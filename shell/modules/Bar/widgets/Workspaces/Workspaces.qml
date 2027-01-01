import QtQuick
import Quickshell
import qs.core
import qs.services

BarWidget {
    id: root
    useGradient: true
    padding: 0
    readonly property int workspacesPerMonitor: ShellState.workspacesPerMonitor
    readonly property string screenName: QsWindow.window?.screen?.name ?? ""
    readonly property var monitor: Compositor.monitors.values.find(m => m.name === screenName) ?? null
    readonly property int currentWorkspaceId: monitor?.activeWorkspace?.id ?? 1
    readonly property int baseWorkspaceId: Math.floor((currentWorkspaceId - 1) / workspacesPerMonitor) * workspacesPerMonitor + 1

    // The scratchpad (SUPER+S), after the workspaces: only while something is
    // in it, or it is open.
    readonly property string scratchpad: "special:magic"
    readonly property bool scratchpadOpen: Compositor.monitorSpecialWorkspaceByName[screenName] === scratchpad
    // As text, which stays the same when a window changes something else, so
    // the icons aren't made again every time.
    readonly property string _scratchpadApps: JSON.stringify(Compositor.windowList.filter(w => w.workspace?.name === scratchpad).map(w => w.class ?? ""))
    readonly property var scratchpadWorkspace: ({
            id: 0,
            toplevels: {
                values: JSON.parse(_scratchpadApps).map(app => ({
                            lastIpcObject: {
                                class: app
                            }
                        }))
            },
            activate: () => Compositor.toggleSpecialWorkspace("magic")
        })
    readonly property bool scratchpadShown: scratchpadOpen || scratchpadWorkspace.toplevels.values.length > 0

    // The room there is in a vertical bar, where not every icon may fit.
    property real maxLength: 0
    readonly property int _maxIcons: {
        if (!vertical)
            return -1;
        const all = scratchpadShown ? [...workspaceModel.values, scratchpadWorkspace] : workspaceModel.values;
        // From the sizes in WorkspaceButton, not from the buttons: those
        // depend on the result.
        const line = size => size * 1.35;
        const length = limit => all.reduce((sum, ws) => {
            const rows = Math.ceil(Math.min(limit, ws.toplevels.values.length) / 2);
            return sum + 8 + row.spacing + line(widgetHeight * (ws.id === Compositor.focusedWorkspaceId || ws.id === 0 && scratchpadOpen ? 0.75 : 0.5)) + rows * line(widgetHeight * 0.38);
        }, scratchpadShown ? 1 + row.spacing : 0);
        return [8, 6, 4, 2].find(limit => length(limit) <= maxLength) ?? 0;
    }

    Item {
        implicitWidth: root.vertical ? root.widgetHeight : row.implicitWidth
        implicitHeight: root.vertical ? row.implicitHeight : root.height

        // ── Focused workspace, slides from one to the next ────────
        // Each edge has a fast and a slow version; spanning both makes
        // the highlight stretch towards its target in either direction.
        Rectangle {
            id: highlight

            // Null while another monitor has the focus.
            readonly property Item focusedButton: {
                // It lies over the workspace, so it is the one in use.
                if (scratchpadButton.isFocused)
                    return scratchpadButton;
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

            // Along the bar.
            readonly property real _start: (root.vertical ? target?.y : target?.x) ?? 0
            readonly property real _end: _start + ((root.vertical ? target?.height : target?.width) ?? 0)
            property real leadStart: _start
            property real trailStart: _start
            property real leadEnd: _end
            property real trailEnd: _end
            readonly property real _from: Math.min(leadStart, trailStart)
            readonly property real _length: Math.max(leadEnd, trailEnd) - _from

            x: root.vertical ? 0 : _from
            y: root.vertical ? _from : 0
            width: root.vertical ? parent.width : _length
            height: root.vertical ? _length : parent.height
            radius: Theme.radius
            color: Qt.rgba(Theme.selected.r, Theme.selected.g, Theme.selected.b, Theme.filledControls ? 0.28 : 0.15) // style-check: ok a control, drawn as the style's
            gradient: Theme.style.twoTone ? accentFill : null // style-check: ok a control, drawn as the style's

            AccentGradient {
                id: accentFill
                alpha: Theme.filledControls ? 0.28 : 0.15 // style-check: ok a control, drawn as the style's
            }
            border.width: Theme.filledControls ? Theme.innerBorderWidth : Theme.innerLineWidth // style-check: ok a control, drawn as the style's
            border.color: Theme.selected
            opacity: focusedButton ? 1 : 0
            visible: opacity > 0

            Behavior on opacity {
                Anim {
                    type: Anim.FastEffects
                }
            }
            Behavior on leadStart {
                enabled: highlight.visible
                Anim {
                    type: Anim.StandardSmall
                }
            }
            Behavior on leadEnd {
                enabled: highlight.visible
                Anim {
                    type: Anim.StandardSmall
                }
            }
            Behavior on trailStart {
                enabled: highlight.visible
                Anim {
                    type: Anim.Standard
                }
            }
            Behavior on trailEnd {
                enabled: highlight.visible
                Anim {
                    type: Anim.Standard
                }
            }
        }

        Grid {
            id: row
            rows: root.vertical ? -1 : 1
            columns: root.vertical ? 1 : -1
            spacing: root.vertical ? 4 : 6

            // itemAt() isn't reactive, so count the changes.
            property int revision: 0

            Repeater {
                id: workspaces
                model: ScriptModel {
                    id: workspaceModel
                    values: Compositor.workspaces.values.filter(ws => {
                        return ws.id >= root.baseWorkspaceId && ws.id < root.baseWorkspaceId + root.workspacesPerMonitor;
                    }).sort((a, b) => a.id - b.id)
                }
                onItemAdded: row.revision++
                onItemRemoved: row.revision++

                delegate: WorkspaceButton {
                    maxIcons: root._maxIcons
                }
            }

            InfoDivider {
                visible: root.scratchpadShown
                vertical: !root.vertical
                width: root.vertical ? root.widgetHeight : 1
                height: root.vertical ? 1 : scratchpadButton.height
            }
            WorkspaceButton {
                id: scratchpadButton
                visible: root.scratchpadShown
                modelData: root.scratchpadWorkspace
                isFocused: root.scratchpadOpen && Compositor.focusedMonitor?.name === root.screenName
                glyph: "󰏗"
                maxIcons: root._maxIcons
            }
        }
    }
}
