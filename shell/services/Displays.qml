pragma Singleton
import QtQuick
import Quickshell
import Quickshell.Hyprland
import Quickshell.Io

// The screens, for Settings > Displays: what Hyprland has now, a copy that
// the tab changes, and putting that copy in place.
//
// A change is tried at once and taken back after 15 seconds unless it is
// kept, so a screen left black fixes itself. Kept ones are saved in the
// hyprland settings ("monitors": by description, or by name for screens
// without one), which variables.lua passes to monitors.lua.
Singleton {
    id: root

    // As Hyprland has them: [{ name, description, key, output, modes, ... }]
    property var monitors: []
    // The copy being changed: [config], see _configOf().
    property var draft: []
    readonly property bool dirty: JSON.stringify(draft) !== JSON.stringify(monitors.map(m => _configOf(m)))

    // Saved ones: { key: { output, mode, position, scale, transform, disabled, mirror } }
    readonly property var saved: ThemeState.hyprland.monitors ?? ({})

    // Waiting for Keep, with the configs to go back to.
    property var _before: null
    property int countdown: 0
    readonly property bool confirming: _before !== null

    property string message: ""
    property bool messageIsError: false

    function refresh() {
        reader.running = true;
    }
    Component.onCompleted: refresh()

    Process {
        id: reader
        command: ["hyprctl", "monitors", "all", "-j"]
        stdout: StdioCollector {
            onStreamFinished: {
                try {
                    root._read(JSON.parse(text));
                } catch (e) {
                    console.warn("Displays: can't read the screens:", e);
                }
            }
        }
    }
    Connections {
        target: Hyprland
        function onRawEvent(event) {
            if (["monitoradded", "monitoraddedv2", "monitorremoved", "monitorremovedv2", "configreloaded"].includes(event.name))
                _refreshSoon.restart();
        }
    }
    Timer {
        id: _refreshSoon
        interval: 300
        onTriggered: root.refresh()
    }

    // Text that can go inside a Lua string as it is.
    function _luaSafe(text) {
        return text !== "" && !/["'\\\n\r]/.test(text);
    }
    // "1920x1080@60.00Hz" → { width, height, refresh: "60.00" }
    function _parseMode(mode) {
        const m = /^(\d+)x(\d+)@([\d.]+)/.exec(mode);
        return m ? {
            width: +m[1],
            height: +m[2],
            refresh: (+m[3]).toFixed(2)
        } : null;
    }

    function _read(list) {
        const byId = {};
        for (const m of list)
            byId[m.id] = m.name;
        // Hyprland run inside another one has that one's window as a screen
        // too: not one to set up.
        const monitors = list.filter(m => !m.name.startsWith("WAYLAND-") || list.length === 1).map(m => {
            const description = (m.description ?? "").trim();
            const byDescription = description !== "" && _luaSafe(description);
            const modes = (m.availableModes ?? []).map(_parseMode).filter(x => x !== null);
            // Some screens (virtual ones, a mode forced in the config) run
            // at a mode their list doesn't have: it still is one to pick.
            if (!m.disabled && !modes.some(x => x.width === m.width && x.height === m.height))
                modes.push({
                    width: m.width,
                    height: m.height,
                    refresh: (+m.refreshRate).toFixed(2)
                });
            // The refresh it runs at, as one of its own modes says it.
            const here = modes.filter(x => x.width === m.width && x.height === m.height);
            const nearest = here.sort((a, b) => Math.abs(a.refresh - m.refreshRate) - Math.abs(b.refresh - m.refreshRate))[0];
            return {
                name: m.name,
                description: description,
                key: byDescription ? description : m.name,
                output: byDescription ? "desc:" + description : m.name,
                make: m.make ?? "",
                model: m.model ?? "",
                modes: modes,
                width: m.width,
                height: m.height,
                refresh: nearest ? nearest.refresh : (+m.refreshRate).toFixed(2),
                x: m.x,
                y: m.y,
                scale: m.scale,
                transform: m.transform,
                disabled: m.disabled,
                mirror: m.mirrorOf !== undefined && m.mirrorOf !== "none" && byId[m.mirrorOf] ? byId[m.mirrorOf] : ""
            };
        });
        monitors.sort((a, b) => a.x - b.x || a.y - b.y || a.name.localeCompare(b.name));
        root.monitors = monitors;
        if (!confirming)
            draft = monitors.map(m => _configOf(m));
    }

    // What can be changed for one screen.
    function _configOf(m) {
        return {
            name: m.name,
            enabled: !m.disabled,
            width: m.width,
            height: m.height,
            refresh: m.refresh,
            x: m.x,
            y: m.y,
            scale: Math.round(m.scale * 1e6) / 1e6,
            transform: m.transform,
            mirror: m.mirror
        };
    }
    function monitorOf(name) {
        return monitors.find(m => m.name === name) ?? null;
    }
    function draftOf(name) {
        return draft.find(c => c.name === name) ?? null;
    }

    // Size on the desktop: the mode through the scale, turned on its side
    // by a 90° or 270° rotation.
    function logicalSize(c) {
        const w = Math.round(c.width / c.scale), h = Math.round(c.height / c.scale);
        return c.transform % 2 === 1 ? {
            width: h,
            height: w
        } : {
            width: w,
            height: h
        };
    }
    // Scales that give a whole number of pixels both ways, as Hyprland wants.
    function scalesFor(width, height) {
        return [1, 1.25, 1.333333, 1.5, 1.6, 1.666667, 1.75, 2, 2.25, 2.5, 3].filter(s => {
            const w = width / s, h = height / s;
            return Math.abs(w - Math.round(w)) < 0.01 && Math.abs(h - Math.round(h)) < 0.01;
        });
    }

    // ── Changing the copy ────────────────────────────────────────────
    function change(name, values) {
        draft = draft.map(c => c.name === name ? Object.assign({}, c, values) : c);
        // A new size can leave a gap or an overlap: put it back against the others.
        if ("width" in values || "scale" in values || "transform" in values || "enabled" in values || "mirror" in values)
            _tidy();
    }
    function setMode(name, width, height) {
        const m = monitorOf(name);
        const rates = m.modes.filter(x => x.width === width && x.height === height).map(x => x.refresh).sort((a, b) => b - a);
        const c = draftOf(name);
        const scales = scalesFor(width, height);
        change(name, {
            width: width,
            height: height,
            refresh: rates.includes(c.refresh) ? c.refresh : rates[0],
            scale: scales.includes(c.scale) ? c.scale : 1
        });
    }
    function discard() {
        draft = monitors.map(m => _configOf(m));
    }

    // The screens on the desktop: on, and not showing another one.
    function _placed(configs) {
        return configs.filter(c => c.enabled && c.mirror === "");
    }
    function _overlap(a, b) {
        const sa = logicalSize(a), sb = logicalSize(b);
        return a.x < b.x + sb.width && b.x < a.x + sa.width && a.y < b.y + sb.height && b.y < a.y + sa.height;
    }
    function _touches(a, b) {
        const sa = logicalSize(a), sb = logicalSize(b);
        const sideBySide = (a.x === b.x + sb.width || b.x === a.x + sa.width) && a.y < b.y + sb.height && b.y < a.y + sa.height;
        const stacked = (a.y === b.y + sb.height || b.y === a.y + sa.height) && a.x < b.x + sb.width && b.x < a.x + sa.width;
        return sideBySide || stacked;
    }
    // Where `c` can go against `other`, near (x, y): on any of its four
    // sides, lined up with an edge or the middle when close to it.
    function _spotsAround(c, other, x, y) {
        const s = logicalSize(c), o = logicalSize(other);
        const snap = (value, lines) => {
            for (const line of lines)
                if (Math.abs(value - line) < Math.max(s.width, s.height) * 0.15)
                    return line;
            return value;
        };
        const ys = [other.y, other.y + o.height - s.height, other.y + (o.height - s.height) / 2].map(Math.round);
        const xs = [other.x, other.x + o.width - s.width, other.x + (o.width - s.width) / 2].map(Math.round);
        const clampY = v => Math.max(other.y - s.height + 1, Math.min(other.y + o.height - 1, v));
        const clampX = v => Math.max(other.x - s.width + 1, Math.min(other.x + o.width - 1, v));
        return [
            {
                x: other.x + o.width,
                y: snap(clampY(y), ys)
            },
            {
                x: other.x - s.width,
                y: snap(clampY(y), ys)
            },
            {
                x: snap(clampX(x), xs),
                y: other.y + o.height
            },
            {
                x: snap(clampX(x), xs),
                y: other.y - s.height
            }
        ];
    }
    // The free spot against the others nearest to (x, y).
    function _bestSpot(c, others, x, y) {
        let best = null, bestDistance = Infinity;
        for (const other of others)
            for (const spot of _spotsAround(c, other, x, y)) {
                const moved = Object.assign({}, c, spot);
                if (others.some(o => _overlap(moved, o)))
                    continue;
                const d = Math.hypot(spot.x - x, spot.y - y);
                if (d < bestDistance) {
                    best = spot;
                    bestDistance = d;
                }
            }
        return best;
    }
    // Top left of everything at 0,0, as Hyprland's own layouts start.
    function _normalize(configs) {
        const placed = _placed(configs);
        if (placed.length === 0)
            return configs;
        const minX = Math.min(...placed.map(c => c.x)), minY = Math.min(...placed.map(c => c.y));
        return configs.map(c => Object.assign({}, c, {
                    x: c.x - minX,
                    y: c.y - minY
                }));
    }
    // A screen dropped at (x, y), in desktop pixels.
    function moveTo(name, x, y) {
        const c = draftOf(name);
        const others = _placed(draft).filter(o => o.name !== name);
        let spot = {
            x: Math.round(x),
            y: Math.round(y)
        };
        if (others.length > 0)
            spot = _bestSpot(c, others, x, y) ?? {
                x: c.x,
                y: c.y
            };
        draft = _normalize(draft.map(o => o.name === name ? Object.assign({}, o, spot) : o));
    }
    // Each screen against the ones before it, from the left.
    function _tidy() {
        const placed = _placed(draft).sort((a, b) => a.x - b.x || a.y - b.y);
        const done = [];
        const spots = {};
        for (const c of placed) {
            if (done.length > 0 && (done.some(o => _overlap(c, o)) || !done.some(o => _touches(c, o)))) {
                const spot = _bestSpot(c, done, c.x, c.y);
                if (spot)
                    Object.assign(c, spot);
            }
            spots[c.name] = {
                x: c.x,
                y: c.y
            };
            done.push(Object.assign({}, c));
        }
        draft = _normalize(draft.map(c => spots[c.name] ? Object.assign({}, c, spots[c.name]) : c));
    }

    // ── Putting it in place ──────────────────────────────────────────
    // One hl.monitor() per screen, by name: here and now, these are exact.
    // Both disabled and mirror are always given: a rule without them keeps
    // a screen off, or still showing another one.
    function _lua(configs) {
        return configs.map(c => {
            if (!c.enabled)
                return "hl.monitor({ output = '" + c.name + "', disabled = true })";
            const fields = ["output = '" + c.name + "'", "mode = '" + c.width + "x" + c.height + "@" + c.refresh + "'", "position = '" + c.x + "x" + c.y + "'", "scale = " + c.scale, "transform = " + c.transform, "disabled = false", "mirror = '" + c.mirror + "'"];
            return "hl.monitor({ " + fields.join(", ") + " })";
        }).join("\n");
    }
    function _run(configs) {
        Quickshell.execDetached(["hyprctl", "eval", _lua(configs)]);
        _refreshSoon.restart();
    }

    function apply() {
        if (!_placed(draft).length) {
            say("At least one screen has to stay on", true);
            return;
        }
        _before = monitors.map(m => _configOf(m));
        _run(draft);
        countdown = 15;
        _tick.restart();
        message = "";
    }
    function keep() {
        if (!confirming)
            return;
        _tick.stop();
        _before = null;
        _save(draft);
        say("Kept and remembered", false);
    }
    function revert() {
        if (!confirming)
            return;
        _tick.stop();
        const before = _before;
        _before = null;
        _run(before);
        draft = before;
        say("Back to how it was", false);
    }
    Timer {
        id: _tick
        interval: 1000
        repeat: true
        onTriggered: {
            root.countdown--;
            if (root.countdown <= 0)
                root.revert();
        }
    }

    function _save(configs) {
        const next = Object.assign({}, saved);
        for (const c of configs) {
            const m = monitorOf(c.name);
            if (!m)
                continue;
            next[m.key] = {
                output: m.output,
                mode: c.width + "x" + c.height + "@" + c.refresh,
                position: c.x + "x" + c.y,
                scale: c.scale,
                transform: c.transform,
                disabled: !c.enabled,
                mirror: c.mirror
            };
        }
        ThemeActions.setSetting("monitors", next, "hyprland");
    }
    // Back to the default for this screen: its best mode, next to the others.
    function forget(name) {
        const m = monitorOf(name);
        if (!m || !(m.key in saved))
            return;
        const next = Object.assign({}, saved);
        delete next[m.key];
        ThemeActions.setSetting("monitors", next, "hyprland");
        say(name + " is back to automatic", false);
    }

    function say(text, isError) {
        message = text;
        messageIsError = isError;
        _messageTimeout.restart();
    }
    Timer {
        id: _messageTimeout
        interval: 6000
        onTriggered: root.message = ""
    }
}
