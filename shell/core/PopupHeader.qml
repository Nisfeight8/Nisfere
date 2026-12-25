import QtQuick
import QtQuick.Layouts
import qs.core

// The top of a bar popup: its icon and title, with a line under them.
ColumnLayout {
    id: root

    property real uiScale: 1.0
    property string icon: ""
    property string title: ""

    Layout.fillWidth: true
    spacing: 10 * uiScale

    RowLayout {
        Layout.fillWidth: true
        spacing: 8 * root.uiScale

        LucideIcon {
            visible: root.icon !== ""
            size: 20 * root.uiScale
            color: Theme.selected
            icon: root.icon
        }
        Text {
            Layout.fillWidth: true
            color: Theme.foreground
            elide: Text.ElideRight
            font.bold: true
            font.family: Theme.fontName
            font.pixelSize: Theme.fontTitle * root.uiScale
            text: root.title
        }
    }
    InfoDivider {}
}
