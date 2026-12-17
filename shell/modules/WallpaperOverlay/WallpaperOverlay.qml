import QtQuick
import Quickshell
import qs.core
import qs.services
import "widgets"
import "widgets/desktop"

// Generic container for anything shown directly over the wallpaper
// (no windows open, nothing else on screen) — visualizer+lyrics+clock.
// Gated only on "is the wallpaper actually showing" (see
// ScreenBorder.qml's Loader) — NOT on whether music is playing, since
// the clock should show regardless of that. The music section gates
// its own visibility on MediaService.isPlaying internally instead.
//
// Layout reasoning (v2 — fixes clock/visualizer sometimes overlapping):
// each element anchors to a DIFFERENT reference point instead of both
// competing for the screen's true center:
//   - Clock: anchored near the TOP (independent of center entirely)
//   - Visualizer: anchored at the screen's true center — this is now
//     its own anchor point, not shared with the clock, so however
//     tall the clock's text happens to render, it can never reach
//     down into the visualizer's space.
//   - Lyrics: hang below the Visualizer's own bottom edge, not
//     anchored to the screen at all — they just follow wherever the
//     visualizer actually ends up.
Item {
    id: root

    anchors.fill: parent

    // The widgets the user added (see DesktopWidgets), in this order, for
    // ScreenBorder's input mask: clicks reach them, and only them.
    readonly property var inputItems: [weatherSlot.item, systemSlot.item, mediaSlot.item, calendarSlot.item]

    // The clock is on every screen, as it always was. The other widgets
    // would only repeat themselves: they are on the first one.
    readonly property var _screen: QsWindow.window?.screen ?? null
    readonly property bool _mainScreen: _screen !== null && _screen === Quickshell.screens[0]
    readonly property bool editing: ShellState.desktopEditing && _mainScreen
    // Away from the bar and the frame.
    readonly property real _gap: 40
    readonly property real _top: Theme.edgeInset(Qt.TopEdge, _screen) + _gap
    readonly property real _bottom: Theme.edgeInset(Qt.BottomEdge, _screen) + _gap
    readonly property real _left: Theme.edgeInset(Qt.LeftEdge, _screen) + _gap
    readonly property real _right: Theme.edgeInset(Qt.RightEdge, _screen) + _gap
    // Where the widgets may go.
    readonly property rect _area: Qt.rect(_left, _top, Math.max(0, width - _left - _right), Math.max(0, height - _top - _bottom))

    // ── Music section (visualizer + lyrics) ───────────────────────
    Item {
        id: musicSection

        property int gap: 20
        property int visualizerHeight: 200

        anchors.fill: parent
        visible: MediaService.isPlaying
        opacity: MediaService.isPlaying ? 1 : 0
        Behavior on opacity {
            NumberAnimation {
                duration: 250
                easing.type: Easing.OutCubic
            }
        }

        // Only created while music is actually playing — same reason
        // AudioVisualizer.isActive gates cava itself: no point paying
        // for a component (or the process behind it) nobody can see.
        //
        // Anchored to the screen's TRUE CENTER — this is its own
        // anchor point now, not shared with the clock or anything
        // else, so it always lands dead-center regardless of how
        // tall the clock or lyrics happen to be.
        Loader {
            id: visualizerLoader
            anchors.centerIn: parent
            width: parent.width
            height: musicSection.visualizerHeight
            active: MediaService.isPlaying
            sourceComponent: Component {
                WallpaperVisualizer {}
            }
        }

        // Only created when LyricsService actually has a match for
        // the current track — no dead Text/Behavior/Connections tree
        // sitting around for songs with no lyrics found. Positioned
        // relative to the VISUALIZER's own bottom edge, not the
        // screen — it just follows the visualizer wherever it is.
        Loader {
            id: lyricsLoader
            anchors {
                top: visualizerLoader.bottom
                topMargin: musicSection.gap + 100
                left: parent.left
                right: parent.right
            }
            height: item ? item.implicitHeight : 0
            active: LyricsService.hasLyrics
            sourceComponent: Component {
                WallpaperLyrics {}
            }
        }
    }

    // ── Arranging: a dim screen, the widgets, and a bar on top ────
    Rectangle {
        anchors.fill: parent
        color: "black"
        opacity: root.editing ? 0.35 : 0
        visible: opacity > 0
        Behavior on opacity {
            Anim {
                type: Anim.FastEffects
            }
        }
    }

    // ── Desktop widgets, where the user put them ──────────────────
    Item {
        anchors.fill: parent

        DesktopSlot {
            key: "clock"
            area: root._area
            editing: root.editing
            active: DesktopWidgets.isOn("clock")
            sourceComponent: Component {
                ClockWidget {}
            }
        }
        DesktopSlot {
            id: weatherSlot
            key: "weather"
            area: root._area
            editing: root.editing
            active: root._mainScreen && DesktopWidgets.isOn("weather")
            sourceComponent: Component {
                WeatherDesktop {
                    large: DesktopWidgets.isLarge("weather")
                }
            }
        }
        DesktopSlot {
            id: systemSlot
            key: "system"
            area: root._area
            editing: root.editing
            active: root._mainScreen && DesktopWidgets.isOn("system")
            sourceComponent: Component {
                SystemDesktop {
                    large: DesktopWidgets.isLarge("system")
                }
            }
        }
        DesktopSlot {
            id: mediaSlot
            key: "media"
            area: root._area
            editing: root.editing
            // Nothing to show without a player.
            active: root._mainScreen && DesktopWidgets.isOn("media") && MediaService.hasPlayer
            sourceComponent: Component {
                MediaDesktop {
                    large: DesktopWidgets.isLarge("media")
                }
            }
        }
        DesktopSlot {
            id: calendarSlot
            key: "calendar"
            area: root._area
            editing: root.editing
            active: root._mainScreen && DesktopWidgets.isOn("calendar")
            sourceComponent: Component {
                CalendarDesktop {
                    large: DesktopWidgets.isLarge("calendar")
                }
            }
        }
    }

    Loader {
        anchors.top: parent.top
        anchors.topMargin: Theme.edgeInset(Qt.TopEdge, root._screen) + 16
        anchors.horizontalCenter: parent.horizontalCenter
        active: root.editing
        sourceComponent: Component {
            GlassCard {
                implicitWidth: toolbar.implicitWidth + 24
                implicitHeight: toolbar.implicitHeight + 20
                radius: Theme.radius

                // Esc leaves, as Done does.
                focus: true
                Component.onCompleted: forceActiveFocus()
                Keys.onEscapePressed: ShellState.desktopEditing = false

                Row {
                    id: toolbar
                    anchors.centerIn: parent
                    spacing: 12

                    LucideIcon {
                        anchors.verticalCenter: parent.verticalCenter
                        icon: "move"
                        size: 18
                        color: Theme.foreground
                    }
                    Text {
                        anchors.verticalCenter: parent.verticalCenter
                        text: "Drag the widgets to move them"
                        color: Theme.foreground
                        font.family: Theme.fontName
                        font.pixelSize: Theme.fontBody
                    }
                    Item {
                        width: 8
                        height: 1
                    }
                    ActionButton {
                        label: "Reset"
                        baseColor: Theme.foreground
                        onTapped: DesktopWidgets.resetPositions()
                    }
                    ActionButton {
                        label: "Done"
                        onTapped: ShellState.desktopEditing = false
                    }
                }
            }
        }
    }
}
