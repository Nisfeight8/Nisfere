"""
StateManager — owns ~/.cache/nisfere/state.json exclusively.

style is split into three explicit scopes instead of one flat
namespace, matching who actually reads what:

  shared:   colorN, background, foreground, cursor, radius, fontName —
            anything both Quickshell (bar/widgets) and Hyprland need.
  shell:    Quickshell-only knobs (barHeight, widgetOpacity, ...).
  hyprland: Hyprland-only knobs (gaps, blur, shadow, cursor size, ...).

ThemeManager (and anything else) should go THROUGH this rather than
touching state.json directly — this is the only class that reads or
writes that file.
"""

import json
import logging
import math
import os
import shutil
import tempfile
from dataclasses import dataclass, field
from pathlib import Path

from .nisfere_chroma import ALGORITHMS

logger = logging.getLogger(__name__)

_SCOPES = ("shared", "shell", "hyprland")

# nisfere_chroma.py's own tuning knobs — kept as its own top-level
# dict, NOT inside style/shared/shell/hyprland, since these affect
# HOW colors get extracted, not the resulting visual style itself.
# No template ever reads these.
_DEFAULT_CHROMA_SETTINGS = {
    "algorithm": "median_cut",
    "saturation": 1.3,
    "bg_saturation": 0.08,
    "contrast": 1.0,
    "resize_to": 200,
}

# Keys that lived in the OLD flat style dict and are Hyprland- or
# shell-only. Used ONLY once, to bucket a pre-existing flat
# state.json the first time it's loaded after upgrading. Anything
# not listed here defaults to "shared" — the safe choice, since it
# keeps colors and any future/unknown key visible to both consumers
# instead of silently dropping it from one of them.
_HYPRLAND_ONLY_KEYS = {
    "workspaceGaps",
    "windowGapsIn",
    "windowGapsOut",
    "windowBorderSize",
    "opacityActive",
    "opacityInactive",
    "opacityFullscreen",
    "blurEnabled",
    "blurSize",
    "blurPasses",
    "blurPopups",
    "shadowEnabled",
    "shadowRange",
    "shadowRenderPower",
    "shadowOffset",
    "windowGlow",
    "windowBorderGradient",
    "cursorTheme",
    "cursorSize",
}
_SHELL_ONLY_KEYS = {
    "enableWidgetBorders",
    "barHeight",
    "screenBorderSize",
    "widgetOpacity",
}

# Keys inside style.shared that are COMPUTED/DERIVED from the current
# wallpaper/theme — ColorSource.flatten() + StateManager.update_shared()
# overwrite ALL of these wholesale on every theme change (wallpaper
# switch, static theme pick, dark/light toggle). NOT durable user
# preferences in the same sense as radius/fontName/workspacesPerMonitor,
# even though they live in the same "shared" bucket (both kinds need to
# be flat/top-level for Jinja templates like variables.lua.template,
# which read colors AND prefs as plain {{ var }} in the same namespace
# — see the conversation this was hashed out in). A settings UI should
# treat these as READ-ONLY display (palette swatches), never as
# editable persistent fields — editing them directly would just get
# silently wiped on the next wallpaper/theme change.
#
# wallpaper/mode are deliberately NOT listed here — they used to be
# duplicated into shared for template convenience, but no template
# actually reads {{ wallpaper }} or {{ mode }} (confirmed via grep), so
# that duplication was removed entirely. They only exist at the
# top-level ThemeState fields now.
PALETTE_KEYS = {
    "color0",
    "color1",
    "color2",
    "color3",
    "color4",
    "color5",
    "color6",
    "color7",
    "color8",
    "color9",
    "color10",
    "color11",
    "color12",
    "color13",
    "color14",
    "color15",
    "background",
    "foreground",
    "cursor",
    "backgroundAlt",
    "foregroundAlt",
    "accent",
    "borderColor",
}


def is_palette_key(key: str) -> bool:
    """True if `key` is a computed/derived palette value rather than a
    durable user preference — see PALETTE_KEYS above for the full
    reasoning. Use this (not a hardcoded list elsewhere) anywhere that
    needs to distinguish the two, so there's exactly one place that
    knows the difference."""
    return key in PALETTE_KEYS


def validate_chroma_setting(key: str, value) -> None:
    """Raises ValueError if extract_palette() could not use this setting."""
    if key not in _DEFAULT_CHROMA_SETTINGS:
        raise ValueError(f"Unknown chroma setting '{key}'")
    if key == "algorithm":
        if value not in ALGORITHMS:
            raise ValueError(
                f"Unknown algorithm: {value!r}. Options: {', '.join(ALGORITHMS)}"
            )
        return
    if (
        isinstance(value, bool)
        or not isinstance(value, (int, float))
        or not math.isfinite(value)
        or value < 0
    ):
        raise ValueError(f"'{key}' must be a non-negative number, got {value!r}")


def _migrate_flat_style(flat: dict) -> dict:
    """One-time bucketing of a pre-refactor flat style dict into the
    new shared/shell/hyprland scopes."""
    bucketed: dict = {"shared": {}, "shell": {}, "hyprland": {}}
    for key, value in flat.items():
        if key in _HYPRLAND_ONLY_KEYS:
            bucketed["hyprland"][key] = value
        elif key in _SHELL_ONLY_KEYS:
            bucketed["shell"][key] = value
        else:
            bucketed["shared"][key] = value
    if flat:
        logger.info(
            "Migrated flat state.json style dict into shared/shell/hyprland scopes"
        )
    return bucketed


@dataclass
class ThemeState:
    """
    ...
    chroma_settings: tuning knobs for nisfere_chroma.py's own
                 extract_palette() (algorithm, saturation, etc.) — see
                 _DEFAULT_CHROMA_SETTINGS above.
    style:       {"shared": {...}, "shell": {...}, "hyprland": {...}}
    terminal_color_scheme: which nisfere-<hash>.colorscheme file is
                 currently valid for the embedded terminal widget (see
                 ThemeManager._update_terminal_color_scheme) — pure
                 metadata about the CURRENT state, same tier as
                 wallpaper/mode/source_type, not a style/template
                 variable, so it lives at this top level rather than
                 inside style.shared.
    mode_origin: {"mode", "colors"} of the palette that the light/dark
                 switch made the current one from, None if it didn't. Any
                 other color change drops it, see ThemeManager.toggle_mode.
    video:       the video playing as the wallpaper, "" for none. Then
                 `wallpaper` is a still frame of it, which everything else
                 uses as it would a picture (see LiveWallpaper).
    """

    wallpaper: str
    mode: str
    source_type: str
    source_name: str | None
    chroma_settings: dict = field(
        default_factory=lambda: dict(_DEFAULT_CHROMA_SETTINGS)
    )
    style: dict = field(
        default_factory=lambda: {"shared": {}, "shell": {}, "hyprland": {}}
    )
    terminal_color_scheme: str = ""
    mode_origin: dict | None = None
    video: str = ""

    def to_dict(self) -> dict:
        return {
            "wallpaper": self.wallpaper,
            "mode": self.mode,
            "source_type": self.source_type,
            "source_name": self.source_name,
            "chroma_settings": self.chroma_settings,
            "style": self.style,
            "terminal_color_scheme": self.terminal_color_scheme,
            "mode_origin": self.mode_origin,
            "video": self.video,
        }

    @classmethod
    def from_dict(cls, data: dict) -> "ThemeState":
        style = data.get("style", {})
        if not any(scope in style for scope in _SCOPES):
            style = _migrate_flat_style(style)
        else:
            for scope in _SCOPES:
                style.setdefault(scope, {})

        # Missing chroma_settings (or missing individual keys within
        # it — e.g. upgrading from before a new knob was added) fall
        # back to defaults, same "fill gaps, never overwrite" spirit
        # as seed_defaults() below.
        chroma_settings = dict(_DEFAULT_CHROMA_SETTINGS)
        for key, value in data.get("chroma_settings", {}).items():
            # A bad value on disk would make every wallpaper change fail.
            try:
                validate_chroma_setting(key, value)
                chroma_settings[key] = value
            except ValueError as e:
                logger.warning("Ignoring saved chroma setting: %s", e)

        return cls(
            wallpaper=data.get("wallpaper", ""),
            mode=data.get("mode", "dark"),
            source_type=data.get("source_type", "dynamic"),
            source_name=data.get("source_name"),
            chroma_settings=chroma_settings,
            style=style,
            terminal_color_scheme=data.get("terminal_color_scheme", ""),
            mode_origin=data.get("mode_origin"),
            video=str(data.get("video") or ""),
        )


class StateManager:
    """The ONLY class that reads or writes state.json."""

    def __init__(self, state_path: Path):
        self.state_path = state_path
        # Copy of the last good state, used if state.json gets corrupted.
        self.backup_path = state_path.with_name(state_path.name + ".bak")
        self.corrupt_path = state_path.with_name(state_path.name + ".corrupt")

    # ── Core I/O ─────────────────────────────────────────────────────────

    def load(self) -> ThemeState | None:
        """Returns None if there is no state file, or if it is corrupt and
        there is no usable backup either."""
        try:
            return self._read(self.state_path)
        except FileNotFoundError:
            logger.debug("No state file yet at %s", self.state_path)
            return None
        except (ValueError, TypeError, AttributeError) as e:
            logger.error(
                "State file is corrupt (%s), keeping it as %s", e, self.corrupt_path
            )
            self._keep_corrupt_copy()

        try:
            state = self._read(self.backup_path)
        except (OSError, ValueError, TypeError, AttributeError) as e:
            logger.error("No usable state backup: %s", e)
            return None
        logger.warning("Using the state backup from %s", self.backup_path)
        return state

    @staticmethod
    def _read(path: Path) -> ThemeState:
        return ThemeState.from_dict(json.loads(path.read_text()))

    def _keep_corrupt_copy(self) -> None:
        try:
            shutil.copyfile(self.state_path, self.corrupt_path)
        except OSError as e:
            logger.warning("Could not keep the corrupt state file: %s", e)

    def save(self, state: ThemeState) -> None:
        """
        Writes via a temp file + os.replace() rather than a direct
        write_text() — that was NOT atomic (open-with-truncate, then
        write, as two separate steps), which left a window where
        Quickshell's FileView (watchChanges: true) could catch the
        file mid-truncate or mid-write and choke on invalid/empty
        JSON. os.replace() is atomic on the same filesystem: any
        reader sees either the complete old file or the complete new
        one, never a torn intermediate state. This was hit in
        practice specifically on toggle_mode, since _apply_colors()
        writes state.json TWICE per call (update_shared() + the
        cursorTheme set_setting() right after) — twice the chances to
        land in the old race window.
        """
        self.state_path.parent.mkdir(parents=True, exist_ok=True)
        data = json.dumps(state.to_dict(), indent=2)
        self.write_atomic(self.state_path, data)
        logger.debug("State saved -> %s", self.state_path)
        try:
            self.write_atomic(self.backup_path, data)
        except OSError as e:
            logger.warning("Could not update the state backup: %s", e)

    @staticmethod
    def write_atomic(path: Path, data: str) -> None:
        # A unique temp name, so two writers can never share one file.
        fd, tmp_name = tempfile.mkstemp(prefix=path.name + ".", dir=path.parent)
        try:
            with os.fdopen(fd, "w") as f:
                f.write(data)
                # Without this a power loss can leave an empty file behind.
                f.flush()
                os.fsync(f.fileno())
            os.replace(tmp_name, path)
        except BaseException:
            os.unlink(tmp_name)
            raise

    def _load_or_new(self) -> ThemeState:
        return self.load() or ThemeState(
            wallpaper="", mode="dark", source_type="dynamic", source_name=None
        )

    # ── Single-setting access (for a future settings UI) ───────────────────

    def get_setting(self, key: str, scope: str | None = None, default=None):
        """
        Reads ANY key from the style namespace — not restricted to a
        fixed whitelist, so a future settings UI can read/write
        arbitrary keys without this class needing changes per key.

        If `scope` is given, looks only there. Otherwise checks
        shared -> shell -> hyprland in that order and returns the
        first match.
        """
        state = self.load()
        if not state:
            return default
        scopes = (scope,) if scope else _SCOPES
        for s in scopes:
            bucket = state.style.get(s, {})
            if key in bucket:
                return bucket[key]
        return default

    def get_editable_shared_settings(self) -> dict:
        """
        The subset of style.shared that's safe for a settings UI to
        list as editable durable preferences — excludes computed
        palette values (see PALETTE_KEYS/is_palette_key above), which
        get silently overwritten wholesale on the next wallpaper/theme
        change and would confuse a UI that treated them like ordinary
        persistent settings.

        e.g. today this returns {"radius": 20, "fontName": "...",
        "workspacesPerMonitor": 10} — NOT color0..15/background/
        foreground/accent/etc, even though those also live in the same
        shared bucket on disk.
        """
        state = self.load()
        if not state:
            return {}
        shared = state.style.get("shared", {})
        return {k: v for k, v in shared.items() if not is_palette_key(k)}

    def get_palette(self) -> dict:
        """
        The complementary view to get_editable_shared_settings() —
        just the computed palette values, for read-only display (color
        swatches) in a settings UI. Includes 'alpha' too: currently a
        hardcoded constant from ColorSource.flatten() (always 100, not
        actually derived from anything), not read by any template
        right now, but grouped here rather than in the editable-prefs
        view since it isn't a real user preference either — revisit if
        it ever becomes one.
        """
        state = self.load()
        if not state:
            return {}
        shared = state.style.get("shared", {})
        return {k: v for k, v in shared.items() if is_palette_key(k) or k == "alpha"}

    def set_setting(self, key: str, value, scope: str = "shared") -> ThemeState:
        """Updates ONE key in the given scope, preserving everything else."""
        return self.set_settings([(key, value, scope)])

    def set_settings(self, settings: list[tuple]) -> ThemeState:
        """Updates several (key, value, scope) at once, with one save."""
        for _, _, scope in settings:
            if scope not in _SCOPES:
                raise ValueError(
                    f"Invalid scope '{scope}', must be one of {_SCOPES}"
                )
        state = self._load_or_new()
        for key, value, scope in settings:
            state.style.setdefault(scope, {})[key] = value
        self.save(state)
        return state

    def get_chroma_settings(self) -> dict:
        state = self.load()
        return dict(state.chroma_settings) if state else dict(_DEFAULT_CHROMA_SETTINGS)

    def set_chroma_setting(self, key: str, value) -> ThemeState:
        """Updates ONE chroma extraction setting, preserving everything else."""
        validate_chroma_setting(key, value)
        state = self._load_or_new()
        state.chroma_settings[key] = value
        self.save(state)
        return state

    def set_terminal_color_scheme(self, name: str) -> ThemeState:
        """
        Updates just the terminal_color_scheme metadata field —
        called after ThemeManager copies the just-rendered
        nisfere.colorscheme to a hash-named file (see
        ThemeManager._update_terminal_color_scheme). Same
        get-or-new/mutate-one-field/save shape as set_setting/
        set_chroma_setting above, preserving everything else.
        """
        state = self._load_or_new()
        state.terminal_color_scheme = name
        self.save(state)
        return state

    # ── Bulk color/theme updates (wallpaper change, theme switch) ───────────

    def update_shared(
        self,
        new_values: dict,
        wallpaper: str,
        mode: str,
        source_type: str,
        source_name: str | None,
        settings: dict | None = None,
        chroma_settings: dict | None = None,
        mode_origin: dict | None = None,
    ) -> ThemeState:
        """
        Merges new_values OVER the existing 'shared' scope ONLY —
        shell and hyprland settings (set via set_setting) are left
        completely untouched. This is the fix for the bug where
        changing wallpaper/theme used to reset general settings back
        to hardcoded defaults: a color/theme change now only ever
        touches the shared bucket, by construction.

        The exception is applying a whole look: `settings` ({scope: {key:
        value}}) and `chroma_settings` are merged in with the same save, so
        the shell never sees the new colors with the old style.
        """
        existing = self.load()
        style = {
            "shared": dict(existing.style.get("shared", {})) if existing else {},
            "shell": dict(existing.style.get("shell", {})) if existing else {},
            "hyprland": dict(existing.style.get("hyprland", {})) if existing else {},
        }
        style["shared"].update(new_values)
        for scope, values in (settings or {}).items():
            style[scope].update(values)

        state = ThemeState(
            wallpaper=wallpaper,
            mode=mode,
            source_type=source_type,
            source_name=source_name,
            style=style,
            chroma_settings=(
                dict(existing.chroma_settings)
                if existing
                else dict(_DEFAULT_CHROMA_SETTINGS)
            ),
            terminal_color_scheme=(existing.terminal_color_scheme if existing else ""),
            mode_origin=mode_origin,
            # A color change keeps the video; changing the wallpaper sets it
            # on its own (ThemeManager.set_wallpaper).
            video=existing.video if existing else "",
        )
        state.chroma_settings.update(chroma_settings or {})
        self.save(state)
        return state

    # ── Seed defaults ────────────────────────────────────────────────────

    def seed_defaults(self, defaults: dict) -> None:
        """
        defaults: {"shared": {...}, "shell": {...}, "hyprland": {...}}

        Ensures every key in each scope actually EXISTS in state.json,
        writing it in if missing (never overwrites a key already
        there). Call once at daemon startup. Always saves, which also
        repairs a corrupt state.json and creates the backup.
        """
        state = self._load_or_new()
        added: dict[str, list[str]] = {}

        for scope in _SCOPES:
            bucket = state.style.setdefault(scope, {})
            for key, value in defaults.get(scope, {}).items():
                if key not in bucket:
                    bucket[key] = value
                    added.setdefault(scope, []).append(key)

        self.save(state)
        if added:
            logger.info("Seeded missing default settings into state.json: %s", added)
