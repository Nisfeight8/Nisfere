pragma Singleton
import QtQuick
import Quickshell
import Quickshell.Io

// The apps that open things, for Settings > Default Apps.
//
// Kinds of files and links go to the system's defaults (mimeapps.list,
// through xdg-mime), so every app that opens one follows them, and so do
// SUPER + B and SUPER + E. There's no such default for a terminal: that one
// is a hyprland setting, which keybinds.lua and the shell start.
Singleton {
    id: root

    // Each kind: its types, the first one being the one asked about and
    // the one an app must open to be offered.
    readonly property var kinds: [
        {
            key: "browser",
            title: "Web browser",
            icon: "globe",
            mimes: ["x-scheme-handler/https", "x-scheme-handler/http", "text/html", "application/xhtml+xml"]
        },
        {
            key: "mail",
            title: "Email",
            icon: "mail",
            mimes: ["x-scheme-handler/mailto"]
        },
        {
            key: "files",
            title: "File manager",
            icon: "folder",
            mimes: ["inode/directory"]
        },
        {
            key: "editor",
            title: "Text editor",
            icon: "file-text",
            mimes: ["text/plain", "text/markdown", "text/x-log"]
        },
        {
            key: "images",
            title: "Images",
            icon: "image",
            mimes: ["image/png", "image/jpeg", "image/gif", "image/webp", "image/bmp", "image/tiff", "image/avif", "image/svg+xml"]
        },
        {
            key: "video",
            title: "Video",
            icon: "film",
            mimes: ["video/mp4", "video/x-matroska", "video/webm", "video/quicktime", "video/x-msvideo", "video/mpeg", "video/ogg"]
        },
        {
            key: "music",
            title: "Music",
            icon: "music",
            mimes: ["audio/mpeg", "audio/flac", "audio/ogg", "audio/x-vorbis+ogg", "audio/opus", "audio/wav", "audio/x-wav", "audio/aac", "audio/mp4"]
        },
        {
            key: "pdf",
            title: "PDF",
            icon: "book-open",
            mimes: ["application/pdf"]
        },
        {
            key: "archives",
            title: "Archives",
            icon: "file-archive",
            mimes: ["application/zip", "application/x-tar", "application/x-compressed-tar", "application/x-7z-compressed", "application/vnd.rar", "application/x-rar", "application/gzip", "application/x-xz-compressed-tar", "application/zstd"]
        }
    ]

    // { "firefox.desktop": ["text/html", ...] }, from the .desktop files.
    property var _mimesOf: ({})
    // { mime: "firefox.desktop" }, the defaults now.
    property var defaults: ({})
    property bool ready: false

    property string message: ""
    property bool messageIsError: false

    function refresh() {
        scanner.running = true;
    }
    Component.onCompleted: refresh()

    // The .desktop files that say what they open, where apps are looked
    // for: the user's own first, so one there hides a system one.
    Process {
        id: scanner
        command: ["sh", "-c", `
            IFS=:
            for d in "\${XDG_DATA_HOME:-$HOME/.local/share}" \${XDG_DATA_DIRS:-/usr/local/share:/usr/share}; do
                a="$d/applications"
                [ -d "$a" ] && grep -rsH --include='*.desktop' '^MimeType=' "$a" | sed "s|^$a/|$a\t|"
            done`]
        stdout: StdioCollector {
            onStreamFinished: {
                const mimesOf = {};
                for (const line of text.split("\n")) {
                    const tab = line.indexOf("\t"), colon = line.indexOf(":MimeType=");
                    if (tab < 0 || colon < 0)
                        continue;
                    // A file in a folder there is known as folder-file.desktop.
                    const id = line.slice(tab + 1, colon).replace(/\//g, "-");
                    if (!(id in mimesOf))
                        mimesOf[id] = line.slice(colon + 10).split(";").filter(m => m !== "");
                }
                root._mimesOf = mimesOf;
                root._readDefaults();
            }
        }
    }

    function _readDefaults() {
        const mimes = kinds.map(k => k.mimes[0]);
        reader.command = ["sh", "-c", 'for m in "$@"; do printf "%s\\t%s\\n" "$m" "$(xdg-mime query default "$m")"; done', "sh"].concat(mimes);
        reader.running = true;
    }
    Process {
        id: reader
        stdout: StdioCollector {
            onStreamFinished: {
                const defaults = {};
                for (const line of text.split("\n")) {
                    const [mime, app] = line.split("\t");
                    if (mime)
                        defaults[mime] = (app ?? "").trim();
                }
                root.defaults = defaults;
                root.ready = true;
                root._checkPending();
            }
        }
    }

    function _entryOf(id) {
        return DesktopEntries.byId(id.replace(/\.desktop$/, ""));
    }
    // What to show for an app: { id, name, icon }.
    function appOf(id) {
        const entry = _entryOf(id);
        return {
            id: id,
            name: entry ? entry.name : id.replace(/\.desktop$/, ""),
            icon: entry ? DesktopEntryService.resolveIconPath(entry.icon, entry.id) : ""
        };
    }

    function currentOf(kind) {
        return defaults[kind.mimes[0]] ?? "";
    }
    // The apps that open a kind's first type, by name. Ones kept out of
    // menus (NoDisplay, like feh) are in: they open files all the same.
    function choicesFor(kind) {
        const current = currentOf(kind);
        const ids = Object.keys(_mimesOf).filter(id => _mimesOf[id].includes(kind.mimes[0]) && (id === current || _entryOf(id) !== null));
        if (current !== "" && !ids.includes(current))
            ids.push(current);
        return ids.map(appOf).sort((a, b) => a.name.localeCompare(b.name));
    }

    // Each of the kind's types the app says it opens; the first one always.
    function setDefault(kind, id) {
        const own = _mimesOf[id] ?? [];
        const mimes = kind.mimes.filter((m, i) => i === 0 || own.includes(m));
        // xdg-mime writes nothing, and still says it did, when the folder
        // for mimeapps.list isn't there.
        setter.command = ["sh", "-c", 'mkdir -p "${XDG_CONFIG_HOME:-$HOME/.config}" && exec xdg-mime default "$@"', "sh", id].concat(mimes);
        _pending = {
            mime: mimes[0],
            id: id,
            text: appOf(id).name + " opens " + (kind.key === "browser" || kind.key === "mail" ? kind.title.toLowerCase() + " links" : kind.title.toLowerCase()) + " now",
            name: appOf(id).name
        };
        setter.running = true;
    }
    // The pick being made, told once the defaults read back show it.
    property var _pending: null
    Process {
        id: setter
        onExited: root._readDefaults()
    }
    function _checkPending() {
        if (!_pending)
            return;
        if (defaults[_pending.mime] === _pending.id)
            say(_pending.text, false);
        else
            say("Couldn't make " + _pending.name + " the default", true);
        _pending = null;
    }

    // ── Terminal ─────────────────────────────────────────────────────
    // The one picked, "" before any is; SUPER + Return starts alacritty then.
    readonly property string terminal: ThemeState.hyprland.terminal ?? ""
    readonly property string currentTerminal: terminal !== "" ? terminal : "alacritty"
    // The program a terminal's entry starts: the first word of its command.
    function _programOf(entry) {
        const program = (entry.command ?? [])[0] ?? "";
        return /^[A-Za-z0-9._+\/-]{1,100}$/.test(program) ? program : "";
    }
    readonly property var terminals: {
        const list = DesktopEntries.applications.values.filter(e => !e.noDisplay && (e.categories ?? []).includes("TerminalEmulator") && _programOf(e) !== "").map(e => ({
                    program: _programOf(e),
                    name: e.name,
                    icon: DesktopEntryService.resolveIconPath(e.icon, e.id)
                }));
        const seen = {};
        const unique = list.filter(t => !seen[t.program] && (seen[t.program] = true));
        if (!seen[currentTerminal])
            unique.push({
                program: currentTerminal,
                name: currentTerminal,
                icon: ""
            });
        return unique.sort((a, b) => a.name.localeCompare(b.name));
    }
    function setTerminal(program, name) {
        ThemeActions.setSetting("terminal", program, "hyprland");
        say(name + " opens with SUPER + Return now", false);
    }

    function say(text, isError) {
        message = text;
        messageIsError = isError;
        _messageTimeout.restart();
    }
    Timer {
        id: _messageTimeout
        interval: 5000
        onTriggered: root.message = ""
    }
}
