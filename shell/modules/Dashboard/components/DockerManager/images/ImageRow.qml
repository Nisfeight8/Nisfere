import QtQuick
import QtQuick.Layouts
import qs.core
import qs.services
import "../components"

Rectangle {
    id: root

    property real uiScale: 1.0
    required property var img // {id, ref, name, tag, size, inUse, dangling}

    // True while THIS row's own delete is in flight. Cleared via the
    // explicit actionResult signal (see DockerService.qml), matched
    // specifically to an "image delete" whose target is THIS image's
    // id — so a delete on a DIFFERENT row, or the bulk "Clean Up"
    // prune action, can never affect this row's spinner.
    property bool deleting: false

    Connections {
        target: DockerService
        function onActionResult(actionType, action, target, success) {
            if (actionType === "image" && action === "delete" && target === root.img.ref) {
                root.deleting = false;
            }
        }
        function onActionStarted(actionType, action, target) {
            if (actionType === "image" && action === "delete" && target === root.img.ref)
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
            icon: "layers"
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
                text: root.img.name + ":" + root.img.tag
            }
            Row {
                spacing: 6 * root.uiScale

                Text {
                    anchors.verticalCenter: parent.verticalCenter
                    color: Theme.foregroundAlt
                    font.family: Theme.fontName
                    font.pixelSize: Theme.fontCaption * root.uiScale
                    text: root.img.size + "  ·  " + root.img.id
                }
                // Made into a container (running or not): deleting it is
                // refused while that container is there.
                TagPill {
                    uiScale: root.uiScale
                    visible: root.img.inUse === true
                    anchors.verticalCenter: parent.verticalCenter
                    tint: Theme.color10
                    text: "in use"
                }
                // No tag left, usually an old build: what Clean Up removes
                // when no container uses it.
                TagPill {
                    uiScale: root.uiScale
                    visible: root.img.dangling === true
                    anchors.verticalCenter: parent.verticalCenter
                    tint: Theme.color3
                    text: "dangling"
                }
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
            // Removes this tag only; the image goes when its last tag does.
            // Docker refuses an image a container still uses.
            onTapped: DockerService.askConfirm("Delete image?", root.img.tag === "<none>" ? "The untagged image " + root.img.id + " is removed." : root.img.ref + " is removed. Other tags of the same image stay.", "Delete", "image", "delete", root.img.ref)
        }
    }
}
