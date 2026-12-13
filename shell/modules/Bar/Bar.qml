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
    
    anchors {
        left: parent.left
        right: parent.right
        top: parent.top
    }
    height: Theme.scaledBarHeight(hostWindow.screen)

    Rectangle {
        anchors.fill: parent
        visible: !Theme.floatingBar
        color: Theme.background
    }

    // As much around the widgets as there is above and below them.
    readonly property real _islandPadding: (Theme.islandHeight(hostWindow.screen) - Theme.barWidgetHeight(hostWindow.screen)) / 2
    readonly property real _sideMargin: Theme.floatingBar ? Theme.edgeGap + _islandPadding : 20
    readonly property real _spacing: Theme.floatingBar ? 6 : 15

    Item {
        id: contentArea
        anchors.fill: parent

        // Gap kept clear between each cluster and the clock — clusters
        // are never allowed to render closer to the clock than this.
        readonly property real clusterClockGap: Theme.floatingBar ? Theme.edgeGap + root._islandPadding : 10

        BarIsland {
            cluster: leftCluster
            hostWindow: root.hostWindow
            padding: root._islandPadding
        }
        BarIsland {
            cluster: clockWidget
            hostWindow: root.hostWindow
            // No padding: the clock has its own.
        }
        BarIsland {
            cluster: rightCluster
            hostWindow: root.hostWindow
            padding: root._islandPadding
        }

        // True visual center, always — independent of either cluster's
        // width, so this can never drift off-center the way two
        // unequal fillWidth spacers would (their split only balances
        // LEFTOVER space, not the clock's actual screen position).
        Clock {
            id: clockWidget
            anchors.centerIn: parent
            hostWindow: root.hostWindow
        }

        // ── Left cluster ──────────────────────────────────────────
        RowLayout {
            id: leftCluster
            anchors {
                left: parent.left
                leftMargin: root._sideMargin
                verticalCenter: parent.verticalCenter
            }
            spacing: root._spacing
            clip: true

            // Capped so it can never render past the clock's left
            // edge. RowLayout, even with an explicit width smaller
            // than its children's summed preferred width, will shrink
            // any Layout.fillWidth child down toward its
            // Layout.minimumWidth to fit — that's what lets
            // ActiveWindow (below) absorb the squeeze via elide instead
            // of this cluster just overflowing past the clock.
            readonly property real availableWidth: Math.max(0, clockWidget.x - contentArea.clusterClockGap - x)
            width: Math.min(implicitWidth, availableWidth)

            LauncherButton {
                id: launcherButton
                hostWindow: root.hostWindow
            }
            Workspaces {
                id: workspacesWidget
                hostWindow: root.hostWindow
            }
            ActiveWindow {
                id: activeWindowWidget
                hostWindow: root.hostWindow
                Layout.fillWidth: true
                Layout.minimumWidth: 0
            }
        }

        // ── Right cluster ─────────────────────────────────────────
        RowLayout {
            id: rightCluster
            anchors {
                right: parent.right
                rightMargin: root._sideMargin
                verticalCenter: parent.verticalCenter
            }
            spacing: root._spacing
            clip: true

            // Mirror of leftCluster's cap — never renders past the
            // clock's right edge. Uses the margin, not x/width: those
            // depend on this value and caused a binding loop.
            readonly property real availableWidth: Math.max(0, contentArea.width - (clockWidget.x + clockWidget.width) - contentArea.clusterClockGap - anchors.rightMargin)
            width: Math.min(implicitWidth, availableWidth)

            RecordingIndicator {
                id: recordingIndicator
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
