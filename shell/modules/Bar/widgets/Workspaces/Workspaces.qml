import QtQuick
import Quickshell
import Quickshell.Hyprland
import qs.core
import qs.services

BarWidget {
    id: root
    useGradient: true
    paddingX: 0
    readonly property int workspacesPerMonitor: ShellState.workspacesPerMonitor
    readonly property string screenName: QsWindow.window?.screen?.name ?? ""
    readonly property var monitorData: HyprlandData.monitors.values.find(m => m.name === screenName)
    readonly property HyprlandMonitor monitor: Hyprland.monitors.values.find(m => m.id === monitorData?.id) ?? null
    readonly property int currentWorkspaceId: monitor?.activeWorkspace?.id ?? 1
    readonly property int baseWorkspaceId: Math.floor((currentWorkspaceId - 1) / workspacesPerMonitor) * workspacesPerMonitor + 1

    Item {
        implicitWidth: row.implicitWidth
        implicitHeight: root.height

        // ── Focused workspace, slides from one to the next ────────
        // Each edge has a fast and a slow version; spanning both makes
        // the highlight stretch towards its target in either direction.
        Rectangle {
            id: highlight

            // Null while another monitor has the focus.
            readonly property Item focusedButton: {
                row.revision;
                for (let i = 0; i < workspaces.count; i++) {
                    const button = workspaces.itemAt(i);
                    if (button?.isFocused)
                        return button;
                }
                return null;
            }
            // Stays on the last one, so it fades out in place.
            property Item target: null
            onFocusedButtonChanged: {
                if (focusedButton)
                    target = focusedButton;
            }

            readonly property real _left: target?.x ?? 0
            readonly property real _right: target ? target.x + target.width : 0
            property real leadLeft: _left
            property real trailLeft: _left
            property real leadRight: _right
            property real trailRight: _right

            x: Math.min(leadLeft, trailLeft)
            width: Math.max(leadRight, trailRight) - x
            height: parent.height
            radius: Theme.radius
            color: Qt.rgba(Theme.selected.r, Theme.selected.g, Theme.selected.b, Theme.filledControls ? 0.28 : 0.15)
            border.width: Theme.filledControls ? Theme.widgetBorderWidth : 1
            border.color: Theme.selected
            opacity: focusedButton ? 1 : 0
            visible: opacity > 0

            Behavior on opacity {
                Anim {
                    type: Anim.FastEffects
                }
            }
            Behavior on leadLeft {
                enabled: highlight.visible
                Anim {
                    type: Anim.StandardSmall
                }
            }
            Behavior on leadRight {
                enabled: highlight.visible
                Anim {
                    type: Anim.StandardSmall
                }
            }
            Behavior on trailLeft {
                enabled: highlight.visible
                Anim {
                    type: Anim.Standard
                }
            }
            Behavior on trailRight {
                enabled: highlight.visible
                Anim {
                    type: Anim.Standard
                }
            }
        }

        Row {
            id: row
            spacing: 6

            // itemAt() isn't reactive, so count the changes.
            property int revision: 0

            Repeater {
                id: workspaces
                model: ScriptModel {
                    values: Hyprland.workspaces.values.filter(ws => {
                        return ws.id >= root.baseWorkspaceId && ws.id < root.baseWorkspaceId + root.workspacesPerMonitor;
                    }).sort((a, b) => a.id - b.id)
                }
                onItemAdded: row.revision++
                onItemRemoved: row.revision++

                delegate: WorkspaceButton {
                    implicitHeight: root.height
                }
            }
        }
    }
}
