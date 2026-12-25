import QtQuick
import QtQuick.Layouts
import qs.core

// A line about what went wrong or needs a look, in its tone (red by
// default): an icon, the message, buttons that act on it (as children),
// and ✕ when it can be dismissed. A detail (what a tool said in full)
// opens under it with ˅.
Rectangle {
    id: root

    property real uiScale: 1.0
    property color tone: Theme.color1
    property string icon: "triangle-alert"
    property string text: ""
    property string detail: ""
    property bool dismissible: true
    property bool expanded: false
    default property alias actions: actionsRow.data
    signal dismissed

    Layout.fillWidth: true
    onVisibleChanged: expanded = false
    implicitHeight: Math.max(30 * uiScale, column.implicitHeight + 12 * uiScale)
    radius: Theme.radiusMedium * uiScale
    color: Qt.rgba(tone.r, tone.g, tone.b, 0.12)
    border.width: Theme.widgetBorderWidth > 0 ? 1 : 0
    border.color: Qt.rgba(tone.r, tone.g, tone.b, 0.40)

    ColumnLayout {
        id: column
        anchors.left: parent.left
        anchors.right: parent.right
        anchors.verticalCenter: parent.verticalCenter
        anchors.leftMargin: 12 * root.uiScale
        anchors.rightMargin: 6 * root.uiScale
        spacing: 4 * root.uiScale

        RowLayout {
            Layout.fillWidth: true
            spacing: 6 * root.uiScale

            LucideIcon {
                icon: root.icon
                size: 13 * root.uiScale
                color: root.tone
            }
            Text {
                Layout.fillWidth: true
                color: root.tone
                font.family: Theme.fontName
                font.pixelSize: Theme.fontCaption * root.uiScale
                maximumLineCount: 3
                elide: Text.ElideRight
                wrapMode: Text.Wrap
                text: root.text
                verticalAlignment: Text.AlignVCenter
            }
            RowLayout {
                id: actionsRow
                spacing: 6 * root.uiScale
            }
            IconButton {
                visible: root.detail !== ""
                icon: root.expanded ? "chevron-up" : "chevron-down"
                size: 20 * root.uiScale
                iconColor: root.tone
                tooltipText: root.expanded ? "Hide details" : "Show details"
                onTapped: root.expanded = !root.expanded
            }
            IconButton {
                visible: root.dismissible
                icon: "x"
                size: 20 * root.uiScale
                iconColor: root.tone
                tooltipText: "Dismiss"
                onTapped: root.dismissed()
            }
        }
        Text {
            Layout.fillWidth: true
            Layout.bottomMargin: 4 * root.uiScale
            visible: root.expanded && root.detail !== ""
            text: root.detail
            color: Theme.foreground
            opacity: 0.8
            font.family: "monospace"
            font.pixelSize: Theme.fontCaption * root.uiScale
            wrapMode: Text.WrapAnywhere
            textFormat: Text.PlainText
        }
    }
}
