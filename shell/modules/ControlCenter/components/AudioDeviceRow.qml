import QtQuick
import QtQuick.Layouts
import qs.core
import qs.services

// A sound device to pick on the Sound page, a card of its own like a Wi-Fi
// network: the current one is in the accent with a check and can't be
// picked again; the rest light up under the pointer (Card's hoverable).
Card {
    id: root

    required property var node
    property real uiScale: 1.0
    property bool current: false
    property string icon: "speaker"
    signal picked

    implicitHeight: 44 * uiScale
    active: current
    hoverable: !current
    cursorShape: Qt.PointingHandCursor
    scale: tap.pressed ? 0.98 : 1

    Behavior on scale {
        Anim {
            type: Anim.Press
        }
    }

    RowLayout {
        anchors {
            fill: parent
            leftMargin: 14 * root.uiScale
            rightMargin: 14 * root.uiScale
        }
        spacing: 10 * root.uiScale

        LucideIcon {
            size: 16 * root.uiScale
            icon: root.icon
            color: root.current ? Theme.selected : Theme.foreground
            opacity: root.current ? 1.0 : 0.75
        }
        Text {
            Layout.fillWidth: true
            text: AudioService.deviceName(root.node)
            elide: Text.ElideRight
            color: Theme.foreground
            font.family: Theme.fontName
            font.pixelSize: Theme.fontBody * root.uiScale
            font.bold: root.current
        }
        LucideIcon {
            visible: root.current
            size: 16 * root.uiScale
            icon: "check"
            color: Theme.selected
        }
    }

    TapHandler {
        id: tap
        enabled: !root.current
        onTapped: root.picked()
    }
}
