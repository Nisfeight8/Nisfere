import QtQuick
import QtQuick.Layouts
import Quickshell
import qs.core
import "widgets"
import "widgets/Workspaces"
import "widgets/InternalTrayWidget"

Item {
    id: root
    required property PanelWindow hostWindow
    
    readonly property bool _vertical: Theme.barVertical
    readonly property real _thickness: Theme.scaledBarHeight(hostWindow.screen)

    width: _vertical ? _thickness : parent.width
    height: _vertical ? parent.height : _thickness
    x: Theme.barEdge === Qt.RightEdge ? parent.width - width : 0
    y: Theme.barEdge === Qt.BottomEdge ? parent.height - height : 0

    Rectangle {
        anchors.fill: parent
        visible: !Theme.floatingBar
        color: Theme.background
    }

    // As much around the widgets as there is on their other two sides.
    readonly property real _islandPadding: (Theme.islandHeight(hostWindow.screen) - Theme.barWidgetHeight(hostWindow.screen)) / 2
    readonly property real _sideMargin: Theme.floatingBar ? Theme.edgeGap + _islandPadding : 20
    readonly property real _spacing: Theme.floatingBar ? 6 : _vertical ? 8 : 15

    Item {
        id: contentArea
        anchors.fill: parent

        // Gap kept clear between each cluster and the clock — clusters
        // are never allowed to render closer to the clock than this.
        readonly property real clusterClockGap: Theme.floatingBar ? Theme.edgeGap + root._islandPadding : 10

        BarIsland {
            cluster: startCluster
            hostWindow: root.hostWindow
            padding: root._islandPadding
        }
        BarIsland {
            cluster: clockWidget
            hostWindow: root.hostWindow
            // No padding: the clock has its own.
        }
        BarIsland {
            cluster: endCluster
            hostWindow: root.hostWindow
            padding: root._islandPadding
        }

        // True visual center, always — independent of either cluster's
        // width, so this can never drift off-center the way two
        // unequal fillWidth spacers would (their split only balances
        // LEFTOVER space, not the clock's actual screen position).
        // A vertical bar is short: there it moves up when the cluster
        // below needs the room.
        Clock {
            id: clockWidget
            hostWindow: root.hostWindow
            x: Math.round((parent.width - width) / 2)
            y: {
                const center = Math.round((parent.height - height) / 2);
                return root._vertical ? Math.min(center, endCluster.y - contentArea.clusterClockGap - height) : center;
            }
        }

        // ── Start cluster: on the left, or on top ─────────────────
        GridLayout {
            id: startCluster
            columns: root._vertical ? 1 : -1
            rowSpacing: root._spacing
            columnSpacing: root._spacing
            x: root._vertical ? Math.round((parent.width - width) / 2) : root._sideMargin
            y: root._vertical ? root._sideMargin : Math.round((parent.height - height) / 2)
            clip: true

            // Capped so it can never render past the clock. A layout,
            // even with an explicit width smaller than its children's
            // summed preferred width, will shrink any Layout.fillWidth
            // child down toward its Layout.minimumWidth to fit — that's
            // what lets ActiveWindow (below) absorb the squeeze via
            // elide instead of this cluster just overflowing past the
            // clock. In a vertical bar the workspaces leave out icons.
            readonly property real available: Math.max(0, (root._vertical ? clockWidget.y : clockWidget.x) - contentArea.clusterClockGap - root._sideMargin)
            width: root._vertical ? implicitWidth : Math.min(implicitWidth, available)
            height: root._vertical ? Math.min(implicitHeight, available) : implicitHeight

            LauncherButton {
                id: launcherButton
                hostWindow: root.hostWindow
            }
            Workspaces {
                id: workspacesWidget
                hostWindow: root.hostWindow
                maxLength: startCluster.available - launcherButton.implicitHeight - activeWindowWidget.implicitHeight - root._spacing * 2
            }
            ActiveWindow {
                id: activeWindowWidget
                hostWindow: root.hostWindow
                Layout.fillWidth: !root._vertical
                Layout.minimumWidth: 0
            }
        }

        // ── End cluster: on the right, or at the bottom ───────────
        GridLayout {
            id: endCluster
            columns: root._vertical ? 1 : -1
            rowSpacing: root._spacing
            columnSpacing: root._spacing
            x: root._vertical ? Math.round((parent.width - width) / 2) : parent.width - width - root._sideMargin
            y: root._vertical ? parent.height - height - root._sideMargin : Math.round((parent.height - height) / 2)
            clip: true

            // Mirror of startCluster's cap — never renders past the
            // clock's right edge. Uses the margin, not x/width: those
            // depend on this value and caused a binding loop.
            readonly property real availableWidth: Math.max(0, contentArea.width - (clockWidget.x + clockWidget.width) - contentArea.clusterClockGap - root._sideMargin)
            width: root._vertical ? implicitWidth : Math.min(implicitWidth, availableWidth)

            RecordingIndicator {
                id: recordingIndicator
                hostWindow: root.hostWindow
            }
            KeepAwakeIndicator {
                hostWindow: root.hostWindow
            }
            TrayWidget {
                id: sysTrayWidget
                hostWindow: root.hostWindow
            }
            BatteryWidget {
                id: batteryWidget
                hostWindow: root.hostWindow
            }
            AudioWidget {
                id: audioWidget
                hostWindow: root.hostWindow
            }
            KeyboardWidget {
                id: keyboardWidget
                hostWindow: root.hostWindow
            }
            InternalTrayWidget {
                id: internalSystemTrayWidget
                hostWindow: root.hostWindow
            }
            PowerButton {
                id: powerButton
                hostWindow: root.hostWindow
            }
        }
    }
}
