import os
from dataclasses import dataclass, field
from pathlib import Path


@dataclass(frozen=True)
class NisfereConfig:
    """All filesystem paths the daemon touches, in one place."""

    nisfere_dir: Path = field(
        default_factory=lambda: Path("~/.config/nisfere").expanduser()
    )
    wallpapers_dir: Path = field(
        default_factory=lambda: Path("~/Pictures/Wallpapers").expanduser()
    )
    cache_dir: Path = field(
        default_factory=lambda: Path("~/.cache/nisfere").expanduser()
    )
    # Where the ready-made themes are, see LookCatalog. The variable is for
    # trying out a local copy: NISFERE_CATALOG=file:///path/to/nisfere-themes
    catalog_url: str = field(
        default_factory=lambda: os.environ.get("NISFERE_CATALOG")
        or "https://raw.githubusercontent.com/Nisfeight8/nisfere-themes/main"
    )

    @property
    def templates_dir(self) -> Path:
        return self.nisfere_dir / "templates"

    @property
    def color_schemes_dir(self) -> Path:
        return self.nisfere_dir / "color-schemes"

    @property
    def looks_dir(self) -> Path:
        return self.nisfere_dir / "looks"

    @property
    def template_map_path(self) -> Path:
        return self.nisfere_dir / "templates.json"

    @property
    def state_path(self) -> Path:
        return self.cache_dir / "state.json"

    @property
    def look_undo_path(self) -> Path:
        return self.cache_dir / "look_undo.json"
