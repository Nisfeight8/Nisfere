pragma Singleton

import QtQuick
import Quickshell

// The windows, workspaces and screens, and what can be done with them,
// whichever compositor the shell runs in. The rest of the shell uses only
// this. Behind it is one of:
//
// - HyprlandData, in Hyprland
// - NisfereWmData, in river with nisfere-wm as its window manager
//
// Both have everything that is here, in the shape Hyprland gives it.
Singleton {
    id: root

    // Hyprland sets it for everything it starts.
    readonly property bool onHyprland: (Quickshell.env("HYPRLAND_INSTANCE_SIGNATURE") ?? "") !== ""
    // Only the one in use is ever loaded.
    readonly property var _backend: onHyprland ? HyprlandData : NisfereWmData

    // Whether it can show a game's frames at once: a nisfere-wm before 0.5.0
    // doesn't know of that.
    readonly property bool canTear: _backend.canTear

    // A shell being tried next to the real desktop (try-wm.sh).
    // It leaves alone what belongs to the whole computer, which the real
    // one takes care of: sleep, the night light, the battery's warnings.
    readonly property bool nested: Quickshell.env("NISFERE_NESTED") === "1"
    // In such a window nisfere-wm has Alt in place of Super, which the real one
    // keeps. Not when it is tried from a text console.
    readonly property bool altIsSuper: Quickshell.env("NISFERE_WM_NESTED") === "1"

    // ── What there is ────────────────────────────────────────────────
    // { values: [{ id, name, x, y, width, height, activeWorkspace }] }
    readonly property var monitors: _backend.monitors
    // Those with windows, and those that show:
    // { values: [{ id, name, toplevels, activate() }] }
    readonly property var workspaces: _backend.workspaces
    // The one in use, on the focused monitor; -1 for none.
    readonly property int focusedWorkspaceId: _backend.focusedWorkspaceId
    readonly property var focusedMonitor: _backend.focusedMonitor
    // [{ address, class, title, at, size, workspace, mapped, floating,
    //    focusHistoryID }], also by address.
    readonly property var windowList: _backend.windowList
    readonly property var windowByAddress: _backend.windowByAddress
    // screen name → the special workspace showing on it, "" for none
    readonly property var monitorSpecialWorkspaceByName: _backend.monitorSpecialWorkspaceByName
    readonly property bool anyScreenShowingWallpaper: _backend.anyScreenShowingWallpaper

    // The compositor has read its config again.
    signal configReloaded
    // A screen was plugged in or taken away.
    signal screenPlugged
    // The keyboard's layout changed, with the new one's full name.
    signal keyboardLayoutChanged(string name)

    Connections {
        target: root._backend
        function onConfigReloaded() {
            root.configReloaded();
        }
        function onScreenPlugged() {
            root.screenPlugged();
        }
        function onKeyboardLayoutChanged(name) {
            root.keyboardLayoutChanged(name);
        }
    }

    // The window in use on a screen, with title, activated, wayland and
    // lastIpcObject.class; null when there is none.
    function activeWindowForScreen(screenName) {
        return _backend.activeWindowForScreen(screenName);
    }
    function hasFullscreenOnScreen(screenName) {
        return _backend.hasFullscreenOnScreen(screenName);
    }
    function isShowingWallpaper(screenName) {
        return _backend.isShowingWallpaper(screenName);
    }
    // The address of a window from Quickshell's ToplevelManager.
    function addressOf(toplevel) {
        return _backend.addressOf(toplevel);
    }

    // ── Reading once ─────────────────────────────────────────────────
    // Each calls done(data), with null when it can't be read.
    function readMonitors(done) {
        _backend.readMonitors(done);
    }
    function readBinds(done) {
        _backend.readBinds(done);
    }
    function readDevices(done) {
        _backend.readDevices(done);
    }
    function readActiveWindowArea(done) {
        _backend.readActiveWindowArea(done);
    }

    // ── Doing ────────────────────────────────────────────────────────
    function focusWindow(address) {
        _backend.focusWindow(address);
    }
    function closeWindow(address) {
        _backend.closeWindow(address);
    }
    function moveWindow(address, workspace) {
        _backend.moveWindow(address, workspace);
    }
    function focusWorkspace(workspace) {
        _backend.focusWorkspace(workspace);
    }
    function toggleSpecialWorkspace(name) {
        _backend.toggleSpecialWorkspace(name);
    }
    function setScreensOn(on) {
        _backend.setScreensOn(on);
    }
    function enterSubmap(name) {
        _backend.enterSubmap(name);
    }
    function resetSubmap() {
        _backend.resetSubmap();
    }
    function leaveSubmap(name) {
        _backend.leaveSubmap(name);
    }
    function switchKeyboardLayout(which) {
        _backend.switchKeyboardLayout(which);
    }
    function reload() {
        _backend.reload();
    }
    // Closes the windows, and goes back to the login.
    function endSession() {
        _backend.endSession();
    }
    function setMonitors(configs) {
        _backend.setMonitors(configs);
    }
}
