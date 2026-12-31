import QtQuick
import Quickshell
import Quickshell.Io
import qs.services

// What can be searched in Settings, read from the tabs themselves: every
// SettingsSection, SettingRow and SettingSlider with a written title (not
// one bound to an expression), with its description and the section it
// is in. Settings made from a list (the idle timers, the desktop widgets,
// the default apps, the shortcuts) are found by their tab's keywords. A
// section for the other compositor, with `visible: root.onHyprland` or its
// opposite, is left out.
Item {
    id: root

    // Settings' tabModel: {key, title, icon, group, file, keywords}.
    property var tabs: []
    property int _loaded: 0 // counts the files read
    // [{tab, kind, title, description, section}]
    readonly property var entries: {
        // What the files are made of isn't noticed by itself: they load
        // after this is first read.
        root._loaded;
        let all = [];
        for (let i = 0; i < files.count; i++) {
            const f = files.objectAt(i);
            if (f)
                all = all.concat(f.found);
        }
        return all;
    }

    function _parse(text, key) {
        const lines = text.split("\n");
        const out = [];
        const sections = [];
        const head = /^(\s*)(SettingsSection|SettingRow|SettingSlider|DefaultAppKind)\s*\{\s*$/;
        for (let i = 0; i < lines.length; i++) {
            const m = head.exec(lines[i]);
            if (!m)
                continue;
            const indent = m[1].length;
            let title = "", description = "", hidden = false;
            // Its own properties: one level in, up to its first child.
            for (let j = i + 1; j < lines.length; j++) {
                const line = lines[j];
                if (line.trim() === "")
                    continue;
                const at = /^\s*/.exec(line)[0].length;
                if (at <= indent || /^\s*[A-Z][\w.]*\s*\{/.test(line))
                    break;
                if (at !== indent + 4)
                    continue;
                const t = /^\s*title:\s*"([^"]*)"\s*$/.exec(line);
                if (t)
                    title = t[1];
                const d = /^\s*description:\s*"([^"]*)"\s*$/.exec(line);
                if (d)
                    description = d[1];
                const v = /^\s*visible:\s*(!?)root\.onHyprland\s*$/.exec(line);
                if (v)
                    hidden = (v[1] === "") !== Compositor.onHyprland;
            }
            if (m[2] === "SettingsSection") {
                while (sections.length > 0 && sections[sections.length - 1].indent >= indent)
                    sections.pop();
                sections.push({
                    indent: indent,
                    title: title,
                    hidden: hidden
                });
            }
            if (sections.some(s => s.hidden && s.indent <= indent))
                continue;
            if (title === "")
                continue;
            const outer = sections.filter(s => s.indent < indent && s.title !== "");
            out.push({
                tab: key,
                kind: m[2],
                title: title,
                description: description,
                section: m[2] === "SettingsSection" ? "" : (outer.length > 0 ? outer[outer.length - 1].title : "")
            });
        }
        return out;
    }

    // Each word of the query somewhere in what is shown or meant; the
    // closest first: a title that starts with it, then one that has it.
    function search(query) {
        const words = query.trim().toLowerCase().split(/\s+/).filter(w => w !== "");
        if (words.length === 0)
            return [];
        const tabOf = {};
        for (const t of root.tabs)
            tabOf[t.key] = t;
        const candidates = root.tabs.map(t => ({
                    tab: t,
                    title: t.title,
                    description: "",
                    section: "",
                    target: "",
                    hay: [t.title, t.group, t.keywords ?? ""].join(" ").toLowerCase()
                })).concat(root.entries.filter(e => tabOf[e.tab]).map(e => ({
                    tab: tabOf[e.tab],
                    title: e.title,
                    description: e.description,
                    section: e.section,
                    target: e.title,
                    hay: [e.title, e.description, e.section, tabOf[e.tab].title].join(" ").toLowerCase()
                })));
        const first = words[0];
        return candidates.filter(c => words.every(w => c.hay.includes(w))).map(c => {
            const t = c.title.toLowerCase();
            c.score = (t.startsWith(first) ? 0 : t.includes(first) ? 1 : 2) + (c.target === "" ? 0 : 0.5);
            return c;
        }).sort((a, b) => a.score - b.score || a.title.localeCompare(b.title)).slice(0, 40);
    }

    Instantiator {
        id: files
        model: root.tabs
        delegate: FileView {
            required property var modelData
            property var found: []
            path: Quickshell.shellPath("modules/Dashboard/components/Settings/tabs/" + modelData.file)
            onLoaded: {
                found = root._parse(text(), modelData.key);
                root._loaded++;
            }
        }
    }
}
