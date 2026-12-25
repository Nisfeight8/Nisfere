import QtQuick
import QtQuick.Layouts
import qs.core

// A card of related settings: its title, what it is about, and the rows.
Card {
    id: root

    property real uiScale: 1.0
    property string title: ""
    property string icon: ""
    property string description: ""
    property real spacing: 14 * uiScale
    default property alias content: body.data

    Layout.fillWidth: true
    implicitHeight: column.implicitHeight + 32 * uiScale

    ColumnLayout {
        id: column
        anchors.left: parent.left
        anchors.right: parent.right
        anchors.top: parent.top
        anchors.margins: 16 * root.uiScale
        spacing: 12 * root.uiScale

        ColumnLayout {
            visible: root.title !== "" || root.description !== ""
            Layout.fillWidth: true
            spacing: 2 * root.uiScale

            RowLayout {
                visible: root.title !== ""
                Layout.fillWidth: true
                spacing: 8 * root.uiScale

                LucideIcon {
                    visible: root.icon !== ""
                    icon: root.icon
                    size: 16 * root.uiScale
                    color: Theme.foreground
                }
                Text {
                    Layout.fillWidth: true
                    text: root.title
                    color: Theme.foreground
                    elide: Text.ElideRight
                    font.family: Theme.fontName
                    font.pixelSize: Theme.fontBody * root.uiScale
                    font.bold: true
                }
            }
            Text {
                visible: root.description !== ""
                Layout.fillWidth: true
                text: root.description
                color: Theme.foreground
                opacity: 0.5
                wrapMode: Text.WordWrap
                font.family: Theme.fontName
                font.pixelSize: Theme.fontCaption * root.uiScale
            }
        }
        ColumnLayout {
            id: body
            // An intro card has no rows.
            visible: children.length > 0
            Layout.fillWidth: true
            spacing: root.spacing
        }
    }
}
