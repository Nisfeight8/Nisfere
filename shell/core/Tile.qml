import QtQuick
import qs.core

// A raised tile: the style's own card, with its glow, shadow, tint or
// gradient where the style has them (TileBackground). For what stands on
// its own: the dashboard's and desktop's widgets, the control toggles.
// Inside a panel, Card is the flat surface instead.
Item {
    id: root

    default property alias content: container.data

    property alias radius: glass.bgRadius
    property alias tint: glass.tint
    property alias glowing: glass.glowing
    property alias tintStrength: glass.tintStrength
    property alias strength: glass.strength

    TileBackground {
        id: glass
    }
    Item {
        id: container

        anchors.fill: parent
    }
}
