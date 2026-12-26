import QtQuick
import QtQuick.Layouts
import qs.core
import "../../components"

// The containers outside any compose project, as one card like a project's.
Card {
    id: root

    property real uiScale: 1.0
    // The list page, for the highlighted row (see ContainerListPage).
    property var listPage: null
    property var containers: []
    readonly property int running: containers.filter(c => c.status === "running").length

    visible: containers.length > 0
    width: parent.width
    implicitHeight: body.implicitHeight
    clip: true

    Column {
        id: body
        width: parent.width
        bottomPadding: 6 * root.uiScale

        Item {
            width: parent.width
            height: 40 * root.uiScale

            RowLayout {
                anchors.fill: parent
                anchors.leftMargin: 12 * root.uiScale
                anchors.rightMargin: 12 * root.uiScale
                spacing: 8 * root.uiScale

                LucideIcon {
                    icon: "box"
                    size: 14 * root.uiScale
                    color: Theme.foregroundAlt
                }
                Text {
                    color: Theme.foreground
                    font.bold: true
                    font.family: Theme.fontName
                    font.pixelSize: Theme.fontBody * 1.05 * root.uiScale
                    text: "Standalone"
                }
                Tag {
                    uiScale: root.uiScale
                    tint: root.running > 0 ? Theme.color10 : Theme.foregroundAlt
                    text: root.running + "/" + root.containers.length + " running"
                }
                Item {
                    Layout.fillWidth: true
                }
            }
        }
        Rectangle {
            x: 12 * root.uiScale
            width: parent.width - 24 * root.uiScale
            height: 1
            color: Theme.borderColor
            opacity: 0.5
        }
        Column {
            x: 6 * root.uiScale
            width: parent.width - 12 * root.uiScale
            topPadding: 4 * root.uiScale
            spacing: 1

            // By id, so a poll updates the rows (see KeyedModel).
            KeyedModel {
                id: rows
                items: root.containers
            }
            Repeater {
                model: rows
                delegate: ContainerRow {
                    required property string key
                    uiScale: root.uiScale
                    listPage: root.listPage
                    cd: rows.byKey[key] ?? ({})
                }
            }
        }
    }
}
