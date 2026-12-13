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

    readonly property string current: _setting.value
    readonly property var preset: presets[current]

    function set(name) {
        if (presets[name])
            _setting.set(name);
    }
    function next() {
        set(names[(names.indexOf(current) + 1) % names.length]);
    }

    readonly property PendingSetting _setting: PendingSetting {
        key: "windowLayout"
        scope: "hyprland"
        saved: root.presets[ThemeState.hyprland.windowLayout] ? ThemeState.hyprland.windowLayout : root.fallback
    }
}
