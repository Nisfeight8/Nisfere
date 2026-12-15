import QtQuick
import QtQuick.Effects
import qs.core

// The light around a rectangle that some styles have, or the soft shadow
// under one (see Styles.qml). Goes inside what gives it, which must not
// clip. Drawn from a formula, so it costs much less than a blur.
RectangularShadow {
    property bool on: true
    // Panels and cards, that have the soft shadow. Controls only light up.
    property bool surface: false

    readonly property bool _shadow: surface && Theme.glow === 0 && Theme.softShadow > 0

    anchors.fill: parent
    z: -1
    blur: _shadow ? Theme.softShadow : Theme.glow * 1.6
    offset.y: _shadow ? Math.round(Theme.softShadow * 0.3) : 0
    color: _shadow ? Theme.softShadowColor : Theme.glowColor
    visible: (_shadow || Theme.glow > 0) && opacity > 0
    opacity: on ? 1 : 0

    Behavior on opacity {
        Anim {
            type: Anim.FastEffects
        }
    }
}
