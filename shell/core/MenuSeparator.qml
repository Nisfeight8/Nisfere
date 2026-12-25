import QtQuick
import QtQuick.Layouts
import qs.core

// A line between groups of MenuEntry rows.
Item {
    id: root

    property real uiScale: 1.0

    implicitHeight: 9 * uiScale
    Layout.fillWidth: true

    Rectangle {
        anchors.verticalCenter: parent.verticalCenter
        anchors.left: parent.left
        anchors.right: parent.right
        anchors.leftMargin: 6 * root.uiScale
        anchors.rightMargin: 6 * root.uiScale
        height: 1
        color: Theme.dividerColor
        opacity: 0.5
    }
}
