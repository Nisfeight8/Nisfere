pragma Singleton
import QtQuick
import Quickshell

// Where everything is on the screen. To add a layout, add it below: the bar
// and the panels read their place from here, and Theme.edgeInset() tells
// them how much of each side is taken.
//
// `edge` is the side something is attached to and comes out of. Panels that
// sit in a corner also have the `corner` they are pushed to, along that side.
Singleton {
    id: root

    readonly property var presets: ({
            classic: {
                label: "Classic",
                hint: "The bar on top",
                bar: Qt.TopEdge,
                dashboard: Qt.TopEdge,
                systemDrawer: Qt.LeftEdge,
                dock: Qt.BottomEdge,
                terminal: Qt.BottomEdge,
                controlCenter: {
                    edge: Qt.RightEdge,
                    corner: Qt.TopEdge
                },
                // The OSD and the notifications.
                popups: {
                    edge: Qt.RightEdge,
                    corner: Qt.BottomEdge
                }
            },
            bottom: {
                label: "Bottom",
                hint: "The bar at the bottom, the dock on top",
                bar: Qt.BottomEdge,
                dashboard: Qt.BottomEdge,
                systemDrawer: Qt.LeftEdge,
                dock: Qt.TopEdge,
                terminal: Qt.TopEdge,
                controlCenter: {
                    edge: Qt.RightEdge,
                    corner: Qt.BottomEdge
                },
                popups: {
                    edge: Qt.RightEdge,
                    corner: Qt.TopEdge
                }
            },
            left: {
                label: "Left",
                hint: "The bar on the left",
                bar: Qt.LeftEdge,
                dashboard: Qt.TopEdge,
                // Away from the bar: it opens by hover.
                systemDrawer: Qt.RightEdge,
                dock: Qt.BottomEdge,
                terminal: Qt.BottomEdge,
                controlCenter: {
                    edge: Qt.LeftEdge,
                    corner: Qt.BottomEdge
                },
                popups: {
                    edge: Qt.RightEdge,
                    corner: Qt.BottomEdge
                }
            },
            right: {
                label: "Right",
                hint: "The bar on the right",
                bar: Qt.RightEdge,
                dashboard: Qt.TopEdge,
                // Away from the bar: it opens by hover.
                systemDrawer: Qt.LeftEdge,
                dock: Qt.BottomEdge,
                terminal: Qt.BottomEdge,
                controlCenter: {
                    edge: Qt.RightEdge,
                    corner: Qt.BottomEdge
                },
                popups: {
                    edge: Qt.LeftEdge,
                    corner: Qt.BottomEdge
                }
            }
        })
    readonly property var names: Object.keys(presets)
    readonly property string fallback: "classic"

    readonly property string currentName: _setting.value
    readonly property var current: presets[currentName]

    function set(name) {
        if (presets[name])
            _setting.set(name);
    }

    readonly property PendingSetting _setting: PendingSetting {
        key: "screenLayout"
        scope: "shell"
        saved: root.presets[ThemeState.shell.screenLayout] ? ThemeState.shell.screenLayout : root.fallback
    }
}
