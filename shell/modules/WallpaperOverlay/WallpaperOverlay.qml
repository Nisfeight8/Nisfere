import QtQuick
import Quickshell
import qs.core
import qs.services
import "widgets"
import "widgets/desktop"

// Everything shown directly over the wallpaper: the clock, the music
// effects and the widgets the user added. Each sits where the user put it
// (see DesktopSlot and DesktopWidgets.position), inside the room the bar
// and the frame leave, so none of them ends up under the bar.
Item {
    id: root

    anchors.fill: parent

    // The widgets the user added (see DesktopWidgets), in this order, for
    // ScreenBorder's input mask: clicks reach them, and only them.
    readonly property var inputItems: [weatherSlot, systemSlot, mediaSlot, calendarSlot].map(slot => slot.covered ? null : slot.item)
    // Where see-through panels are open, in this item: the widgets under
    // them step aside (see ScreenBorder).
    property var covers: []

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
    // The music effects and the lyrics go edge to edge, as they always
    // did: they only keep clear of the bar, on whichever edge it is.
    readonly property real _barSize: Theme.scaledBarHeight(_screen)
    readonly property real _barLeft: Theme.barEdge === Qt.LeftEdge ? _barSize : 0
    readonly property real _barRight: Theme.barEdge === Qt.RightEdge ? _barSize : 0
    readonly property real _barTop: Theme.barEdge === Qt.TopEdge ? _barSize : 0
    readonly property real _barBottom: Theme.barEdge === Qt.BottomEdge ? _barSize : 0
    readonly property rect _musicArea: Qt.rect(_barLeft, _barTop, Math.max(0, width - _barLeft - _barRight), Math.max(0, height - _barTop - _barBottom))
    // Where the music effects are, from the top (0) to the bottom (1) of
    // their room, live while they are dragged: they grow from the edge
    // they are nearest to.
    readonly property real _musicSpot: (musicSlot.y - _musicArea.y) / Math.max(1, _musicArea.height - musicSlot.height)
    readonly property string _musicDirection: _musicSpot < 1 / 3 ? "down" : _musicSpot > 2 / 3 ? "up" : "center"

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

        // As wide as the room, so it only moves up and down. It is not
        // clickable, so it is not one of the inputItems.
        DesktopSlot {
            id: musicSlot
            key: "music"
            area: root._musicArea
            editing: root.editing
            covers: root.covers
            active: DesktopWidgets.isOn("music")
            sourceComponent: Component {
                WallpaperMusic {
                    width: root._musicArea.width
                    editing: root.editing
                    direction: root._musicDirection
                }
            }
        }
        DesktopSlot {
            key: "lyrics"
            area: root._musicArea
            editing: root.editing
            covers: root.covers
            active: DesktopWidgets.isOn("lyrics") && (root.editing || MediaService.isPlaying && LyricsService.hasLyrics)
            sourceComponent: Component {
                WallpaperLyrics {
                    width: Math.min(1100, root._musicArea.width)
                    sample: root.editing && !(MediaService.isPlaying && LyricsService.hasLyrics)
                }
            }
        }
        DesktopSlot {
            key: "clock"
            area: root._area
            editing: root.editing
            covers: root.covers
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
            covers: root.covers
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
            covers: root.covers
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
            covers: root.covers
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
            covers: root.covers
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
                strength: DesktopWidgets.cardStrength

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
                    TextButton {
                        compact: false
                        label: "Reset"
                        onTapped: DesktopWidgets.resetPositions()
                    }
                    TextButton {
                        compact: false
                        variant: TextButton.Solid
                        label: "Done"
                        onTapped: ShellState.desktopEditing = false
                    }
                }
            }
        }
    }
}
