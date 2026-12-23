import QtQuick
import qs.core

Item {
    id: root

    default property alias content: container.data

    property alias radius: glass.bgRadius
    property alias tint: glass.tint
    property alias glowing: glass.glowing
    property alias tintStrength: glass.tintStrength
    property alias strength: glass.strength

    GlassBackground {
        id: glass
    }
    Item {
        id: container

        anchors.fill: parent
    }
}
