import asyncio
import json
import logging
import os
import socket
from typing import Awaitable, Callable

from .config import NisfereConfig

logger = logging.getLogger(__name__)

MessageHandler = Callable[[str], Awaitable[None]]

# Per the systemd socket activation protocol, the first fd systemd
# passes to an activated process is always fd 3 (stdin/stdout/stderr
# occupy 0/1/2). LISTEN_FDS tells you how many were passed; we only
# ever expect one here.
_SYSTEMD_LISTEN_FDS_START = 3

# One command is one line. asyncio's default of 64 KiB is too small for
# e.g. staging a few thousand files by name.
_MAX_COMMAND_BYTES = 16 * 1024 * 1024

# How long a client may leave its messages unread before it's dropped.
_SEND_TIMEOUT_SECONDS = 10.0


class DevShellSocket:
    def __init__(self, path: str | None = None):
        self.path = path or str(NisfereConfig().socket_path)
        self.active_connections: set[asyncio.StreamWriter] = set()
        self._message_handler: MessageHandler | None = None
        # Strong references, asyncio itself keeps only weak ones.
        self._command_tasks: set[asyncio.Task] = set()

    # ── Server lifecycle ────────────────────────────────────────────────────

    def _get_systemd_socket(self) -> socket.socket | None:
        """Return the socket systemd handed us via socket activation, or
        None if we weren't started that way — in which case start_server
        falls back to creating (and owning) the socket file itself, same
        as before. This makes `python3 main.py` still work unchanged for
        local/manual runs with no systemd involved at all."""
        listen_pid = os.environ.get("LISTEN_PID")
        listen_fds = os.environ.get("LISTEN_FDS")

        if not listen_pid or not listen_fds:
            return None

        try:
            if int(listen_pid) != os.getpid():
                # These env vars can be inherited by child processes that
                # aren't actually the intended socket-activation target —
                # only trust them if they were meant for THIS process.
                return None
            if int(listen_fds) < 1:
                return None
        except ValueError:
            logger.warning("Malformed LISTEN_PID/LISTEN_FDS, ignoring")
            return None

        sock = socket.socket(fileno=_SYSTEMD_LISTEN_FDS_START)
        sock.setblocking(False)
        logger.info("Using systemd-provided socket (socket activation)")
        return sock

    async def start_server(self, message_handler: MessageHandler) -> asyncio.Server:
        self._message_handler = message_handler

        systemd_sock = self._get_systemd_socket()
        if systemd_sock is not None:
            # The file is systemd's, which goes on listening on it when we
            # stop. Python would delete it, and after a logout and a login
            # the shell would find nothing to connect to.
            server = await asyncio.start_unix_server(
                self._handle_client,
                sock=systemd_sock,
                limit=_MAX_COMMAND_BYTES,
                cleanup_socket=False,
            )
            logger.info("Socket listening via systemd activation on %s", self.path)
        else:
            self._remove_stale_socket()
            server = await asyncio.start_unix_server(
                self._handle_client, path=self.path, limit=_MAX_COMMAND_BYTES
            )
            os.chmod(self.path, 0o600)  # owner-only access
            logger.info(
                "Socket listening on %s (self-managed, no systemd activation)",
                self.path,
            )

        return server

    def _remove_stale_socket(self) -> None:
        try:
            os.unlink(self.path)
            logger.debug("Removed stale socket at %s", self.path)
        except FileNotFoundError:
            pass
        except OSError as e:
            logger.warning("Could not remove stale socket: %s", e)

    # ── Client handler ──────────────────────────────────────────────────────

    async def _handle_client(
        self, reader: asyncio.StreamReader, writer: asyncio.StreamWriter
    ) -> None:
        addr = writer.get_extra_info("peername", "unknown")
        logger.info("Client connected: %s", addr)
        self.active_connections.add(writer)
        try:
            while True:
                data = await reader.readline()
                if not data:
                    break
                message = data.decode("utf-8", errors="replace").strip()
                if message and self._message_handler:
                    # Each command runs as its own task, so a slow one
                    # (Docker prune, git push) doesn't stop this loop from
                    # reading the next. So commands can finish in a
                    # different order than they arrived. A module that needs
                    # a strict order has to queue them itself.
                    #
                    # They keep running if the client disconnects: reloading
                    # the shell must not abandon a commit or a compose
                    # action halfway. Answers go to whoever is connected.
                    task = asyncio.create_task(self._run_handler(message, addr))
                    self._command_tasks.add(task)
                    task.add_done_callback(self._command_tasks.discard)
        except (asyncio.CancelledError, ConnectionError):
            pass
        except ValueError:
            logger.error(
                "Client %s sent a command over %d bytes, disconnecting it",
                addr,
                _MAX_COMMAND_BYTES,
            )
        except Exception as e:
            logger.error("Unexpected error for client %s: %s", addr, e)
        finally:
            logger.info("Client disconnected: %s", addr)
            self._drop(writer)

    async def _run_handler(self, message: str, addr) -> None:
        """Runs one command's handler and makes sure a failure in it is
        logged instead of vanishing — since these run as detached tasks
        now (see _handle_client), nothing else would catch or report an
        exception raised in here otherwise."""
        try:
            await self._message_handler(message)
        except Exception as e:
            logger.error("Message handler error for client %s: %s", addr, e)

    def _drop(self, writer: asyncio.StreamWriter) -> None:
        self.active_connections.discard(writer)
        # Not close(), which waits for a client that may never read again.
        writer.transport.abort()

    # ── Outgoing broadcast ──────────────────────────────────────────────────

    def has_active_connections(self) -> bool:
        return bool(self.active_connections)

    async def send(self, data: dict) -> None:
        """Broadcast a JSON message to all connected clients."""
        if not self.active_connections:
            return

        payload = (json.dumps(data) + "\n").encode("utf-8")
        writers = list(self.active_connections)

        # Everyone gets the message before waiting for anyone, so a client
        # that stopped reading can't delay the others.
        for writer in writers:
            writer.write(payload)
        await asyncio.gather(*(self._drain(writer) for writer in writers))

    async def _drain(self, writer: asyncio.StreamWriter) -> None:
        """Waits until the client has caught up, which also slows down
        whoever produces the messages (e.g. a fast Docker log)."""
        try:
            await asyncio.wait_for(writer.drain(), timeout=_SEND_TIMEOUT_SECONDS)
        except (asyncio.TimeoutError, OSError) as e:
            if writer in self.active_connections:
                reason = str(e) or "it stopped reading"
                logger.warning("Send failed, dropping connection: %s", reason)
                self._drop(writer)
