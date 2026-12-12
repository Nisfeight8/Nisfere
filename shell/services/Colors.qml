pragma Singleton
import QtQuick
import Quickshell
import qs.core
import qs.services

// Color-related properties only — derived from ThemeState.shared.
// Colors always live in the 'shared' scope: both the shell and
// Hyprland need them. Sibling to Settings.qml (same underlying
// state, different named slice of it). Theme.qml aggregates both
// into the single API the rest of the shell already uses.
Singleton {
    id: root

    // ── Defaults: Catppuccin Mocha (used until state.json loads, or
    // for any key it doesn't contain yet) ──────────────────────────
    property color background: "#1e1e2e"
    property color backgroundAlt: "#252535"
    property color foreground: "#cdd6f4"
    property color foregroundAlt: "#8f95aa"

    property color cursor: "#cdd6f4"
    property color borderColor: "#313244"
    property color selected: "#cba6f7"

    property color color0: "#45475a"
    property color color1: "#f38ba8"
    property color color2: "#a6e3a1"
    property color color3: "#f9e2af"
    property color color4: "#89b4fa"
    property color color5: "#cba6f7"
    property color color6: "#94e2d5"
    property color color7: "#bac2de"
    property color color8: "#585b70"
    property color color9: "#f38ba8"
    property color color10: "#a6e3a1"
    property color color11: "#f9e2af"
    property color color12: "#89b4fa"
    property color color13: "#cba6f7"
    property color color14: "#94e2d5"
    property color color15: "#a6adc8"

    // Metadata passthrough — same field names Theme.qml already exposed
    readonly property string wallpaper: ThemeState.wallpaper
    readonly property string mode: ThemeState.mode
    readonly property string sourceType: ThemeState.sourceType
    readonly property string sourceName: ThemeState.sourceName

    // ── Theme change ─────────────────────────────────────────────
    // A new theme fades in instead of snapping. One animation drives
    // every color, so they all move together. AnimColor checks
    // `transitioning` to follow along without adding its own delay (the
    // album art accent of MediaColors works the same way).
    readonly property bool themeFading: fade.running
    readonly property bool transitioning: themeFading || MediaColors.fading

    readonly property var _names: ["background", "backgroundAlt", "foreground", "foregroundAlt", "cursor", "borderColor", "selected", "color0", "color1", "color2", "color3", "color4", "color5", "color6", "color7", "color8", "color9", "color10", "color11", "color12", "color13", "color14", "color15"]
    property var _changes: []    // [{ name, from, to }] of the running fade
    property bool _loaded: false // the first theme is applied without a fade

    property NumberAnimation _fade: NumberAnimation {
        id: fade
        target: root
        property: "_progress"
        from: 0
        to: 1
        duration: AnimTokens.durationSlowEffects
        easing.type: Easing.InOutQuad
    }
    property real _progress: 1
    on_ProgressChanged: {
        const p = _progress;
        for (const c of _changes)
            root[c.name] = p >= 1 ? c.to : Qt.rgba(c.from.r + (c.to.r - c.from.r) * p, c.from.g + (c.to.g - c.from.g) * p, c.from.b + (c.to.b - c.from.b) * p, 1);
    }

    function _update() {
        const shared = ThemeState.shared;
        const changes = [];
        for (const name of _names) {
            // selected = accent (color4, matches wallust palette convention)
            const value = shared[name === "selected" ? "accent" : name];
            if (value)
                changes.push({
                    name: name,
                    from: root[name],
                    to: Qt.color(value)
                });
        }
        if (changes.length === 0)
            return;

        // state.json also changes for settings that have nothing to do
        // with colors: leave a running fade alone, and don't start one.
        const key = changes.map(c => c.to.toString()).join();
        if (key === _targetKey)
            return;
        _targetKey = key;

        fade.stop();
        _changes = changes.filter(c => !Qt.colorEqual(c.from, c.to));
        if (_loaded) {
            fade.start();
        } else {
            _loaded = true;
            for (const c of changes)
                root[c.name] = c.to;
        }
    }
    property string _targetKey: ""

    Component.onCompleted: _update()

    property Connections connections: Connections {
        target: ThemeState
        function onSharedChanged() {
            root._update();
        }
    }
}
