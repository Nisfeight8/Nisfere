pragma ComponentBehavior: Bound

import QtQuick
import QtQuick.Layouts
import Qt5Compat.GraphicalEffects
import Quickshell
import Quickshell.Hyprland
import qs.core
import qs.services

BaseDrawer {
    id: dockRoot

    edge: ScreenLayouts.current.dock
    openedRequest: ShellState.dockOpened
    toggleOnHover: true
    onCloseRequest: ShellState.dockOpened = false

    property bool contextMenuOpen: false

    minPanelHeight: 72 * Theme.scaleFor(screen)

    readonly property real _s: Theme.scaleFor(screen)

    // ── Content ──────────────────────────────────────────────────────
    // Root is a plain Item, NOT the RowLayout itself — pinPopup lives
    // as a SIBLING of dockRow, structurally outside the RowLayout
    // entirely (not just excluded via some "ignore me" attached
    // property — QtQuick.Layouts has no Layout.ignoreLayout property
    // at all, that was a mistaken guess earlier — see chat). Being
    // outside the RowLayout by construction means it can NEVER be
    // counted toward dockRow's own width, regardless of pinPopup's own
    // dynamic `parent:` reassignment or visible state.
    contentComponent: Component {
        Item {
            id: dockContentRoot
            readonly property bool _empty: DockApps.items.length === 0
            implicitWidth: _empty ? emptyCard.implicitWidth : dockRow.implicitWidth
            implicitHeight: _empty ? emptyCard.implicitHeight : dockRow.implicitHeight

            // Nothing pinned and nothing open: say so, and where to pin.
            RowLayout {
                id: emptyCard
                visible: dockContentRoot._empty
                anchors.centerIn: parent
                spacing: 14 * dockRoot._s

                Text {
                    text: "No apps pinned"
                    color: Theme.foreground
                    opacity: 0.6
                    font.family: Theme.fontName
                    font.pixelSize: Theme.fontBody * dockRoot._s
                }
                TextButton {
                    compact: false
                    variant: TextButton.Primary
                    label: "Choose apps"
                    uiScale: dockRoot._s
                    onTapped: {
                        ShellState.closeDock();
                        ShellState.settingsTab = "dock";
                        ShellState.openSettings(dockRoot.screenName);
                    }
                }
            }

            RowLayout {
                id: dockRow
                visible: !dockContentRoot._empty
                anchors.fill: parent
                spacing: 10 * Theme.scaleFor(dockRoot.screen)

                Repeater {
                    id: dockRepeater
                    model: DockApps.items

                    delegate: ColumnLayout {
                        id: iconDelegate
                        required property var modelData
                        spacing: 3 * Theme.scaleFor(dockRoot.screen)

                        Rectangle {
                            id: iconRect
                            property alias hovered: hover.hovered

                            Layout.preferredWidth: 52 * Theme.scaleFor(dockRoot.screen)
                            Layout.preferredHeight: 52 * Theme.scaleFor(dockRoot.screen)
                            radius: Theme.radius
                            color: hover.hovered ? Qt.rgba(Theme.foreground.r, Theme.foreground.g, Theme.foreground.b, 0.12) : "transparent"

                            Behavior on color {
                                AnimColor {
                                    type: Anim.FastEffects
                                }
                            }

                            Image {
                                anchors.centerIn: parent
                                width: 34 * Theme.scaleFor(dockRoot.screen)
                                height: 34 * Theme.scaleFor(dockRoot.screen)
                                source: iconDelegate.modelData.iconPath !== "" ? iconDelegate.modelData.iconPath : ""
                                fillMode: Image.PreserveAspectFit
                                asynchronous: true
                                visible: iconDelegate.modelData.iconPath !== ""
                            }
                            LucideIcon {
                                anchors.centerIn: parent
                                icon: "app-window"
                                size: 26 * Theme.scaleFor(dockRoot.screen)
                                color: Theme.foreground
                                opacity: 0.5
                                visible: iconDelegate.modelData.iconPath === ""
                            }

                            HoverHandler {
                                id: hover
                                cursorShape: Qt.PointingHandCursor
                            }
                            TapHandler {
                                acceptedButtons: Qt.LeftButton
                                onTapped: {
                                    ShellState.closeDock();
                                    DockApps.activate(iconDelegate.modelData);
                                }
                            }
                            // Middle: one more window of it.
                            TapHandler {
                                acceptedButtons: Qt.MiddleButton
                                enabled: iconDelegate.modelData.entry !== null
                                onTapped: {
                                    ShellState.closeDock();
                                    DockApps.launch(iconDelegate.modelData);
                                }
                            }
                            TapHandler {
                                acceptedButtons: Qt.RightButton
                                onTapped: pinPopup.openFor(iconDelegate.modelData, iconRect)
                            }
                        }

                        // A dot for each window, up to three; bright for the
                        // app in front, faint for the others.
                        Row {
                            Layout.alignment: Qt.AlignHCenter
                            Layout.preferredHeight: 5 * dockRoot._s
                            spacing: 3 * dockRoot._s
                            Repeater {
                                model: Math.min(iconDelegate.modelData.windows.length, 3)
                                delegate: Rectangle {
                                    width: 5 * dockRoot._s
                                    height: 5 * dockRoot._s
                                    radius: width / 2
                                    color: Theme.selected
                                    opacity: iconDelegate.modelData.focused ? 1 : 0.45
                                }
                            }
                        }
                    }
                }
            }

            // ── Pin/unpin + window-picker popup ──────────────────────
            // Sibling of dockRow, not a child of it — see the note on
            // dockContentRoot above for why that matters.
            Item {
                id: pinPopup
                property var targetItem: null
                property Item anchorItem: null

                readonly property real _rowH: 34 * Theme.scaleFor(dockRoot.screen)
                readonly property real _sepH: 9 * Theme.scaleFor(dockRoot.screen)

                // The app, what it can start, its windows, pinning, closing.
                readonly property var _rows: {
                    const item = targetItem;
                    if (!item)
                        return [];
                    const rows = [
                        {
                            type: "title",
                            text: item.name
                        }
                    ];
                    if (item.entry) {
                        rows.push({
                            type: "new",
                            text: item.windows.length > 0 ? "New window" : "Open",
                            icon: "plus"
                        });
                        // Its own actions, but not one that only repeats New window.
                        for (const action of (item.entry.actions ?? []).filter(a => a.name.toLowerCase() !== "new window"))
                            rows.push({
                                type: "action",
                                text: action.name,
                                icon: "chevron-right",
                                action: action
                            });
                    }
                    if (item.windows.length > 0) {
                        rows.push({
                            type: "separator"
                        });
                        for (const win of item.windows)
                            rows.push({
                                type: "window",
                                text: win.title || item.name,
                                icon: win.focusHistoryID === 0 ? "app-window" : "",
                                window: win
                            });
                    }
                    rows.push({
                        type: "separator"
                    });
                    if (item.entry)
                        rows.push({
                            type: "pin",
                            text: item.pinned ? "Unpin from Dock" : "Pin to Dock",
                            icon: item.pinned ? "pin-off" : "pin"
                        });
                    if (item.windows.length > 0)
                        rows.push({
                            type: "close",
                            text: item.windows.length === 1 ? "Close window" : "Close all " + item.windows.length + " windows",
                            icon: "x"
                        });
                    if (rows[rows.length - 1].type === "separator")
                        rows.pop();
                    return rows;
                }

                readonly property bool _open: targetItem !== null
                readonly property bool _staysOpenViaHover: popupHover.hovered || (anchorItem ? anchorItem.hovered : false)

                parent: anchorItem ? (anchorItem.QsWindow.window?.contentItem ?? dockContentRoot) : dockContentRoot
                z: 200

                readonly property point _anchorPos: anchorItem ? anchorItem.mapToItem(pinPopup.parent, 0, 0) : Qt.point(0, 0)
                x: _anchorPos.x
                // Away from the side the dock is on.
                readonly property bool _below: dockRoot.edge === Qt.TopEdge
                readonly property real _gap: 6 * Theme.scaleFor(dockRoot.screen)
                y: _below ? _anchorPos.y + (anchorItem?.height ?? 0) + _gap : _anchorPos.y - height - _gap

                width: 230 * Theme.scaleFor(dockRoot.screen)
                height: {
                    let h = 0;
                    for (const r of _rows)
                        h += (r.type === "separator" ? _sepH : _rowH);
                    return h;
                }

                opacity: _open ? 1 : 0
                scale: _open ? 1 : 0.92
                visible: opacity > 0.01
                transformOrigin: _below ? Item.Top : Item.Bottom

                Behavior on opacity {
                    Anim {
                        type: Anim.FastEffects
                    }
                }
                Behavior on scale {
                    Anim {
                        type: Anim.Press
                    }
                }

                onVisibleChanged: {
                    dockRoot.contextMenuOpen = visible;
                    if (visible)
                        ShellState.registerPopup(pinPopup);
                    else
                        ShellState.unregisterPopup(pinPopup);
                }
                Component.onDestruction: ShellState.unregisterPopup(pinPopup)

                HoverHandler {
                    id: popupHover
                }

                Timer {
                    id: popupAutoCloseTimer
                    interval: 200
                    running: pinPopup._open && !pinPopup._staysOpenViaHover
                    onTriggered: pinPopup.close()
                }

                function openFor(item, anchor) {
                    if (pinPopup._open && pinPopup.anchorItem === anchor) {
                        pinPopup.close();
                        return;
                    }
                    pinPopup.targetItem = item;
                    pinPopup.anchorItem = anchor;
                }
                function close() {
                    pinPopup.targetItem = null;
                    pinPopup.anchorItem = null;
                }
                function pick(row) {
                    const item = pinPopup.targetItem;
                    if (!item)
                        return;
                    pinPopup.close();
                    switch (row.type) {
                    case "new":
                        ShellState.closeDock();
                        DockApps.launch(item);
                        break;
                    case "action":
                        ShellState.closeDock();
                        row.action.execute();
                        break;
                    case "window":
                        ShellState.closeDock();
                        DockApps.focusWindow(row.window);
                        break;
                    case "pin":
                        DockApps.togglePin(item.id);
                        break;
                    case "close":
                        for (const win of item.windows)
                            DockApps.closeWindow(win);
                        break;
                    }
                }

                Rectangle {
                    id: popupBg
                    anchors.fill: parent
                    radius: Theme.radius
                    color: Theme.backgroundAlt
                    border.width: Theme.widgetBorderWidth
                    border.color: Theme.borderColor
                }

                Item {
                    id: maskedRows
                    anchors.fill: parent
                    layer.enabled: true
                    layer.effect: OpacityMask {
                        maskSource: popupMaskShape
                    }

                    Column {
                        anchors.fill: parent

                        Repeater {
                            model: pinPopup._rows

                            delegate: Item {
                                id: rowRoot
                                required property var modelData
                                required property int index
                                width: pinPopup.width
                                height: rowRoot.modelData.type === "separator" ? pinPopup._sepH : pinPopup._rowH

                                Rectangle {
                                    visible: rowRoot.modelData.type === "separator"
                                    anchors.centerIn: parent
                                    width: parent.width - 16 * Theme.scaleFor(dockRoot.screen)
                                    height: 1
                                    color: Theme.dividerColor
                                    opacity: 0.4
                                }

                                Rectangle {
                                    visible: rowRoot.modelData.type !== "separator"
                                    anchors.fill: parent
                                    color: rowHover.hovered && rowRoot.modelData.type !== "title" ? Qt.rgba(Theme.foreground.r, Theme.foreground.g, Theme.foreground.b, 0.10) : "transparent"

                                    Behavior on color {
                                        AnimColor {
                                            type: Anim.FastEffects
                                        }
                                    }

                                    RowLayout {
                                        anchors.fill: parent
                                        anchors.leftMargin: 10 * dockRoot._s
                                        anchors.rightMargin: 10 * dockRoot._s
                                        spacing: 8 * dockRoot._s

                                        LucideIcon {
                                            visible: rowRoot.modelData.type !== "title"
                                            Layout.preferredWidth: 16 * dockRoot._s
                                            icon: rowRoot.modelData.icon || "app-window"
                                            opacity: (rowRoot.modelData.icon ?? "") !== "" ? 1 : 0
                                            size: 16 * dockRoot._s
                                            color: rowRoot.modelData.type === "close" ? Theme.color1 : Theme.selected
                                        }
                                        Text {
                                            Layout.fillWidth: true
                                            elide: Text.ElideRight
                                            text: rowRoot.modelData.text ?? ""
                                            color: rowRoot.modelData.type === "close" ? Theme.color1 : Theme.foreground
                                            opacity: rowRoot.modelData.type === "title" ? 0.6 : 1
                                            font.family: Theme.fontName
                                            font.pixelSize: (rowRoot.modelData.type === "title" ? Theme.fontCaption : Theme.fontBody) * dockRoot._s
                                            font.bold: rowRoot.modelData.type === "title"
                                        }
                                    }
                                    HoverHandler {
                                        id: rowHover
                                        enabled: rowRoot.modelData.type !== "title"
                                        cursorShape: Qt.PointingHandCursor
                                    }
                                    TapHandler {
                                        enabled: rowRoot.modelData.type !== "title"
                                        onTapped: pinPopup.pick(rowRoot.modelData)
                                    }
                                }
                            }
                        }
                    }
                }
                Rectangle {
                    id: popupMaskShape
                    anchors.fill: parent
                    radius: Theme.radius
                    visible: false
                }
            }

            Connections {
                target: dockRoot
                function onOpenedChanged() {
                    if (!dockRoot.opened)
                        pinPopup.close();
                }
            }
        }
    }
}
