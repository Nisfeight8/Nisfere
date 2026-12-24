pragma ComponentBehavior: Bound
import QtQuick
import QtQuick.Controls
import QtQuick.Layouts
import Quickshell
import Quickshell.Io
import Quickshell.Wayland
import qs.core
import qs.services

// Every shortcut, read from Hyprland's binds when it opens, so it is
// always the ones in use. Each bind's description, "Group: what it does"
// (see dots/hypr/modules/keybinds.lua), says where it goes and what to
// call it.
PanelWindow {
    id: win

    screen: Quickshell.screens.find(s => s.name === ShellState.activeScreenName) ?? Quickshell.screens[0]
    color: "transparent"
    exclusionMode: ExclusionMode.Ignore

    readonly property real uiScale: Theme.scaleFor(screen)

    // [{ name, rows: [{ text, combos: [[chip, ...], ...] }] }]
    property var groups: []
    readonly property var _order: ["Shell", "Apps", "Windows", "Workspaces", "Groups", "Look", "Tools", "Media"]

    WlrLayershell.namespace: "nisfere-shell" // for the blur rule in decoration.lua
    WlrLayershell.layer: WlrLayer.Overlay
    WlrLayershell.keyboardFocus: WlrKeyboardFocus.Exclusive
    anchors {
        top: true
        bottom: true
        left: true
        right: true
    }

    // ── Reading the binds ────────────────────────────────────────────
    Process {
        running: true
        command: ["hyprctl", "binds", "-j"]
        stdout: StdioCollector {
            onStreamFinished: {
                try {
                    win.groups = win._build(JSON.parse(text));
                } catch (e) {
                    console.warn("Shortcuts: can't read the binds:", e);
                }
            }
        }
    }

    readonly property var _keyNames: ({
            "return": "Enter",
            "space": "Space",
            "grave": "`",
            "semicolon": ";",
            "slash": "/",
            "comma": ",",
            "period": ".",
            "bracketleft": "[",
            "bracketright": "]",
            "minus": "−",
            "equal": "=",
            "escape": "Esc",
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

    function _keyName(key) {
        const known = _keyNames[key.toLowerCase()];
        if (known)
            return known;
        return key.length === 1 ? key.toUpperCase() : key;
    }
    function _mods(mask) {
        const mods = [];
        if (mask & 64)
            mods.push("Super");
        if (mask & 4)
            mods.push("Ctrl");
        if (mask & 8)
            mods.push("Alt");
        if (mask & 1)
            mods.push("Shift");
        return mods;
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

    function _build(binds) {
        const groups = {};
        for (const bind of binds) {
            if (bind.submap)
                continue;
            const description = bind.description || "";
            const colon = description.indexOf(": ");
            const group = colon > 0 ? description.slice(0, colon) : "Other";
            const text = colon > 0 ? description.slice(colon + 2) : description !== "" ? description : bind.dispatcher.replace(/^HL\.Dispatcher\((.*)\)$/, "$1");
            const rows = groups[group] ?? (groups[group] = {});
            const row = rows[text] ?? (rows[text] = { text: text, byMods: {} });
            // Tapping Super alone: it is the key, not a modifier.
            const alone = /^super_[lr]$/i.test(bind.key);
            const mods = alone ? [] : _mods(bind.modmask);
            const key = alone ? "Super" : _keyName(bind.key);
            const modsKey = mods.join("+");
            (row.byMods[modsKey] ?? (row.byMods[modsKey] = { mods: mods, keys: [] })).keys.push(key);
        }

        const names = Object.keys(groups).sort((a, b) => {
            const ia = _order.indexOf(a), ib = _order.indexOf(b);
            return (ia < 0 ? 99 : ia) - (ib < 0 ? 99 : ib) || a.localeCompare(b);
        });
        return names.map(name => ({
                    name: name,
                    rows: Object.values(groups[name]).map(row => {
                        const combos = [];
                        for (const entry of Object.values(row.byMods)) {
                            const joined = _joinKeys(entry.keys);
                            if (joined !== null)
                                combos.push(entry.mods.concat([joined]));
                            else
                                for (const key of entry.keys)
                                    combos.push(entry.mods.concat([key]));
                        }
                        return {
                            text: row.text,
                            combos: combos
                        };
                    })
                }));
    }

    // ── Filtering and columns ────────────────────────────────────────
    readonly property string _query: search.text.trim().toLowerCase()
    readonly property var shown: {
        const q = _query;
        if (q === "")
            return groups;
        const result = [];
        for (const group of groups) {
            const inName = group.name.toLowerCase().includes(q);
            const rows = group.rows.filter(row => inName || row.text.toLowerCase().includes(q) || row.combos.some(c => c.join(" ").toLowerCase().includes(q)));
            if (rows.length > 0)
                result.push({
                    name: group.name,
                    rows: rows
                });
        }
        return result;
    }
    readonly property int columnCount: 3
    // Each group goes to the shortest column so far.
    readonly property var columns: {
        const cols = [];
        const heights = [];
        for (let i = 0; i < columnCount; i++) {
            cols.push([]);
            heights.push(0);
        }
        for (const group of shown) {
            const i = heights.indexOf(Math.min(...heights));
            cols[i].push(group);
            heights[i] += group.rows.length + 2;
        }
        return cols;
    }

    Shortcut {
        sequence: "Escape"
        onActivated: ShellState.closeShortcuts()
    }

    GlassBackground {
        anchors.fill: parent
        strength: 0.65
        Rectangle {
            anchors.fill: parent
            color: Theme.mode === "light" ? "white" : "black"
            opacity: 0.4
        }
    }
    MouseArea {
        anchors.fill: parent
        onClicked: ShellState.closeShortcuts()
    }

    // A key on the keyboard.
    component KeyChip: Rectangle {
        id: chip
        required property string label
        implicitWidth: Math.max(chipText.implicitWidth + 12 * win.uiScale, 24 * win.uiScale)
        implicitHeight: 22 * win.uiScale
        radius: Math.min(Theme.radiusSmall, 6) * win.uiScale
        color: Theme.backgroundAlt
        border.width: 1
        border.color: Theme.borderColor

        Text {
            id: chipText
            anchors.centerIn: parent
            text: chip.label
            color: Theme.foreground
            font.family: Theme.fontName
            font.pixelSize: Theme.fontCaption * win.uiScale
            font.bold: true
        }
    }

    Item {
        id: panel
        anchors.centerIn: parent
        width: Math.min(1180 * win.uiScale, win.width - 80 * win.uiScale)
        height: Math.min(layout.implicitHeight + 48 * win.uiScale, win.height - 80 * win.uiScale)

        FloatingPanel {
            anchors.fill: parent
        }
        // Clicks on the panel don't close it.
        MouseArea {
            anchors.fill: parent
        }

        ColumnLayout {
            id: layout
            anchors.fill: parent
            anchors.margins: 24 * win.uiScale
            spacing: 18 * win.uiScale

            RowLayout {
                Layout.fillWidth: true
                spacing: 16 * win.uiScale

                Text {
                    text: "Shortcuts"
                    color: Theme.foreground
                    font.family: Theme.fontName
                    font.pixelSize: Theme.fontHeading * win.uiScale
                    font.bold: true
                }
                Item {
                    Layout.fillWidth: true
                }
                SearchBar {
                    id: search
                    Layout.preferredWidth: 280 * win.uiScale
                    placeholderText: "Filter…"
                    uiScale: win.uiScale
                    Component.onCompleted: input.forceActiveFocus()
                }
                IconButton {
                    icon: "x"
                    size: 32 * win.uiScale
                    iconSize: 16 * win.uiScale
                    onTapped: ShellState.closeShortcuts()
                }
            }

            CustomScrollView {
                id: scroll
                Layout.fillWidth: true
                Layout.fillHeight: true
                Layout.preferredHeight: columnsRow.implicitHeight
                uiScale: win.uiScale

                RowLayout {
                    id: columnsRow
                    width: scroll.width
                    spacing: 28 * win.uiScale

                    Repeater {
                        model: win.columns

                        delegate: ColumnLayout {
                            id: column
                            required property var modelData
                            Layout.fillWidth: true
                            Layout.preferredWidth: 1
                            Layout.alignment: Qt.AlignTop
                            spacing: 20 * win.uiScale

                            Repeater {
                                model: column.modelData

                                delegate: ColumnLayout {
                                    id: group
                                    required property var modelData
                                    Layout.fillWidth: true
                                    spacing: 6 * win.uiScale

                                    Text {
                                        text: group.modelData.name
                                        color: Theme.selected
                                        font.family: Theme.fontName
                                        font.pixelSize: Theme.fontCaption * win.uiScale
                                        font.bold: true
                                        font.capitalization: Font.AllUppercase
                                        font.letterSpacing: 1
                                    }

                                    Repeater {
                                        model: group.modelData.rows

                                        delegate: RowLayout {
                                            id: row
                                            required property var modelData
                                            Layout.fillWidth: true
                                            spacing: 8 * win.uiScale

                                            Text {
                                                Layout.fillWidth: true
                                                text: row.modelData.text
                                                color: Theme.foreground
                                                elide: Text.ElideRight
                                                font.family: Theme.fontName
                                                font.pixelSize: Theme.fontBody * win.uiScale
                                            }

                                            Repeater {
                                                model: row.modelData.combos

                                                delegate: RowLayout {
                                                    id: combo
                                                    required property var modelData
                                                    required property int index
                                                    spacing: 3 * win.uiScale

                                                    Text {
                                                        visible: combo.index > 0
                                                        text: "or"
                                                        color: Theme.foreground
                                                        opacity: 0.5
                                                        font.family: Theme.fontName
                                                        font.pixelSize: Theme.fontCaption * win.uiScale
                                                        rightPadding: 3 * win.uiScale
                                                    }
                                                    Repeater {
                                                        model: combo.modelData
                                                        delegate: KeyChip {
                                                            required property string modelData
                                                            label: modelData
                                                        }
                                                    }
                                                }
                                            }
                                        }
                                    }
                                }
                            }
                        }
                    }
                }
            }

            Text {
                Layout.alignment: Qt.AlignHCenter
                visible: win.shown.length === 0 && win.groups.length > 0
                text: "No shortcut matches"
                color: Theme.foreground
                opacity: 0.6
                font.family: Theme.fontName
                font.pixelSize: Theme.fontBody * win.uiScale
            }
        }
    }
}
