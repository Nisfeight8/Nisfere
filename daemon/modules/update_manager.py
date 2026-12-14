import asyncio
import json
import logging
import os
import signal
import subprocess
import time

from services.config import NisfereConfig

logger = logging.getLogger(__name__)

# A dead network can make checkupdates wait for a very long time.
_CHECK_TIMEOUT_SECONDS = 120.0

# The check after login: waits before each try, the network may not be up yet.
_LOGIN_CHECK_DELAYS = (30, 60, 300)
# Skipped if the last check is newer than this, e.g. on a daemon restart.
_LOGIN_CHECK_MIN_AGE = 3600

# pacman runs in this systemd scope instead of the daemon's own service, so
# that restarting the daemon can't kill it in the middle of an update.
_SCOPE = "nisfere-update.scope"
_LOG_PATH = NisfereConfig().cache_dir / "update.log"
# The last successful check, so that it survives a daemon restart.
_CACHE_PATH = NisfereConfig().cache_dir / "updates.json"

_cached_updates: list[dict] = []
_last_check: float | None = None  # time.time() of the last successful check

_check_task: asyncio.Task | None = None
_report_check_error = False  # whether the user asked for the running check
_update_task: asyncio.Task | None = None


class CheckError(Exception):
    """The check itself failed, so the number of updates is unknown."""


# ── Saved check ──────────────────────────────────────────────────────────────


def _load_cache() -> None:
    global _cached_updates, _last_check
    try:
        data = json.loads(_CACHE_PATH.read_text())
        checked_at = float(data["checkedAt"])
        updates = [
            {key: str(u[key]) for key in ("name", "current", "new")}
            for u in data["updates"]
        ]
    except FileNotFoundError:
        return
    except (OSError, ValueError, KeyError, TypeError) as e:
        logger.warning("Ignoring the saved update check: %s", e)
        return
    _cached_updates, _last_check = updates, checked_at


def _save_cache() -> None:
    try:
        _CACHE_PATH.parent.mkdir(parents=True, exist_ok=True)
        tmp = _CACHE_PATH.with_suffix(".tmp")
        tmp.write_text(
            json.dumps({"checkedAt": _last_check, "updates": _cached_updates})
        )
        os.replace(tmp, _CACHE_PATH)
    except OSError as e:
        logger.warning("Could not save the update check: %s", e)


async def _drop_installed_updates() -> None:
    """Forgets updates that were installed since the check, e.g. in a terminal."""
    global _cached_updates
    checked = _cached_updates
    if not checked:
        return
    try:
        proc = await asyncio.create_subprocess_exec(
            "pacman",
            "-Q",
            stdin=asyncio.subprocess.DEVNULL,
            stdout=asyncio.subprocess.PIPE,
            stderr=asyncio.subprocess.DEVNULL,
        )
        stdout, _ = await proc.communicate()
    except OSError:
        return
    # Also skipped if a new check replaced the list while pacman was running.
    if proc.returncode != 0 or _cached_updates is not checked:
        return
    installed = set(stdout.decode(errors="replace").splitlines())
    _cached_updates = [u for u in checked if f"{u['name']} {u['current']}" in installed]


_load_cache()


# ── Checking ─────────────────────────────────────────────────────────────────


async def _run_checkupdates() -> list[dict]:
    try:
        proc = await asyncio.create_subprocess_exec(
            "checkupdates",
            "--nocolor",
            stdin=asyncio.subprocess.DEVNULL,
            stdout=asyncio.subprocess.PIPE,
            stderr=asyncio.subprocess.PIPE,
            start_new_session=True,
        )
    except FileNotFoundError:
        raise CheckError("checkupdates not found, install pacman-contrib") from None

    try:
        stdout, stderr = await asyncio.wait_for(
            proc.communicate(), timeout=_CHECK_TIMEOUT_SECONDS
        )
    except asyncio.TimeoutError:
        try:
            # The whole group, it runs pacman through fakeroot.
            os.killpg(proc.pid, signal.SIGTERM)
        except ProcessLookupError:
            pass
        await proc.wait()
        raise CheckError("Timed out, check your connection") from None

    # 2 means there are no updates.
    if proc.returncode not in (0, 2):
        message = stderr.decode(errors="replace").strip().removeprefix("==> ERROR: ")
        raise CheckError(message or f"checkupdates failed (exit {proc.returncode})")

    updates = []
    for line in stdout.decode(errors="replace").splitlines():
        parts = line.split()
        if len(parts) >= 4:
            updates.append({"name": parts[0], "current": parts[1], "new": parts[3]})
    return updates


async def _send_updates(sock, error: str = "", cached: bool = False) -> None:
    await sock.send(
        {
            "type": "arch_updates",
            "payload": {
                "updates": _cached_updates,
                "count": len(_cached_updates),
                "checkedAt": _last_check,
                "updateRunning": await _is_update_running(sock),
                "error": error,
                "cached": cached,
            },
        }
    )


async def _check(sock) -> None:
    global _cached_updates, _last_check, _report_check_error

    error = ""
    try:
        _cached_updates = await _run_checkupdates()
        _last_check = time.time()
        _save_cache()
        logger.info("Arch updates: %d available", len(_cached_updates))
    except Exception as e:
        # Keeps the previous list: "unknown" must not look like "no updates".
        logger.warning("Update check failed: %s", e)
        error = str(e)
    report_error, _report_check_error = _report_check_error, False
    if not error or report_error:
        await _send_updates(sock, error)


def _start_check(sock, quiet: bool = False) -> asyncio.Task:
    """quiet: a failure is only logged, unless the user asks meanwhile."""
    # Two checks at once would fight over the same temporary database.
    global _check_task, _report_check_error
    if not quiet:
        _report_check_error = True
    if _check_task is None or _check_task.done():
        _check_task = asyncio.create_task(_check(sock))
    return _check_task


async def check_after_login(sock) -> None:
    for delay in _LOGIN_CHECK_DELAYS:
        await asyncio.sleep(delay)
        # abs(): a wrong clock must not block the check with a future time.
        if _last_check and abs(time.time() - _last_check) < _LOGIN_CHECK_MIN_AGE:
            return
        # The end of an update is followed by a check anyway.
        if await _is_update_running(sock):
            return
        await _start_check(sock, quiet=True)


# ── Updating ─────────────────────────────────────────────────────────────────


async def _stream_line(sock, line: str, status: str = "running") -> None:
    await sock.send(
        {"type": "update_stream", "payload": {"line": line, "status": status}}
    )


async def _succeeds(*cmd: str) -> bool:
    try:
        proc = await asyncio.create_subprocess_exec(
            *cmd,
            stdin=asyncio.subprocess.DEVNULL,
            stdout=asyncio.subprocess.DEVNULL,
            stderr=asyncio.subprocess.DEVNULL,
        )
        return await proc.wait() == 0
    except OSError:
        return False


async def _is_scope_active() -> bool:
    return await _succeeds("systemctl", "--user", "--quiet", "is-active", _SCOPE)


async def _is_update_running(sock) -> bool:
    if _update_task is not None and not _update_task.done():
        return True
    if not await _is_scope_active():
        return False
    # Started before the daemon was restarted: report when it ends.
    _start_update_task(_wait_for_scope(), sock)
    return True


async def _wait_for_scope() -> None:
    while await _is_scope_active():
        await asyncio.sleep(2)


def _start_update_task(coro, sock) -> None:
    """Only one at a time, every end of an update is followed by a check."""
    global _update_task
    if _update_task is not None and not _update_task.done():
        coro.close()
        return
    _update_task = asyncio.create_task(coro)
    _update_task.add_done_callback(
        lambda t: None if t.cancelled() else _start_check(sock)
    )


async def _stream_log(proc: subprocess.Popen, log, sock) -> None:
    """
    Follows the log file until the update ends.
    pacman separates its progress lines with \\r, so both \\r and \\n end
    a line here. Skips consecutive identical lines (download progress spam).
    """
    buffer = b""
    last_line = ""

    while True:
        # Before reading: whatever was written up to the exit is still read.
        finished = proc.poll() is not None
        chunk = log.read()
        buffer += chunk
        parts = buffer.replace(b"\r", b"\n").split(b"\n")
        # Keep the incomplete last line for the next round.
        buffer = b"" if finished else parts.pop()

        for part in parts:
            line = part.decode("utf-8", errors="replace").strip()
            if line and line != last_line:
                await _stream_line(sock, line)
                last_line = line

        if finished:
            return
        await asyncio.sleep(0.2)


async def _run_update(sock) -> None:
    """
    Runs pacman -Syu and streams its output live via socket.

    Auth strategy:
      1. sudo -n  → no dialog, if the user accepted install.sh's sudoers
         rule. The rule allows exactly these two pacman commands, so they
         must stay the same as in install.sh.
      2. pkexec   → polkit GUI dialog, needs a running polkit agent.
    """
    global _cached_updates

    await _stream_line(sock, "Checking authentication...", "start")

    if await _succeeds("sudo", "-n", "/usr/bin/pacman", "--version"):
        await _stream_line(sock, "Using sudo (NOPASSWD)")
        auth = ["sudo", "-n"]
    else:
        await _stream_line(sock, "Requesting polkit authorization...")
        auth = ["pkexec"]

    _LOG_PATH.parent.mkdir(parents=True, exist_ok=True)
    with open(_LOG_PATH, "wb") as output, open(_LOG_PATH, "rb") as log:
        # Writes to a file, not to a pipe: a pipe would break together with
        # the daemon and take pacman down. Popen instead of asyncio, because
        # asyncio kills its child processes when the loop closes.
        proc = subprocess.Popen(
            # fmt: off
            [
                "systemd-run", "--user", "--scope", "--quiet", "--collect",
                f"--unit={_SCOPE}", "--",
                *auth, "/usr/bin/pacman", "-Syu", "--noconfirm",
            ],
            # fmt: on
            stdin=subprocess.DEVNULL,
            stdout=output,
            stderr=subprocess.STDOUT,
            start_new_session=True,
        )
        await _stream_log(proc, log, sock)

    if proc.returncode == 0:
        _cached_updates = []
        await _stream_line(sock, "System is up to date ✓", "done")
    elif auth == ["pkexec"] and proc.returncode == 126:
        await _stream_line(sock, "Update cancelled, nothing was changed", "error")
    elif auth == ["pkexec"] and proc.returncode == 127:
        await _stream_line(
            sock, "Authorization failed. Is a polkit agent running?", "error"
        )
    else:
        await _stream_line(
            sock, f"Update failed (exit {proc.returncode}), see {_LOG_PATH}", "error"
        )


async def _update(sock) -> None:
    try:
        await _run_update(sock)
    except Exception as e:
        logger.error("Update error: %s", e)
        await _stream_line(sock, f"Error: {e}", "error")


# ── Command handler ───────────────────────────────────────────────────────────


async def handle_command(action: str, payload: dict, sock) -> None:
    match action:
        case "check_updates":
            _start_check(sock)

        case "get_cached_updates":
            await _drop_installed_updates()
            await _send_updates(sock, cached=True)

        case "run_updates":
            if await _is_update_running(sock):
                logger.warning("An update is already running")
                await _send_updates(sock, cached=True)
                return
            _start_update_task(_update(sock), sock)

        case _:
            logger.warning("Unknown update action: '%s'", action)
