import QtQuick
import qs.core

// Background of every tile: the palette's backgroundAlt, as solid as the
// style makes cards, never a color mixed in code. What makes it raised is
// on top of it: the style's glow or shadow, and in Glass a sheen from the
// top (see Styles.qml).
Item {
    id: root
    property real bgRadius: Theme.radius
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
        color: Theme.backgroundAlt
        opacity: root.strength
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
