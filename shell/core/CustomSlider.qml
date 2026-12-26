import QtQuick
import QtQuick.Controls
import qs.core

Slider {
    id: control

    property color progressColor: Theme.selected
    property color trackColor: Theme.backgroundAlt
    property real uiScale: 1.0

    from: 0
    hoverEnabled: true
    to: 1

    // Drawn the way the style draws values (see ProgressLine), unless its
    // meter is the plain one, as ControlSlider is. Where the style has
    // thick sliders, only a position in something (progress), like the
    // music, is drawn so; a setting keeps the thick slider. `moving` makes
    // a wave flow; without it the wave is a straight line.
    property bool progress: false
    property bool moving: false

    readonly property bool _line: (Theme.style.meter ?? "ring") !== "ring" && (progress || !Theme.style.thickSliders)
    readonly property bool _thick: Theme.style.thickSliders && !_line

    HoverHandler {
        cursorShape: Qt.PointingHandCursor
    }

    background: Rectangle {
        color: control._thick || control._line ? "transparent" : control.trackColor
        height: implicitHeight
        implicitHeight: control._line ? line.implicitHeight : (control._thick ? 20 : 8) * control.uiScale
        implicitWidth: 150 * control.uiScale
        radius: Theme.roundEnds(height)
        width: control.availableWidth
        x: control.leftPadding
        y: control.topPadding + control.availableHeight / 2 - height / 2

        Rectangle {
            color: control.progressColor
            gradient: Theme.style.twoTone && Qt.colorEqual(control.progressColor, Theme.selected) ? accentFill : null

            AccentGradient {
                id: accentFill
            }
            height: parent.height
            radius: parent.radius
            width: control.visualPosition * parent.width
            visible: !control._thick && !control._line
        }
        ProgressLine {
            id: line
            anchors.fill: parent
            visible: control._line
            value: control.visualPosition
            color: control.progressColor
            trackColor: control.trackColor
            uiScale: control.uiScale
            moving: control.moving && !control.pressed
            flat: !control.moving
            bold: true
        }
        SliderTrack {
            id: track
            anchors.fill: parent
            visible: control._thick
            position: control.visualPosition
            uiScale: control.uiScale
            accent: control.progressColor
            pressed: control.pressed
        }
    }
    handle: Rectangle {
        border.color: Theme.background
        border.width: _upright ? 0 : 2
        opacity: control._thick ? 0 : 1 // SliderTrack draws its own
        color: control.pressed || control.hovered ? Theme.foreground : control.progressColor
        // With a wave: a thin upright handle, as in Material 3.
        readonly property bool _upright: control._line && Theme.style.meter === "wavy"
        implicitHeight: (_upright ? 20 : 16) * control.uiScale
        implicitWidth: control._thick ? track.handleWidth : _upright ? 4 * control.uiScale : 16 * control.uiScale
        radius: Theme.roundEnds(width)
        x: control.leftPadding + control.visualPosition * (control.availableWidth - width)
        y: control.topPadding + control.availableHeight / 2 - height / 2

        Behavior on color {
            AnimColor {
                type: Anim.FastEffects
            }
        }
    }
}
