pragma Singleton
import QtQuick
import Quickshell
import Quickshell.Io
import qs.services

// Clipboard history via cliphist (pacman: cliphist).
// Requires the cliphist store daemon running in hyprland.conf:
//   exec-once = wl-paste --watch cliphist store
Singleton {
    id: root

    // [{id, preview, raw, image, thumbnail}]: image is {format, size,
    // width, height} for a picture, else null; thumbnail its file in the
    // cache once written, else "".
    property var  entries: []
    property bool loading: false

    readonly property string thumbDir: Quickshell.env("HOME") + "/.cache/nisfere/clipboard"

    // cliphist lists a picture as "[[ binary data 3 MiB png 1920x1080 ]]".
    function _imageInfo(preview) {
        const m = /^\[\[ binary data (.+?) (png|jpe?g|webp|gif|bmp) (\d+)x(\d+) \]\]$/i.exec(preview);
        return m ? {
            size: m[1],
            format: m[2].toUpperCase(),
            width: Number(m[3]),
            height: Number(m[4])
        } : null;
    }

    // ── List ─────────────────────────────────────────────────────
    property Process _listProc: Process {
        command: ["cliphist", "list"]
        stdout: StdioCollector {
            onStreamFinished: {
                const lines = text.split("\n").filter(l => l.trim() !== "");
                const list = lines.map(line => {
                    const tabIdx = line.indexOf("\t");
                    const preview = tabIdx >= 0 ? line.slice(tabIdx + 1) : line;
                    return {
                        id: tabIdx >= 0 ? line.slice(0, tabIdx) : line,
                        preview: preview,
                        raw: line,   // full line — required by cliphist decode/delete
                        image: root._imageInfo(preview),
                        thumbnail: ""
                    };
                });
                // Kept from the last list, so they don't blink out.
                const known = {};
                for (const e of root.entries)
                    if (e.thumbnail)
                        known[e.id] = e.thumbnail;
                for (const e of list)
                    e.thumbnail = known[e.id] ?? "";
                root.entries = list;
                root._writeThumbnails(list);
                root.loading = false;
            }
        }
    }

    // Each picture decoded once into the cache, named by its id; files of
    // entries no longer listed are removed. The entries get their
    // thumbnail when it is there.
    property var _pendingThumbs: []
    property Process _thumbProc: Process {
        running: false
        onExited: {
            const ids = new Set(root._pendingThumbs);
            root._pendingThumbs = [];
            const fileOf = id => root.thumbDir + "/" + id + ".img";
            // Only when one changes: a new list moves the selection to
            // the top.
            if (!root.entries.some(e => ids.has(e.id) && e.thumbnail !== fileOf(e.id)))
                return;
            root.entries = root.entries.map(e => ids.has(e.id) ? Object.assign({}, e, {
                    thumbnail: fileOf(e.id)
                }) : e);
        }
    }
    function _writeThumbnails(list) {
        if (_thumbProc.running)
            return;
        const images = list.filter(e => e.image && /^\d+$/.test(e.id));
        _pendingThumbs = images.map(e => e.id);
        _thumbProc.command = ["bash", "-c", `
            dir="$1"; shift
            mkdir -p "$dir" || exit 1
            declare -A keep
            for raw in "$@"; do
                id="\${raw%%$'\\t'*}"
                keep["$id.img"]=1
                [ -s "$dir/$id.img" ] || printf '%s' "$raw" | cliphist decode > "$dir/$id.img"
            done
            for f in "$dir"/*.img; do
                [ -e "$f" ] || continue
                [ -n "\${keep[\${f##*/}]}" ] || command rm -f -- "$f"
            done
        `, "_", thumbDir].concat(images.map(e => e.raw));
        _thumbProc.running = true;
    }

    function refresh() {
        root.loading = true;
        _listProc.running = true;
    }

    // ── Copy ─────────────────────────────────────────────────────
    // Pass the raw line as an argv element (not shell-interpolated) —
    // avoids any quoting issues with special characters in clipboard
    // content. "$1" inside the script refers to it safely regardless
    // of quotes/tabs/newlines it might contain.
    property Process _copyProc: Process { running: false }

    function copyEntry(raw) {
        _copyProc.command = [
            "bash", "-c",
            "printf '%s' \"$1\" | cliphist decode | wl-copy",
            "_", raw
        ];
        _copyProc.running = true;
        InternalNotificationService.send("Copied to clipboard", "", "edit-copy");
    }

    // ── Delete single entry ──────────────────────────────────────
    property Process _deleteProc: Process {
        running: false
        onExited: root.refresh()
    }

    function deleteEntry(raw) {
        _deleteProc.command = [
            "bash", "-c",
            "printf '%s' \"$1\" | cliphist delete",
            "_", raw
        ];
        _deleteProc.running = true;
    }

    // ── Wipe all ─────────────────────────────────────────────────
    property Process _wipeProc: Process {
        running: false
        onExited: root.refresh()
    }

    function wipeAll() {
        _wipeProc.command = ["cliphist", "wipe"];
        _wipeProc.running = true;
    }
}
