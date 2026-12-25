import QtQuick
import QtQuick.Layouts
import qs.core

// A thin line between groups in a layout (cards, popups, panels).
// Usage: InfoDivider {}
Rectangle {
    Layout.fillWidth: true
    Layout.preferredHeight: 1
    color: Theme.dividerColor
    opacity: 0.5
}
