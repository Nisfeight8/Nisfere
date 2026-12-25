import QtQuick
import qs.core

// Background of every card. The look depends on the style: see-through
// with a gradient, or one solid color (see Styles.qml).
Item {
    id: root
    property real bgRadius: Theme.radius
    property color tint: Theme.selected
    property real tintStrength: Theme.style.cardTint
    property real strength: Theme.style.cardOpacity
    property int lineWidth: Theme.widgetBorderWidth
    // Gives light, in the styles that have it.
    property bool glowing: false
    anchors.fill: parent

    readonly property bool _gradient: Theme.style.cardGradient

    Glow {
        radius: root.bgRadius
        surface: true
        // Cards have the shadow, but only active ones light up.
        on: root.strength === 1 && (root.glowing || Theme.glow === 0)
    }
    HardShadow {
        visible: Theme.hardShadow > 0 && root.strength === 1
        radius: root.bgRadius
    }

    Rectangle {
        anchors.fill: parent
        radius: root.bgRadius
        color: root._gradient ? Theme.backgroundAlt : Theme.tint(Theme.style.raisedCards ? Theme.raisedColor : Theme.backgroundAlt, root.tint, root.tintStrength)
        opacity: root.strength
        // From the tint to the second color, top to bottom.
        gradient: Theme.style.twoTone ? twoTone : null

        Gradient {
            id: twoTone
            GradientStop {
                position: 0
                color: Theme.tint(Theme.backgroundAlt, root.tint, root.tintStrength)
            }
            GradientStop {
                position: 1
                color: Theme.tint(Theme.backgroundAlt, Theme.accent2, root.tintStrength)
            }
        }
    }

    Rectangle {
        anchors.fill: parent
        visible: root._gradient
        radius: root.bgRadius
        gradient: Gradient {
            GradientStop {
                position: 0.0
                color: Qt.rgba(Theme.backgroundAlt.r, Theme.backgroundAlt.g, Theme.backgroundAlt.b, 0.2)
            }
            GradientStop {
                position: 0.55
                color: "transparent"
            }
            GradientStop {
                position: 1.0
                color: Qt.rgba(root.tint.r, root.tint.g, root.tint.b, root.tintStrength)
            }
        }
    }

    // Outline
    Rectangle {
        anchors.fill: parent
        visible: root.lineWidth > 0
        radius: root.bgRadius
        color: "transparent"
        border.color: Theme.borderColor
        border.width: root.lineWidth
    }
}
