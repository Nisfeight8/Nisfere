pragma Singleton

import QtQuick
import Quickshell
import Quickshell.Io
import Quickshell.Wayland

// nisfere-wm's side of Compositor, where everything here is described. It sends
// its whole state down a socket whenever that changes, and takes actions on it
// (see its src/ipc.rs). Its settings it has from the daemon, in a file:
// templates/nisfere-wm.toml.template.
Singleton {
    id: root

    signal configReloaded
    signal screenPlugged
    signal keyboardLayoutChanged(string name)

    // ── The socket ───────────────────────────────────────────────────
    readonly property string _display: (Quickshell.env("WAYLAND_DISPLAY") ?? "").split("/").pop()

    Socket {
        id: socket
        path: Paths.runtime + "/nisfere-wm-" + root._display + ".sock"
        connected: true
        parser: SplitParser {
            onRead: line => root._hear(line)
        }
    }
    // The shell can be up before nisfere-wm is, and nisfere-wm can start again.
    Timer {
        interval: 500
        repeat: true
        running: !socket.connected
        onTriggered: socket.connected = true
    }

    function _hear(line) {
        let message;
        try {
            message = JSON.parse(line);
        } catch (e) {
            console.warn("NisfereWmData: can't read what nisfere-wm sent:", e);
            return;
        }
        if (message.error)
            console.warn("NisfereWmData:", message.error);
        else if (message.shortcuts)
            _listed(message.shortcuts);
        else if (message.setup)
            _gotSetup(message.setup);
        else if (message.version === 1)
            _update(message);
        else if (message.version)
            console.warn("NisfereWmData: this shell doesn't know version", message.version, "of nisfere-wm's state");
    }
    function _send(action) {
        if (!socket.connected)
            return;
        socket.write(JSON.stringify(action) + "\n");
        socket.flush();
    }

    // ── The state ────────────────────────────────────────────────────
    property var _state: ({
            screens: [],
            windows: [],
            focused: null,
            focused_screen: null
        })

    // What is shown stays the same object while it changes, so the lists
    // that show it keep their rows.
    readonly property QtObject monitors: QtObject {
        property var values: []
    }
    readonly property QtObject workspaces: QtObject {
        property var values: []
    }
    // The scratchpad is workspace 0 there, and here what Hyprland calls it.
    readonly property string _scratchpad: "special:magic"
    readonly property bool canTear: _state.screens.some(s => s.tearing !== undefined)
    readonly property int focusedWorkspaceId: _state.screens.find(s => s.name === _state.focused_screen)?.workspace ?? -1
    property var _workspaceObjects: ({}) // number → the object in workspaces
    property var _windowObjects: ({}) // id → the object in a workspace's toplevels

    Component {
        id: listComponent
        QtObject {
            property var values: []
        }
    }
    function _workspace(number) {
        if (!_workspaceObjects[number])
            _workspaceObjects[number] = {
                id: number,
                name: String(number),
                toplevels: listComponent.createObject(root),
                activate: () => root.focusWorkspace(number)
            };
        return _workspaceObjects[number];
    }
    // Sets it only when something in it is another object.
    function _fill(list, values) {
        if (values.length !== list.values.length || values.some((v, i) => v !== list.values[i]))
            list.values = values;
    }

    Component {
        id: windowComponent
        QtObject {
            property string address
            property string title
            property bool activated
            property var lastIpcObject
            readonly property var wayland: root._toplevels[address] ?? null
        }
    }

    function _update(state) {
        const screens = JSON.stringify(state.screens) !== JSON.stringify(_state.screens);
        const plugged = state.screens.map(s => s.name).join() !== _state.screens.map(s => s.name).join();
        const settings = state.config !== _state.config;
        const layout = _state.keyboard && state.keyboard.layout !== _state.keyboard.layout;
        _state = state;
        if (settings)
            configReloaded();
        if (layout)
            keyboardLayoutChanged(state.keyboard.names[state.keyboard.layout] ?? "");
        const waiting = _forKeyboard;
        _forKeyboard = [];
        for (const done of waiting)
            done(_devices());

        const objects = {};
        for (const w of state.windows) {
            const object = _windowObjects[w.id] ?? windowComponent.createObject(root, {
                address: w.id
            });
            object.title = w.title;
            object.activated = w.id === state.focused;
            if (object.lastIpcObject?.class !== w.app_id)
                object.lastIpcObject = {
                    class: w.app_id
                };
            objects[w.id] = object;
        }
        const gone = Object.keys(_windowObjects).filter(id => !(id in objects)).map(id => _windowObjects[id]);
        _windowObjects = objects;
        const numbers = new Set([...state.screens, ...state.windows].map(x => x.workspace));
        numbers.delete(0);
        const shown = [...numbers].sort((a, b) => a - b).map(n => _workspace(n));
        for (const workspace of Object.values(_workspaceObjects))
            _fill(workspace.toplevels, state.windows.filter(w => w.workspace === workspace.id).map(w => objects[w.id]));
        _fill(workspaces, shown);
        for (const object of gone)
            object.destroy();

        if (screens)
            monitors.values = state.screens.map((s, i) => ({
                        id: i,
                        name: s.name,
                        x: s.x,
                        y: s.y,
                        width: s.width,
                        height: s.height,
                        lastIpcObject: {
                            reserved: s.reserved
                        },
                        activeWorkspace: _workspace(s.workspace)
                    }));
        if (plugged)
            screenPlugged();
    }

    readonly property var windowList: _state.windows.map(w => ({
                address: w.id,
                class: w.app_id,
                title: w.title,
                at: [w.x, w.y],
                size: [w.width, w.height],
                // Where the overview draws it: some of it can be off the screen.
                overview: w.overview,
                workspace: {
                    id: w.workspace,
                    name: w.workspace === 0 ? _scratchpad : String(w.workspace)
                },
                mapped: true,
                floating: w.floating,
                focusHistoryID: w.id === _state.focused ? 0 : 1
            }))
    readonly property var windowByAddress: {
        const byAddress = {};
        for (const w of windowList)
            byAddress[w.address] = w;
        return byAddress;
    }
    readonly property var monitorSpecialWorkspaceByName: {
        const open = {};
        for (const s of _state.screens)
            open[s.name] = s.scratchpad ? _scratchpad : "";
        return open;
    }

    // ── Which screen ─────────────────────────────────────────────────
    // The windows that show there.
    function _windowsOn(screenName) {
        const screen = _state.screens.find(s => s.name === screenName);
        return screen ? _state.windows.filter(w => w.workspace === screen.workspace || w.workspace === 0 && screen.scratchpad) : [];
    }
    readonly property var focusedMonitor: monitors.values.find(m => m.name === _state.focused_screen) ?? monitors.values[0] ?? null
    readonly property bool anyScreenShowingWallpaper: _state.screens.some(s => isShowingWallpaper(s.name))

    function activeWindowForScreen(screenName) {
        const windows = _windowsOn(screenName);
        const window = windows.find(w => w.id === _state.focused) ?? windows[0];
        return window ? _windowObjects[window.id] ?? null : null;
    }
    function hasFullscreenOnScreen(screenName) {
        return _windowsOn(screenName).some(w => w.fullscreen);
    }
    function isShowingWallpaper(screenName) {
        return _windowsOn(screenName).length === 0;
    }

    // ── Quickshell's own windows ─────────────────────────────────────
    // id → the same window in ToplevelManager, which can show a picture of
    // it. River doesn't give those an id, so they are told apart by app and
    // title; two with both the same can change places, and look the same.
    readonly property var _toplevels: {
        const left = [...ToplevelManager.toplevels.values];
        const found = {};
        for (const w of _state.windows) {
            const i = left.findIndex(t => t.appId === w.app_id && t.title === w.title);
            if (i >= 0)
                found[w.id] = left.splice(i, 1)[0];
        }
        return found;
    }
    function addressOf(toplevel) {
        return Object.keys(_toplevels).find(id => _toplevels[id] === toplevel) ?? "";
    }

    // ── Reading once ─────────────────────────────────────────────────
    function readActiveWindowArea(done) {
        const w = _state.windows.find(w => w.id === _state.focused);
        done(w ? {
            x: w.x,
            y: w.y,
            width: w.width,
            height: w.height
        } : null);
    }
    // As hyprctl has them. The ones that are off are here too.
    property var _forMonitors: []
    function readMonitors(done) {
        if (!socket.connected) {
            done(null);
            return;
        }
        _forMonitors.push(done);
        _send({
            ask: "screens"
        });
    }
    function _gotSetup(screens) {
        const monitors = screens.map((s, i) => ({
                    id: i,
                    name: s.name,
                    description: s.description,
                    make: s.make,
                    model: s.model,
                    width: s.mode?.[0] ?? 0,
                    height: s.mode?.[1] ?? 0,
                    refreshRate: (s.mode?.[2] ?? 0) / 1000,
                    x: s.x,
                    y: s.y,
                    scale: s.scale,
                    transform: s.transform,
                    disabled: !s.on,
                    mirrorOf: "none",
                    vrr: s.adaptive_sync,
                    availableModes: s.modes.map(m => `${m[0]}x${m[1]}@${(m[2] / 1000).toFixed(2)}Hz`)
                }));
        const waiting = _forMonitors;
        _forMonitors = [];
        for (const done of waiting)
            done(monitors);
    }
    // As hyprctl has them, with the keys spelled as in keybinds.lua, so that
    // a changed shortcut is the same one in the settings of both.
    property var _waiting: []
    function readBinds(done) {
        if (!socket.connected) {
            done(null);
            return;
        }
        _waiting.push(done);
        _send({
            ask: "shortcuts"
        });
    }
    readonly property var _spelling: ({
            "Left": "left",
            "Right": "right",
            "Up": "up",
            "Down": "down",
            "minus": "Minus",
            "equal": "Equal",
            "space": "SPACE"
        })
    readonly property var _buttons: ({
            "Left": "mouse:272",
            "Right": "mouse:273",
            "Middle": "mouse:274"
        })
    readonly property var _masks: ({
            "Super": 64,
            "Ctrl": 4,
            "Alt": 8,
            "Shift": 1
        })
    function _listed(shortcuts) {
        const binds = shortcuts.map(s => {
            const parts = s.keys.split("+");
            const key = parts.pop();
            const tap = key === "Super";
            return {
                modmask: tap ? _masks.Super : parts.reduce((mask, m) => mask | _masks[m], 0),
                key: tap ? "SUPER_L" : s.mouse ? _buttons[key] : _spelling[key] ?? key,
                keycode: 0,
                mouse: s.mouse,
                submap: "",
                description: s.description,
                dispatcher: ""
            };
        });
        const waiting = _waiting;
        _waiting = [];
        for (const done of waiting)
            done(binds);
    }
    // Its keyboards all have the same layouts, and the same one in use. When
    // the shell starts it can be here before the first state is.
    property var _forKeyboard: []
    function readDevices(done) {
        if (_state.keyboard)
            done(_devices());
        else
            _forKeyboard.push(done);
    }
    function _devices() {
        const keyboard = _state.keyboard;
        return {
            keyboards: [
                {
                    main: true,
                    layout: keyboard.layouts.join(","),
                    active_keymap: keyboard.names[keyboard.layout] ?? ""
                }
            ]
        };
    }

    // ── Doing ────────────────────────────────────────────────────────
    function focusWindow(address) {
        _send({
            action: "focus",
            window: address
        });
    }
    function closeWindow(address) {
        _send({
            action: "close",
            window: address
        });
    }
    function focusWorkspace(workspace) {
        _send({
            action: "focus-workspace",
            workspace: Number(workspace)
        });
    }
    function moveWindow(address, workspace) {
        if (workspace === _scratchpad) {
            _send({
                action: "move-to-scratchpad",
                window: address
            });
            return;
        }
        _send({
            action: "move-to-workspace",
            workspace: Number(workspace),
            window: address,
            follow: false
        });
    }
    function toggleSpecialWorkspace(name) {
        _send({
            action: "toggle-scratchpad"
        });
    }
    function setScreensOn(on) {
        _send({
            action: on ? "screens-on" : "screens-off"
        });
    }
    // There is only the one without shortcuts, to press the keys of a new one.
    // It ends by itself if the shell goes away.
    function enterSubmap(name) {
        _send({
            ask: "pause-shortcuts"
        });
    }
    function resetSubmap() {
        _send({
            ask: "resume-shortcuts"
        });
    }
    function leaveSubmap(name) {
    }
    function switchKeyboardLayout(which) {
        _send(which === "next" ? {
            action: "next-layout"
        } : {
            action: "set-layout",
            layout: String(Number(which) + 1) // counted from 1 there
        });
    }
    function endSession() {
        _send({
            action: "quit"
        });
    }
    // It reads its settings again by itself.
    function reload() {
    }
    // Until it reads its settings again: those have the ones that are kept.
    function setMonitors(configs) {
        const screens = {};
        for (const c of configs)
            screens[c.name] = c.enabled ? {
                mode: `${c.width}x${c.height}@${c.refresh}`,
                position: [c.x, c.y],
                scale: c.scale,
                rotation: c.transform % 4 * 90,
                flipped: c.transform >= 4,
                // Left out when undefined, for one that doesn't know it.
                adaptive_sync: c.vrr
            } : {
                on: false
            };
        _send({
            action: "set-screens",
            screens: screens
        });
    }
}
