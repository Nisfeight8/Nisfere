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

    readonly property bool _thick: Theme.style.thickSliders

    HoverHandler {
        cursorShape: Qt.PointingHandCursor
    }

    background: Rectangle {
        color: control._thick ? "transparent" : control.trackColor
        height: implicitHeight
        implicitHeight: (control._thick ? 20 : 8) * control.uiScale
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
            visible: !control._thick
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
        border.width: 2
        opacity: control._thick ? 0 : 1 // SliderTrack draws its own
        color: control.pressed || control.hovered ? Theme.foreground : control.progressColor
        implicitHeight: 16 * control.uiScale
        implicitWidth: control._thick ? track.handleWidth : 16 * control.uiScale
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
