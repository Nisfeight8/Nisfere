"""
Pure color-math helpers — no filesystem, no state, no subprocess.
Shared by TemplateRenderer (Jinja2 filters) and DesktopIntegration
(Papirus hue matching), so they live here instead of being duplicated
or stuck inside a single "does everything" service.
"""

import colorsys


def filter_strip(hex_val: str) -> str:
    return hex_val.lstrip("#") if isinstance(hex_val, str) else hex_val


def filter_lighten(hex_val: str, amount: float = 0.1) -> str:
    hex_val = hex_val.lstrip("#")
    rgb = [int(hex_val[i : i + 2], 16) for i in (0, 2, 4)]
    new_rgb = [min(255, int(c + (255 - c) * amount)) for c in rgb]
    return f"#{new_rgb[0]:02x}{new_rgb[1]:02x}{new_rgb[2]:02x}"


def filter_darken(hex_val: str, amount: float = 0.1) -> str:
    hex_val = hex_val.lstrip("#")
    rgb = [int(hex_val[i : i + 2], 16) for i in (0, 2, 4)]
    new_rgb = [max(0, int(c * (1 - amount))) for c in rgb]
    return f"#{new_rgb[0]:02x}{new_rgb[1]:02x}{new_rgb[2]:02x}"


def filter_rgb(hex_val: str) -> str:
    """Converts #rrggbb → R,G,B — required by KColorScheme format."""
    hex_val = hex_val.lstrip("#")
    r, g, b = (int(hex_val[i : i + 2], 16) for i in (0, 2, 4))
    return f"{r},{g},{b}"


def filter_lua_bool(value) -> str:
    """Python's str(True)/str(False) → 'True'/'False' (capitalized),
    but Lua needs lowercase true/false — this filter fixes that."""
    return "true" if value else "false"


def filter_whole(value, low: int, high: int) -> int:
    """A whole number inside its range, for a config that would refuse
    another."""
    return max(low, min(high, round(value)))


def partner_color(base: str, fallback: str) -> str:
    """
    The second color of the styles in two colors: base turned a little around
    the color wheel, towards violet, like the colors of an aurora. Grey has no
    place on the wheel, so it gets fallback. The same as Theme.partnerColor in
    the shell.
    """
    value = base.strip().lstrip("#")
    hue, lightness, saturation = colorsys.rgb_to_hls(*(int(value[i:i + 2], 16) / 255 for i in (0, 2, 4)))
    if saturation < 0.15:
        return fallback
    hue = (hue + _partner_turn(hue)) % 1
    r, g, b = colorsys.hls_to_rgb(hue, lightness, saturation)
    return "#" + "".join(f"{round(c * 255):02x}" for c in (r, g, b))


def _partner_turn(hue: float) -> float:
    # The shortest way to violet, at most a tenth of the wheel. Violet
    # itself goes to blue.
    way = (_VIOLET - hue + 0.5) % 1 - 0.5
    if abs(way) < 0.03:
        return -0.12
    return max(-0.1, min(0.1, way))


_VIOLET = 0.72


def hue_to_papirus_color(hue: float, pale: bool) -> str:
    """Maps HSV hue (0–360) to the closest Papirus folder color name."""
    if pale:
        if hue < 15 or hue >= 345:
            return "palered"
        if hue < 40:
            return "paleorange"
        if hue < 70:
            return "yellow"  # no pale yellow exists
        if hue < 150:
            return "palegreen"
        if hue < 195:
            return "paleteal"
        if hue < 220:
            return "palecyan"
        if hue < 265:
            return "breeze"  # closest pale blue
        if hue < 290:
            return "paleviolet"
        if hue < 320:
            return "palepurple"
        return "palepink"
    else:
        if hue < 15 or hue >= 345:
            return "red"
        if hue < 25:
            return "deeporange"
        if hue < 40:
            return "orange"
        if hue < 70:
            return "yellow"
        if hue < 150:
            return "green"
        if hue < 185:
            return "teal"
        if hue < 205:
            return "cyan"
        if hue < 255:
            return "blue"
        if hue < 275:
            return "indigo"
        if hue < 295:
            return "violet"
        if hue < 320:
            return "purple"
        return "pink"


# ── Contrast ─────────────────────────────────────────────────────────────


def _channels(hex_val: str) -> list[float]:
    """Linear light, 0 to 1."""
    values = [int(hex_val[i : i + 2], 16) / 255 for i in (1, 3, 5)]
    return [
        v / 12.92 if v <= 0.04045 else ((v + 0.055) / 1.055) ** 2.4 for v in values
    ]


def contrast_ratio(a: str, b: str) -> float:
    """WCAG contrast of two #rrggbb colors, 1 to 21."""
    light, dark = sorted(
        (
            0.2126 * red + 0.7152 * green + 0.0722 * blue
            for red, green, blue in (_channels(a), _channels(b))
        ),
        reverse=True,
    )
    return (light + 0.05) / (dark + 0.05)


# ── OKLab: lightness can change without the color looking like another ───


def _to_oklab(hex_val: str) -> tuple[float, float, float]:
    r, g, b = _channels(hex_val)
    x = (0.4122214708 * r + 0.5363325363 * g + 0.0514459929 * b) ** (1 / 3)
    y = (0.2119034982 * r + 0.6806995451 * g + 0.1073969566 * b) ** (1 / 3)
    z = (0.0883024619 * r + 0.2817188376 * g + 0.6299787005 * b) ** (1 / 3)
    return (
        0.2104542553 * x + 0.7936177850 * y - 0.0040720468 * z,
        1.9779984951 * x - 2.4285922050 * y + 0.4505937099 * z,
        0.0259040371 * x + 0.7827717662 * y - 0.8086757660 * z,
    )


def _from_oklab(lightness: float, a: float, b: float) -> str:
    """The closest #rrggbb, with less color if the screen can't show it."""
    lightness = min(1.0, max(0.0, lightness))
    for step in range(21):
        keep = 1 - step / 20
        x = (lightness + (0.3963377774 * a + 0.2158037573 * b) * keep) ** 3
        y = (lightness - (0.1055613458 * a + 0.0638541728 * b) * keep) ** 3
        z = (lightness - (0.0894841775 * a + 1.2914855480 * b) * keep) ** 3
        rgb = (
            4.0767416621 * x - 3.3077115913 * y + 0.2309699292 * z,
            -1.2684380046 * x + 2.6097574011 * y - 0.3413193965 * z,
            -0.0041960863 * x - 0.7034186147 * y + 1.7076147010 * z,
        )
        if all(-0.001 <= v <= 1.001 for v in rgb):
            break
    encoded = (
        12.92 * v if v <= 0.0031308 else 1.055 * v ** (1 / 2.4) - 0.055
        for v in (min(1.0, max(0.0, v)) for v in rgb)
    )
    return "#" + "".join(f"{round(v * 255):02x}" for v in encoded)


# ── The same palette for the other mode ──────────────────────────────────

# Everything between the background and the text. The rest are the colors.
_NEUTRALS = (
    "background",
    "backgroundAlt",
    "foreground",
    "foregroundAlt",
    "color0",
    "color7",
    "color8",
    "color15",
)
# Lightness of the background and of the text, and how much color a
# background can have before it stops looking like one.
_MODE_RANGE = {"light": (0.955, 0.27, 0.018), "dark": (0.18, 0.93, 0.04)}


def palette_for_mode(colors: dict, mode: str) -> dict:
    """
    A light palette made from a dark one or the other way around. The
    neutrals trade places, the colors keep their hue and only get as much
    darker or lighter as they need to be readable. Always the same result
    for the same palette.
    """
    new_bg, new_fg, bg_chroma = _MODE_RANGE[mode]
    old_bg = _to_oklab(colors["background"])[0]
    distance = _to_oklab(colors["foreground"])[0] - old_bg
    if abs(distance) < 0.1:  # unreadable anyway
        distance = 0.1 if distance >= 0 else -0.1

    result = {}
    for key in _NEUTRALS:
        lightness, a, b = _to_oklab(colors[key])
        # 0 is the background, 1 the text.
        place = min(1.1, max(-0.05, (lightness - old_bg) / distance))
        chroma = (a * a + b * b) ** 0.5
        limit = bg_chroma + max(0.0, place) * 0.04
        scale = min(1.0, limit / chroma) if chroma else 0.0
        result[key] = _from_oklab(
            new_bg + place * (new_fg - new_bg), a * scale, b * scale
        )

    def readable(color: str, ratio: float) -> str:
        lightness, a, b = _to_oklab(color)
        while contrast_ratio(color, result["backgroundAlt"]) < ratio:
            lightness += -0.01 if mode == "light" else 0.01
            if not 0 <= lightness <= 1:
                break
            color = _from_oklab(lightness, a, b)
        return color

    result["foregroundAlt"] = readable(result["foregroundAlt"], 4.0)
    for key, color in colors.items():
        if key not in result:
            result[key] = readable(color, 4.0)
    return result
