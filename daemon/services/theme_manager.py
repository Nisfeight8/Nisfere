"""
ThemeManager — orchestrates a theme change end to end:
  1. get raw colors from ColorSource (nisfere_chroma or static json)
  2. merge them into StateManager's 'shared' scope
  3. re-render everything via TemplateRenderer
  4. trigger desktop side-effects via DesktopIntegration

It doesn't do any of steps 1-4 itself anymore. See:
  color_source.py, template_renderer.py, desktop_integration.py,
  state_manager.py
"""

import hashlib
import json
import logging
import math
import os
import re
import shutil
import threading
import time
from pathlib import Path

from PIL import Image

from . import compositor
from .config import NisfereConfig
from .color_source import ColorSource
from .color_utils import filter_darken, filter_lighten, palette_for_mode
from .desktop_integration import DesktopIntegration
from .live_wallpaper import LiveWallpaper, check_video, is_video
from .look_catalog import LookCatalog
from .look_store import LookStore, capture, check_look
from .state_manager import PALETTE_KEYS, StateManager
from .template_renderer import TemplateRenderer

logger = logging.getLogger(__name__)

_IMAGE_EXTENSIONS = {".jpg", ".jpeg", ".png", ".webp", ".gif"}

# Settings that change how the video wallpaper plays.
_LIVE_SETTINGS = {"liveWallpapers", "liveFps"}
_DEFAULT_SCREEN = (1920, 1080)

# Seeded into state.json on first daemon startup (see
# StateManager.seed_defaults) so these exist as real, editable values
# from day one — not just QML-side fallback constants nobody's ever
# confirmed are actually in effect.
_DEFAULT_SETTINGS: dict = {
    "shared": {
        "radius": 20,
        "fontName": "Noto Nerd Font",
        "workspacesPerMonitor": 10,
        "animationsEnabled": True,
        "animationSpeed": 1.0,
    },
    "shell": {
        "style": "glass",
        "enableWidgetBorders": True,
        "outlineColor": "auto",
        "windowsFollowStyle": True,
        "barStyle": "full",
        "screenLayout": "classic",
        "barHeight": 50,
        "screenBorderSize": 10,
        "widgetOpacity": 1.0,
        # The font changes with the style (see Styles.qml), until the user
        # picks one of their own.
        "fontFollowsStyle": True,
        # What's playing, next to the clock, in a horizontal bar.
        "barShowSong": False,
        # The dock: open apps that aren't pinned are shown too.
        "dockShowRunning": True,
        # Screen recording: the sound that goes in ("none", "output",
        # "input" or "both") and a countdown first, in seconds.
        "recordAudio": "output",
        "recordDelay": 0,
        # Screenshots: seconds to wait before one, for any kind.
        "screenshotDelay": 0,
        # Video wallpapers: played at all, how smooth, and whether to stop
        # on battery (that last one is the shell's, see LiveWallpaper.qml).
        "liveWallpapers": True,
        "liveFps": 30,
        "livePauseOnBattery": False,
    },
    "hyprland": {
        "windowLayout": "dwindle",
        # How much of the screen the anchor has, in nisfere-wm.
        "anchorWidth": 0.5,
        "workspaceGaps": 20,
        "windowGapsIn": 6,
        "windowGapsOut": 20,
        "windowBorderSize": 2,
        "opacityActive": 0.95,
        "opacityInactive": 0.85,
        "opacityFullscreen": 1.0,
        "blurEnabled": True,
        "blurSize": 8,
        "blurPasses": 3,
        "blurPopups": True,
        "blurShell": False,
        "windowMotion": "glass",
        "windowBorderColor": "auto",
        "shadowEnabled": True,
        "shadowRange": 15,
        "shadowRenderPower": 4,
        "shadowOffset": 0,
        "windowGlow": 0,
        "windowBorderGradient": False,
        "cursorTheme": "Bibata-Modern-Ice",
        "cursorSize": 24,
        # Fullscreen games show their frames at once.
        "gameTearing": False,
    },
}

# Where the qmltermwidget package installs its bundled color-schemes —
# same directory install.sh chown's to the current user (see chat: no
# per-user override location exists upstream, so this is the only
# writable-without-root place ColorSchemeManager actually scans).
# NOT VERIFIED across all setups — standard Arch Qt6 QML plugin path.
# If your qmltermwidget installs elsewhere, this needs to match
# install.sh's own QMLTERMWIDGET_SCHEMES_DIR.
_QMLTERMWIDGET_SCHEMES_DIR = Path("/usr/lib/qt6/qml/QMLTermWidget/color-schemes")
_QMLTERMWIDGET_BASE_SCHEME = _QMLTERMWIDGET_SCHEMES_DIR / "nisfere.colorscheme"

# The copies made by _update_terminal_color_scheme. Strict, so the cleanup
# can't match any other file in that directory.
_SCHEME_COPY_NAME = re.compile(r"nisfere-[0-9a-f]{8}\.colorscheme")
_SCHEME_COPIES_TO_KEEP = 5


# A key combination as Hyprland takes it: "SUPER + SHIFT + F", "code:65".
_COMBO = re.compile(r"[A-Za-z0-9_:]+( \+ [A-Za-z0-9_:]+)*")


def _validate_keybinds(value) -> None:
    """The changed shortcuts: {default combo: {"to": combo or "" for off,
    "desc": what it does}}. They end up as Lua strings in variables.lua."""
    if not isinstance(value, dict) or len(value) > 500:
        raise ValueError("'keybinds' must be a table of at most 500 shortcuts")
    for default, entry in value.items():
        if not isinstance(default, str) or not _COMBO.fullmatch(default):
            raise ValueError(f"'keybinds': not a key combination: {default!r}")
        if not isinstance(entry, dict) or not isinstance(entry.get("to"), str):
            raise ValueError(f"'keybinds': {default!r} needs a 'to' combination")
        if entry["to"] != "" and not _COMBO.fullmatch(entry["to"]):
            raise ValueError(f"'keybinds': not a key combination: {entry['to']!r}")
        desc = entry.get("desc", "")
        if not isinstance(desc, str) or not desc.isprintable() or any(c in desc for c in "\"'\\"):
            raise ValueError(f"'keybinds': bad description for {default!r}")


# Text that goes inside a Lua string: printable, no quotes or backslash.
def _lua_safe(text) -> bool:
    return isinstance(text, str) and 0 < len(text) <= 200 and text.isprintable() and not any(c in text for c in "\"'\\")


_MODE = re.compile(r"\d{2,5}x\d{2,5}(@\d{1,3}(\.\d{1,3})?)?")
_POSITION = re.compile(r"-?\d{1,6}x-?\d{1,6}")


def _validate_monitors(value) -> None:
    """The screens set in Settings > Displays: {name or description: {output,
    mode, position, scale, transform, disabled, mirror, vrr}}. They end up as Lua
    values in variables.lua, read by monitors.lua."""
    if not isinstance(value, dict) or len(value) > 32:
        raise ValueError("'monitors' must be a table of at most 32 screens")
    for key, m in value.items():
        if not _lua_safe(key) or not isinstance(m, dict):
            raise ValueError(f"'monitors': bad screen {key!r}")
        if m.get("output") not in (key, "desc:" + key):
            raise ValueError(f"'monitors': {key!r} needs its output, the name or desc:description")
        if not isinstance(m.get("disabled"), bool):
            raise ValueError(f"'monitors': {key!r} needs disabled, true or false")
        mode = m.get("mode")
        if not isinstance(mode, str) or not (mode == "preferred" or _MODE.fullmatch(mode)):
            raise ValueError(f"'monitors': bad mode for {key!r}: {mode!r}")
        position = m.get("position")
        if not isinstance(position, str) or not (position == "auto" or _POSITION.fullmatch(position)):
            raise ValueError(f"'monitors': bad position for {key!r}: {position!r}")
        scale = m.get("scale")
        if isinstance(scale, bool) or not isinstance(scale, (int, float)) or not 0.25 <= scale <= 4:
            raise ValueError(f"'monitors': bad scale for {key!r}: {scale!r}")
        transform = m.get("transform")
        if isinstance(transform, bool) or not isinstance(transform, int) or not 0 <= transform <= 7:
            raise ValueError(f"'monitors': bad rotation for {key!r}: {transform!r}")
        mirror = m.get("mirror")
        if mirror != "" and not _lua_safe(mirror):
            raise ValueError(f"'monitors': bad mirror for {key!r}: {mirror!r}")
        # Adaptive sync. Only there once it was used.
        if not isinstance(m.get("vrr", False), bool):
            raise ValueError(f"'monitors': {key!r} needs vrr, true or false")


# The terminal picked in Settings > Default Apps: the program to run, as
# keybinds.lua and the shell start it.
_PROGRAM = re.compile(r"[A-Za-z0-9._+/-]{1,100}")


# An app pinned to the dock: its desktop entry's id ("firefox",
# "org.gnome.Nautilus"), without ".desktop".
_ENTRY_ID = re.compile(r"[A-Za-z0-9._+-]{1,200}")


def _validate_dock_pins(value) -> None:
    """The apps pinned to the dock, in their order: a list of entry ids."""
    if not isinstance(value, list) or len(value) > 50:
        raise ValueError("'dockPins' must be a list of at most 50 apps")
    for entry_id in value:
        if not isinstance(entry_id, str) or not _ENTRY_ID.fullmatch(entry_id):
            raise ValueError(f"'dockPins': not an app id: {entry_id!r}")
    if len(set(value)) != len(value):
        raise ValueError("'dockPins': an app is pinned twice")


def _validate_setting(key: str, value, scope: str) -> None:
    """Raises ValueError for values that would break the rendered configs."""
    if key == "keybinds" and scope == "hyprland":
        _validate_keybinds(value)
        return
    if key == "monitors" and scope == "hyprland":
        _validate_monitors(value)
        return
    if key == "dockPins" and scope == "shell":
        _validate_dock_pins(value)
        return
    if key == "terminal" and scope == "hyprland":
        if not isinstance(value, str) or not _PROGRAM.fullmatch(value):
            raise ValueError(f"'terminal' must be a program name, got {value!r}")
        return
    if isinstance(value, str):
        # Strings end up inside quotes in Lua, CSS and ini files.
        if not value.strip() or not value.isprintable() or any(c in value for c in "\"'\\"):
            raise ValueError(f"'{key}' is empty or has quotes, \\ or control characters")
    elif isinstance(value, (int, float)):
        if not math.isfinite(value) or value < 0:
            raise ValueError(f"'{key}' must be a non-negative number, got {value!r}")
    else:
        raise ValueError(f"'{key}' must be text, a number or a boolean")

    default = _DEFAULT_SETTINGS.get(scope, {}).get(key)
    if default is None:
        return
    # bool is a subclass of int, so compare the kinds explicitly.
    kinds = [
        "boolean" if isinstance(v, bool) else "text" if isinstance(v, str) else "number"
        for v in (default, value)
    ]
    if kinds[0] != kinds[1]:
        raise ValueError(f"'{key}' must be a {kinds[0]}, got {value!r}")


def _check_image(path: str) -> None:
    """Raises ValueError if the file is missing or is not a readable image.
    Only reads the header, so it's cheap enough to run before every change."""
    try:
        with Image.open(Path(path).expanduser()):
            pass
    except FileNotFoundError:
        raise ValueError(f"Wallpaper not found: {path}") from None
    except OSError as e:
        raise ValueError(f"Cannot read wallpaper: {e}") from e


class _LatestOnly:
    """Runs a slow job in a background thread, one at a time. After several
    quick theme changes only the last one counts, so the ones that were
    still waiting are skipped and can't overwrite it."""

    def __init__(self):
        self._lock = threading.Lock()
        self._latest = 0

    def start(self, fn, *args, **kwargs) -> None:
        self._latest += 1
        number = self._latest

        def run():
            with self._lock:
                if number == self._latest:
                    fn(*args, **kwargs)

        threading.Thread(target=run, daemon=True).start()


class ThemeManager:
    """Every public method that changes the state rewrites the whole file, so
    callers must run them one at a time (see theme_controller)."""

    def __init__(self, config: NisfereConfig | None = None):
        self.config = config or NisfereConfig()
        self._ensure_dirs()

        self.colors = ColorSource(self.config)
        self.renderer = TemplateRenderer(
            self.config.templates_dir, self.config.template_map_path
        )
        self.desktop = DesktopIntegration()
        self.live = LiveWallpaper(self.config.cache_dir)
        # A wallpaper of the picker is shown instead of the one in use.
        self._previewing = False
        # When the picture awww is bringing in is fully there.
        self._transition_end = 0.0
        self.state = StateManager(self.config.state_path)
        self.state.seed_defaults(_DEFAULT_SETTINGS)
        self._render_missing()
        self.looks = LookStore(self.config.looks_dir)
        self.catalog = LookCatalog(self.config.catalog_url, self.config.cache_dir)
        self._background_jobs: dict[str, _LatestOnly] = {
            name: _LatestOnly() for name in ("papirus", "desktop", "live")
        }
        self._background_jobs["live"].start(self._restore_wallpaper)

    def _ensure_dirs(self) -> None:
        for d in (
            self.config.nisfere_dir,
            self.config.templates_dir,
            self.config.color_schemes_dir,
            self.config.cache_dir,
        ):
            d.mkdir(parents=True, exist_ok=True)

    def _render_missing(self) -> None:
        """An update can bring a template whose file isn't there until the
        next change of theme. nisfere-wm, for one, starts nothing without its
        own. Before the first theme there are no colors to write any with."""
        state = self.state.load()
        if not state or "background" not in state.style.get("shared", {}):
            return
        if not self.renderer.missing_targets():
            return
        try:
            self.renderer.render_all(state.style)
        except Exception as e:
            logger.error("Failed to render the missing files: %s", e)

    # ── Public API ───────────────────────────────────────────────────────────

    def set_setting(self, key: str, value, scope: str = "shared") -> dict:
        """
        Updates ONE key in the given style scope (shared/shell/hyprland)
        and re-renders all templates so consumers see the change
        immediately.
        """
        _validate_setting(key, value, scope)
        try:
            state = self.state.set_setting(key, value, scope)
            self.renderer.render_all(state.style)
        except Exception as e:
            logger.error("Failed to re-render templates for setting '%s': %s", key, e)
            return {"success": False, "key": key, "scope": scope, "error": str(e)}

        logger.info("Setting updated: %s.%s = %r", scope, key, value)
        if key in _LIVE_SETTINGS:
            self._sync_live_later()
        return {"success": True, "key": key, "value": value, "scope": scope}

    def set_settings(self, settings: list[tuple]) -> dict:
        """
        Like set_setting() for several (key, value, scope) at once, with a
        single save and render. If any of them is invalid, none is saved.
        """
        for key, value, scope in settings:
            _validate_setting(key, value, scope)
        try:
            state = self.state.set_settings(settings)
            self.renderer.render_all(state.style)
        except Exception as e:
            logger.error("Failed to re-render templates for settings: %s", e)
            return {"success": False, "error": str(e)}

        logger.info(
            "Settings updated: %s",
            ", ".join(f"{scope}.{key} = {value!r}" for key, value, scope in settings),
        )
        if any(key in _LIVE_SETTINGS for key, _, _ in settings):
            self._sync_live_later()
        return {"success": True}

    def set_chroma_setting(self, key: str, value) -> dict:
        """
        Updates ONE nisfere_chroma extraction knob (algorithm/
        saturation/bg_saturation/contrast/resize_to) and, if a
        wallpaper-derived (dynamic) theme is currently active,
        immediately re-extracts + re-applies colors from that SAME
        wallpaper — same instant-feedback idea as set_setting() for
        style values, instead of the change silently sitting inert
        until the next wallpaper switch.

        Deliberately uses _extract_and_apply() directly rather than
        set_wallpaper() — set_wallpaper() also re-triggers
        DesktopIntegration.apply_wallpaper() (the `awww img ...`
        transition), which would restart the wallpaper-set animation
        on every single slider tweak in a settings UI even though the
        image itself never changed, only how it's being color-sampled.
        """
        try:
            state = self.state.set_chroma_setting(key, value)
        except ValueError:
            raise  # Bad value, reported to the client as it is
        except Exception as e:
            logger.error("Failed to update chroma setting '%s': %s", key, e)
            return {"success": False, "key": key, "error": str(e)}

        reapplied = False
        if state.source_type == "dynamic" and state.wallpaper:
            reapplied = self._extract_and_apply(state.wallpaper, state.mode)

        logger.info(
            "Chroma setting updated: %s = %r (live-reapplied=%s)",
            key,
            value,
            reapplied,
        )
        return {
            "success": True,
            "key": key,
            "value": value,
            "reapplied": reapplied,
        }

    def toggle_mode(self) -> dict:
        state = self.state.load()
        if not state:
            return {"success": False, "error": "No state found"}

        new_mode = "light" if state.mode == "dark" else "dark"
        logger.info("Toggling mode from %s to %s", state.mode, new_mode)

        if state.source_type == "static" and state.source_name:
            success = self.set_colors(state.source_name, new_mode)
        elif self._is_from_wallpaper(state):
            # The video, if there is one, so it keeps playing.
            success = self.set_wallpaper(state.video or state.wallpaper, True, new_mode)
        else:
            success = self._switch_own_palette(state, new_mode)

        return {"success": success, "mode": new_mode}

    def _is_from_wallpaper(self, state) -> bool:
        """
        Whether the current colors are what the current wallpaper gives.
        They aren't with a look that has its own palette, or if the
        wallpaper was changed without the colors.
        """
        if not state.wallpaper:
            return False
        try:
            extracted = self.colors.extract_dynamic(
                state.wallpaper, state.mode, **state.chroma_settings
            )
        except (OSError, ValueError) as e:
            logger.warning("Cannot read colors from the wallpaper: %s", e)
            return False
        current = state.style.get("shared", {})
        return all(
            current.get(key) == color
            for key, color in extracted.items()
            if key != "borderColor"  # made from the background, see _apply_colors
        )

    def _switch_own_palette(self, state, new_mode: str) -> bool:
        """
        The same colors in the other mode. The original palette is kept, so
        switching back gives exactly that one and not a copy of a copy.
        """
        shared = state.style.get("shared", {})
        # borderColor is made from the background, see _apply_colors.
        keys = PALETTE_KEYS - {"borderColor"}
        try:
            colors = {key: shared[key] for key in keys}
            new_colors = palette_for_mode(colors, new_mode)
        except (KeyError, ValueError, TypeError) as e:
            logger.error("Cannot switch these colors to %s: %r", new_mode, e)
            return False
        new_origin = {"mode": state.mode, "colors": colors}

        try:
            origin = state.mode_origin
            if (
                origin
                and origin["mode"] == new_mode
                and palette_for_mode(origin["colors"], state.mode) == colors
            ):
                new_colors, new_origin = origin["colors"], None
        except (KeyError, ValueError, TypeError, AttributeError) as e:
            logger.warning("Ignoring the saved original palette: %r", e)
        return self._apply_colors(
            new_colors,
            new_mode,
            state.wallpaper,
            "dynamic",
            None,
            mode_origin=new_origin,
        )

    def preview_wallpaper(self, wallpaper_path: str) -> None:
        state = self.state.load()
        if state and wallpaper_path in (state.video, state.wallpaper):
            if not self._previewing:
                # Nothing else is shown: the picker closing after a choice,
                # which is still coming in.
                return
            # Back to the wallpaper in use, and its video plays again.
            self._previewing = False
            self._show(state.wallpaper, preview=True)
            self._sync_live_later()
            return
        image = wallpaper_path
        if is_video(wallpaper_path):
            image = self.live.still(wallpaper_path, self._screen_size())
        self._previewing = True
        # The video is on top of awww: out of the way, so the preview shows.
        self._show(image, preview=True, hide_video=True)

    def _show(self, image: str, preview: bool = False, hide_video: bool = False) -> None:
        """
        Puts a picture on awww, and notes when it's fully in: a video
        starts after that, not over the transition. A video that is to
        go goes back to its still while awww reads the picture, and is
        gone as the transition starts, so all of it is seen.
        """
        show = self.desktop.preview_wallpaper if preview else self.desktop.apply_wallpaper
        if seconds := show(image, self.live.settle if hide_video else None):
            self._transition_end = time.monotonic() + seconds
        if hide_video:
            self.live.stop()

    def set_wallpaper(
        self, wallpaper_path: str, apply_colors: bool, mode: str = "dark"
    ) -> bool:
        # Before touching the desktop, so a bad file changes nothing.
        video = wallpaper_path if is_video(wallpaper_path) else ""
        if video:
            if not self.live.available():
                raise ValueError("Video wallpapers need mpvpaper and ffmpeg")
            # Everything else uses a still frame of it, as a picture.
            image = self.live.still(video, self._screen_size())
        else:
            _check_image(wallpaper_path)
            image = wallpaper_path
        self._previewing = False
        self._show(image, hide_video=bool(self.live.source) and self.live.source != video)

        state = self.state.load()
        if state and state.video != video:
            state.video = video
            self.state.save(state)
        self._sync_live_later()

        if not apply_colors:
            # Just update wallpaper field in existing state.
            if state:
                state.wallpaper = image
                self.state.save(state)
            return True

        return self._extract_and_apply(image, mode)

    def _extract_and_apply(self, wallpaper_path: str, mode: str) -> bool:
        """
        The actual extract-colors-from-image-and-apply-them step,
        factored out of set_wallpaper() so set_chroma_setting() can
        re-run just this part (re-extraction with new tuning knobs)
        without also re-triggering the desktop wallpaper-set transition
        via DesktopIntegration.apply_wallpaper() — the image path is
        the same, only how it gets sampled changed.
        """
        chroma_settings = self.state.get_chroma_settings()
        try:
            raw = self.colors.extract_dynamic(wallpaper_path, mode, **chroma_settings)
        except OSError as e:
            raise ValueError(f"Cannot read colors from the wallpaper: {e}") from e
        return self._apply_colors(raw, mode, wallpaper_path, "dynamic", None)

    def set_colors(self, theme_name: str, mode: str = "dark") -> bool:
        raw = self.colors.load_static(theme_name, mode)
        state = self.state.load()
        wallpaper = state.wallpaper if state else ""
        return self._apply_colors(raw, mode, wallpaper, "static", theme_name)

    def get_wallpapers(self) -> list[dict]:
        """Pictures and, when they can be played, videos. `thumb` is what
        the picker shows: a frame, for a video."""
        d = self.config.wallpapers_dir
        if not d.exists():
            logger.warning("Wallpapers directory not found: %s", d)
            return []
        videos = self.live.available()
        wallpapers = []
        for p in sorted(d.iterdir()):
            if not p.is_file():
                continue
            if p.suffix.lower() in _IMAGE_EXTENSIONS:
                wallpapers.append({"name": p.stem, "path": str(p), "thumb": str(p), "video": False})
            elif videos and is_video(str(p)) and (thumb := self.live.thumbnail(str(p))):
                wallpapers.append({"name": p.stem, "path": str(p), "thumb": thumb, "video": True})
        return wallpapers

    def get_themes(self) -> list[dict]:
        """
        Returns unique theme base names (stripping -dark/-light
        suffixes) together with a color preview for each — read via
        the SAME ColorSource.load_static()/flatten() the daemon
        already uses when actually applying a theme, so the preview
        can never drift out of sync with reality.
        e.g. tokyo-night-dark.json + tokyo-night-light.json →
          [{"name": "tokyo-night", "colors": {...flattened dark palette...}}]
        Preview always reads the dark variant (falling back to light
        if no dark variant exists) regardless of the shell's current
        mode — just a representative swatch for a picker UI. The mode
        toggle still determines which variant actually gets applied.
        """
        d = self.config.color_schemes_dir
        if not d.exists():
            logger.warning("Color schemes directory not found: %s", d)
            return []

        seen: set[str] = set()
        result: list[dict] = []
        for p in sorted(d.iterdir()):
            if not p.is_file() or p.suffix != ".json":
                continue
            name = p.stem
            for suffix in ("-dark", "-light"):
                if name.endswith(suffix):
                    name = name[: -len(suffix)]
                    break
            if name in seen:
                continue
            seen.add(name)

            preview: dict = {}
            for preview_mode in ("dark", "light"):
                try:
                    raw = self.colors.load_static(name, preview_mode)
                    preview = self.colors.flatten(raw, preview_mode)
                    break
                except FileNotFoundError:
                    continue
                except Exception as e:
                    logger.warning(
                        "Failed to read preview colors for theme '%s': %s", name, e
                    )
                    break

            result.append({"name": name, "colors": preview})
        return result

    def get_state(self) -> dict | None:
        state = self.state.load()
        return state.to_dict() if state else None

    # ── Looks (see LookStore) ────────────────────────────────────────────────

    def get_looks(self) -> dict:
        """The saved looks, and which one can be undone ("" for none)."""
        undo = self._load_undo()
        return {"looks": self.looks.list(), "undo": undo["name"] if undo else ""}

    def save_look(self, name: str, replace: bool = False) -> str:
        if replace:
            self._keep_wallpaper(self.looks.make_id(name))
        look = self.looks.save(name, self._current_state(), replace)
        logger.info("Look saved: %s", look["name"])
        return look["name"]

    def apply_look(self, look_id: str) -> str:
        look = self.looks.load(look_id)
        state = self._current_state()
        try:
            before = {
                "name": look["name"],
                "wallpaper": state.wallpaper,
                "video": state.video,
                **capture(state),
            }
        except ValueError as e:
            logger.warning("This theme can't be undone: %s", e)
            before = None
        self._apply_look(look)
        if before:
            self.state.write_atomic(self.config.look_undo_path, json.dumps(before))
        else:
            self.config.look_undo_path.unlink(missing_ok=True)
        logger.info("Look applied: %s", look["name"])
        return look["name"]

    def undo_look(self) -> str:
        """Back to how everything was before the last apply_look()."""
        before = self._load_undo()
        if not before:
            raise ValueError("There is nothing to undo")
        self._apply_look(before)
        self.config.look_undo_path.unlink(missing_ok=True)
        logger.info("Look undone: %s", before["name"])
        return before["name"]

    def delete_look(self, look_id: str) -> str:
        """The desktop stays as it is, even if this look is in use."""
        self._keep_wallpaper(look_id)
        self.looks.delete(look_id)
        logger.info("Look deleted: %s", look_id)
        return look_id

    def export_look(self, look_id: str, path: str) -> str:
        target = self.looks.export_file(look_id, path)
        logger.info("Look exported: %s", target)
        return str(target)

    def import_look(self, path: str, catalog_id: str = "") -> str:
        """Only adds it to the list, nothing changes on the desktop."""
        # Without ffprobe a video can't be checked: the theme keeps its picture.
        videos = check_video if shutil.which("ffprobe") else None
        look = self.looks.import_file(path, self._adapt_look, catalog_id, videos)
        logger.info("Look imported: %s", look["name"])
        return look["name"]

    def _adapt_look(self, look: dict) -> None:
        # The colors themselves are in the look. Without their color scheme
        # only the light/dark switch is missing, so that one goes by the
        # wallpaper instead.
        if look["source_type"] == "static":
            try:
                self.colors.load_static(look["source_name"], look["mode"])
            except (OSError, ValueError):
                look.update(source_type="dynamic", source_name=None)

        # The default isn't a family of its own, so it's never "installed":
        # fontconfig picks the closest one everywhere.
        default = _DEFAULT_SETTINGS["shared"]["fontName"]
        font = look["settings"]["shared"].get("fontName", default)
        if font != default and not self.desktop.has_font(font):
            logger.info("The look wants the font '%s', keeping the current one", font)
            del look["settings"]["shared"]["fontName"]

    # ── Video wallpaper ──────────────────────────────────────────────────

    def _sync_live_later(self) -> None:
        """Makes mpvpaper match the state, in the background: making a
        video fit the screen can take a while."""
        self._background_jobs["live"].start(self._sync_live)

    def _restore_wallpaper(self) -> None:
        """After a restart or a new login: the picture where there is none,
        and a video plays again."""
        state = self.state.load()
        if state and state.wallpaper and Path(state.wallpaper).is_file():
            if seconds := self.desktop.restore_wallpaper(state.wallpaper):
                self._transition_end = time.monotonic() + seconds
        self._sync_live()

    def _sync_live(self) -> None:
        state = self.state.load()
        shell = state.style.get("shell", {}) if state else {}
        # A preview is on top of the video's place.
        if self._previewing or not state or not state.video or not shell.get("liveWallpapers", True):
            self.live.stop()
            return
        if not self.live.available():
            logger.warning("Video wallpapers need mpvpaper and ffmpeg, showing a still")
            self.live.stop()
            return
        if self.live.source and self.live.source != state.video:
            # Another video: not on top of the new colors while this one
            # is being made to fit.
            self.live.stop()
        fps = 60 if _number(shell.get("liveFps"), 30) >= 60 else 30
        try:
            path = self.live.prepare(state.video, self._screen_size(), fps)
        except (OSError, ValueError) as e:
            logger.warning("Cannot play the video wallpaper: %s", e)
            self.live.stop()
            return
        if not self.live.plays(path):
            # Its first frame is the picture coming in: after that is in.
            time.sleep(max(0.0, self._transition_end - time.monotonic()))
        # Another wallpaper may have been picked while it was being made.
        latest = self.state.load()
        if latest and latest.video == state.video and not self._previewing:
            self.live.play(path, state.video)

    @staticmethod
    def _screen_size() -> tuple[int, int]:
        """The largest screen, in real pixels: what a video is made to fit."""
        return compositor.screen_size() or _DEFAULT_SCREEN

    def _current_state(self):
        state = self.state.load()
        if not state:
            raise ValueError("There is no saved state yet")
        return state

    def _apply_look(self, look: dict) -> None:
        wallpaper = look["wallpaper"]
        if wallpaper:
            # Before anything changes, so a bad look changes nothing.
            _check_image(wallpaper)
            # Its wallpaper is a frame of the video: shown until the video
            # plays, and all there is where videos can't be played.
            video = look.get("video", "")
            if video and not Path(video).is_file():
                logger.warning("The theme's video was not found: %s", video)
                video = ""
            state = self._current_state()
            self._previewing = False
            self._show(wallpaper, hide_video=bool(self.live.source) and self.live.source != video)
            if state.video != video:
                state.video = video
                self.state.save(state)
            self._sync_live_later()
        if not self._apply_colors(
            look["colors"],
            look["mode"],
            wallpaper,
            look["source_type"],
            look["source_name"],
            look["settings"],
            look["chroma_settings"],
            own_border=True,
        ):
            raise ValueError("The theme could not be applied, see the daemon's log")

    def _load_undo(self) -> dict | None:
        try:
            data = json.loads(self.config.look_undo_path.read_text())
            return {
                "name": str(data["name"]),
                "wallpaper": str(data["wallpaper"]),
                "video": str(data.get("video") or ""),
                **check_look(data),
            }
        except FileNotFoundError:
            return None
        except (OSError, ValueError, KeyError, TypeError) as e:
            logger.warning("Ignoring the saved undo: %s", e)
            return None

    def _keep_wallpaper(self, look_id: str) -> None:
        """
        Call before a look is deleted or replaced. If its copy of the
        wallpaper or video is in use, or undo needs it, moves them to
        another copy.
        """
        look_dir = self.config.looks_dir / look_id
        moved: dict[str, str] = {}

        def keep(path: str) -> str | None:
            source = Path(path)
            if path in moved:
                return moved[path]
            if source.parent != look_dir or not source.is_file():
                return None
            kept = self.config.nisfere_dir / "wallpapers" / source.name
            kept.parent.mkdir(exist_ok=True)
            if is_video(path):
                # Moved, not copied: a copy would be made to fit the screen
                # again. The look is about to go or be made anew anyway.
                source.replace(kept)
            else:
                shutil.copyfile(source, kept)
            moved[path] = str(kept)
            return str(kept)

        state = self._current_state()
        changed = False
        for key in ("wallpaper", "video"):
            if kept := keep(getattr(state, key)):
                setattr(state, key, kept)
                changed = True
        if changed:
            self.state.save(state)
            # The same video, but mpvpaper has to play it from the new copy.
            self._sync_live_later()
        undo = self._load_undo()
        if undo:
            kept = {key: keep(undo[key]) for key in ("wallpaper", "video")}
            if any(kept.values()):
                undo.update((key, path) for key, path in kept.items() if path)
                self.state.write_atomic(self.config.look_undo_path, json.dumps(undo))

    # ── Internal ─────────────────────────────────────────────────────────────

    def _update_terminal_color_scheme(self) -> None:
        """
        qmltermwidget's ColorSchemeManager caches a scheme's parsed
        contents in memory the FIRST time a given name is requested,
        and doesn't re-read the file from disk after that — so simply
        re-rendering the SAME nisfere.colorscheme on every theme
        change is invisible to an already-running terminal widget (see
        chat). Sidesteps this by copying the just-rendered file to a
        NEW name derived from a hash of its own content — a genuinely
        new name has never been requested before, so it's always a
        cache MISS, forcing a fresh disk read every time colors
        actually change. Re-applying the SAME theme produces the SAME
        hash (file already exists, no-op), so files don't pile up
        on repeat applies of the same theme, and only the most recent
        copies are kept (see _remove_old_scheme_copies).

        The shell picks up which name is currently valid via
        state.json's terminal_color_scheme field (see
        StateManager.set_terminal_color_scheme), which ThemeState.qml
        already watches reactively like everything else in that file.

        Best-effort: any failure here (missing dir, permissions, no
        qmltermwidget installed) is logged and swallowed rather than
        failing the whole theme-apply — the rest of the desktop theme
        already applied successfully by this point regardless.
        """
        try:
            if not _QMLTERMWIDGET_BASE_SCHEME.exists():
                logger.debug(
                    "qmltermwidget base colorscheme not found at %s — skipping "
                    "(qmltermwidget not installed, or templates.json doesn't "
                    "include the qmltermwidget.colorscheme template yet)",
                    _QMLTERMWIDGET_BASE_SCHEME,
                )
                return

            content = _QMLTERMWIDGET_BASE_SCHEME.read_bytes()
            digest = hashlib.md5(content).hexdigest()[:8]
            name = f"nisfere-{digest}"
            dst = _QMLTERMWIDGET_SCHEMES_DIR / f"{name}.colorscheme"

            if not dst.exists():
                dst.write_bytes(content)
                logger.debug("Wrote new terminal color scheme: %s", dst)
            else:
                os.utime(dst)  # Used again, so it's a recent one

            self.state.set_terminal_color_scheme(name)
            self._remove_old_scheme_copies(keep=dst)
        except Exception as e:
            logger.error("Failed to update terminal color scheme: %s", e)

    @staticmethod
    def _remove_old_scheme_copies(keep: Path) -> None:
        copies = [
            p
            for p in _QMLTERMWIDGET_SCHEMES_DIR.iterdir()
            if _SCHEME_COPY_NAME.fullmatch(p.name) and p != keep
        ]
        copies.sort(key=lambda p: p.stat().st_mtime, reverse=True)
        for old in copies[_SCHEME_COPIES_TO_KEEP - 1 :]:
            old.unlink(missing_ok=True)

    def _apply_colors(
        self,
        raw: dict,
        mode: str,
        wallpaper_path: str,
        source_type: str,
        source_name: str | None,
        settings: dict | None = None,
        chroma_settings: dict | None = None,
        mode_origin: dict | None = None,
        own_border: bool = False,
    ) -> bool:
        try:
            shared_vars = self.colors.flatten(raw, mode)

            # A theme's border is part of it: the shell shows it as in use
            # only when every color is the theme's.
            if not (own_border and shared_vars.get("borderColor")):
                bg = shared_vars["background"]
                if mode == "light":
                    shared_vars["borderColor"] = filter_darken(bg, 0.10)
                else:
                    shared_vars["borderColor"] = filter_lighten(bg, 0.10)

            # Merges over existing 'shared' scope only — shell/hyprland
            # settings the user customized via set_setting() survive
            # untouched. This is the actual fix for the "wallpaper
            # change resets my settings" bug.
            state = self.state.update_shared(
                shared_vars,
                wallpaper_path,
                mode,
                source_type,
                source_name,
                settings,
                chroma_settings,
                mode_origin,
            )

            # Contrast-matched: Classic (black) on light backgrounds,
            # Ice (white) on dark backgrounds — reversed from this
            # would give the WORST possible contrast in both modes.
            cursor_theme = (
                "Bibata-Modern-Classic" if mode == "light" else "Bibata-Modern-Ice"
            )
            cursor_size = state.style.get("hyprland", {}).get("cursorSize", 24)

            # set_setting() returns a fresh ThemeState — MUST reassign
            # `state` here, or render_all() below renders whatever
            # cursorTheme was already on disk before this call (one
            # theme-apply behind), not the value we just computed.
            state = self.state.set_setting("cursorTheme", cursor_theme, "hyprland")
            self.renderer.render_all(state.style)

            # Must run AFTER render_all() — reads the just-rendered
            # nisfere.colorscheme file to compute this theme's hash.
            self._update_terminal_color_scheme()

            # All desktop side-effect threading lives here, in one
            # place, instead of scattered across services.
            self._background_jobs["papirus"].start(
                self.desktop.sync_papirus_folders,
                state.style.get("shared", {}).get("accent", ""),
            )
            self._background_jobs["desktop"].start(
                self.desktop.reload_desktop,
                mode,
                cursor_theme=cursor_theme,
                cursor_size=cursor_size,
            )

            logger.info(
                "Theme applied - mode=%s source=%s", mode, source_name or "dynamic"
            )
            return True

        except Exception as e:
            logger.error("Failed to apply theme: %s", e)
            return False


def _number(value, default: float) -> float:
    return value if isinstance(value, (int, float)) and not isinstance(value, bool) else default
