pragma Singleton
import QtQuick
import Quickshell
import qs.core

// The widgets that can sit on the desktop, over the wallpaper. Each one has
// its own shell settings, named after its key: desktopWeather (shown or not),
// desktopWeatherSize ("small" or "large") and desktopWeatherX/Y (where it is).
// Plain values, because those are what the daemon keeps.
//
// X and Y go from 0 to 1 across the room left on the screen, so 0 and 1 are
// its edges: a widget there stays there in any size and on any screen.
Singleton {
    id: root

    // How solid their cards are. On the desktop nothing is behind them but
    // the wallpaper, so not as see-through as some styles make cards in the
    // panels (Outline has none): their text has to be read over any picture.
    readonly property real cardStrength: Math.max(Theme.style.cardOpacity, 0.8)

    // Moving them around. See WallpaperOverlay.
    signal positionsReset

    readonly property var _defaultPositions: ({
            clock: Qt.point(0.5, 0.08),
            weather: Qt.point(0, 0),
            system: Qt.point(1, 0),
            media: Qt.point(0, 1),
            calendar: Qt.point(1, 1),
            // The visualizer about the middle of the screen, as it was, with
            // the lyrics low under it.
            music: Qt.point(0.5, 0.6),
            lyrics: Qt.point(0.5, 0.95)
        })

    // On before the user picks anything: they always were.
    readonly property var _onAtFirst: ["clock", "music", "lyrics"]

    readonly property var kinds: [
        {
            key: "clock",
            title: "Clock",
            icon: "clock",
            hint: "Time and date over the wallpaper",
            sizes: false
        },
        {
            key: "weather",
            title: "Weather",
            icon: "cloud-sun",
            hint: "Now, and the next days when large",
            sizes: true
        },
        {
            key: "system",
            title: "System",
            icon: "cpu",
            hint: "Processor, memory and disk",
            sizes: true
        },
        {
            key: "media",
            title: "Media",
            icon: "music",
            hint: "What is playing, with its controls",
            sizes: true
        },
        {
            key: "calendar",
            title: "Calendar",
            icon: "calendar",
            hint: "Today, or the whole month when large",
            sizes: true
        },
        {
            key: "music",
            title: "Music Effects",
            icon: "audio-lines",
            hint: "Moves with the sound, in the look of the style",
            sizes: false
        },
        {
            key: "lyrics",
            title: "Lyrics",
            icon: "mic-vocal",
            hint: "The words of the song, when they are found",
            sizes: false
        }
    ]

    function _setting(key) {
        return "desktop" + key.charAt(0).toUpperCase() + key.slice(1);
    }

    function isOn(key) {
        return ThemeState.shell[_setting(key)] ?? _onAtFirst.includes(key);
    }

    function isLarge(key) {
        return ThemeState.shell[_setting(key) + "Size"] === "large";
    }

    function setOn(key, on) {
        ThemeActions.setSetting(_setting(key), on, "shell");
    }

    function setLarge(key, large) {
        ThemeActions.setSetting(_setting(key) + "Size", large ? "large" : "small", "shell");
    }

    function position(key) {
        const shell = ThemeState.shell;
        const fallback = _defaultPositions[key];
        return Qt.point(shell[_setting(key) + "X"] ?? fallback.x, shell[_setting(key) + "Y"] ?? fallback.y);
    }

    function setPosition(key, x, y) {
        ThemeActions.setSetting(_setting(key) + "X", Math.round(x * 10000) / 10000, "shell");
        ThemeActions.setSetting(_setting(key) + "Y", Math.round(y * 10000) / 10000, "shell");
    }

    function resetPositions() {
        for (const key in _defaultPositions) {
            const place = _defaultPositions[key];
            setPosition(key, place.x, place.y);
        }
        positionsReset();
    }
}
