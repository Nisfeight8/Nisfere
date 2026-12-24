pragma Singleton
import QtQuick
import Quickshell
import Quickshell.Io

// The emoji for the launcher's picker (@emoji), read from Unicode's own list
// that the unicode-emoji package installs, so it follows Unicode's updates.
// Kept: every fully-qualified emoji in its default (yellow) look, without
// the skin tone variants or the bare components, and none newer than the
// emoji font can draw. The ones picked last come first.
Singleton {
    id: root

    readonly property string sourcePath: "/usr/share/unicode/emoji/emoji-test.txt"
    // [{ char, name, group, words }] in Unicode's order.
    property var all: []
    readonly property bool available: all.length > 0
    property bool missing: false

    // The groups as Unicode orders them, with a short label and an icon.
    readonly property var groups: [
        {
            name: "Smileys & Emotion",
            label: "Smileys",
            icon: "smile"
        },
        {
            name: "People & Body",
            label: "People",
            icon: "hand"
        },
        {
            name: "Animals & Nature",
            label: "Nature",
            icon: "leaf"
        },
        {
            name: "Food & Drink",
            label: "Food",
            icon: "apple"
        },
        {
            name: "Travel & Places",
            label: "Travel",
            icon: "plane"
        },
        {
            name: "Activities",
            label: "Activities",
            icon: "trophy"
        },
        {
            name: "Objects",
            label: "Objects",
            icon: "lightbulb"
        },
        {
            name: "Symbols",
            label: "Symbols",
            icon: "heart"
        },
        {
            name: "Flags",
            label: "Flags",
            icon: "flag"
        }
    ]

    // Matches for a search: every word typed starts a word of the name or
    // of its subgroup ("face-smiling"); names that start with it first.
    function search(query) {
        const q = query.trim().toLowerCase();
        if (q === "")
            return all;
        const parts = q.split(/\s+/);
        const hits = all.filter(e => parts.every(p => e.words.some(w => w.startsWith(p))));
        return hits.sort((a, b) => (b.name.startsWith(q) ? 1 : 0) - (a.name.startsWith(q) ? 1 : 0));
    }

    // ── Recently picked ──────────────────────────────────────────────
    readonly property int _recentMax: 24
    property var recent: []
    readonly property var recentEntries: recent.map(c => all.find(e => e.char === c)).filter(e => !!e)

    function pick(entry) {
        Quickshell.execDetached(["wl-copy", entry.char]);
        recent = [entry.char].concat(recent.filter(c => c !== entry.char)).slice(0, _recentMax);
        _recentFile.setText(JSON.stringify(recent));
    }

    property FileView _recentFile: FileView {
        path: Quickshell.env("HOME") + "/.cache/nisfere/emoji-recent.json"
        printErrors: false
        onLoaded: {
            try {
                root.recent = JSON.parse(text());
            } catch (e) {
                root.recent = [];
            }
        }
    }

    // ── Loading ──────────────────────────────────────────────────────
    // The newest emoji version the font draws, from one emoji each
    // version brought; 0 until known.
    property real _maxVersion: 0
    property Process _fontCheck: Process {
        running: true
        command: ["sh", "-c", `
            for v in "18.0 1faeb" "17.0 1faea" "16.0 1fae9" "15.0 1fae8"; do
                set -- $v
                fc-list ":charset=$2" family | grep -qi emoji && { echo "$1"; exit; }
            done
            echo 14.0`]
        stdout: StdioCollector {
            onStreamFinished: {
                root._maxVersion = parseFloat(text) || 14;
                root._parse();
            }
        }
    }

    property FileView _source: FileView {
        path: root.sourcePath
        printErrors: false
        property bool ready: false
        onLoaded: {
            ready = true;
            root._parse();
        }
        onLoadFailed: root.missing = true
    }

    function _parse() {
        if (_maxVersion === 0 || !_source.ready)
            return;
        const out = [];
        let group = "", subgroup = "";
        for (const line of _source.text().split("\n")) {
            if (line.startsWith("# group: ")) {
                group = line.substring(9).trim();
                continue;
            }
            if (line.startsWith("# subgroup: ")) {
                subgroup = line.substring(12).trim();
                continue;
            }
            // 1F600 ; fully-qualified # 😀 E1.0 grinning face
            const m = line.match(/^([0-9A-F ]+?)\s*;\s*fully-qualified\s*#\s*(\S+)\s+E(\d+\.\d+)\s+(.+)$/);
            if (!m || group === "Component" || /\b1F3F[B-F]\b/.test(m[1]) || parseFloat(m[3]) > _maxVersion)
                continue;
            const name = m[4].trim();
            out.push({
                char: m[2],
                name: name,
                group: group,
                words: (name + " " + subgroup).toLowerCase().split(/[\s\-:,]+/).filter(w => w !== "")
            });
        }
        all = out;
        missing = false;
    }
}
