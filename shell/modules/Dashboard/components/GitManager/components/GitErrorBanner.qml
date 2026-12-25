import QtQuick
import QtQuick.Layouts
import qs.core
import qs.services

// What went wrong with the last action, in a line; what git said in full
// opens under it. Dismissed with ✕, or by the next action.
Rectangle {
    id: root

    property real uiScale: 1.0
    property string repo: ""
    readonly property var error: GitService.errorFor(repo)
    readonly property string detail: error?.detail ?? ""
    property bool expanded: false

    Layout.fillWidth: true
    visible: error !== null
    onVisibleChanged: expanded = false
    implicitHeight: column.implicitHeight + 12 * uiScale
    radius: Theme.radiusMedium * uiScale
    color: Qt.rgba(Theme.color1.r, Theme.color1.g, Theme.color1.b, 0.12)
    border.width: Theme.widgetBorderWidth > 0 ? 1 : 0
    border.color: Qt.rgba(Theme.color1.r, Theme.color1.g, Theme.color1.b, 0.40)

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
                icon: "triangle-alert"
                size: 13 * root.uiScale
                color: Theme.color1
            }
            Text {
                Layout.fillWidth: true
                text: root.error ? root.error.action + ": " + root.error.message : ""
                color: Theme.color1
                font.family: Theme.fontName
                font.pixelSize: Theme.fontCaption * root.uiScale
                maximumLineCount: 3
                elide: Text.ElideRight
                wrapMode: Text.Wrap
            }
            IconButton {
                visible: root.detail !== ""
                icon: root.expanded ? "chevron-up" : "chevron-down"
                size: 20 * root.uiScale
                iconColor: Theme.color1
                tooltipText: root.expanded ? "Hide details" : "What git said"
                onTapped: root.expanded = !root.expanded
            }
            IconButton {
                icon: "x"
                size: 20 * root.uiScale
                iconColor: Theme.color1
                tooltipText: "Dismiss"
                onTapped: GitService.dismissError(root.repo)
            }
        }
        Text {
            Layout.fillWidth: true
            Layout.bottomMargin: 4 * root.uiScale
            visible: root.expanded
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
