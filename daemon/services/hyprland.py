"""
Everything the daemon asks of Hyprland or tells it: the only file here
that runs hyprctl, as HyprlandData.qml is in the shell.

Nothing raises: without Hyprland, a command is logged and skipped. The one
that runs is looked up each time: after a new login it isn't the one that the
daemon was started from.
"""

import json
import logging
import os
import socket
import subprocess
from pathlib import Path

logger = logging.getLogger(__name__)


def running() -> bool:
    return _instance() is not None


def set_cursor(theme: str, size: int) -> None:
    """Changes the live cursor, for hyprcursor-aware apps."""
    _run("setcursor", theme, str(size))


def reload() -> None:
    """Makes Hyprland read its config again."""
    _run("reload")


def screen_size() -> tuple[int, int] | None:
    """The largest width and height of the screens in use, in real pixels;
    None when they can't be read."""
    try:
        out = subprocess.run(
            ["hyprctl", "-i", _instance() or "0", "monitors", "-j"], capture_output=True, check=True, timeout=5
        ).stdout
        monitors = [m for m in json.loads(out) if not m.get("disabled")]
        if monitors:
            return (
                max(int(m["width"]) for m in monitors),
                max(int(m["height"]) for m in monitors),
            )
    except (OSError, subprocess.SubprocessError, ValueError, KeyError, TypeError) as e:
        logger.debug("Cannot read the screen size: %s", e)
    return None


def _instance() -> str | None:
    """The signature of a Hyprland that answers, our own if it still does."""
    folder = Path(os.environ.get("XDG_RUNTIME_DIR", f"/run/user/{os.getuid()}")) / "hypr"
    own = os.environ.get("HYPRLAND_INSTANCE_SIGNATURE", "")
    # The folder of one that crashed stays.
    for path in sorted(folder.glob("*/.socket.sock"), key=lambda p: p.parent.name != own):
        try:
            with socket.socket(socket.AF_UNIX) as sock:
                sock.settimeout(2)
                sock.connect(str(path))
            return path.parent.name
        except OSError:
            continue
    return None


def _run(*args: str) -> None:
    try:
        subprocess.run(["hyprctl", "-i", _instance() or "0", *args], check=False)
        logger.debug("hyprctl %s done.", args[0])
    except Exception as e:
        logger.warning("hyprctl %s failed (non-fatal): %s", args[0], e)
