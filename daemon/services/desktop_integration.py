"""
DesktopIntegration — everything that reaches out and pokes the running
desktop: setting the wallpaper via awww, recoloring Papirus folders,
forcing GTK to reload. No state, no rendering, no color extraction —
just OS-facing side effects. Threading policy for these lives with the
caller (ThemeManager), not here, so it stays in one place.
"""

import json
import logging
import re
import subprocess
import time
from pathlib import Path

from . import compositor
from .color_utils import hue_to_papirus_color

logger = logging.getLogger(__name__)

# How a new wallpaper comes in: a circle from the middle. A preview, while
# going through the picker, only fades: it changes often.
WALLPAPER_SECONDS = 1.5
PREVIEW_SECONDS = 0.3
_TRANSITION_FPS = "60"
# How long awww may take to start with the session, and then to bring back
# the picture it had itself.
_AWWW_START_SECONDS = 15
_AWWW_RESTORE_SECONDS = 1.5

# Same UI font as qtengine's config.json, so GTK and Qt apps match.
GTK_FONT = "Noto Sans 11"


class DesktopIntegration:
    def __init__(self):
        # What awww shows, as far as is known here.
        self._shown = ""

    def apply_wallpaper(self, path: str, meanwhile=None) -> float:
        """Returns how long the change takes to be seen, 0 if awww shows
        this picture already. `meanwhile` runs while awww reads the
        picture, which takes a moment: the transition starts after."""
        return self._show(path, "center", WALLPAPER_SECONDS, meanwhile)

    def preview_wallpaper(self, path: str, meanwhile=None) -> float:
        return self._show(path, "fade", PREVIEW_SECONDS, meanwhile)

    def _show(self, path: str, transition: str, seconds: float, meanwhile) -> float:
        if path == self._shown:
            return 0
        awww = subprocess.Popen(
            [
                "awww", "img", path,
                "--transition-type", transition,
                "--transition-duration", str(seconds),
                "--transition-fps", _TRANSITION_FPS,
            ],
        )
        if meanwhile:
            meanwhile()
        if awww.wait() == 0:
            self._shown = path
        return seconds

    def restore_wallpaper(self, path: str) -> float:
        """
        awww brings back the last picture of each screen by itself, but it
        has none for a screen it hasn't seen: after an install, where the
        theme was set with no desktop running, and with a new monitor. Puts
        `path` on those, and returns as apply_wallpaper does. Waits for awww.
        """
        end = time.monotonic() + _AWWW_START_SECONDS
        while (empty := self._empty_screens()) is None:
            if time.monotonic() > end:
                return 0
            time.sleep(0.5)
        if not empty:
            return 0
        time.sleep(_AWWW_RESTORE_SECONDS)
        empty = self._empty_screens()
        if not empty:
            return 0
        subprocess.run(
            [
                "awww", "img", path,
                "--outputs", ",".join(empty),
                "--transition-type", "fade",
                "--transition-duration", str(PREVIEW_SECONDS),
            ],
            check=False,
        )
        return PREVIEW_SECONDS

    @staticmethod
    def _empty_screens() -> list[str] | None:
        """The screens awww shows no picture on, or None while it can't
        say: it isn't running, or has no screen yet."""
        try:
            result = subprocess.run(
                ["awww", "query", "--json"],
                capture_output=True, timeout=5, check=True,
            )
            screens = [s for group in json.loads(result.stdout).values() for s in group]
            return [s["name"] for s in screens if "image" not in s["displaying"]] if screens else None
        except (OSError, subprocess.SubprocessError, ValueError, KeyError, TypeError, AttributeError):
            return None

    def has_font(self, family: str) -> bool:
        try:
            # As a property: in a plain pattern "-" and "," mean something.
            escaped = re.sub(r"([\\\-:,])", r"\\\1", family)
            result = subprocess.run(
                ["fc-list", f":family={escaped}", "family"],
                capture_output=True,
                check=False,
            )
            return bool(result.stdout.strip())
        except OSError:
            return False

    def sync_papirus_folders(self, accent_hex: str) -> None:
        """
        Recolors Papirus folder icons to match the current accent color.
        Uses a nearest-neighbor RGB distance algorithm against the known
        Papirus folder color palette.
        """
        try:
            if (
                subprocess.run(
                    ["which", "papirus-folders"], capture_output=True, check=False
                ).returncode
                != 0
            ):
                return

            papirus_paths = [
                Path("/usr/share/icons/Papirus"),
                Path("/usr/share/icons/Papirus-Dark"),
                Path.home() / ".local/share/icons/Papirus",
                Path.home() / ".icons/Papirus",
            ]
            if not any(p.exists() for p in papirus_paths):
                return

            hex_color = accent_hex.lstrip("#")
            if len(hex_color) != 6:
                return

            # Target RGB from the accent hex
            target_r, target_g, target_b = (
                int(hex_color[i : i + 2], 16) for i in (0, 2, 4)
            )

            # The exact color palette supported by papirus-folders
            papirus_palette = {
                "black": (84, 84, 84),
                "blue": (82, 148, 226),
                "bluegrey": (84, 110, 122),
                "breeze": (61, 174, 233),
                "brown": (121, 85, 72),
                "carmine": (224, 79, 95),
                "cyan": (0, 188, 212),
                "darkcyan": (0, 150, 136),
                "deeporange": (255, 112, 67),
                "green": (76, 175, 80),
                "grey": (158, 158, 158),
                "indigo": (63, 81, 181),
                "magenta": (233, 30, 99),
                "nordic": (76, 86, 106),
                "orange": (255, 152, 0),
                "palebrown": (161, 136, 127),
                "paleorange": (255, 183, 77),
                "pink": (244, 143, 177),
                "red": (244, 67, 54),
                "teal": (0, 150, 136),
                "violet": (126, 87, 194),
                "white": (250, 250, 250),
                "yellow": (255, 235, 59),
            }

            # Find the closest matching Papirus color using simple RGB Euclidean distance
            best_color_name = "blue"
            min_distance = float("inf")

            for name, (pr, pg, pb) in papirus_palette.items():
                distance = (
                    ((target_r - pr) ** 2)
                    + ((target_g - pg) ** 2)
                    + ((target_b - pb) ** 2)
                )
                if distance < min_distance:
                    min_distance = distance
                    best_color_name = name

            color = best_color_name

            # Detect which Papirus variant is currently active
            icon_theme_result = subprocess.run(
                ["gsettings", "get", "org.gnome.desktop.interface", "icon-theme"],
                capture_output=True,
                text=True,
                check=False,
            )
            active_icon_theme = icon_theme_result.stdout.strip().strip("'")
            papirus_theme = (
                active_icon_theme if "apirus" in active_icon_theme else "Papirus"
            )

            # Run and wait so icon cache is updated before GTK reload
            subprocess.run(
                ["papirus-folders", "-C", color, "--theme", papirus_theme],
                stdout=subprocess.DEVNULL,
                stderr=subprocess.DEVNULL,
                check=False,
            )
            logger.info(
                "Papirus folders → %s (theme=%s accent=%s)",
                color,
                papirus_theme,
                accent_hex,
            )

        except Exception as e:
            logger.warning("Papirus sync failed: %s", e)

    def reload_gtk(
        self, mode: str, cursor_theme: str = "", cursor_size: int = 24
    ) -> None:
        """
        Forces GTK3/4 apps to pick up the new theme, and updates the
        live cursor (see reload_compositor) + GTK's own cursor settings.

        gsettings alone doesn't work under Hyprland (or any non-GNOME
        compositor) — it writes to the dconf database, but nothing
        actually applies that to running/launching GTK apps without
        gnome-settings-daemon (part of a full GNOME session, which
        Hyprland doesn't have). settings.ini is what GTK3/4 actually
        read directly, regardless of desktop environment — the
        reliable mechanism, not just a fallback. gsettings is still
        called too since it's harmless and some portal-aware apps do
        check it.

        cursor_theme/cursor_size are passed in (not hardcoded) because
        this method does a FULL overwrite of settings.ini each call —
        omitting them here would silently wipe the cursor theme out of
        GTK's settings on every future dark/light toggle, even though
        Hyprland/Qt (which read XCURSOR_THEME/XCURSOR_SIZE env vars
        instead, via variables.lua.template) would be unaffected.
        - Uses adw-gtk3 (no dark/light suffix) — our CSS variables handle colors.
        """
        gtk_theme = "adw-gtk3-dark" if mode == "dark" else "adw-gtk3"

        try:
            subprocess.run(
                ["gsettings", "set", "org.gnome.desktop.interface", "gtk-theme", ""],
                check=False,
            )
        except Exception as e:
            logger.warning("gsettings gtk-theme reset failed (non-fatal): %s", e)

        try:
            subprocess.run(
                [
                    "gsettings",
                    "set",
                    "org.gnome.desktop.interface",
                    "gtk-theme",
                    gtk_theme,
                ],
                check=False,
            )
        except Exception as e:
            logger.warning("gsettings gtk-theme set failed (non-fatal): %s", e)

        try:
            # What browsers, GTK4/libadwaita and other portal-aware apps
            # follow, they ignore gtk-theme.
            subprocess.run(
                [
                    "gsettings",
                    "set",
                    "org.gnome.desktop.interface",
                    "color-scheme",
                    "prefer-dark" if mode == "dark" else "prefer-light",
                ],
                check=False,
            )
        except Exception as e:
            logger.warning("gsettings color-scheme set failed (non-fatal): %s", e)

        try:
            # On Wayland this overrides gtk-font-name from settings.ini.
            subprocess.run(
                [
                    "gsettings",
                    "set",
                    "org.gnome.desktop.interface",
                    "font-name",
                    GTK_FONT,
                ],
                check=False,
            )
        except Exception as e:
            logger.warning("gsettings font-name set failed (non-fatal): %s", e)

        if cursor_theme:
            try:
                subprocess.run(
                    [
                        "gsettings",
                        "set",
                        "org.gnome.desktop.interface",
                        "cursor-theme",
                        cursor_theme,
                    ],
                    check=False,
                )
            except Exception as e:
                logger.warning("gsettings cursor-theme set failed (non-fatal): %s", e)

        settings_ini = (
            "[Settings]\n"
            f"gtk-theme-name={gtk_theme}\n"
            "gtk-icon-theme-name=Papirus\n"
            f"gtk-cursor-theme-name={cursor_theme}\n"
            f"gtk-cursor-theme-size={cursor_size}\n"
            f"gtk-font-name={GTK_FONT}\n"
            f"gtk-application-prefer-dark-theme={'1' if mode == 'dark' else '0'}\n"
            "gtk-button-images=1\n"
            "gtk-menu-images=1\n"
        )

        for gtk_dir in ("gtk-3.0", "gtk-4.0"):
            dst = Path.home() / ".config" / gtk_dir / "settings.ini"
            try:
                dst.parent.mkdir(parents=True, exist_ok=True)
                dst.write_text(settings_ini)
            except Exception as e:
                logger.warning("Failed to write %s: %s", dst, e)

        logger.debug(
            "GTK reloaded (mode=%s, theme=%s, cursor=%s@%s)",
            mode,
            gtk_theme,
            cursor_theme,
            cursor_size,
        )

    def reload_compositor(self, cursor_theme: str = "", cursor_size: int = 24) -> None:
        """
        Updates the live cursor and has the compositor take its new config.
        """
        compositor.apply(cursor_theme, cursor_size)

    def reload_thunar(self) -> None:
        """
        Checks if Thunar is running. If not, runs `thunar -q` in the background
        to ensure any stuck daemon is killed/refreshed.
        """
        try:
            result = subprocess.run(
                ["pgrep", "-x", "thunar"], capture_output=True, check=False
            )
            is_running = result.returncode == 0

            if is_running:
                logger.debug(
                    "Thunar is running, skipping reload so we don't close user windows."
                )
            else:
                logger.debug("Thunar is not running, issuing 'thunar -q' just in case.")
                subprocess.run(
                    ["thunar", "-q"],
                    stdout=subprocess.DEVNULL,
                    stderr=subprocess.DEVNULL,
                    check=False,
                )
        except Exception as e:
            logger.warning("Thunar check/reload failed: %s", e)

    def reload_desktop(
        self, mode: str, cursor_theme: str = "", cursor_size: int = 24
    ) -> None:
        """
        Central orchestration method for all desktop-related reloads.
        """
        logger.info("Initiating full desktop reload...")
        self.reload_gtk(mode, cursor_theme, cursor_size)
        self.reload_compositor(cursor_theme, cursor_size)
        self.reload_thunar()
        logger.info("Desktop reload complete.")
