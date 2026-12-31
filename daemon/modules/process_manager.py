"""
process_manager.py — process listing for the System Monitor tool.

Everything else the System Monitor UI needs (overall CPU%, RAM%, uptime,
username, distro name) already exists via SystemInfo/SystemStatsService.
This module's jobs are the per-process breakdown, swap, and ending the
user's own processes.
"""

import asyncio
import logging
import os
import signal
import time
from dataclasses import dataclass

import psutil

logger = logging.getLogger(__name__)

_current_uid = os.getuid()
_TICKS_PER_SECOND = os.sysconf("SC_CLK_TCK")
_PAGE_BYTES = os.sysconf("SC_PAGE_SIZE")

# CPU usage is the difference between two samples. If the previous one is
# missing or older than this (the tool was just opened, or the refresh was
# paused), take two quick ones instead of showing the average since then.
_MAX_SAMPLE_AGE_SECONDS = 20.0
_QUICK_SAMPLE_SECONDS = 0.5

# A command line is shown on one line; longer ones are cut.
_MAX_CMD_CHARS = 400
# How long an ended process gets to go before the answer says it didn't.
_TERM_WAIT_SECONDS = 3.0

# Never ended from the monitor, even when they are the user's: the session
# itself, the shell drawing the monitor, and this daemon (pid checked below).
_PROTECTED_NAMES = {
    "systemd",
    "Hyprland",
    "hyprland",
    "river",
    "nisfere-wm",
    "quickshell",
    "qs",
    "dbus-daemon",
    "dbus-broker",
    "pipewire",
    "wireplumber",
    "Xwayland",
}


@dataclass
class _Process:
    # PIDs get reused, so a PID is the same process only if this matches too.
    start_time: int
    comm: str
    name: str
    is_system: bool
    cpu_ticks: int
    rss_bytes: int
    cmd: str
    is_protected: bool
    cpu_percent: float = 0.0


_tracked: dict[int, _Process] = {}
_last_sample: float | None = None  # time.monotonic()

# The state above belongs to one request at a time.
_lock = asyncio.Lock()


def _read_process(pid: int) -> _Process:
    """One read of /proc/<pid>/stat has everything that changes. psutil would
    need several reads per process to get the same."""
    with open(f"/proc/{pid}/stat", "rb") as f:
        stat = f.read().decode(errors="replace")
    # The name is in parentheses and may itself contain spaces and ")".
    comm = stat[stat.index("(") + 1 : stat.rindex(")")]
    # Starts at field 3 of proc_pid_stat(5), so field N is fields[N - 3].
    fields = stat[stat.rindex(")") + 2 :].split()
    start_time = int(fields[22 - 3])

    old = _tracked.get(pid)
    if old and old.start_time == start_time and old.comm == comm:
        name, is_system, cmd, is_protected = old.name, old.is_system, old.cmd, old.is_protected
    else:
        # Read once per process: none of these change while it runs.
        proc = psutil.Process(pid)
        # The kernel cuts names at 15 characters, psutil finds the rest.
        name = proc.name()
        is_system = proc.uids().real != _current_uid
        try:
            cmd = " ".join(proc.cmdline())[:_MAX_CMD_CHARS]
        except psutil.Error:
            cmd = ""
        is_protected = _is_protected(pid, name)

    return _Process(
        start_time=start_time,
        comm=comm,
        name=name,
        is_system=is_system,
        cpu_ticks=int(fields[14 - 3]) + int(fields[15 - 3]),
        rss_bytes=int(fields[24 - 3]) * _PAGE_BYTES,
        cmd=cmd,
        is_protected=is_protected,
    )


def _is_protected(pid: int, name: str) -> bool:
    return pid <= 1 or pid in (os.getpid(), os.getppid()) or name in _PROTECTED_NAMES


def _start_time(pid: int) -> int | None:
    """The process's start time, which tells it apart from a later one
    that got the same pid; None when it is gone."""
    try:
        with open(f"/proc/{pid}/stat", "rb") as f:
            stat = f.read().decode(errors="replace")
        return int(stat[stat.rindex(")") + 2 :].split()[22 - 3])
    except (OSError, ValueError, IndexError):
        return None


def _sample() -> None:
    global _tracked, _last_sample

    now = time.monotonic()
    elapsed = now - _last_sample if _last_sample is not None else 0.0
    current: dict[int, _Process] = {}

    for entry in os.listdir("/proc"):
        if not entry.isdigit():
            continue
        pid = int(entry)
        try:
            process = _read_process(pid)
        except (OSError, ValueError, psutil.Error):
            continue  # Ended meanwhile
        old = _tracked.get(pid)
        if old and old.start_time == process.start_time and elapsed > 0:
            seconds = (process.cpu_ticks - old.cpu_ticks) / _TICKS_PER_SECOND
            process.cpu_percent = max(0.0, seconds / elapsed * 100)
        current[pid] = process

    _tracked = current
    _last_sample = now


def list_processes() -> list[dict]:
    """All processes, heaviest first. Blocks, so call it in a thread."""
    age = time.monotonic() - _last_sample if _last_sample is not None else None
    if age is None or age > _MAX_SAMPLE_AGE_SECONDS:
        _sample()
        time.sleep(_QUICK_SAMPLE_SECONDS)
    _sample()

    results = [
        {
            "pid": pid,
            "name": p.name,
            "cpuPercent": round(p.cpu_percent, 1),
            "memMb": round(p.rss_bytes / (1024 * 1024), 1),
            "isSystem": p.is_system,
            "protected": p.is_protected,
            "cmd": p.cmd,
            "start": p.start_time,
        }
        for pid, p in _tracked.items()
        # Idle kernel threads: a couple of hundred rows of zeros.
        if p.rss_bytes > 0 or p.cpu_percent >= 0.05
    ]
    results.sort(key=lambda p: p["memMb"], reverse=True)
    return results


def _swap() -> dict:
    swap = psutil.swap_memory()
    return {"swapUsedMb": round(swap.used / (1024 * 1024)), "swapTotalMb": round(swap.total / (1024 * 1024))}


def _signal_one(pid: int, start: int, sig: int) -> str:
    """Sends sig to pid if it is still the process the user saw and theirs
    to end. Returns "" when sent, else why not."""
    if _start_time(pid) != start:
        return "already ended"
    try:
        process = psutil.Process(pid)
        if process.uids().real != _current_uid:
            return "owned by another user"
        if _is_protected(pid, process.name()):
            return "part of the session, not ended from here"
        os.kill(pid, sig)
        return ""
    except ProcessLookupError:
        return "already ended"
    except psutil.NoSuchProcess:
        return "already ended"
    except (PermissionError, psutil.AccessDenied):
        return "not allowed"
    except OSError as e:
        return e.strerror or str(e)


async def _end(targets: list[dict], force: bool) -> dict:
    """Ends the targets ({pid, start}); after a plain end, waits a moment
    and says which of them are still running."""
    sig = signal.SIGKILL if force else signal.SIGTERM
    sent: list[dict] = []
    failed: list[dict] = []
    for target in targets:
        try:
            pid, start = int(target["pid"]), int(target["start"])
        except (KeyError, TypeError, ValueError):
            continue
        reason = _signal_one(pid, start, sig)
        if reason == "":
            sent.append({"pid": pid, "start": start})
        elif reason != "already ended":
            failed.append({"pid": pid, "reason": reason})

    deadline = time.monotonic() + (1.0 if force else _TERM_WAIT_SECONDS)
    alive = sent
    while alive and time.monotonic() < deadline:
        await asyncio.sleep(0.2)
        alive = [t for t in alive if _start_time(t["pid"]) == t["start"]]
    return {
        "force": force,
        "ended": len(sent) - len(alive),
        "stillRunning": alive,
        "failed": failed,
    }


async def handle_command(action: str, payload: dict, sock) -> None:
    match action:
        case "get_processes":
            async with _lock:
                processes = await asyncio.to_thread(list_processes)
            await sock.send(
                {
                    "type": "process_list",
                    "payload": {
                        "processes": processes,
                        "count": len(processes),
                        **_swap(),
                    },
                }
            )

        case "end":
            targets = payload.get("targets") or []
            force = bool(payload.get("force"))
            logger.info(
                "Processes · %s %s", "kill" if force else "end",
                ", ".join(str(t.get("pid")) for t in targets if isinstance(t, dict)),
            )
            result = await _end([t for t in targets if isinstance(t, dict)], force)
            await sock.send(
                {
                    "type": "process_end_result",
                    "payload": {"name": payload.get("name") or "", **result},
                }
            )

        case _:
            logger.warning("Unknown process action: '%s'", action)
