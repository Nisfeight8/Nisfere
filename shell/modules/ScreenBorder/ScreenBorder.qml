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
        readonly property real topBarHeight: Theme.scaledBarHeight(screen)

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

            // The terminal takes Exclusive focus only for a moment, so it
            // can be typed into right after its shortcut opens it, and
            // then drops to OnDemand so other windows can take the
            // keyboard back while it stays open.
            readonly property bool terminalOpenHere: _isActiveScreen && ShellState.terminalOpened
            property bool terminalGrab: false
            onTerminalOpenHereChanged: {
                terminalGrab = terminalOpenHere;
                if (terminalOpenHere)
                    terminalGrabTimer.restart();
                else
                    terminalGrabTimer.stop();
            }
            Timer {
                id: terminalGrabTimer
                interval: 150
                onTriggered: visualWindow.terminalGrab = false
            }

            readonly property bool needsExclusiveFocus: _isActiveScreen && (ShellState.overviewOpen || terminalGrab || ShellState.dashboardWantsExclusiveFocus)
            readonly property bool needsOnDemandFocus: _isActiveScreen && (terminalOpenHere || ShellState.dashboardWantsOnDemandFocus || ShellState.controlCenterWantsOnDemandFocus)

            readonly property var _monitorData: screen ? HyprlandData.monitors.values.find(m => m.name === screen.name) : null

            readonly property bool hasFullscreen: screen ? HyprlandData.hasFullscreenOnScreen(screen.name) : false
            readonly property bool showingWallpaper: screen ? HyprlandData.isShowingWallpaper(screen.name) : false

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
            readonly property bool hasMonitorToLeft: _monitorData ? HyprlandData.monitors.values.some(m => m.name !== _monitorData.name && Math.abs((m.x + m.width) - _monitorData.x) < 2 && _yOverlaps(m)) : false
            readonly property bool hasMonitorToRight: _monitorData ? HyprlandData.monitors.values.some(m => m.name !== _monitorData.name && Math.abs(m.x - (_monitorData.x + _monitorData.width)) < 2 && _yOverlaps(m)) : false
            readonly property bool hasMonitorAbove: _monitorData ? HyprlandData.monitors.values.some(m => m.name !== _monitorData.name && Math.abs((m.y + m.height) - _monitorData.y) < 2 && _xOverlaps(m)) : false
            readonly property bool hasMonitorBelow: _monitorData ? HyprlandData.monitors.values.some(m => m.name !== _monitorData.name && Math.abs(m.y - (_monitorData.y + _monitorData.height)) < 2 && _xOverlaps(m)) : false

            WlrLayershell.keyboardFocus: needsExclusiveFocus ? WlrKeyboardFocus.Exclusive : (needsOnDemandFocus ? WlrKeyboardFocus.OnDemand : WlrKeyboardFocus.None)
            WlrLayershell.namespace: "nisfere-shell" // for the blur rule in decoration.lua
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
                triggerHovered: borderBezels.topHovered
            }
            ControlCenter {
                id: controlCenterDrawer
                z: 10
                screen: visualWindow.screen
                visible: !visualWindow.hasFullscreen
                triggerHovered: borderBezels.rightHovered
            }
            SystemDrawer {
                id: systemDrawer
                z: 10
                screen: visualWindow.screen
                visible: !visualWindow.hasFullscreen
                triggerHovered: borderBezels.leftHovered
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
                triggerHovered: borderBezels.bottomHovered || dock.contextMenuOpen
            }
            Loader {
                id: wallpaperOverlayLoader
                anchors.fill: parent
                active: visualWindow.showingWallpaper
                // It is part of the same surface, so Hyprland can't blur it
                // behind a see-through panel: out of the way instead.
                readonly property bool _covered: visualWindow._isActiveScreen && (ShellState.dashboardOpened || ShellState.controlCenterOpened || ShellState.systemDrawerOpened || ShellState.terminalOpened || ShellState.overviewOpen)
                opacity: _covered && StyleSettings.widgetOpacity < 1 ? 0 : 1
                Behavior on opacity {
                    Anim {
                        type: Anim.FastEffects
                    }
                }
                sourceComponent: Component {
                    WallpaperOverlay {}
                }
            }
            // ── Border bezels + hover detection ──
            BorderBezels {
                id: borderBezels
                visible: !visualWindow.hasFullscreen
                topBarHeight: rootScope.topBarHeight
                panels: [dashboardDrawer.panelItem, controlCenterDrawer.panelItem, systemDrawer.panelItem, terminalDrawer.panelItem, dock.panelItem, osd.panelItem, notificationPopup.panelItem, ...ShellState.visiblePopupItems.filter(p => p.hostWindow === visualWindow)]
            }

            Connections {
                target: borderBezels
                function onTopHoveredChanged() {
                    if (!visualWindow.screen)
                        return;
                    if (borderBezels.topHovered && !dashboardDrawer.toggleOnHover)
                        return; // dashboard uses toggleOnHover:false, ignore hover-open here
                    if (borderBezels.topHovered && !visualWindow.hasMonitorAbove)
                        ShellState.openDashboardTabs(visualWindow.screen.name);
                }
                // Terminal is keyboard-triggered only now (see
                // IpcHandlers.qml's "terminal" IPC target +
                // keybinds.lua's SUPER+grave) — freed the bottom edge
                // for the Dock's own hover trigger below.
                //
                // Gated on !terminalDrawer.opened so hovering the
                // bottom edge while the terminal is already open
                // (covering that same screen area) doesn't ALSO pop
                // the Dock up underneath/over it — the two share the
                // same edge but are mutually exclusive triggers.
                function onBottomHoveredChanged() {
                    if (!visualWindow.screen)
                        return;
                    if (borderBezels.bottomHovered && dock.toggleOnHover && !terminalDrawer.opened && !visualWindow.hasMonitorBelow)
                        ShellState.openDock(visualWindow.screen.name);
                }
                function onLeftHoveredChanged() {
                    if (!visualWindow.screen)
                        return;
                    if (borderBezels.leftHovered && systemDrawer.toggleOnHover && !visualWindow.hasMonitorToLeft)
                        ShellState.openSystemDrawer(visualWindow.screen.name);
                }
                function onRightHoveredChanged() {
                    if (!visualWindow.screen)
                        return;
                    if (borderBezels.rightHovered && controlCenterDrawer.toggleOnHover && !visualWindow.hasMonitorToRight)
                        ShellState.openControlCenter(visualWindow.screen.name);
                }
            }

            // ── Mask ──────────────────────────────────────────────
            // Only what is on screen takes the pointer. A region follows its
            // item even while that is hidden, and a closed panel that floats
            // is still right where it opens.
            function _ifShown(panel) {
                return panel && panel.visible && panel.opacity > 0 ? panel : null;
            }
            mask: Region {
                Region {
                    width: visualWindow.width
                    // Without the gap below the islands.
                    height: rootScope.topBarHeight - (Theme.floatingBar ? Theme.edgeGap : 0)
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
        // 3. Reservation windows (bar height + bezel margins)
        // ---------------------------------------------------------
        ExclusionZones {
            screen: rootScope.screen
            barHeight: rootScope.topBarHeight
            bezelSize: rootScope.bezelSize
        }
    }
}
