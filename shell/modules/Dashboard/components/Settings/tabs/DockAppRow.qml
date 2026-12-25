import QtQuick
import QtQuick.Layouts
import qs.core

// One app in a list: its icon and name, then its buttons.
RowLayout {
    id: row

    property real uiScale: 1.0
    property string name: ""
    property string iconPath: ""
    property string note: ""
    default property alias buttons: buttonRow.data

    Layout.fillWidth: true
    spacing: 12 * uiScale

    Item {
        Layout.preferredWidth: 28 * row.uiScale
        Layout.preferredHeight: 28 * row.uiScale
        Image {
            anchors.fill: parent
            visible: row.iconPath !== ""
            source: row.iconPath
            sourceSize.width: 56
            sourceSize.height: 56
            fillMode: Image.PreserveAspectFit
            asynchronous: true
        }
        LucideIcon {
            anchors.centerIn: parent
            visible: row.iconPath === ""
            icon: "app-window"
            size: 20 * row.uiScale
            color: Theme.foreground
            opacity: 0.5
        }
    }
    ColumnLayout {
        Layout.fillWidth: true
        spacing: 0
        Text {
            Layout.fillWidth: true
            elide: Text.ElideRight
            text: row.name
            color: Theme.foreground
            font.family: Theme.fontName
            font.pixelSize: Theme.fontBody * row.uiScale
        }
        Text {
            visible: row.note !== ""
            text: row.note
            color: Theme.color1
            font.family: Theme.fontName
            font.pixelSize: Theme.fontCaption * row.uiScale
        }
    }
    Row {
        id: buttonRow
        spacing: 2 * row.uiScale
    }
}
