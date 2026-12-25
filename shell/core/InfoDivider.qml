import QtQuick
import QtQuick.Layouts
import qs.core

// A thin line between groups in a layout (cards, popups, panels), or
// between groups of buttons in a row with vertical.
// Usage: InfoDivider {}  or  InfoDivider { vertical: true; Layout.preferredHeight: 44 }
Rectangle {
    property bool vertical: false

    implicitWidth: vertical ? 1 : 0
    implicitHeight: vertical ? 0 : 1
    Layout.fillWidth: !vertical
    Layout.preferredWidth: vertical ? 1 : -1
    Layout.preferredHeight: vertical ? -1 : 1
    color: Theme.dividerColor
    opacity: 0.5
}
