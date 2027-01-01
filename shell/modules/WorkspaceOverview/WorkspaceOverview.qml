import QtQuick
import QtQuick.Layouts
import Quickshell
import Quickshell.Wayland
import qs.core
import qs.services

Item {
    id: root
    property var screen: null
    // On its way in or out: 0 is in its place, 1 is gone.
    property real offset: 0
    readonly property string screenName: screen?.name ?? ""

    anchors.fill: parent
    focus: true
    Component.onCompleted: {
        forceActiveFocus();
    }

    Connections {
        target: ShellState
        function onOverviewOpenChanged() {
            if (ShellState.overviewOpen) {
                forceActiveFocus();
            }
        }
    }

    // ── Config ─────────────────────────────────────────────────────────────
    readonly property int rows: ShellState.overviewRows
    readonly property int columns: ShellState.overviewColumns
    readonly property bool previewsEnabled: ShellState.overviewPreviewsEnabled
    readonly property bool livePreviews: ShellState.overviewLivePreviews
    property real tileGap: 12

    // What a dragged window would go to, and where it came from, as
    // Hyprland names workspaces ("3", "special:magic"); "" for none.
    property string draggingTarget: ""
    property string draggingFrom: ""
    readonly property alias dragLayer: dragLayer

    // A window's workspace, as WorkspaceTile.target names it.
    function keyOf(win) {
        const ws = win?.workspace;
        if (!ws)
            return "";
        return (ws.name ?? "").startsWith("special:") ? ws.name : String(ws.id);
    }

    // The tiles a window can be dropped on.
    property var _tiles: []
    function registerTile(tile) {
        _tiles = _tiles.concat([tile]);
    }
    function unregisterTile(tile) {
        _tiles = _tiles.filter(t => t !== tile);
    }
    function targetAt(globalX, globalY) {
        for (const t of _tiles) {
            const p = t.mapFromItem(null, globalX, globalY);
            if (p.x >= 0 && p.y >= 0 && p.x <= t.width && p.y <= t.height)
                return t.target;
        }
        return "";
    }

    // The scratchpad (SUPER+S) always, so a window can be dropped in it,
    // and any other special workspace that has windows.
    readonly property string scratchpad: "special:magic"
    readonly property var specialWorkspaces: {
        const names = Compositor.windowList.map(w => w.workspace?.name ?? "").filter(n => n.startsWith("special:") && n !== root.scratchpad);
        return [root.scratchpad].concat([...new Set(names)].sort());
    }
    readonly property string activeSpecial: Compositor.monitorSpecialWorkspaceByName[root.screenName] ?? ""

    // ── Monitor Context ────────────────────────────────────────────────────
    readonly property var monitorData: Compositor.monitors.values.find(m => m.name === root.screenName) ?? null

    // ── Sizes & Calculations (Per-Monitor Isolation) ──────────────────────
    readonly property var reserved: monitorData?.lastIpcObject?.reserved ?? [0, 0, 0, 0]
    readonly property real availWidth: root.width - reserved[0] - reserved[2]
    readonly property real availHeight: root.height - reserved[1] - reserved[3]

    readonly property int workspacesShown: ShellState.workspacesPerMonitor
    readonly property int currentWorkspaceId: monitorData?.activeWorkspace?.id ?? 1

    // The block size of workspaces per monitor
    readonly property int monitorBlockSize: ShellState.workspacesPerMonitor
    readonly property int baseWorkspaceId: Math.floor((currentWorkspaceId - 1) / monitorBlockSize) * monitorBlockSize + 1

    readonly property real contentWidth: Math.min(availWidth * 0.75, 1020)
    readonly property real tileWidth: (contentWidth - (root.columns + 1) * root.tileGap) / root.columns
    readonly property real tileHeight: tileWidth * (availHeight / availWidth)
    readonly property real tileScale: tileWidth / availWidth

    // ── Scrim Background ──────────────────────────────────────────────────
    Rectangle {
        anchors.fill: parent
        color: Qt.rgba(Theme.scrim.r, Theme.scrim.g, Theme.scrim.b, 0.4)

        MouseArea {
            anchors.fill: parent
            hoverEnabled: true
            cursorShape: Qt.PointingHandCursor
            onClicked: ShellState.overviewOpen = false
        }
    }

    // ── Arrows/Vim bindings ─────────────────────
    Keys.onShortcutOverride: event => {
        if (event.key === Qt.Key_Left || event.key === Qt.Key_Right || event.key === Qt.Key_Up || event.key === Qt.Key_Down) {
            event.accepted = true;
        }
    }

    Keys.onPressed: event => {
        if (event.key === Qt.Key_Escape || event.key === Qt.Key_Return || event.key === Qt.Key_Enter) {
            ShellState.overviewOpen = false;
            event.accepted = true;
            return;
        }

        const idxInGroup = root.currentWorkspaceId - root.baseWorkspaceId;

        let row = Math.floor(idxInGroup / root.columns);
        let col = idxInGroup % root.columns;
        const rowLength = Math.min(root.columns, root.workspacesShown - row * root.columns);

        if (event.key === Qt.Key_Left || event.key === Qt.Key_H) {
            col = (col - 1 + rowLength) % rowLength;
        } else if (event.key === Qt.Key_Right || event.key === Qt.Key_L) {
            col = (col + 1) % rowLength;
        } else if (event.key === Qt.Key_Up || event.key === Qt.Key_K) {
            row = (row - 1 + root.rows) % root.rows;
        } else if (event.key === Qt.Key_Down || event.key === Qt.Key_J) {
            row = (row + 1) % root.rows;
        } else {
            return;
        }

        event.accepted = true;
        const targetIndex = row * root.columns + col;
        if (targetIndex >= root.workspacesShown)
            return;
        const targetId = root.baseWorkspaceId + targetIndex;
        Compositor.focusWorkspace(targetId);
    }

    // ── Layer for Drag & Drop ─────────────────────────────────────────────
    Item {
        id: dragLayer
        anchors.fill: parent
        z: 10000
    }

    // ── Central Container (Grid) ─────────────────────────────────────────
    Item {
        id: contentCard
        anchors {
            top: parent.top
            topMargin: 20
            horizontalCenter: parent.horizontalCenter
        }
        implicitWidth: column.implicitWidth + 32
        implicitHeight: column.implicitHeight + 32
        // As OverlayWindow moves what is in it.
        scale: 1 - (1 - AnimTokens.overlayScale) * root.offset
        transform: Translate {
            y: root.height * AnimTokens.overlayRise * root.offset
        }

        Surface {
            anchors.fill: parent
        }

        Text {
            anchors {
                top: parent.top
                right: parent.right
                margins: 10
            }
            visible: true
            text: root.baseWorkspaceId + "–" + (root.baseWorkspaceId + root.workspacesShown - 1)
            color: Theme.foreground
            font.family: Theme.fontName
            font.pixelSize: Theme.fontCaption
            opacity: 0.4
        }

        ColumnLayout {
            id: column
            anchors.centerIn: parent
            spacing: root.tileGap

            GridLayout {
                id: grid
                columns: root.columns
                rowSpacing: root.tileGap
                columnSpacing: root.tileGap

                Repeater {
                    // Not rows * columns: the last row can be shorter.
                    model: root.workspacesShown

                    WorkspaceTile {
                        required property int index
                        readonly property int workspaceId: root.baseWorkspaceId + index

                        Layout.preferredWidth: root.tileWidth
                        Layout.preferredHeight: root.tileHeight
                        overview: root
                        target: String(workspaceId)
                        isActive: (root.monitorData?.activeWorkspace?.id ?? -1) === workspaceId
                        onActivated: {
                            ShellState.overviewOpen = false;
                            Compositor.focusWorkspace(workspaceId);
                        }
                    }
                }
            }

            InfoDivider {}

            SectionLabel {
                text: "Special"
            }

            GridLayout {
                columns: root.columns
                rowSpacing: root.tileGap
                columnSpacing: root.tileGap

                Repeater {
                    model: root.specialWorkspaces

                    // The name under the tile, where it hides no window.
                    ColumnLayout {
                        id: specialItem
                        required property string modelData
                        readonly property string _name: modelData.slice("special:".length)
                        readonly property bool _active: root.activeSpecial === modelData

                        spacing: 4

                        WorkspaceTile {
                            Layout.preferredWidth: root.tileWidth
                            // Only the scratchpad, empty: a strip to drop on.
                            Layout.preferredHeight: root.specialWorkspaces.length === 1 && windowCount === 0 ? root.tileHeight * 0.4 : root.tileHeight
                            overview: root
                            target: specialItem.modelData
                            label: specialItem.modelData === root.scratchpad ? "Scratchpad" : specialItem._name
                            special: true
                            isActive: specialItem._active
                            onActivated: {
                                ShellState.overviewOpen = false;
                                Compositor.toggleSpecialWorkspace(specialItem._name);
                            }
                        }
                        Text {
                            Layout.preferredWidth: root.tileWidth
                            // An empty tile already shows its name.
                            visible: Compositor.windowList.some(w => root.keyOf(w) === specialItem.modelData)
                            horizontalAlignment: Text.AlignHCenter
                            elide: Text.ElideRight
                            text: specialItem.modelData === root.scratchpad ? "Scratchpad" : specialItem._name
                            color: specialItem._active ? Theme.selected : Theme.foreground
                            opacity: specialItem._active ? 1 : 0.6
                            font.family: Theme.fontName
                            font.pixelSize: Theme.fontCaption
                            font.bold: specialItem._active
                        }
                    }
                }
            }
        }
    }
}
