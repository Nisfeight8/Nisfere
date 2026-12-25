import QtQuick
import QtQuick.Layouts
import qs.core
import qs.services

Rectangle {
    id: root

    property real uiScale: 1.0
    required property var vol // {name, driver, mountpoint}

    // True while THIS row's own delete is in flight. Cleared via the
    // explicit actionResult signal (see DockerService.qml), matched
    // specifically to a "volume delete" whose target is THIS volume's
    // name — so a delete on a DIFFERENT row, or the bulk "Clean Up"
    // prune action, can never affect this row's spinner.
    property bool deleting: false

    Connections {
        target: DockerService
        function onActionResult(actionType, action, target, success) {
            if (actionType === "volume" && action === "delete" && target === root.vol.name) {
                root.deleting = false;
            }
        }
        function onActionStarted(actionType, action, target) {
            if (actionType === "volume" && action === "delete" && target === root.vol.name)
                root.deleting = true;
        }
    }

    border.color: Qt.rgba(Theme.borderColor.r, Theme.borderColor.g, Theme.borderColor.b, 0.40)
    border.width: Theme.widgetBorderWidth
    color: Theme.cardColor
    height: 42 * root.uiScale
    radius: Theme.radius
    width: parent.width

    RowLayout {
        anchors.fill: parent
        anchors.leftMargin: 10 * root.uiScale
        anchors.rightMargin: 10 * root.uiScale
        spacing: 8 * root.uiScale

        LucideIcon {
            icon: "database"
            size: 14 * root.uiScale
            color: Theme.color6
        }

        Column {
            Layout.fillWidth: true
            spacing: 1 * root.uiScale

            Text {
                width: parent.width
                color: Theme.foreground
                elide: Text.ElideRight
                font.bold: true
                font.family: Theme.fontName
                font.pixelSize: Theme.fontBody * root.uiScale
                text: root.vol.name
            }
            Text {
                width: parent.width
                color: Theme.foregroundAlt
                elide: Text.ElideMiddle
                font.family: Theme.fontName
                font.pixelSize: Theme.fontCaption * root.uiScale
                text: root.vol.driver + " · " + (root.vol.mountpoint || "—")
            }
        }

        IconButton {
            icon: "x"
            size: 22 * root.uiScale
            variant: IconButton.Tonal
            accent: Theme.color9
            tooltipText: "Delete"
            spinning: root.deleting
            enabled: !root.deleting
            onTapped: DockerService.askConfirm("Delete volume?", root.vol.name + " and all the data in it are removed. Docker refuses a volume a container still uses.", "Delete", "volume", "delete", root.vol.name)
        }
    }
}
