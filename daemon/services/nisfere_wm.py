"""
Everything the daemon asks of nisfere-wm, Nisfere's own window manager for
river, as hyprland.py does for Hyprland.

There is nothing to tell it: it reads nisfere.toml again by itself whenever the
templates are rendered.
"""

import json
import logging
import os
import socket
from pathlib import Path

logger = logging.getLogger(__name__)


def screen_size() -> tuple[int, int] | None:
    """The largest width and height of the screens in use, in real pixels;
    None when it isn't running."""
    folder = Path(os.environ.get("XDG_RUNTIME_DIR", f"/run/user/{os.getuid()}"))
    for path in folder.glob("nisfere-wm-*.sock"):
        try:
            with socket.socket(socket.AF_UNIX) as sock:
                sock.settimeout(2)
                sock.connect(str(path))
                # Whoever connects is sent the whole state, in one line.
                with sock.makefile() as lines:
                    modes = [s["mode"] for s in json.loads(lines.readline())["screens"]]
            if modes:
                return max(int(w) for w, _ in modes), max(int(h) for _, h in modes)
        except (OSError, ValueError, KeyError, TypeError) as e:
            # Left behind by one that crashed, or of another version.
            logger.debug("Cannot read the screen size from %s: %s", path, e)
    return None
