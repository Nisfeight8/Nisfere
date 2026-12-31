"""
The compositor in use, whichever it is: Hyprland, or river with nisfere-wm. The
rest of the daemon goes through here, as the shell does through Compositor.qml.

The daemon can outlive a session and see the other compositor in the next, so
it looks every time. The configs of both are always written (templates.json).
"""

from . import hyprland, nisfere_wm


def apply(cursor_theme: str = "", cursor_size: int = 24) -> None:
    """Has it take its new config, and the cursor. nisfere-wm sees by itself
    that its file has changed, and has the cursor in there."""
    if not hyprland.running():
        return
    if cursor_theme:
        hyprland.set_cursor(cursor_theme, cursor_size)
    hyprland.reload()


def screen_size() -> tuple[int, int] | None:
    """The largest width and height of the screens in use, in real pixels;
    None when they can't be read."""
    # Hyprland first: with both, the other one runs in a window of it.
    if hyprland.running():
        return hyprland.screen_size()
    return nisfere_wm.screen_size()
