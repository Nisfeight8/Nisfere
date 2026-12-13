pragma Singleton
import QtQuick
import Quickshell

// How Hyprland arranges the windows. The choice is saved with the other
// Hyprland settings; its config reads it in general.lua, and in
// keybinds.lua for the keys that depend on it.
Singleton {
    id: root

    // `tiles` is the drawing (see LayoutPreview): x, y, width and height of
    // each window as parts of the screen. The last one is the active one.
    readonly property var presets: ({
            dwindle: {
                label: "Dwindle",
                hint: "Every new window splits the active one",
                icon: "layout-template",
                tiles: [[0.5, 0, 0.5, 0.5], [0.5, 0.5, 0.25, 0.5], [0.75, 0.5, 0.25, 0.5], [0, 0, 0.5, 1]]
            },
            master: {
                label: "Master",
                hint: "A big window, the others in a column",
                icon: "layout-panel-left",
                tiles: [[0.62, 0, 0.38, 0.334], [0.62, 0.334, 0.38, 0.333], [0.62, 0.667, 0.38, 0.333], [0, 0, 0.62, 1]]
            },
            scrolling: {
                label: "Scrolling",
                hint: "A strip of columns wider than the screen",
                icon: "gallery-horizontal",
                tiles: [[-0.36, 0, 0.56, 1], [0.8, 0, 0.56, 1], [0.2, 0, 0.6, 1]]
            },
            monocle: {
                label: "Monocle",
                hint: "One window at a time, as big as it gets",
                icon: "square-square",
                tiles: [[0.12, 0, 0.76, 0.8], [0.06, 0.09, 0.88, 0.8], [0, 0.18, 1, 0.82]]
            }
        })
    readonly property var names: Object.keys(presets)
    readonly property string fallback: "dwindle"

    // The one in use, or the one on its way: it takes the daemon a moment,
    // and several clicks in a row should each count.
    readonly property string current: _wanted !== "" ? _wanted : _saved
    readonly property var preset: presets[current]

    readonly property string _saved: presets[ThemeState.hyprland.windowLayout] ? ThemeState.hyprland.windowLayout : fallback
    property string _wanted: ""
    on_SavedChanged: {
        if (_saved === _wanted)
            _wanted = "";
    }
    Timer {
        id: wantedTimeout
        interval: 5000
        onTriggered: root._wanted = ""
    }

    function set(name) {
        if (!presets[name] || name === current)
            return;
        _wanted = name;
        wantedTimeout.restart();
        ThemeActions.setSetting("windowLayout", name, "hyprland");
    }
    function next() {
        set(names[(names.indexOf(current) + 1) % names.length]);
    }
}
