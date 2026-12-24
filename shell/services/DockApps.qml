pragma Singleton
import QtQuick
import Quickshell
import Quickshell.Hyprland

// What the dock shows: the apps pinned to it, in their order, then the
// open ones that aren't (if that is on), each with its windows.
//
// Pins are desktop entry ids ("firefox"), kept in the shell's settings
// ("dockPins") and set in Settings > Dock or from the dock's own menu. They
// are their own list: the launcher's favorites (its star) are another.
Singleton {
    id: root

    // ── Pins ─────────────────────────────────────────────────────────
    // Before any pin is saved, the dock starts from the launcher's
    // favorites, which it used to share: nothing goes missing. They're
    // kept by name there, so each is found by its name.
    readonly property var _fromFavorites: AppUsageService.favorites.map(name => {
        const entry = DesktopEntries.applications.values.find(e => e.name === name);
        return entry ? entry.id : "";
    }).filter((id, i, all) => id !== "" && all.indexOf(id) === i)
    readonly property var _saved: ThemeState.shell.dockPins ?? _fromFavorites

    // A change shows at once; the daemon takes a moment to save it.
    property var _wanted: null
    readonly property var pins: _wanted ?? _saved
    on_SavedChanged: {
        if (_wanted !== null && JSON.stringify(_saved) === JSON.stringify(_wanted))
            _wanted = null;
    }
    Timer {
        id: _wantedTimeout
        interval: 5000
        onTriggered: root._wanted = null
    }

    function setPins(list) {
        _wanted = list;
        _wantedTimeout.restart();
        ThemeActions.setSetting("dockPins", list, "shell");
    }
    function isPinned(id) {
        return id !== "" && pins.includes(id);
    }
    function pin(id) {
        if (id !== "" && !isPinned(id))
            setPins(pins.concat([id]));
    }
    function unpin(id) {
        if (isPinned(id))
            setPins(pins.filter(p => p !== id));
    }
    function togglePin(id) {
        isPinned(id) ? unpin(id) : pin(id);
    }
    // One place towards the start (-1) or the end (+1).
    function move(id, delta) {
        const list = pins.slice();
        const from = list.indexOf(id), to = from + delta;
        if (from < 0 || to < 0 || to >= list.length)
            return;
        list.splice(from, 1);
        list.splice(to, 0, id);
        setPins(list);
    }

    property bool _showRunningWanted: true
    property bool _showRunningPending: false
    readonly property bool showRunning: _showRunningPending ? _showRunningWanted : (ThemeState.shell.dockShowRunning ?? true)
    function setShowRunning(on) {
        _showRunningWanted = on;
        _showRunningPending = true;
        _showRunningTimeout.restart();
        ThemeActions.setSetting("dockShowRunning", on, "shell");
    }
    Timer {
        id: _showRunningTimeout
        interval: 5000
        onTriggered: root._showRunningPending = false
    }
    Connections {
        target: ThemeState
        function onShellChanged() {
            if ((ThemeState.shell.dockShowRunning ?? true) === root._showRunningWanted)
                root._showRunningPending = false;
        }
    }

    // ── Apps ─────────────────────────────────────────────────────────
    function entryOf(id) {
        return id !== "" ? DesktopEntries.byId(id) : null;
    }
    function iconOf(entry) {
        return entry ? DesktopEntryService.resolveIconPath(entry.icon, entry.id) : "";
    }

    // Open windows by app: { key: { entry, windows } }. The key is the
    // entry's id, or "class:<class>" for windows no app owns.
    readonly property var _running: {
        const groups = {};
        for (const w of HyprlandData.windowList) {
            if (!w.mapped)
                continue;
            const entry = DesktopEntryService.lookup(w.class);
            const key = entry ? entry.id : "class:" + w.class;
            if (!groups[key])
                groups[key] = {
                    entry: entry,
                    name: entry ? entry.name : w.class,
                    windows: []
                };
            groups[key].windows.push(w);
        }
        return groups;
    }

    // [{ key, id, entry, name, iconPath, windows, focused, pinned }]
    readonly property var items: {
        const items = [];
        const make = (key, entry, name, windows) => ({
                    key: key,
                    id: entry ? entry.id : "",
                    entry: entry,
                    name: name,
                    iconPath: iconOf(entry),
                    windows: windows,
                    focused: windows.some(w => w.focusHistoryID === 0),
                    pinned: entry !== null && isPinned(entry.id)
                });
        // Pinned ones that are installed; one that is gone waits in Settings.
        for (const id of pins) {
            const entry = entryOf(id);
            if (entry)
                items.push(make(id, entry, entry.name, _running[id]?.windows ?? []));
        }
        if (showRunning)
            for (const key in _running)
                if (!pins.includes(key))
                    items.push(make(key, _running[key].entry, _running[key].name, _running[key].windows));
        return items;
    }

    // ── Doing ────────────────────────────────────────────────────────
    function launch(item) {
        if (!item.entry)
            return;
        item.entry.execute();
        AppUsageService.recordLaunch(item.entry.name);
    }
    function focusWindow(win) {
        Hyprland.dispatch(`hl.dsp.focus({ window = "address:${win.address}" })`);
    }
    function closeWindow(win) {
        Hyprland.dispatch(`hl.dsp.window.close({ window = "address:${win.address}" })`);
    }

    // A click: start it, bring its window, or go round its windows.
    property var _cycle: ({})
    function activate(item) {
        if (item.windows.length === 0) {
            launch(item);
            return;
        }
        if (item.windows.length === 1) {
            focusWindow(item.windows[0]);
            return;
        }
        const next = ((_cycle[item.key] ?? -1) + 1) % item.windows.length;
        const cycle = Object.assign({}, _cycle);
        cycle[item.key] = next;
        _cycle = cycle;
        focusWindow(item.windows[next]);
    }
}
