import QtQuick
import Quickshell
import qs.core

// What is behind one of the bar's clusters when the bar floats (see
// Theme.floatingBar). A sibling of the cluster, so it can follow its size.
Rectangle {
    id: root

    required property PanelWindow hostWindow
    required property Item cluster
    property real padding: 0

    visible: Theme.floatingBar && cluster.width > 0
    readonly property bool _vertical: Theme.barVertical
    readonly property real _thickness: Theme.islandHeight(hostWindow.screen)
    width: _vertical ? _thickness : cluster.width + padding * 2
    height: _vertical ? cluster.height + padding * 2 : _thickness
    x: _vertical ? Math.round((parent.width - width) / 2) : cluster.x - padding
    y: _vertical ? cluster.y - padding : Math.round((parent.height - height) / 2)
    // Square stays square: no corner to follow around.
    radius: Theme.radius === 0 ? 0 : Math.min(Theme.radius + (_thickness - Theme.barWidgetHeight(hostWindow.screen)) / 2, _thickness / 2)
    color: Theme.background
    border.width: Theme.widgetBorderWidth
    border.color: Theme.borderColor

    Glow {
        radius: root.radius
        surface: true
    }
    HardShadow {
        radius: root.radius
    }
}
