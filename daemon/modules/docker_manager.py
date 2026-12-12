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


async def handle_command(action: str, payload: dict, sock) -> None:
    target = payload.get("target")
    action_type = payload.get("action_type", "container")
    logger.info("Docker · %s · %s → %s", action_type, action, target)

    try:
        match action:
            case "get_stats":
                stats = await asyncio.to_thread(docker_svc.get_docker_status)
                await sock.send(stats)

            case "inspect_container":
                details = await asyncio.to_thread(
                    docker_svc.get_container_details, target
                )
                await sock.send(details)

            case "start_stream":
                await _streams.start(target, sock)

            case "stop_stream":
                await _streams.stop()

            case _:
                # Container / image / volume / compose actions
                if action_type == "compose":
                    success = await docker_svc.docker_action_async(
                        action, target, action_type
                    )
                else:
                    success = await asyncio.to_thread(
                        docker_svc.docker_action, action, target, action_type
                    )

                # Explicit, correlated "this specific action just finished"
                # message — sent BEFORE the generic stats refresh below, and
                # deliberately separate from it. The client can't reliably
                # infer "my action is done" from the next docker_stats that
                # happens to arrive, because the client also polls get_stats
                # on its own independent timer — an unrelated periodic poll
                # response could arrive WHILE this action is still running
                # and would look identical to a real completion. Carrying
                # action_type/action/target here lets the client match this
                # response to the specific action that triggered it, with
                # no ambiguity, regardless of what else is in flight.
                #
                # For compose, `target` is the whole project object the
                # client sent (working_dir, config_files, a snapshot of its
                # containers, ...) — only working_dir is a stable
                # correlation key, so that's all we echo back here rather
                # than the full (and potentially large/stale) object.
                result_target = target
                if action_type == "compose" and isinstance(target, dict):
                    result_target = {"working_dir": target.get("working_dir", "")}

                await sock.send(
                    {
                        "type": "action_result",
                        "payload": {
                            "action_type": action_type,
                            "action": action,
                            "target": result_target,
                            "success": success,
                        },
                    }
                )

                if success:
                    await sock.send(
                        await asyncio.to_thread(docker_svc.get_docker_status)
                    )
                else:
                    await sock.send(
                        {
                            "type": "error",
                            "payload": {
                                "action": action,
                                "error": "Docker action failed",
                            },
                        }
                    )

    except Exception as e:
        logger.error("Docker command error [%s]: %s", action, e)
        exc_target = target
        if action_type == "compose" and isinstance(target, dict):
            exc_target = {"working_dir": target.get("working_dir", "")}
        await sock.send(
            {
                "type": "action_result",
                "payload": {
                    "action_type": action_type,
                    "action": action,
                    "target": exc_target,
                    "success": False,
                },
            }
        )
        await sock.send(
            {
                "type": "error",
                "payload": {"action": action, "error": str(e)},
            }
        )
