import QtQuick
import QtQuick.Layouts
import qs.core
import qs.services

// Docker's trouble, on every tab: that Docker can't be reached
// (errorMessage, from the poll) or the last action that failed, with its
// reason. An action's error can be dismissed and goes by itself after a
// while (see DockerService.lastActionError).
Rectangle {
    id: root

    property real uiScale: 1.0
    readonly property bool _actionError: DockerService.errorMessage === ""

    Layout.fillWidth: true
    border.color: Qt.rgba(Theme.color1.r, Theme.color1.g, Theme.color1.b, 0.40)
    border.width: Theme.widgetBorderWidth > 0 ? 1 : 0
    color: Qt.rgba(Theme.color1.r, Theme.color1.g, Theme.color1.b, 0.12)
    implicitHeight: Math.max(30 * root.uiScale, message.implicitHeight + 12 * root.uiScale)
    radius: Theme.radiusMedium * root.uiScale
    visible: DockerService.errorMessage !== "" || DockerService.lastActionError !== ""

    RowLayout {
        anchors.fill: parent
        anchors.leftMargin: 12 * root.uiScale
        anchors.rightMargin: 6 * root.uiScale
        spacing: 6 * root.uiScale

        LucideIcon {
            icon: "triangle-alert"
            size: 13 * root.uiScale
            color: Theme.color1
        }
        Text {
            id: message
            Layout.fillWidth: true
            color: Theme.color1
            font.family: Theme.fontName
            font.pixelSize: Theme.fontCaption * root.uiScale
            maximumLineCount: 3
            elide: Text.ElideRight
            wrapMode: Text.Wrap
            text: root._actionError ? (DockerService.lastActionErrorAction !== "" ? DockerService.lastActionErrorAction + ": " : "") + DockerService.lastActionError : DockerService.errorMessage
            verticalAlignment: Text.AlignVCenter
        }
        IconButton {
            visible: root._actionError
            icon: "x"
            size: 20 * root.uiScale
            iconColor: Theme.color1
            tooltipText: "Dismiss"
            onTapped: DockerService.clearActionError()
        }
    }
}
