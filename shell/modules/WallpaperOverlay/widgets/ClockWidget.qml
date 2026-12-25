import QtQuick
import Qt5Compat.GraphicalEffects
import qs.core
import qs.services

// Large centered wallpaper clock/date, meant to sit in WallpaperOverlay's
// reserved center slot.
//
// Sourced from the shared TimeService singleton (SystemClock at
// Minutes precision) rather than keeping its own Timer — this widget
// lives inside ScreenBorder's per-screen Variants, so a self-managed
// Timer here would spin up one independent clock PER MONITOR, exactly
// the wasted-duplication problem TimeService's own comment already
// describes. One shared SystemClock, every screen's ClockWidget just
// reads from it.
//
// Readability: the clock takes the theme's light or dark color, whichever
// stands out more on the wallpaper behind it (see WallpaperTone), with a
// soft halo in the other tone for busy pictures. It shows once that is
// known, so it never flashes the wrong color first.
Item {
    id: root

    readonly property alias lightBehind: tone.lightBehind
    readonly property color _ink: tone.ink

    // Shown once its color is known; after a second anyway, should the
    // wallpaper never be read.
    property bool _waitedEnough: false
    readonly property bool _ready: tone.measured || _waitedEnough
    // Colors change smoothly only once it is on screen: before, at once.
    property bool _settled: false

    property color timeColor: _ink
    property color dateColor: _ink
    property color dividerColor: Theme.selected
    property int timeFontSize: 96
    property int dateFontSize: 22
    property real dateOpacity: 0.75
    property int spacing: 10
    property int dividerWidth: 36

    // Qt.formatTime/formatDate respect the system locale automatically
    // (same as the bar's own clock), so this matches whatever format
    // the rest of the shell already shows without hardcoding anything
    // locale-specific here.
    readonly property string timeText: Qt.formatTime(TimeService.date, "HH:mm")
    readonly property string dateText: Qt.formatDate(TimeService.date, "dddd, d MMMM")

    implicitWidth: column.implicitWidth
    implicitHeight: column.implicitHeight

    Column {
        id: column
        anchors.centerIn: parent
        spacing: root.spacing
        opacity: root._ready ? 1 : 0
        Behavior on opacity {
            Anim {
                type: Anim.FastEffects
            }
        }

        // Single shadow layer for the whole group — cheaper than
        // shadowing each Text separately, and keeps the two lines
        // reading as one cohesive unit rather than two independently
        // "floating" pieces.
        layer.enabled: true
        layer.effect: DropShadow {
            horizontalOffset: 0
            verticalOffset: root.lightBehind ? 0 : 3
            radius: 18 // style-check: ok the shadow's blur, not a corner
            samples: 37
            spread: tone.haloSpread
            color: tone.haloColor
        }

        Text {
            anchors.horizontalCenter: parent.horizontalCenter
            text: root.timeText
            color: root.timeColor
            font.family: Theme.fontName
            font.pixelSize: root.timeFontSize
            font.bold: true
            font.letterSpacing: 2

            Behavior on color {
                enabled: root._settled
                AnimColor {}
            }
        }

        Rectangle {
            anchors.horizontalCenter: parent.horizontalCenter
            width: root.dividerWidth
            height: 3
            radius: height / 2
            color: root.dividerColor
        }

        Text {
            anchors.horizontalCenter: parent.horizontalCenter
            text: root.dateText
            color: root.dateColor
            opacity: root.dateOpacity
            font.family: Theme.fontName
            font.pixelSize: root.dateFontSize

            Behavior on color {
                enabled: root._settled
                AnimColor {}
            }
        }
    }

    // ── What is behind the clock ─────────────────────────────────────
    WallpaperTone {
        id: tone
    }

    Timer {
        running: true
        interval: 1000
        onTriggered: root._waitedEnough = true
    }
    Timer {
        running: root._ready
        interval: 400
        onTriggered: root._settled = true
    }

    onXChanged: _measureLater()
    onYChanged: _measureLater()
    onWidthChanged: _measureLater()

    // Also called by DesktopSlot when the clock is moved.
    function _measureLater() {
        tone.measureLater();
    }
}
