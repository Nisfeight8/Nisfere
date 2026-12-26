pragma ComponentBehavior: Bound

import QtQuick
import QtQuick.Layouts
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

                // Keyed, so a change of windows (focus too) updates the
                // icons instead of making them again (see KeyedModel).
                KeyedModel {
                    id: dockRows
                    items: DockApps.items
                    keyField: "key"
                }

                Repeater {
                    id: dockRepeater
                    model: dockRows

                    delegate: ColumnLayout {
                        id: iconDelegate
                        required property string key
                        readonly property var modelData: dockRows.byKey[key] ?? ({
                                windows: [],
                                iconPath: "",
                                entry: null
                            })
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

                readonly property real _rowH: 32 * dockRoot._s
                readonly property real _titleH: 28 * dockRoot._s
                readonly property real _sepH: 9 * dockRoot._s
                readonly property real _spacing: 2 * dockRoot._s
                // The rows' corners follow the box's, as in PopupBox.
                readonly property real _pad: Math.max(4 * dockRoot._s, Theme.radius - Theme.radiusMedium)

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
                                icon: "app-window",
                                focused: win.focusHistoryID === 0,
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
                    let h = _pad * 2 + Math.max(0, _rows.length - 1) * _spacing;
                    for (const r of _rows)
                        h += r.type === "separator" ? _sepH : r.type === "title" ? _titleH : _rowH;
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
                    color: Theme.popupColor
                    border.width: Theme.widgetBorderWidth
                    border.color: Theme.borderColor
                }

                Column {
                    anchors.fill: parent
                    anchors.margins: pinPopup._pad
                    spacing: pinPopup._spacing

                    Repeater {
                        model: pinPopup._rows

                        delegate: Item {
                            id: rowRoot
                            required property var modelData
                            readonly property string type: modelData.type

                            width: parent.width
                            height: type === "separator" ? pinPopup._sepH : type === "title" ? pinPopup._titleH : pinPopup._rowH

                            MenuSeparator {
                                visible: rowRoot.type === "separator"
                                width: parent.width
                                uiScale: dockRoot._s
                            }
                            Text {
                                visible: rowRoot.type === "title"
                                anchors.fill: parent
                                anchors.leftMargin: 10 * dockRoot._s
                                anchors.rightMargin: 10 * dockRoot._s
                                verticalAlignment: Text.AlignVCenter
                                elide: Text.ElideRight
                                text: rowRoot.modelData.text ?? ""
                                color: Theme.foregroundAlt
                                font.family: Theme.fontName
                                font.pixelSize: Theme.fontCaption * dockRoot._s
                                font.bold: true
                            }
                            MenuEntry {
                                visible: rowRoot.type !== "separator" && rowRoot.type !== "title"
                                anchors.fill: parent
                                uiScale: dockRoot._s
                                icon: rowRoot.modelData.icon ?? ""
                                label: rowRoot.modelData.text ?? ""
                                // The window that has the focus.
                                checked: rowRoot.modelData.focused ?? false
                                danger: rowRoot.type === "close"
                                onTapped: pinPopup.pick(rowRoot.modelData)
                            }
                        }
                    }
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
