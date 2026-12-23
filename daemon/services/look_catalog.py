"""
LookCatalog — the ready-made themes that can be installed, from the
nisfere-themes repository on GitHub. Nothing is downloaded until the user
opens the list.

    catalog.json            every theme with its look and the hashes below
    previews/<id>.jpg       a small picture of the wallpaper
    themes/<id>.nisfere     the theme itself, see LookStore.import_file()

catalog.json gives no paths, only ids, and everything in it is checked.
"""

import hashlib
import http.client
import json
import logging
import re
import tempfile
import time
import urllib.error
import urllib.request
from concurrent.futures import ThreadPoolExecutor
from pathlib import Path

from PIL import Image

from .look_store import FILE_SUFFIX, check_look

logger = logging.getLogger(__name__)

_FORMAT = 1
_ID = re.compile(r"[a-z0-9][a-z0-9-]{0,59}")
_HASH = re.compile(r"[0-9a-f]{64}")

_TIMEOUT_SECONDS = 15
_KEEP_SECONDS = 600
_MAX_THEMES = 500
_MAX_CATALOG_BYTES = 4 * 1024 * 1024
_MAX_PREVIEW_BYTES = 512 * 1024
_MAX_THEME_BYTES = 101 * 1024 * 1024


def _check_entry(data) -> dict:
    if not isinstance(data, dict):
        raise ValueError("not an object")
    entry_id, size = data.get("id"), data.get("size")
    if not isinstance(entry_id, str) or not _ID.fullmatch(entry_id):
        raise ValueError("bad id")
    if type(size) is not int or not 0 < size <= _MAX_THEME_BYTES:
        raise ValueError("bad size")
    for key in ("sha256", "preview_sha256"):
        if not isinstance(data.get(key), str) or not _HASH.fullmatch(data[key]):
            raise ValueError(f"bad {key}")
    for key in ("name", "author"):
        text = data.get(key)
        if not isinstance(text, str) or not text.strip() or not text.isprintable():
            raise ValueError(f"bad {key}")
    return {
        "id": entry_id,
        "name": data["name"].strip()[:40],
        "author": data["author"].strip()[:40],
        "size": size,
        "sha256": data["sha256"],
        "preview_sha256": data["preview_sha256"],
        # Its wallpaper is a video: the preview is a frame of it.
        "video": data.get("video") is True,
        **check_look(data.get("look")),
    }


class LookCatalog:
    def __init__(self, url: str, cache_dir: Path):
        self.url = url.rstrip("/") + "/"
        self.previews_dir = cache_dir / "catalog"
        self._entries: list[dict] = []
        self._fetched_at = 0.0

    def get(self, refresh: bool = False) -> list[dict]:
        """
        The themes, each with the path of its preview ("" if it failed). The
        list is kept for a while, `refresh` downloads it again.
        """
        if refresh or not self._entries or time.monotonic() - self._fetched_at > _KEEP_SECONDS:
            self._entries = self._fetch()
            self._fetched_at = time.monotonic()
        return self._entries

    def download(self, entry_id: str, directory: Path) -> Path:
        """Saves the .nisfere file in `directory`."""
        entry = next((e for e in self.get() if e["id"] == entry_id), None)
        if not entry:
            raise ValueError("This theme is not in the list anymore")
        content = self._read(f"themes/{entry_id}{FILE_SUFFIX}", entry["size"])
        if hashlib.sha256(content).hexdigest() != entry["sha256"]:
            # Right after an update, GitHub can serve the old one for a while.
            self._entries = []
            raise ValueError("The theme is not the one in the list, try again later")
        path = directory / f"{entry_id}{FILE_SUFFIX}"
        path.write_bytes(content)
        return path

    def _fetch(self) -> list[dict]:
        try:
            data = json.loads(self._read("catalog.json", _MAX_CATALOG_BYTES))
        except (RecursionError, UnicodeDecodeError, json.JSONDecodeError) as e:
            raise ValueError("The list of themes is damaged") from e
        if not isinstance(data, dict) or not isinstance(data.get("themes"), list):
            raise ValueError("The list of themes is damaged")
        if data.get("format") != _FORMAT:
            raise ValueError("The list needs a newer version of Nisfere")

        entries: dict[str, dict] = {}
        for item in data["themes"][:_MAX_THEMES]:
            try:
                entry = _check_entry(item)
                entries.setdefault(entry["id"], entry)
            except ValueError as e:
                logger.warning("Skipping a theme in the catalog: %s", e)

        self.previews_dir.mkdir(parents=True, exist_ok=True)
        with ThreadPoolExecutor(max_workers=6) as pool:
            for entry, preview in zip(
                entries.values(), pool.map(self._preview, entries.values())
            ):
                entry["wallpaper"] = preview

        used = {entry["wallpaper"] for entry in entries.values()}
        for old in self.previews_dir.iterdir():
            if str(old) not in used:
                old.unlink(missing_ok=True)
        logger.info("Theme catalog: %d themes", len(entries))
        return list(entries.values())

    def _preview(self, entry: dict) -> str:
        digest = entry["preview_sha256"]
        path = self.previews_dir / f"{digest}.jpg"
        if path.is_file():
            return str(path)
        try:
            content = self._read(f"previews/{entry['id']}.jpg", _MAX_PREVIEW_BYTES)
            if hashlib.sha256(content).hexdigest() != digest:
                raise ValueError("wrong hash")
            with tempfile.NamedTemporaryFile(dir=self.previews_dir, delete=False) as f:
                f.write(content)
            part = Path(f.name)
            try:
                with Image.open(part, formats=("JPEG",)) as image:
                    if image.width > 1920 or image.height > 1920:
                        raise ValueError("too big")
            except Exception:
                part.unlink()
                raise
            part.replace(path)
            return str(path)
        except Exception as e:  # the card only shows the colors then
            logger.warning("No preview for '%s': %s", entry["id"], e)
            return ""

    def _read(self, path: str, limit: int) -> bytes:
        request = urllib.request.Request(
            self.url + path, headers={"User-Agent": "Nisfere"}
        )
        try:
            with urllib.request.urlopen(request, timeout=_TIMEOUT_SECONDS) as response:
                if self.url.startswith("https:") and not response.geturl().startswith(
                    "https:"
                ):
                    raise ValueError("The download was redirected to an unsafe address")
                content = response.read(limit + 1)
        except urllib.error.HTTPError as e:
            raise ValueError(f"The themes are not available (error {e.code})") from e
        except (OSError, http.client.HTTPException) as e:  # URLError, timeouts
            logger.warning("Cannot download %s: %s", path, e)
            raise ValueError("Could not download, check your connection") from e
        if len(content) > limit:
            raise ValueError("The download is bigger than expected")
        return content
