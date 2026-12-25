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

    HoverHandler {
        cursorShape: Qt.PointingHandCursor
    }

    background: LevelBar {
        id: track
        height: (control._thick ? 40 : 24) * control.uiScale
        width: control.availableWidth
        x: control.leftPadding
        y: control.topPadding + control.availableHeight / 2 - height / 2
        value: control.visualPosition
        muted: control.isMuted
        uiScale: control.uiScale
        progressColor: control.progressColor
        trackColor: control.trackColor
        thick: control._thick
        pressed: control.pressed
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
