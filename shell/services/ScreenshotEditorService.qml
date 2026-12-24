pragma Singleton
import QtQuick
import Quickshell
import Quickshell.Io
import Quickshell.Hyprland
import qs.services

// The screenshot editor's state (the editor itself is
// modules/ScreenshotEditor). Two ways in: the screen in use, frozen, to
// pick an area from and mark up (an "Area" screenshot), or an image
// already saved, from its notification's Edit.
Singleton {
    id: root

    property bool active: false
    // The monitor it shows on.
    property string screenName: ""
    // The image being edited, as a file:// url.
    property string source: ""
    // A frozen screen: an area is still to be picked.
    property bool frozen: false

    readonly property string _runtimeDir: Quickshell.env("XDG_RUNTIME_DIR") || "/tmp"
    readonly property string _frozenPath: _runtimeDir + "/nisfere-screenshot-frozen.png"
    // Where the editor writes what it made, before it goes on.
    readonly property string exportPath: _runtimeDir + "/nisfere-screenshot-edited.png"

    signal opened
    signal closed

    property var _onOpened: null

    // Freezes the screen in use. `done` runs once it shows, or failed.
    function openFrozen(done) {
        if (root.active || _freezeProc.running)
            return;
        root._onOpened = done ?? null;
        root.screenName = Hyprland.focusedMonitor?.name ?? "";
        _freezeProc.command = ["grim", "-o", root.screenName, root._frozenPath];
        _freezeProc.running = true;
    }

    function openFile(path) {
        if (root.active)
            return;
        root.screenName = Hyprland.focusedMonitor?.name ?? "";
        // The query makes Image read it again rather than from its cache.
        root.source = "file://" + path + "?" + Date.now();
        root.frozen = false;
        root.active = true;
        root.opened();
    }

    function close() {
        if (!root.active)
            return;
        root.active = false;
        root.source = "";
        root.closed();
    }

    property Process _freezeProc: Process {
        onExited: code => {
            const done = root._onOpened;
            root._onOpened = null;
            if (code === 0) {
                root.source = "file://" + root._frozenPath + "?" + Date.now();
                root.frozen = true;
                root.active = true;
                root.opened();
            } else {
                ScreenshotService.failed("grim failed (exit " + code + ")");
            }
            if (done)
                done();
        }
    }

    // ── What comes out ────────────────────────────────────────────
    // After the editor wrote exportPath: kept in Screenshots (and copied),
    // or only copied.
    function deliver(keep) {
        const copy = `wl-copy --type image/png < "$1" >/dev/null 2>&1`;
        if (keep) {
            const path = ScreenshotService._outputPath();
            _deliverProc.kept = path;
            _deliverProc.command = ["bash", "-c", `mkdir -p "$(dirname "$2")" && cp -- "$1" "$2" && ${copy.replace('"$1"', '"$2"')}`, "_", root.exportPath, path];
        } else {
            _deliverProc.kept = "";
            _deliverProc.command = ["bash", "-c", copy, "_", root.exportPath];
        }
        _deliverProc.running = true;
    }

    property Process _deliverProc: Process {
        property string kept: ""
        onExited: code => {
            if (code !== 0)
                ScreenshotService.failed("Couldn't " + (kept !== "" ? "save" : "copy") + " the screenshot (exit " + code + ")");
            else if (kept !== "")
                ScreenshotService.notifySaved(kept);
            else
                InternalNotificationService.send("Screenshot copied", "Paste it anywhere", "edit-copy", "low");
        }
    }
}
