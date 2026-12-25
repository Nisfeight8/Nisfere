import QtQuick
import QtQuick.Layouts
import qs.core
import qs.services
import "../components"

// One volume: its name, which containers use it (or that none does, so a
// clean up removes it) and where it lives; delete under the pointer.
Card {
    id: root

    property real uiScale: 1.0
    required property var vol // {name, driver, mountpoint, usedBy}
    readonly property var usedBy: vol.usedBy ?? []

    // True while this volume's delete is in flight.
    property bool deleting: false
    Connections {
        target: DockerService
        function onActionStarted(actionType, action, target) {
            if (actionType === "volume" && action === "delete" && target === root.vol.name)
                root.deleting = true;
        }
        function onActionResult(actionType, action, target, success) {
            if (actionType === "volume" && action === "delete" && target === root.vol.name)
                root.deleting = false;
        }
    }

    width: parent.width
    height: 54 * root.uiScale
    hoverable: true

    RowLayout {
        anchors.fill: parent
        anchors.leftMargin: 12 * root.uiScale
        anchors.rightMargin: 8 * root.uiScale
        spacing: 10 * root.uiScale

        IconDisc {
            uiScale: root.uiScale
            icon: "database"
            tone: root.usedBy.length > 0 ? Theme.color5 : Theme.foregroundAlt
        }

        Column {
            Layout.fillWidth: true
            spacing: 3 * root.uiScale

            Row {
                width: parent.width
                spacing: 8 * root.uiScale

                Text {
                    anchors.verticalCenter: parent.verticalCenter
                    width: Math.min(implicitWidth, parent.width - unused.width - 8 * root.uiScale)
                    color: Theme.foreground
                    elide: Text.ElideMiddle
                    font.bold: true
                    font.family: Theme.fontName
                    font.pixelSize: Theme.fontBody * root.uiScale
                    text: root.vol.name
                }
                Tag {
                    id: unused
                    anchors.verticalCenter: parent.verticalCenter
                    visible: root.usedBy.length === 0
                    width: visible ? implicitWidth : 0
                    uiScale: root.uiScale
                    tint: Theme.color3
                    text: "unused"
                }
            }
            Text {
                width: parent.width
                color: Theme.foregroundAlt
                elide: Text.ElideRight
                font.family: Theme.fontName
                font.pixelSize: Theme.fontCaption * 0.9 * root.uiScale
                text: (root.usedBy.length > 0 ? "Used by " + root.usedBy.join(", ") : "No container uses it") + "  ·  " + root.vol.driver
            }
        }

        RowAction {
            uiScale: root.uiScale
            icon: "trash-2"
            accent: Theme.color1
            visible: root.hovered || root.deleting
            spinning: root.deleting
            enabled: !root.deleting
            tooltipText: "Delete"
            onTapped: DockerService.askConfirm("Delete volume?", root.vol.name + " and all the data in it are removed." + (root.usedBy.length > 0 ? " Docker refuses while " + root.usedBy.join(", ") + " uses it." : ""), "Delete", "volume", "delete", root.vol.name)
        }
    }
}
