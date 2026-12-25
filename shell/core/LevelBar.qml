import QtQuick
import qs.core

// A slider's bar without its handle, the way the style draws sliders: a
// thick Material track (SliderTrack) where it has thick sliders, the line
// its values are drawn with (its meter, see ProgressLine) where that is
// not the plain one, and a track with a fill otherwise, in the style's two
// colors where it has them.
// ControlSlider stands on it; alone it shows a level (the OSD).
// Usage: LevelBar { value: volume; muted: isMuted; animated: true }
Item {
    id: root

    property real value: 0 // 0 to 1
    property bool muted: false
    property real uiScale: 1.0
    property color progressColor: Theme.selected
    property color trackColor: Theme.trackColor
    property bool thick: Theme.style.thickSliders
    property bool pressed: false
    // How thick the Material track is.
    property real thickness: Math.round(height * 0.65)
    // Eases between values, for a level that jumps (a key press).
    property bool animated: false
    // The style's line, drawn as for something to grab (see ProgressLine).
    property bool bold: true

    // Drawn as the style's line, which is as high as it needs.
    readonly property bool line: !thick && (Theme.style.meter ?? "ring") !== "ring"
    implicitHeight: line ? styleLine.implicitHeight : 0

    readonly property real handleWidth: track.handleWidth
    readonly property color mutedColor: Theme.style.solidButtons ? Theme.tint(Theme.backgroundAlt, Theme.foreground, 0.35) : Theme.dividerColor
    readonly property real _v: Math.max(0, Math.min(1, value))

    property real _shown: _v
    Behavior on _shown {
        enabled: root.animated
        Anim {
            type: Anim.FastToggle
        }
    }

    Rectangle {
        anchors.fill: parent
        visible: !root.thick && !root.line
        color: root.trackColor
        radius: Theme.roundEnds(height)

        Rectangle {
            height: parent.height
            width: root._shown * parent.width
            radius: parent.radius
            color: root.muted ? root.mutedColor : root.progressColor
            gradient: Theme.style.twoTone && !root.muted && Qt.colorEqual(root.progressColor, Theme.selected) ? accentFill : null

            AccentGradient {
                id: accentFill
            }
            Behavior on color {
                AnimColor {
                    type: Anim.FastEffects
                }
            }
        }
    }
    ProgressLine {
        id: styleLine
        anchors.verticalCenter: parent.verticalCenter
        width: parent.width
        visible: root.line
        value: root._shown
        color: root.muted ? root.mutedColor : root.progressColor
        trackColor: root.trackColor
        uiScale: root.uiScale
        bold: root.bold
    }
    SliderTrack {
        id: track
        anchors.fill: parent
        visible: root.thick
        position: root._shown
        uiScale: root.uiScale
        thickness: root.thickness
        accent: root.muted ? root.mutedColor : root.progressColor
        pressed: root.pressed
    }
}
