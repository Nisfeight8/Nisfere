import QtQuick
import Quickshell
import qs.core

// What is behind one of the bar's clusters when the bar floats (see
// Theme.floatingBar). A sibling of the cluster, so it can follow its width.
Rectangle {
    id: root

    required property PanelWindow hostWindow
    required property Item cluster
    property real padding: 0

    visible: Theme.floatingBar && cluster.width > 0
    x: cluster.x - padding
    width: cluster.width + padding * 2
    height: Theme.islandHeight(hostWindow.screen)
    anchors.verticalCenter: parent.verticalCenter
    radius: Math.min(Theme.radius + (height - Theme.barWidgetHeight(hostWindow.screen)) / 2, height / 2)
    color: Theme.background
    border.width: Theme.widgetBorderWidth
    border.color: Theme.borderColor
}
