pragma Singleton
import QtQuick
import Quickshell
import Quickshell.Hyprland
import Quickshell.Io

// The shortcuts, read from Hyprland's binds, and the changes made to them.
//
// Each bind's description, "Group: what it does" (see
// dots/hypr/modules/keybinds.lua), says where it goes and what to call it.
// Changed keys are saved in the hyprland settings ("keybinds": default
// keys → { to: new keys, "" for off, desc }), which variables.lua passes to
// keybinds.lua, and Hyprland reloads with them.
//
// Shown by the shortcut list (SUPER + /) and changed in Settings > Shortcuts.
Singleton {
    id: root

    // [{ name, rows: [{ text, combos: [combo] }] }], where a combo is
    // { chips: [label], binds: [{ current, default, key, description }],
    //   joined, editable, changed, off }: one or more binds shown as one
    //   set of keys.
    property var groups: []
    property var _binds: []
    readonly property var _order: ["Shell", "Apps", "Windows", "Workspaces", "Groups", "Look", "Tools", "Media"]

    // The changed shortcuts, as saved.
    readonly property var overrides: ThemeState.hyprland.keybinds ?? ({})
    onOverridesChanged: _rebuild()
    readonly property int changedCount: Object.values(overrides).filter(e => e?.to).length
    readonly property int offCount: Object.values(overrides).filter(e => e?.to === "").length

    // The combo getting new keys, while it waits for them.
    property var capturing: null
    property string message: ""
    property bool messageIsError: false

    function refresh() {
        reader.running = true;
    }

    // ── Reading the binds ────────────────────────────────────────────
    Process {
        id: reader
        command: ["hyprctl", "binds", "-j"]
        stdout: StdioCollector {
            onStreamFinished: {
                try {
                    root._binds = JSON.parse(text);
                    root._rebuild();
                } catch (e) {
                    console.warn("Keybinds: can't read the binds:", e);
                }
            }
        }
    }
    // Hyprland has the new keys once it has reloaded.
    Connections {
        target: Hyprland
        function onRawEvent(event) {
            if (event.name === "configreloaded") {
                _reloadFallback.stop();
                root.refresh();
            }
        }
    }
    // In case Hyprland doesn't reload by itself when variables.lua changes.
    Timer {
        id: _reloadFallback
        interval: 2500
        onTriggered: Quickshell.execDetached(["hyprctl", "reload"])
    }

    readonly property var _keyNames: ({
            "return": "Enter",
            "space": "Space",
            "grave": "`",
            "semicolon": ";",
            "apostrophe": "'",
            "slash": "/",
            "backslash": "\\",
            "comma": ",",
            "period": ".",
            "bracketleft": "[",
            "bracketright": "]",
            "minus": "−",
            "equal": "=",
            "escape": "Esc",
            "backspace": "Backspace",
            "prior": "Page Up",
            "next": "Page Down",
            "left": "←",
            "right": "→",
            "up": "↑",
            "down": "↓",
            "mouse:272": "Left drag",
            "mouse:273": "Right drag",
            "mouse_down": "Scroll down",
            "mouse_up": "Scroll up",
            "xf86audioraisevolume": "Volume up",
            "xf86audiolowervolume": "Volume down",
            "xf86audiomute": "Mute",
            "xf86audiomicmute": "Mic mute",
            "xf86monbrightnessup": "Brightness up",
            "xf86monbrightnessdown": "Brightness down",
            "xf86audionext": "Next",
            "xf86audioprev": "Previous",
            "xf86audioplay": "Play",
            "xf86audiopause": "Pause"
        })

    function keyName(key) {
        const known = _keyNames[key.toLowerCase()];
        if (known)
            return known;
        return key.length === 1 ? key.toUpperCase() : key;
    }
    readonly property var _modNames: ({
            "SUPER": "Super",
            "CTRL": "Ctrl",
            "ALT": "Alt",
            "SHIFT": "Shift"
        })
    // "SUPER + SHIFT + F" → "Super + Shift + F"
    function comboName(combo) {
        return combo.split(" + ").map(p => _modNames[p] ?? keyName(p)).join(" + ");
    }
    function _mods(mask) {
        const mods = [];
        if (mask & 64)
            mods.push("SUPER");
        if (mask & 4)
            mods.push("CTRL");
        if (mask & 8)
            mods.push("ALT");
        if (mask & 1)
            mods.push("SHIFT");
        return mods;
    }
    function _join(mods, key) {
        return mods.concat([key]).join(" + ");
    }
    function _current(bind) {
        return _join(_mods(bind.modmask), bind.key || ("code:" + bind.keycode));
    }
    // Keys that make one chip together: the arrows, or the digits.
    function _joinKeys(keys) {
        const arrows = ["←", "↑", "→", "↓"];
        if (keys.every(k => arrows.includes(k)))
            return arrows.filter(a => keys.includes(a)).join(" ");
        if (keys.length > 2 && keys.every(k => /^[0-9]$/.test(k))) {
            // 1…9 then 0, as on the keyboard.
            const sorted = keys.slice().sort((a, b) => (a === "0" ? 10 : +a) - (b === "0" ? 10 : +b));
            return sorted[0] + "…" + sorted[sorted.length - 1];
        }
        return null;
    }
    function splitDescription(description) {
        const colon = description.indexOf(": ");
        return colon > 0 ? {
            group: description.slice(0, colon),
            text: description.slice(colon + 2)
        } : {
            group: "Other",
            text: description
        };
    }

    function _rebuild() {
        // New keys → the default they replace.
        const defaults = {};
        for (const [from, entry] of Object.entries(overrides))
            if (entry?.to)
                defaults[entry.to] = from;

        const byGroup = {};
        for (const b of _binds) {
            if (b.submap)
                continue;
            const key = b.key || ("code:" + b.keycode);
            const current = _current(b);
            const description = b.description || b.dispatcher.replace(/^HL\.Dispatcher\((.*)\)$/, "$1");
            const where = splitDescription(description);
            // Tapping Super alone: it is the key, not a modifier.
            const alone = /^super_[lr]$/i.test(key);
            const chipMods = alone ? [] : _mods(b.modmask).map(m => _modNames[m]);
            const rows = byGroup[where.group] ?? (byGroup[where.group] = {});
            const row = rows[where.text] ?? (rows[where.text] = {
                    text: where.text,
                    byMods: {}
                });
            const entry = row.byMods[chipMods.join("+")] ?? (row.byMods[chipMods.join("+")] = {
                    mods: chipMods,
                    keys: []
                });
            entry.keys.push({
                label: alone ? "Super" : keyName(key),
                bind: {
                    current: current,
                    default: defaults[current] ?? current,
                    key: key,
                    description: b.description || "",
                    editable: !b.mouse && !alone && !!b.description
                }
            });
        }

        const combosOf = row => {
            const combos = [];
            for (const entry of Object.values(row.byMods)) {
                const joined = _joinKeys(entry.keys.map(k => k.label));
                const make = (labels, keys) => ({
                        chips: entry.mods.concat(labels),
                        binds: keys.map(k => k.bind),
                        joined: keys.length > 1,
                        editable: keys.every(k => k.bind.editable),
                        changed: keys.some(k => k.bind.current !== k.bind.default),
                        off: false
                    });
                if (joined !== null)
                    combos.push(make([joined], entry.keys));
                else
                    for (const k of entry.keys)
                        combos.push(make([k.label], [k]));
            }
            return combos;
        };

        const result = Object.keys(byGroup).sort((a, b) => {
            const ia = _order.indexOf(a), ib = _order.indexOf(b);
            return (ia < 0 ? 99 : ia) - (ib < 0 ? 99 : ib) || a.localeCompare(b);
        }).map(name => ({
                    name: name,
                    rows: Object.values(byGroup[name]).map(row => ({
                                text: row.text,
                                combos: combosOf(row)
                            }))
                }));

        // The ones turned off are no binds any more: listed from the settings.
        const off = Object.entries(overrides).filter(([, entry]) => entry?.to === "").map(([from, entry]) => {
            const parts = from.split(" + ");
            const key = parts[parts.length - 1];
            return {
                text: entry.desc ? splitDescription(entry.desc).text : from,
                combos: [
                    {
                        chips: parts.slice(0, -1).map(m => _modNames[m] ?? m).concat([keyName(key)]),
                        binds: [
                            {
                                current: "",
                                default: from,
                                key: key,
                                description: entry.desc ?? ""
                            }
                        ],
                        joined: false,
                        editable: false,
                        changed: true,
                        off: true
                    }
                ]
            };
        });
        if (off.length > 0)
            result.push({
                name: "Turned off",
                rows: off
            });
        groups = result;
    }

    // Groups and rows that have the text in their name or keys.
    function filtered(query) {
        const q = query.trim().toLowerCase();
        if (q === "")
            return groups;
        const result = [];
        for (const group of groups) {
            const inName = group.name.toLowerCase().includes(q);
            const rows = group.rows.filter(row => inName || row.text.toLowerCase().includes(q) || row.combos.some(c => c.chips.join(" ").toLowerCase().includes(q)));
            if (rows.length > 0)
                result.push({
                    name: group.name,
                    rows: rows
                });
        }
        return result;
    }

    // ── Changing them ────────────────────────────────────────────────
    function _save(changes) {
        const next = Object.assign({}, overrides);
        for (const change of changes) {
            if (change.to === change.bind.default)
                delete next[change.bind.default];
            else
                next[change.bind.default] = {
                    to: change.to,
                    desc: change.bind.description
                };
        }
        ThemeActions.setSetting("keybinds", next, "hyprland");
        _reloadFallback.restart();
    }
    function resetCombo(combo) {
        _save(combo.binds.map(b => ({
                    bind: b,
                    to: b.default
                })));
        say(combo.off ? "Turned back on" : "Back to " + combo.binds.map(b => comboName(b.default)).join(", "), false);
    }
    function turnOff(combo) {
        _save(combo.binds.map(b => ({
                    bind: b,
                    to: ""
                })));
        say("Turned off: it's under Turned off, to bring it back", false);
    }
    function resetAll() {
        ThemeActions.setSetting("keybinds", ({}), "hyprland");
        _reloadFallback.restart();
        say("Every shortcut is back to its default keys", false);
    }

    function startCapture(combo) {
        capturing = combo;
        say(combo.joined ? "Press the new modifiers with any key (Esc to cancel)" : "Press the new keys (Esc to cancel)", false);
        // No shortcut takes the keys first in this submap (keybinds.lua).
        Quickshell.execDetached(["hyprctl", "dispatch", "hl.dsp.submap(\"nisfere-capture\")"]);
        _captureTimeout.restart();
    }
    function stopCapture() {
        if (capturing === null)
            return;
        capturing = null;
        _captureTimeout.stop();
        Quickshell.execDetached(["hyprctl", "dispatch", "hl.dsp.submap(\"reset\")"]);
    }
    function isCapturing(combo) {
        return capturing !== null && !combo.off && capturing.binds[0].current === combo.binds[0].current;
    }
    Timer {
        id: _captureTimeout
        interval: 10000
        onTriggered: {
            root.stopCapture();
            root.say("No keys pressed, nothing changed", false);
        }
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

    // Qt keys → Hyprland's key names. Shift turns the top row into symbols,
    // so those are taken back to their keys (US layout).
    readonly property var _shifted: ({
            "!": "1",
            "@": "2",
            "#": "3",
            "$": "4",
            "%": "5",
            "^": "6",
            "&": "7",
            "*": "8",
            "(": "9",
            ")": "0",
            "_": "minus",
            "+": "equal",
            "{": "bracketleft",
            "}": "bracketright",
            "|": "backslash",
            ":": "semicolon",
            "\"": "apostrophe",
            "<": "comma",
            ">": "period",
            "?": "slash",
            "~": "grave"
        })
    function _hyprKey(event) {
        const k = event.key;
        if (k >= Qt.Key_A && k <= Qt.Key_Z)
            return String.fromCharCode(k);
        if (k >= Qt.Key_0 && k <= Qt.Key_9)
            return String.fromCharCode(k);
        if (k >= Qt.Key_F1 && k <= Qt.Key_F24)
            return "F" + (k - Qt.Key_F1 + 1);
        const named = {
            [Qt.Key_Return]: "Return",
            [Qt.Key_Enter]: "Return",
            [Qt.Key_Space]: "space",
            [Qt.Key_Tab]: "Tab",
            [Qt.Key_Backtab]: "Tab",
            [Qt.Key_Backspace]: "BackSpace",
            [Qt.Key_Delete]: "Delete",
            [Qt.Key_Insert]: "Insert",
            [Qt.Key_Home]: "Home",
            [Qt.Key_End]: "End",
            [Qt.Key_PageUp]: "Prior",
            [Qt.Key_PageDown]: "Next",
            [Qt.Key_Left]: "left",
            [Qt.Key_Right]: "right",
            [Qt.Key_Up]: "up",
            [Qt.Key_Down]: "down",
            [Qt.Key_Print]: "Print",
            [Qt.Key_Escape]: "Escape",
            [Qt.Key_Minus]: "minus",
            [Qt.Key_Equal]: "equal",
            [Qt.Key_BracketLeft]: "bracketleft",
            [Qt.Key_BracketRight]: "bracketright",
            [Qt.Key_Backslash]: "backslash",
            [Qt.Key_Semicolon]: "semicolon",
            [Qt.Key_Apostrophe]: "apostrophe",
            [Qt.Key_Comma]: "comma",
            [Qt.Key_Period]: "period",
            [Qt.Key_Slash]: "slash",
            [Qt.Key_QuoteLeft]: "grave",
            [Qt.Key_VolumeUp]: "XF86AudioRaiseVolume",
            [Qt.Key_VolumeDown]: "XF86AudioLowerVolume",
            [Qt.Key_VolumeMute]: "XF86AudioMute",
            [Qt.Key_MicMute]: "XF86AudioMicMute",
            [Qt.Key_MediaPlay]: "XF86AudioPlay",
            [Qt.Key_MediaTogglePlayPause]: "XF86AudioPlay",
            [Qt.Key_MediaPause]: "XF86AudioPause",
            [Qt.Key_MediaNext]: "XF86AudioNext",
            [Qt.Key_MediaPrevious]: "XF86AudioPrev",
            [Qt.Key_MonBrightnessUp]: "XF86MonBrightnessUp",
            [Qt.Key_MonBrightnessDown]: "XF86MonBrightnessDown"
        }[k];
        if (named)
            return named;
        if (_shifted[event.text])
            return _shifted[event.text];
        // Anything else (another layout's letters...): by where it is.
        return event.nativeScanCode > 8 ? "code:" + event.nativeScanCode : "";
    }
    readonly property var _modifierKeys: [Qt.Key_Shift, Qt.Key_Control, Qt.Key_Alt, Qt.Key_AltGr, Qt.Key_Meta, Qt.Key_Super_L, Qt.Key_Super_R, Qt.Key_Hyper_L, Qt.Key_Hyper_R, Qt.Key_CapsLock, Qt.Key_NumLock]

    // A key pressed while recording: { key, modifiers, text, nativeScanCode }.
    function captured(event) {
        const combo = capturing;
        if (combo === null || _modifierKeys.includes(event.key))
            return;
        const mods = [];
        if (event.modifiers & Qt.MetaModifier)
            mods.push("SUPER");
        if (event.modifiers & Qt.ControlModifier)
            mods.push("CTRL");
        if (event.modifiers & Qt.AltModifier)
            mods.push("ALT");
        if (event.modifiers & Qt.ShiftModifier)
            mods.push("SHIFT");
        const key = _hyprKey(event);
        if (key === "Escape" && mods.length === 0) {
            stopCapture();
            say("Nothing changed", false);
            return;
        }
        if (key === "")
            return;
        stopCapture();

        // A set of keys (the arrows, the digits) keeps its keys and takes
        // only the new modifiers.
        const changes = combo.binds.map(b => ({
                    bind: b,
                    to: _join(mods, combo.joined ? b.key : key)
                }));
        const typing = /^([A-Za-z0-9]|space|Return|Tab|BackSpace|minus|equal|bracketleft|bracketright|backslash|semicolon|apostrophe|comma|period|slash|grave|left|right|up|down)$/.test(combo.joined ? combo.binds[0].key : key);
        if (mods.length === 0 && typing) {
            say("That key needs a modifier (Super, Ctrl, Alt) with it", true);
            return;
        }
        if (changes.some(c => c.to === "SUPER + Escape")) {
            say("Super + Esc is kept for getting out of the key recording", true);
            return;
        }
        const mine = combo.binds.map(b => b.current);
        for (const change of changes) {
            const other = _binds.find(b => _current(b) === change.to && !mine.includes(change.to));
            if (other) {
                say(comboName(change.to) + " is already " + (other.description ? "“" + splitDescription(other.description).text + "”" : "taken"), true);
                return;
            }
        }
        if (changes.every(c => c.to === c.bind.current)) {
            say("Those are its keys already", false);
            return;
        }
        _save(changes);
        say("Saved: " + changes.map(c => comboName(c.to)).join(", "), false);
    }
}
