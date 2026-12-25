import QtQuick
import Quickshell
import Quickshell.Wayland
import Quickshell.Hyprland
import qs.core
import qs.services

// One workspace in the overview, regular ("3") or special
// ("special:magic"), with its windows drawn to scale. Windows can be
// dragged out of it onto another tile.
Rectangle {
    id: tile

    // The WorkspaceOverview this tile is in.
    required property Item overview
    // What Hyprland calls the workspace when moving a window to it.
    required property string target
    property string label: target
    property bool special: false
    property bool isActive: false

    signal activated

    readonly property bool _dropTarget: overview.draggingTarget === target
    readonly property int windowCount: HyprlandData.windowList.filter(w => overview.keyOf(w) === tile.target).length

    radius: Theme.radius
    color: Theme.backgroundAlt
    border.width: Theme.widgetBorderWidth + (isActive ? 1 : 0)
    border.color: _dropTarget || isActive ? Theme.selected : Theme.borderColor
    clip: true

    Behavior on border.color {
        AnimColor {
            type: Anim.FastEffects
        }
    }

    Component.onCompleted: overview.registerTile(tile)
    Component.onDestruction: overview.unregisterTile(tile)

    // An empty one shows what it is.
    Text {
        anchors.centerIn: parent
        width: parent.width - 16
        horizontalAlignment: Text.AlignHCenter
        elide: Text.ElideRight
        visible: tile.windowCount === 0
        text: tile.label
        color: Theme.foreground
        opacity: 0.35
        font.family: Theme.fontName
        font.pixelSize: Math.min(tile.width, tile.height) * (tile.special ? 0.16 : 0.4)
        font.bold: true
    }

    MouseArea {
        anchors.fill: parent
        onClicked: tile.activated()
    }

    Repeater {
        model: ScriptModel {
            values: ToplevelManager.toplevels.values.filter(t => {
                const win = HyprlandData.windowByAddress[`0x${t.HyprlandToplevel.address}`];
                return tile.overview.keyOf(win) === tile.target;
            }).sort((a, b) => {
                const floatA = HyprlandData.windowByAddress[`0x${a.HyprlandToplevel.address}`]?.floating ?? false;
                const floatB = HyprlandData.windowByAddress[`0x${b.HyprlandToplevel.address}`]?.floating ?? false;
                if (floatA !== floatB)
                    return floatA ? 1 : -1;
                return 0;
            })
        }

        delegate: WorkspaceOverviewWindow {
            id: winTile
            required property var modelData
            readonly property string address: `0x${modelData.HyprlandToplevel.address}`

            toplevel: modelData
            windowData: HyprlandData.windowByAddress[address]
            tileScale: tile.overview.tileScale

            xOffset: (-tile.overview.reserved[0] - (tile.overview.monitorData?.x ?? 0)) * tile.overview.tileScale
            yOffset: (-tile.overview.reserved[1] - (tile.overview.monitorData?.y ?? 0)) * tile.overview.tileScale
            previewsEnabled: tile.overview.previewsEnabled
            live: tile.overview.livePreviews

            property Item homeParent: null
            Component.onCompleted: homeParent = winTile.parent

            onPressedAt: (gx, gy) => {
                tile.overview.draggingFrom = tile.target;
                const layer = tile.overview.dragLayer;
                const mapped = winTile.mapToItem(layer, 0, 0);
                winTile.parent = layer;
                winTile.x = mapped.x;
                winTile.y = mapped.y;
            }
            onReleased: {
                const target = tile.overview.draggingTarget;
                const from = tile.overview.draggingFrom;
                tile.overview.draggingTarget = "";
                tile.overview.draggingFrom = "";

                winTile.parent = winTile.homeParent;

                if (target !== "" && target !== from) {
                    Hyprland.dispatch(`hl.dsp.window.move({ workspace = "${target}", follow = false, window = "address:${winTile.address}" })`);
                } else {
                    winTile.x = winTile.initX;
                    winTile.y = winTile.initY;
                }
            }
            onDraggedTo: (gx, gy) => tile.overview.draggingTarget = tile.overview.targetAt(gx, gy)
        }
    }
}
