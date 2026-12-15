import QtQuick
import QtQuick.Controls
import qs.core

Slider {
    id: control

    property bool isMuted: false
    property real uiScale: 1.0

    property color progressColor: Theme.selected
    property color trackColor: Theme.trackColor

    from: 0
    hoverEnabled: true
    implicitHeight: (_thick ? 40 : 32) * uiScale
    implicitWidth: 150 * uiScale
    to: 1

    readonly property bool _thick: Theme.style.thickSliders
    readonly property color _mutedColor: Theme.style.solidButtons ? Theme.tint(Theme.backgroundAlt, Theme.foreground, 0.35) : Theme.dividerColor

    HoverHandler {
        cursorShape: Qt.PointingHandCursor
    }

    background: Rectangle {
        color: control._thick ? "transparent" : control.trackColor
        height: (control._thick ? 40 : 24) * control.uiScale
        radius: Theme.roundEnds(height)
        width: control.availableWidth
        x: control.leftPadding
        y: control.topPadding + control.availableHeight / 2 - height / 2

        Rectangle {
            color: control.isMuted ? control._mutedColor : control.progressColor
            gradient: Theme.style.twoTone && !control.isMuted && Qt.colorEqual(control.progressColor, Theme.selected) ? accentFill : null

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
            thickness: 26 * control.uiScale
            accent: control.isMuted ? control._mutedColor : control.progressColor
            pressed: control.pressed
        }
    }
    handle: Rectangle {
        border.color: Theme.background
        border.width: 2
        color: control.pressed ? Theme.foreground : Theme.selected
        implicitHeight: 36 * control.uiScale
        implicitWidth: control._thick ? track.handleWidth : 16 * control.uiScale
        visible: !control._thick // SliderTrack draws its own
        opacity: (control.hovered || control.pressed) ? 1.0 : 0.0
        radius: Theme.roundEnds(width)
        scale: (control.hovered || control.pressed) ? 1.0 : 0.5
        x: control.leftPadding + control.visualPosition * (control.availableWidth - width)
        y: control.topPadding + control.availableHeight / 2 - height / 2

        Behavior on opacity {
            Anim {
                type: Anim.FastEffects
            }
        }
        Behavior on scale {
            Anim {
                type: Anim.FastEffects
            }
        }
    }
}
