pragma ComponentBehavior: Bound
import QtQuick
import Quickshell
import Quickshell.Wayland
import qs.modules.Bar
import qs.modules.Dashboard
import qs.modules.ControlCenter
import qs.modules.SystemDrawer
import qs.modules.TerminalDrawer
import qs.modules.Dock
import qs.modules.Osd
import qs.modules.NotificationPopup
import qs.modules.WorkspaceOverview
import qs.modules.WallpaperOverlay
import qs.modules.DesktopMenu

import qs.core
import qs.services

// One instance of everything below per screen (Variants). Each
// instance gets its own visualWindow + ExclusionZones bound to that
// specific screen via `screen: modelData`.
Variants {
    id: screenVariants
    model: Quickshell.screens

    Scope {
        id: rootScope
        required property var modelData
        readonly property var screen: modelData

        property real bezelSize: Theme.screenBorderSize
        readonly property real barSize: Theme.scaledBarHeight(screen)

        // ---------------------------------------------------------
        // 1. VISUAL WINDOW
        // ---------------------------------------------------------
        PanelWindow {
            id: visualWindow
            screen: rootScope.screen

            color: "transparent"
            exclusionMode: ExclusionMode.Ignore

            readonly property bool _isActiveScreen: screen && ShellState.activeScreenName === screen.name

            readonly property bool isAnyUIOpen: _isActiveScreen && (ShellState.dashboardWantsOverlayLayer || ShellState.overviewOpen || ShellState.controlCenterWantsOverlayLayer)

            // The terminal, and the dashboard's tabs or the control center
            // when a shortcut opened them, take Exclusive focus only for a
            // moment, so they can be typed into right away, and then drop
            // to OnDemand so other windows can take the keyboard back
            // while they stay open.
            readonly property bool terminalOpenHere: _isActiveScreen && ShellState.terminalOpened
            readonly property bool _dashboardKeysHere: _isActiveScreen && ShellState.dashboardWantsKeys
            readonly property bool _controlCenterKeysHere: _isActiveScreen && ShellState.controlCenterWantsKeys
            property bool keyGrab: false
            function _grabKeys(wanted) {
                if (!wanted)
                    return;
                keyGrab = true;
                keyGrabTimer.restart();
            }
            onTerminalOpenHereChanged: _grabKeys(terminalOpenHere)
            on_DashboardKeysHereChanged: _grabKeys(_dashboardKeysHere)
            on_ControlCenterKeysHereChanged: _grabKeys(_controlCenterKeysHere)
            Timer {
                id: keyGrabTimer
                interval: 150
                onTriggered: visualWindow.keyGrab = false
            }

            // The desktop widgets are arranged on the first screen only.
            readonly property bool _editingHere: ShellState.desktopEditing && screen !== null && screen === Quickshell.screens[0]
            // The desktop's menu takes the keyboard while it is open here,
            // for its arrows and Esc.
            readonly property bool _desktopMenuHere: ShellState.desktopMenu !== null && screen !== null && ShellState.desktopMenu.screen === screen.name
            readonly property bool needsExclusiveFocus: _editingHere || _desktopMenuHere || (_isActiveScreen && (ShellState.overviewOpen || keyGrab || ShellState.dashboardWantsExclusiveFocus))
            readonly property bool needsOnDemandFocus: _isActiveScreen && (terminalOpenHere || _dashboardKeysHere || _controlCenterKeysHere || ShellState.dashboardWantsOnDemandFocus || ShellState.controlCenterWantsOnDemandFocus)

            readonly property var _monitorData: screen ? Compositor.monitors.values.find(m => m.name === screen.name) : null

            readonly property bool hasFullscreen: screen ? Compositor.hasFullscreenOnScreen(screen.name) : false
            readonly property bool showingWallpaper: screen ? Compositor.isShowingWallpaper(screen.name) : false

            onHasFullscreenChanged: {
                if (!hasFullscreen || !_isActiveScreen)
                    return;
                if (ShellState.dashboardOpened)
                    ShellState.closeDashboard();
                if (ShellState.controlCenterOpened)
                    ShellState.closeControlCenter();
                if (ShellState.systemDrawerOpened)
                    ShellState.closeSystemDrawer();
                ShellState.activePopupItems = [];
            }

            function _yOverlaps(other) {
                if (!_monitorData || !other)
                    return false;
                const aTop = _monitorData.y, aBottom = _monitorData.y + _monitorData.height;
                const bTop = other.y, bBottom = other.y + other.height;
                return aTop < bBottom && bTop < aBottom;
            }
            function _xOverlaps(other) {
                if (!_monitorData || !other)
                    return false;
                const aLeft = _monitorData.x, aRight = _monitorData.x + _monitorData.width;
                const bLeft = other.x, bRight = other.x + other.width;
                return aLeft < bRight && bLeft < aRight;
            }
            readonly property bool hasMonitorToLeft: _monitorData ? Compositor.monitors.values.some(m => m.name !== _monitorData.name && Math.abs((m.x + m.width) - _monitorData.x) < 2 && _yOverlaps(m)) : false
            readonly property bool hasMonitorToRight: _monitorData ? Compositor.monitors.values.some(m => m.name !== _monitorData.name && Math.abs(m.x - (_monitorData.x + _monitorData.width)) < 2 && _yOverlaps(m)) : false
            readonly property bool hasMonitorAbove: _monitorData ? Compositor.monitors.values.some(m => m.name !== _monitorData.name && Math.abs((m.y + m.height) - _monitorData.y) < 2 && _xOverlaps(m)) : false
            readonly property bool hasMonitorBelow: _monitorData ? Compositor.monitors.values.some(m => m.name !== _monitorData.name && Math.abs(m.y - (_monitorData.y + _monitorData.height)) < 2 && _xOverlaps(m)) : false

            function hasMonitorAt(edge) {
                switch (edge) {
                case Qt.TopEdge:
                    return hasMonitorAbove;
                case Qt.BottomEdge:
                    return hasMonitorBelow;
                case Qt.LeftEdge:
                    return hasMonitorToLeft;
                default:
                    return hasMonitorToRight;
                }
            }

            WlrLayershell.keyboardFocus: needsExclusiveFocus ? WlrKeyboardFocus.Exclusive : (needsOnDemandFocus ? WlrKeyboardFocus.OnDemand : WlrKeyboardFocus.None)
            WlrLayershell.namespace: "nisfere-shell" // for the rules in decoration.lua
            WlrLayershell.layer: (isAnyUIOpen || osd.shown || notificationPopup.shown) ? WlrLayer.Overlay : WlrLayer.Top

            anchors {
                bottom: true
                left: true
                right: true
                top: true
            }

            Bar {
                id: bar
                visible: !visualWindow.hasFullscreen
                hostWindow: visualWindow
            }

            // Opened by a right click on the bare desktop, over the rest.
            DesktopMenu {
                z: 60
                screenName: visualWindow.screen?.name ?? ""
                uiScale: Theme.scaleFor(visualWindow.screen)
            }

            OSD {
                id: osd
                z: 20
                hasFullscreen: visualWindow.hasFullscreen
            }
            NotificationPopup {
                id: notificationPopup
                z: 20
                hasFullscreen: visualWindow.hasFullscreen
            }

            AnimatedContentLoader {
                id: overviewLoader
                z: 50
                anchors.fill: parent
                shouldBeActive: ShellState.overviewOpen && visualWindow.screen && ShellState.activeScreenName === visualWindow.screen.name
                sourceComponent: Component {
                    WorkspaceOverview {
                        screen: visualWindow.screen
                        offset: overviewLoader.offset
                    }
                }
            }

            // ── Drawers ──────────────────────────────────────────────
            // Explicit z above BorderBezels (which paints after these
            // in file order otherwise, and would sit ON TOP of them by
            // default sibling paint order — that's exactly why the
            // bottom accent line stayed visible OVER the open Terminal
            // drawer). z here makes the drawer's own panel actually
            // paint over that line when open, the same way it should
            // for every edge — not hiding the line via opacity, just
            // correctly stacking the drawer above it.
            Dashboard {
                id: dashboardDrawer
                z: 10
                screen: visualWindow.screen
                visible: !visualWindow.hasFullscreen
                triggerHovered: borderBezels.isHovered(edge)
            }
            ControlCenter {
                id: controlCenterDrawer
                z: 10
                screen: visualWindow.screen
                visible: !visualWindow.hasFullscreen
                triggerHovered: borderBezels.isHovered(edge)
            }
            SystemDrawer {
                id: systemDrawer
                z: 10
                screen: visualWindow.screen
                visible: !visualWindow.hasFullscreen
                triggerHovered: borderBezels.isHovered(edge)
            }
            TerminalDrawer {
                id: terminalDrawer
                z: 10
                screen: visualWindow.screen
                visible: !visualWindow.hasFullscreen
            }
            Dock {
                id: dock
                z: 10
                screen: visualWindow.screen
                visible: !visualWindow.hasFullscreen
                triggerHovered: borderBezels.isHovered(edge) || dock.contextMenuOpen
            }
            Loader {
                id: wallpaperOverlayLoader
                anchors.fill: parent
                active: visualWindow.showingWallpaper || visualWindow._editingHere
                // It is part of the same surface, so Hyprland can't blur it
                // behind a see-through panel: the widgets a panel covers
                // step out of the way instead, the others stay. The
                // overview covers them all.
                readonly property bool _seeThrough: StyleSettings.widgetOpacity < 1
                readonly property var _panels: _seeThrough ? [dashboardDrawer.panelItem, dashboardDrawer.footerItem, controlCenterDrawer.panelItem, systemDrawer.panelItem, terminalDrawer.panelItem] : []
                readonly property var _covers: _panels.filter(p => visualWindow._ifShown(p) && p.width > 0 && p.height > 0).map(p => Qt.rect(p.x, p.y, p.width, p.height))
                opacity: _seeThrough && visualWindow._isActiveScreen && ShellState.overviewOpen ? 0 : 1
                Behavior on opacity {
                    Anim {
                        type: Anim.FastEffects
                    }
                }
                sourceComponent: Component {
                    WallpaperOverlay {
                        covers: wallpaperOverlayLoader._covers
                    }
                }
            }
            // ── Border bezels + hover detection ──
            BorderBezels {
                id: borderBezels
                visible: !visualWindow.hasFullscreen
                barSize: rootScope.barSize
                panels: [dashboardDrawer.panelItem, controlCenterDrawer.panelItem, systemDrawer.panelItem, terminalDrawer.panelItem, dock.panelItem, osd.panelItem, notificationPopup.panelItem, ...ShellState.visiblePopupItems.filter(p => p.hostWindow === visualWindow)]
            }

            Connections {
                target: borderBezels
                // The panel on this side opens, if it is one that opens
                // by hover. Between two monitors the side is only a way
                // through. The terminal is keyboard-triggered (see
                // IpcHandlers.qml) and shares its side with the dock,
                // which stays closed while the terminal covers it.
                function onHoverChanged(edge) {
                    const screen = visualWindow.screen;
                    if (!screen || !borderBezels.isHovered(edge) || visualWindow.hasMonitorAt(edge))
                        return;
                    const opens = drawer => drawer.toggleOnHover && drawer.edge === edge;
                    if (opens(dock) && !terminalDrawer.opened)
                        ShellState.openDock(screen.name);
                    if (opens(systemDrawer))
                        ShellState.openSystemDrawer(screen.name);
                    if (opens(dashboardDrawer))
                        dashboardDrawer.openByHover();
                    if (opens(controlCenterDrawer))
                        ShellState.openControlCenter(screen.name);
                }
            }

            // ── Mask ──────────────────────────────────────────────
            // Only what is on screen takes the pointer. A region follows its
            // item even while that is hidden, and a closed panel that floats
            // is still right where it opens.
            function _ifShown(panel) {
                return panel && panel.visible && panel.opacity > 0 ? panel : null;
            }
            function _desktopWidget(index) {
                const overlay = wallpaperOverlayLoader.item;
                return overlay && wallpaperOverlayLoader.opacity > 0 ? overlay.inputItems[index] ?? null : null;
            }
            mask: Region {
                Region {
                    // Without the gap between the islands and the desktop.
                    readonly property real _thickness: rootScope.barSize - (Theme.floatingBar ? Theme.edgeGap : 0)
                    x: Theme.barEdge === Qt.RightEdge ? visualWindow.width - width : 0
                    y: Theme.barEdge === Qt.BottomEdge ? visualWindow.height - height : 0
                    width: Theme.barVertical ? _thickness : visualWindow.width
                    height: Theme.barVertical ? visualWindow.height : _thickness
                }
                Region {
                    item: visualWindow._ifShown(dashboardDrawer.panelItem)
                }
                Region {
                    item: visualWindow._ifShown(dashboardDrawer.panelItem) ? dashboardDrawer.footerMaskTarget : null
                }
                Region {
                    item: visualWindow._ifShown(controlCenterDrawer.panelItem)
                }
                Region {
                    item: visualWindow._ifShown(systemDrawer.panelItem)
                }
                Region {
                    item: visualWindow._ifShown(terminalDrawer.panelItem)
                }
                Region {
                    item: visualWindow._ifShown(dock.panelItem)
                }
                Region {
                    item: visualWindow._ifShown(osd.panelItem)
                }
                Region {
                    item: visualWindow._ifShown(notificationPopup.panelItem)
                }
                Region {
                    width: overviewLoader.shouldBeActive ? visualWindow.width : 0
                    height: overviewLoader.shouldBeActive ? visualWindow.height : 0
                }
                Region {
                    item: ShellState.activePopupItems.length > 0 ? ShellState.activePopupItems[0] : null
                }
                Region {
                    item: ShellState.activePopupItems.length > 1 ? ShellState.activePopupItems[1] : null
                }
                Region {
                    item: ShellState.activePopupItems.length > 2 ? ShellState.activePopupItems[2] : null
                }
                Region {
                    item: ShellState.activePopupItems.length > 3 ? ShellState.activePopupItems[3] : null
                }
                Region {
                    item: ShellState.activePopupItems.length > 4 ? ShellState.activePopupItems[4] : null
                }
                Region {
                    item: ShellState.activePopupItems.length > 5 ? ShellState.activePopupItems[5] : null
                }
                // The whole screen, while the desktop widgets are arranged.
                Region {
                    width: visualWindow._editingHere ? visualWindow.width : 0
                    height: visualWindow._editingHere ? visualWindow.height : 0
                }
                // Desktop widgets, while they can be seen.
                Region {
                    item: visualWindow._desktopWidget(0)
                }
                Region {
                    item: visualWindow._desktopWidget(1)
                }
                Region {
                    item: visualWindow._desktopWidget(2)
                }
                Region {
                    item: visualWindow._desktopWidget(3)
                }
                Region {
                    item: borderBezels.topBorderItem
                }
                Region {
                    item: borderBezels.bottomBorderItem
                }
                Region {
                    item: borderBezels.leftBorderItem
                }
                Region {
                    item: borderBezels.rightBorderItem
                }
            }
        }

        // ---------------------------------------------------------
        // 3. The bare desktop, for the right click that opens its menu
        // ---------------------------------------------------------
        DesktopClickLayer {
            screen: rootScope.screen
        }

        // ---------------------------------------------------------
        // 4. Reservation windows (bar height + bezel margins)
        // ---------------------------------------------------------
        ExclusionZones {
            screen: rootScope.screen
            barHeight: rootScope.barSize
            bezelSize: rootScope.bezelSize
        }
    }
}
