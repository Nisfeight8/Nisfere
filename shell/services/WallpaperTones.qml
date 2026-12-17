pragma Singleton
import Quickshell
import QtQuick

// How light the wallpaper is behind the things drawn on it (see
// WallpaperTone), kept across the overlay being made again: it goes away
// whenever a window covers the wallpaper, and comes back with the right
// colors at once instead of measuring, and flashing, every time.
Singleton {
    id: root

    property var _seen: ({})

    function key(url, screen, rect) {
        const r = v => Math.round(v / 8);
        return `${url}|${screen}|${r(rect.x)},${r(rect.y)},${r(rect.width)},${r(rect.height)}`;
    }

    // { behind, busy } as WallpaperTone found them, or null.
    function get(key) {
        return _seen[key] ?? null;
    }

    function put(key, value) {
        // A new wallpaper makes the old ones useless: keep it small.
        if (Object.keys(_seen).length > 64)
            _seen = {};
        _seen[key] = value;
    }
}
