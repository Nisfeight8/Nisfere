import QtQuick
import QtQuick.Layouts
import qs.core

// The card at the top of a panel: what it is (an IconDisc and a title),
// a line about it, and on the right whatever goes in it (a search field,
// a button).
// Usage:
//   TitleCard {
//       icon: "activity"; title: "System Monitor"; subtitle: "up 2 hours"
//       TextButton { label: "Clean Up" }
//   }
Card {
    id: root

    property real uiScale: 1.0
    property string icon: ""
    property color tone: Theme.selected
    property string title: ""
    property string subtitle: ""
    default property alias actions: actionsRow.data

    implicitHeight: 48 * uiScale

    RowLayout {
        anchors.fill: parent
        anchors.leftMargin: 10 * root.uiScale
        anchors.rightMargin: 8 * root.uiScale
        spacing: 10 * root.uiScale

        IconDisc {
            uiScale: root.uiScale
            size: 30 * root.uiScale
            icon: root.icon
            tone: root.tone
        }
        Text {
            color: Theme.foreground
            font.bold: true
            font.family: Theme.fontName
            font.pixelSize: Theme.fontTitle * root.uiScale
            text: root.title
        }
        Text {
            Layout.fillWidth: true
            color: Theme.foregroundAlt
            elide: Text.ElideRight
            font.family: Theme.fontName
            font.pixelSize: Theme.fontCaption * root.uiScale
            text: root.subtitle
        }
        RowLayout {
            id: actionsRow
            spacing: 8 * root.uiScale
        }
    }
}
