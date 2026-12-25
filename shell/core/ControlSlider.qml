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
        height: track.line ? implicitHeight : (control._thick ? 40 : 24) * control.uiScale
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
    // On the style's line, a dot that always shows where the value is,
    // as on the music's (CustomSlider); on the plain bar, a tall one that
    // comes under the pointer.
    handle: Rectangle {
        readonly property bool _dot: track.line
        // With a wave: a thin upright handle, as in Material 3.
        readonly property bool _upright: _dot && Theme.style.meter === "wavy"
        readonly property bool _shown: _dot || control.hovered || control.pressed

        border.color: Theme.background
        border.width: _upright ? 0 : 2
        color: control.pressed || (_dot && control.hovered) ? Theme.foreground : control.isMuted && _dot ? track.mutedColor : control.progressColor
        implicitHeight: (_dot ? (_upright ? 20 : 16) : 36) * control.uiScale
        implicitWidth: control._thick ? track.handleWidth : _upright ? 4 * control.uiScale : 16 * control.uiScale
        visible: !control._thick // SliderTrack draws its own
        opacity: _shown ? 1.0 : 0.0
        radius: Theme.roundEnds(width)
        scale: _shown ? 1.0 : 0.5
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
        Behavior on color {
            AnimColor {
                type: Anim.FastEffects
            }
        }
    }
}
