"""
Everything the daemon asks of Hyprland or tells it: the only file here
that runs hyprctl, as HyprlandData.qml is in the shell.

Nothing raises: without Hyprland, a command is logged and skipped.
"""

import json
import logging
import subprocess

logger = logging.getLogger(__name__)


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
            ["hyprctl", "monitors", "-j"], capture_output=True, check=True, timeout=5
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


def _run(*args: str) -> None:
    try:
        subprocess.run(["hyprctl", *args], check=False)
        logger.debug("hyprctl %s done.", args[0])
    except Exception as e:
        logger.warning("hyprctl %s failed (non-fatal): %s", args[0], e)
