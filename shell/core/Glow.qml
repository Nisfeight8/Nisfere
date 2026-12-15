import QtQuick
import QtQuick.Effects
import qs.core

// The light around a rectangle that some styles have (see Styles.qml). Goes
// inside what gives it, which must not clip. Drawn from a formula, so it
// costs much less than a blur.
RectangularShadow {
    property bool on: true

    anchors.fill: parent
    z: -1
    blur: Theme.glow * 1.6
    color: Theme.glowColor
    visible: Theme.glow > 0 && opacity > 0
    opacity: on ? 1 : 0

    Behavior on opacity {
        Anim {
            type: Anim.FastEffects
        }
    }
}
