"""
LookStore — the themes a user saves: wallpaper, colors, style, bar and
window look together. The shell calls them "Themes". Here they are "looks",
because "theme" already means a color scheme (see ColorSource).

Each one is a directory with look.json and a copy of its wallpaper. They are
plain data, and everything read from them is checked: only the settings in
_SETTINGS can be changed by a look.

A look can also have a video, played as the wallpaper. Its wallpaper is then
a frame of the video: what the cards show, and what a Nisfere that can't
play videos uses instead.

A look can be shared as a .nisfere file, a zip with the same files in it.
Those come from strangers, see import_file().
"""

import contextlib
import hashlib
import json
import logging
import re
import shutil
import tempfile
import time
import warnings
import zipfile
import zlib
from pathlib import Path

from PIL import Image

from .state_manager import PALETTE_KEYS, ThemeState, validate_chroma_setting

logger = logging.getLogger(__name__)

_FORMAT = 1
_MAX_NAME_LENGTH = 40

FILE_SUFFIX = ".nisfere"
_MAX_LOOK_BYTES = 256 * 1024
_MAX_WALLPAPER_BYTES = 100 * 1024 * 1024
_MAX_WALLPAPER_PIXELS = 100_000_000
_MAX_VIDEO_BYTES = 300 * 1024 * 1024
_IMAGE_SUFFIXES = {"JPEG": ".jpg", "PNG": ".png", "WEBP": ".webp", "GIF": ".gif"}
_ID = re.compile(r"\w[\w-]*")
_COLOR = re.compile(r"#[0-9a-fA-F]{6}")
_TEXT = re.compile(r"[\w .,+-]{1,64}")

_WHOLE = int
_PART = float  # between the two limits, not only whole numbers

# What belongs to a look, and the values that are allowed. Left out on
# purpose: how someone works (window layout, workspaces, animations) and
# what depends on their screen (cursor size).
_SETTINGS: dict = {
    "shared": {
        "radius": (_WHOLE, 0, 100),
        "fontName": str,
    },
    "shell": {
        "style": str,
        "enableWidgetBorders": bool,
        "outlineColor": str,
        "windowsFollowStyle": bool,
        "fontFollowsStyle": bool,
        "barStyle": str,
        "screenLayout": str,
        "barHeight": (_WHOLE, 20, 120),
        "screenBorderSize": (_WHOLE, 0, 50),
        "widgetOpacity": (_PART, 0, 1),
    },
    "hyprland": {
        "workspaceGaps": (_WHOLE, 0, 200),
        "windowGapsIn": (_WHOLE, 0, 200),
        "windowGapsOut": (_WHOLE, 0, 200),
        "windowBorderSize": (_WHOLE, 0, 20),
        "windowBorderColor": str,
        "windowMotion": str,
        "opacityActive": (_PART, 0.1, 1),
        "opacityInactive": (_PART, 0.1, 1),
        "opacityFullscreen": (_PART, 0.1, 1),
        "blurEnabled": bool,
        "blurSize": (_WHOLE, 0, 50),
        "blurPasses": (_WHOLE, 0, 10),
        "blurPopups": bool,
        "blurShell": bool,
        "shadowEnabled": bool,
        "shadowRange": (_WHOLE, 0, 200),
        "shadowRenderPower": (_WHOLE, 1, 4),
        "shadowOffset": (_WHOLE, 0, 50),
        "windowGlow": (_WHOLE, 0, 50),
        "windowBorderGradient": bool,
    },
}


# Upper limits: the state itself only has lower ones, and a huge resize_to
# would take all the memory at the next color extraction.
_CHROMA_LIMITS = {
    "saturation": 10,
    "bg_saturation": 10,
    "contrast": 10,
    "resize_to": 2000,
}


def _is_text(value) -> bool:
    return (
        isinstance(value, str)
        and bool(value.strip())
        and _TEXT.fullmatch(value) is not None
    )


def _check_value(key: str, value, rule):
    """Returns the value to use, raises ValueError if it isn't allowed."""
    if rule is bool:
        if isinstance(value, bool):
            return value
    elif rule is str:
        if _is_text(value):
            return value
    elif isinstance(value, (int, float)) and not isinstance(value, bool):
        kind, low, high = rule
        # False for nan and infinity too.
        if low <= value <= high:
            return round(value) if kind is _WHOLE else value
    raise ValueError(f"The theme has a bad value for '{key}': {value!r:.40}")


def _as_dict(value, what: str) -> dict:
    if not isinstance(value, dict):
        raise ValueError(f"The theme has no valid {what}")
    return value


def check_look(data) -> dict:
    """
    A clean copy of a look with only what is known and allowed, or
    ValueError. Settings may be missing, those stay as they are.
    """
    data = _as_dict(data, "content")
    if data.get("format", _FORMAT) != _FORMAT:
        raise ValueError("The theme was made for another version of Nisfere")

    mode = data.get("mode")
    if mode not in ("dark", "light"):
        raise ValueError(f"The theme has a bad mode: {mode!r:.40}")

    source_type = data.get("source_type")
    source_name = data.get("source_name")
    if source_type == "dynamic":
        source_name = None
    elif source_type != "static" or not _is_text(source_name):
        raise ValueError("The theme has a bad color source")

    saved_colors = _as_dict(data.get("colors"), "colors")
    colors = {}
    for key in sorted(PALETTE_KEYS):
        color = saved_colors.get(key)
        if not isinstance(color, str) or not _COLOR.fullmatch(color):
            raise ValueError(f"The theme has a bad color for '{key}': {color!r:.40}")
        colors[key] = color

    chroma = {}
    for key, value in _as_dict(data.get("chroma_settings", {}), "chroma settings").items():
        limit = _CHROMA_LIMITS.get(key)
        if limit and isinstance(value, (int, float)) and value > limit:
            raise ValueError(f"The theme has a bad value for '{key}'")
        validate_chroma_setting(key, value)
        # 0 would read the colors from the image in its full size.
        if key == "resize_to" and value < 1:
            raise ValueError(f"The theme has a bad value for '{key}'")
        chroma[key] = value

    saved_settings = _as_dict(data.get("settings"), "settings")
    settings: dict = {}
    for scope, rules in _SETTINGS.items():
        saved = _as_dict(saved_settings.get(scope, {}), "settings")
        settings[scope] = {
            key: _check_value(key, saved[key], rule)
            for key, rule in rules.items()
            if key in saved
        }
    # Looks from before hard shadows, glow and border gradients had none of them. Without this they
    # would keep those of whatever was in use.
    if "shadowEnabled" in settings["hyprland"]:
        settings["hyprland"].setdefault("shadowOffset", 0)
        settings["hyprland"].setdefault("windowGlow", 0)
        settings["hyprland"].setdefault("windowBorderGradient", False)

    return {
        "mode": mode,
        "source_type": source_type,
        "source_name": source_name,
        "chroma_settings": chroma,
        "colors": colors,
        "settings": settings,
    }


def capture(state: ThemeState) -> dict:
    """
    The look that is in use now. A setting with a value that a look can't
    have (edited by hand?) is left out.
    """
    settings: dict = {}
    for scope, rules in _SETTINGS.items():
        settings[scope] = {}
        for key, rule in rules.items():
            try:
                settings[scope][key] = _check_value(
                    key, state.style.get(scope, {}).get(key), rule
                )
            except ValueError as e:
                logger.warning("Left out of the look: %s", e)
    return check_look(
        {
            "mode": state.mode,
            "source_type": state.source_type,
            "source_name": state.source_name,
            "chroma_settings": state.chroma_settings,
            # The colors themselves: they can be from another wallpaper than
            # the current one, and a color scheme can change or be removed.
            "colors": state.style.get("shared", {}),
            "settings": settings,
        }
    )


class LookStore:
    def __init__(self, looks_dir: Path):
        self.dir = looks_dir

    def _path(self, look_id: str) -> Path:
        # The id comes from a client and names a directory.
        if not isinstance(look_id, str) or not _ID.fullmatch(look_id):
            raise ValueError(f"Not a theme: {look_id!r}")
        return self.dir / look_id

    @staticmethod
    def make_id(name: str) -> str:
        return re.sub(r"[^\w]+", "-", name.lower()).strip("-_")

    def list(self) -> list[dict]:
        looks = []
        for path in self.dir.iterdir() if self.dir.is_dir() else ():
            if not _ID.fullmatch(path.name) or not path.is_dir():
                continue
            try:
                looks.append(self.load(path.name))
            except ValueError as e:
                logger.warning("Skipping the theme in %s: %s", path, e)
        return sorted(looks, key=lambda look: look["name"].casefold())

    def load(self, look_id: str) -> dict:
        path = self._path(look_id)
        try:
            data = json.loads((path / "look.json").read_text())
        except FileNotFoundError:
            raise ValueError(f"Theme not found: {look_id}") from None
        except (OSError, ValueError) as e:
            raise ValueError(f"Cannot read the theme: {e}") from e

        look = check_look(data)
        return {
            "id": look_id,
            "name": str(data.get("name") or look_id)[:_MAX_NAME_LENGTH],
            "wallpaper": str(self._file(path, data, "wallpaper")),
            "video": str(self._file(path, data, "video")) if data.get("video") else "",
            # Which theme of the catalog it is, "" for the user's own.
            "catalog_id": str(data.get("catalog_id") or ""),
            **look,
        }

    @staticmethod
    def _file(path: Path, data: dict, key: str) -> Path:
        """The look's wallpaper or video."""
        name = data.get(key)
        if not isinstance(name, str) or name != Path(name).name or name in ("", "..", "."):
            raise ValueError(f"The theme has no valid {key}")
        copy = path / name
        # The user's own file if it's still there, so that it also shows as
        # the current one among their wallpapers.
        original = data.get(f"original_{key}")
        if isinstance(original, str):
            try:
                if Path(original).stat().st_size == copy.stat().st_size:
                    return Path(original)
            except OSError:
                pass
        return copy

    def save(self, name: str, state: ThemeState, replace: bool) -> dict:
        """Saves the look in use under this name."""
        if not isinstance(name, str) or not name.isprintable():
            raise ValueError("The name has characters that can't be used")
        name = name.strip()
        look_id = self.make_id(name)
        if not look_id:
            raise ValueError("The name needs at least one letter or number")
        if len(name) > _MAX_NAME_LENGTH:
            raise ValueError(f"The name is longer than {_MAX_NAME_LENGTH} characters")
        target = self._path(look_id)
        if target.exists() and not replace:
            raise ValueError("There is already a theme with this name")

        look = capture(state)
        wallpaper = Path(state.wallpaper).expanduser()
        if not state.wallpaper or not wallpaper.is_file():
            raise ValueError("The current wallpaper was not found")

        # The wallpaper of a video is a frame of it, made for this screen.
        video = Path(state.video).expanduser() if state.video else None
        if video and not video.is_file():
            raise ValueError("The current video wallpaper was not found")

        data = {"name": name, "created": int(time.time()), **look}
        if self.dir not in wallpaper.parents and not video:
            data["original_wallpaper"] = str(wallpaper)
        if video and self.dir not in video.parents:
            data["original_video"] = str(video)

        with self._new_dir() as new:
            shutil.copyfile(wallpaper, new / "wallpaper")
            if video:
                shutil.copyfile(video, new / "video")
            self._complete(
                new, target, data, wallpaper.suffix.lower(), video and video.suffix.lower()
            )
        return self.load(look_id)

    @contextlib.contextmanager
    def _new_dir(self):
        """
        Where a look is put together, next to the others: it's renamed when
        it's complete. The dot keeps list() from seeing it.
        """
        self.dir.mkdir(parents=True, exist_ok=True)
        new = Path(tempfile.mkdtemp(prefix=".new-", dir=self.dir))
        try:
            new.chmod(0o755)
            yield new
        finally:
            # Not there anymore if everything went well.
            shutil.rmtree(new, ignore_errors=True)

    def _complete(
        self, new: Path, target: Path, data: dict, suffix: str, video_suffix: str | None = None
    ) -> None:
        files = {"wallpaper": suffix}
        if video_suffix:
            files["video"] = video_suffix
        for key, file_suffix in files.items():
            with (new / key).open("rb") as f:
                digest = hashlib.file_digest(f, "md5").hexdigest()[:8]
            # Another file gets another name: the shell caches by path.
            files[key] = f"{key}-{digest}{file_suffix}"
            (new / key).rename(new / files[key])
        (new / "look.json").write_text(
            json.dumps(
                {"format": _FORMAT, **files, **data},
                indent=2,
                ensure_ascii=False,
            )
        )
        if target.exists():
            self._remove(target)
        new.rename(target)

    # ── Sharing ──────────────────────────────────────────────────────────────

    def export_file(self, look_id: str, path: str) -> Path:
        """Writes the look to a .nisfere file, over the one that is there."""
        look = self.load(look_id)
        target = Path(path).expanduser()
        if not target.is_absolute():
            raise ValueError("Not a full path")
        if target.suffix.lower() != FILE_SUFFIX:
            target = target.with_name(target.name + FILE_SUFFIX)
            # The file dialog asked about the other name.
            if target.exists():
                raise ValueError(f"{target.name} already exists")
        files = {
            key: (Path(look[key]), f"{key}{Path(look[key]).suffix.lower()}")
            for key in ("wallpaper", "video")
            if look[key]
        }

        # Only what check_look() knows: where the wallpaper came from has
        # the user's name in it.
        data = {"format": _FORMAT, "name": look["name"]}
        data.update((key, name) for key, (_, name) in files.items())
        data.update(
            (key, look[key])
            for key in look
            if key not in ("id", "catalog_id", "wallpaper", "video", *data)
        )

        part = None
        try:
            with tempfile.NamedTemporaryFile(
                prefix=".nisfere-", dir=target.parent, delete=False
            ) as f:
                part = Path(f.name)
                with zipfile.ZipFile(f, "w") as archive:
                    archive.writestr(
                        "look.json", json.dumps(data, indent=2, ensure_ascii=False)
                    )
                    # Images and videos are compressed already.
                    for source, name in files.values():
                        archive.write(source, name)
            part.chmod(0o644)
            part.replace(target)
        except OSError as e:
            if part:
                part.unlink(missing_ok=True)
            raise ValueError(f"Cannot write the file: {e.strerror or e}") from e
        return target

    def import_file(self, path: str, adapt, catalog_id: str = "", check_video=None) -> dict:
        """
        Adds the look in a .nisfere file, under another name if there is one
        with the same. `adapt` gets the checked look, to change what this
        computer doesn't have.

        The file can be from anyone. Only the entries it names are read, up
        to a limit and never by the path they give, and the wallpaper has to
        be an image. A video is checked by `check_video` (returns its suffix,
        raises ValueError); without one the look keeps only the picture.
        """
        try:
            with zipfile.ZipFile(Path(path).expanduser()) as archive:
                data = json.loads(self._read_entry(archive, "look.json"))
                look = check_look(data)
                adapt(look)
                name = self._free_name(data.get("name"), Path(path).stem)
                target = self._path(self.make_id(name))
                with self._new_dir() as new:
                    self._extract(archive, data, "wallpaper", new, _MAX_WALLPAPER_BYTES)
                    suffix = self._check_image(new / "wallpaper")
                    video_suffix = None
                    if data.get("video") is not None and check_video:
                        self._extract(archive, data, "video", new, _MAX_VIDEO_BYTES)
                        video_suffix = check_video(new / "video")
                    elif data.get("video") is not None:
                        logger.info("Videos can't be played here, the theme keeps its picture")
                    self._complete(
                        new,
                        target,
                        {
                            "name": name,
                            "created": int(time.time()),
                            "catalog_id": catalog_id,
                            **look,
                        },
                        suffix,
                        video_suffix,
                    )
        except FileNotFoundError:
            raise ValueError("The file was not found") from None
        except (
            zipfile.BadZipFile,
            json.JSONDecodeError,
            UnicodeDecodeError,
            zlib.error,
            EOFError,
            KeyError,
            NotImplementedError,
            RuntimeError,  # encrypted, or nested too deep
        ) as e:
            logger.warning("Cannot import %s: %r", path, e)
            raise ValueError("This is not a Nisfere theme, or it is damaged") from e
        except OSError as e:
            raise ValueError(f"Cannot read the file: {e.strerror or e}") from e
        return self.load(target.name)

    @staticmethod
    def _open_entry(archive: zipfile.ZipFile, name: str, limit: int):
        info = archive.getinfo(name)
        if info.compress_type not in (zipfile.ZIP_STORED, zipfile.ZIP_DEFLATED):
            raise NotImplementedError("compression")
        # The reader stops at this size, whatever is really in there.
        if info.file_size > limit:
            raise ValueError(f"{name} in the theme is too big")
        return archive.open(info)

    def _read_entry(self, archive: zipfile.ZipFile, name: str) -> bytes:
        with self._open_entry(archive, name, _MAX_LOOK_BYTES) as f:
            return f.read(_MAX_LOOK_BYTES)

    def _extract(self, archive, data: dict, key: str, new: Path, limit: int) -> None:
        name = data.get(key)
        if not isinstance(name, str):
            raise ValueError(f"The theme has no valid {key}")
        with (
            self._open_entry(archive, name, limit) as source,
            (new / key).open("wb") as f,
        ):
            shutil.copyfileobj(source, f)

    @staticmethod
    def _check_image(path: Path) -> str:
        """Returns the suffix for what the image really is."""
        try:
            with warnings.catch_warnings():
                warnings.simplefilter("ignore", Image.DecompressionBombWarning)
                with Image.open(path, formats=tuple(_IMAGE_SUFFIXES)) as image:
                    if image.width * image.height > _MAX_WALLPAPER_PIXELS:
                        raise Image.DecompressionBombError
                    image.verify()
                    return _IMAGE_SUFFIXES[image.format]
        except Image.DecompressionBombError:
            raise ValueError("The wallpaper in the theme is too big") from None
        except Exception as e:  # Pillow raises all sorts for damaged files
            raise ValueError("The wallpaper in the theme is not an image") from e

    def _free_name(self, wanted, fallback: str) -> str:
        for name in (wanted, fallback, "Theme"):
            if isinstance(name, str) and name.isprintable() and self.make_id(name):
                break
        name = name.strip()[:_MAX_NAME_LENGTH].strip()
        free, number = name, 1
        while not self.make_id(free) or (self.dir / self.make_id(free)).exists():
            number += 1
            ending = f" {number}"
            free = name[: _MAX_NAME_LENGTH - len(ending)].strip() + ending
        return free

    def delete(self, look_id: str) -> None:
        path = self._path(look_id)
        if not (path / "look.json").is_file():
            raise ValueError(f"Theme not found: {look_id}")
        self._remove(path)

    def _remove(self, path: Path) -> None:
        # Out of the way in one step, so it's never seen half deleted.
        old = Path(tempfile.mkdtemp(prefix=".old-", dir=self.dir))
        path.rename(old / path.name)
        shutil.rmtree(old, ignore_errors=True)
