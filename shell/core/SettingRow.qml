import QtQuick
import QtQuick.Layouts
import qs.core

// One setting: its name and what it does on the left, the control (a
// switch, buttons, a field) on the right.
RowLayout {
    id: root

    property real uiScale: 1.0
    property string title: ""
    property string description: ""
    default property alias control: controls.data

    Layout.fillWidth: true
    spacing: 12 * uiScale

    ColumnLayout {
        Layout.fillWidth: true
        spacing: 2 * root.uiScale

        Text {
            Layout.fillWidth: true
            text: root.title
            color: Theme.foreground
            elide: Text.ElideRight
            font.family: Theme.fontName
            font.pixelSize: Theme.fontBody * root.uiScale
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
    RowLayout {
        id: controls
        Layout.alignment: Qt.AlignVCenter
        spacing: 8 * root.uiScale
    }
}
