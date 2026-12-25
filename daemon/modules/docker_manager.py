import asyncio
import codecs
import json
import logging

from services.docker_service import DockerService

logger = logging.getLogger(__name__)

docker_svc = DockerService()


# ── Live stats and logs ───────────────────────────────────────────────────────


class _Streams:
    """The live stats and logs of one container at a time."""

    def __init__(self):
        self._running: list[tuple[asyncio.Task, asyncio.subprocess.Process]] = []
        self._watcher: asyncio.Task | None = None
        # Starting takes a moment. Without this, two quick starts would both
        # go through and mix the output of two containers.
        self._lock = asyncio.Lock()

    async def start(self, container_id: str, sock) -> None:
        async with self._lock:
            self._stop()
            proc = await docker_svc.get_stats_process(container_id)
            self._add(_stream_stats(proc, sock), proc)
            proc = await docker_svc.get_logs_process(container_id)
            self._add(_stream_logs(proc, sock), proc)
            self._watcher = asyncio.create_task(self._stop_when_unseen(sock))

    async def _stop_when_unseen(self, sock) -> None:
        while sock.has_active_connections():
            await asyncio.sleep(2)
        self._watcher = None
        await self.stop()

    async def stop(self) -> None:
        async with self._lock:
            self._stop()

    def _add(self, coro, proc) -> None:
        self._running.append((asyncio.create_task(coro), proc))

    def _stop(self) -> None:
        if self._watcher:
            self._watcher.cancel()
            self._watcher = None
        for task, proc in self._running:
            task.cancel()
            _terminate(proc)
        self._running.clear()


_streams = _Streams()


def _terminate(proc) -> None:
    try:
        proc.terminate()
    except ProcessLookupError:
        pass  # Already exited


async def _stream_stats(proc, sock) -> None:
    try:
        while True:
            line = await proc.stdout.readline()
            if not line:
                break
            raw = line.decode("utf-8", errors="replace")
            start = raw.find("{")
            end = raw.rfind("}") + 1
            if start == -1 or end == 0:
                continue
            try:
                stats = json.loads(raw[start:end])
            except json.JSONDecodeError:
                continue
            await sock.send({"type": "stream_stat", "payload": stats})
    except Exception as e:
        logger.error("Docker stats stream failed: %s", e)
    finally:
        _terminate(proc)


async def _stream_logs(proc, sock) -> None:
    # In chunks, not in lines: a line can be longer than readline() accepts.
    # The decoder keeps a character that is split between two chunks, and
    # replaces bytes that are not valid UTF-8.
    decoder = codecs.getincrementaldecoder("utf-8")(errors="replace")
    try:
        while True:
            chunk = await proc.stdout.read(65536)
            text = decoder.decode(chunk, final=not chunk)
            if text:
                await sock.send({"type": "stream_log", "payload": text})
            if not chunk:
                break
    except Exception as e:
        logger.error("Docker log stream failed: %s", e)
    finally:
        _terminate(proc)


# ── Command handler ───────────────────────────────────────────────────────────


# Polls and stream commands come every few seconds; only actions that
# change something are worth an info line.
_QUIET = {"get_stats", "inspect_container", "start_stream", "stop_stream"}


def _result_target(target, action_type):
    # A compose target is the whole project the client sent; working_dir is
    # the part that names it.
    # A stack adds its files, so its own button is told apart from the
    # project's.
    if action_type == "compose" and isinstance(target, dict):
        out = {"working_dir": target.get("working_dir", "")}
        if target.get("files"):
            out["files"] = target["files"]
        return out
    return target


async def handle_command(action: str, payload: dict, sock) -> None:
    target = payload.get("target")
    action_type = payload.get("action_type", "container")
    log = logger.debug if action in _QUIET else logger.info
    log("Docker · %s · %s → %s", action_type, action, _result_target(target, action_type))

    try:
        match action:
            case "get_stats":
                include = payload.get("include") or ()
                stats = await asyncio.to_thread(docker_svc.get_docker_status, include)
                await sock.send(stats)

            case "inspect_container":
                details = await asyncio.to_thread(
                    docker_svc.get_container_details,
                    target,
                    payload.get("with_logs", True),
                )
                await sock.send(details)

            case "start_stream":
                await _streams.start(target, sock)

            case "stop_stream":
                await _streams.stop()

            case _:
                # Container / image / volume / compose actions
                if action_type == "compose":
                    error = await docker_svc.docker_action_async(
                        action, target, action_type
                    )
                else:
                    error = await asyncio.to_thread(
                        docker_svc.docker_action, action, target, action_type
                    )
                await _send_result(sock, action, target, action_type, error)
                # Even a failed action may have changed something, such as a
                # compose up that started half its services.
                await sock.send(await asyncio.to_thread(docker_svc.get_docker_status))

    except Exception as e:
        logger.error("Docker command error [%s]: %s", action, e)
        if action in _QUIET:
            await sock.send(
                {
                    "type": "docker_error",
                    "payload": {"action": action, "target": "", "error": str(e)},
                }
            )
        else:
            await _send_result(sock, action, target, action_type, str(e) or "failed")


async def _send_result(sock, action, target, action_type, error: str) -> None:
    """The one answer to an action: the client matches it to the button that
    asked by action_type, action and target. error is "" on success."""
    await sock.send(
        {
            "type": "action_result",
            "payload": {
                "action_type": action_type,
                "action": action,
                "target": _result_target(target, action_type),
                "success": not error,
                "error": error,
            },
        }
    )
