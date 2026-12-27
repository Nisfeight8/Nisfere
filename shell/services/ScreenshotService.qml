pragma Singleton
import QtQuick
import Quickshell
import Quickshell.Io
import qs.services

Singleton {
    id: root

    // ── State ─────────────────────────────────────────────────────
    property bool isCapturing: false
    property int countdown: 0
    property string lastCapture: ""

    // Seconds to wait before taking it, for any kind: 0, 2 or 5.
    readonly property int delay: ThemeState.shell.screenshotDelay ?? 0
    function setDelay(seconds) {
        ThemeActions.setSetting("screenshotDelay", seconds, "shell");
    }

    // ── Signals ───────────────────────────────────────────────────
    signal captured(string path)
    signal failed(string error)
    signal countdownTick(int remaining)

    onFailed: error => InternalNotificationService.send("Screenshot failed", error, "dialog-error", "critical")

    function _outputPath() {
        let dir = Quickshell.env("HOME") + "/Pictures/Screenshots";
        return dir + "/" + Qt.formatDateTime(new Date(), "yyyyMMdd_HHmmss") + ".png";
    }

    // ── Single shell command per mode ───────────────────────────────
    property Process _captureProc: Process {
        running: false
        onExited: code => {
            root.isCapturing = false;
            if (code === 0) {
                root.captured(root.lastCapture);
                root.notifySaved(root.lastCapture);
            } else {
                root.failed("grim failed (exit " + code + ")");
            }
        }
    }

    // Saved and copied: open it, show it, or mark it up (ScreenshotEditor).
    function notifySaved(path) {
        InternalNotificationService.sendWithActions("Screenshot saved", path.split("/").pop() + " · copied", path, "normal", [
            {
                id: "edit",
                label: "Edit",
                run: () => ScreenshotEditorService.openFile(path)
            },
            {
                id: "open",
                label: "Open Image",
                command: ["xdg-open", path]
            },
            {
                id: "show",
                label: "Show in Files",
                command: ["dbus-send", "--session", "--dest=org.freedesktop.FileManager1", "--type=method_call", "/org/freedesktop/FileManager1", "org.freedesktop.FileManager1.ShowItems", `array:string:file://${path}`, "string:"]
            }
        ]);
    }

    // Saved, then put on the clipboard too. wl-copy stays behind to serve
    // it: its output goes nowhere, so this process can end.
    function _run(bashCmd) {
        const copy = `wl-copy --type image/png < '${root.lastCapture}' >/dev/null 2>&1 || true`;
        _captureProc.command = ["bash", "-c", `mkdir -p "$(dirname '${root.lastCapture}')" && { ${bashCmd}; } && ${copy}`];
        _captureProc.running = true;
    }

    // ── Pending-capture delay ────────────────────────────────────────
    // Gives the Dashboard drawer time to finish its close-slide
    // animation before grim actually fires — otherwise "Full screen" and
    // "Window" modes catch the drawer itself mid-close in the screenshot.
    property Timer _pendingCaptureTimer: Timer {
        interval: ShellState.drawerDelayInterval
        property var pendingShot: null
        onTriggered: pendingShot()
    }

    function _scheduleCapture(shot) {
        root.isCapturing = true;
        _pendingCaptureTimer.pendingShot = shot;
        _pendingCaptureTimer.restart();
    }

    // ── Countdown (any mode) ───────────────────────────────────────
    // Counts down after the dashboard has gone, then waits for the
    // number itself to go (CountdownOverlay) before the shot.
    property string _delayedMode: ""
    property Timer _delayTimer: Timer {
        interval: 1000
        repeat: true
        onTriggered: {
            root.countdown--;
            root.countdownTick(root.countdown);
            if (root.countdown <= 0) {
                stop();
                root._afterCountdown.restart();
            }
        }
    }
    property Timer _afterCountdown: Timer {
        interval: ShellState.drawerDelayInterval
        onTriggered: root._captureNow(root._delayedMode, true)
    }
    property Timer _startCountdown: Timer {
        interval: ShellState.drawerDelayInterval
        onTriggered: {
            root.countdown = root.delay;
            root.countdownTick(root.countdown);
            root._delayTimer.start();
        }
    }

    property Timer _freezeTimer: Timer {
        interval: ShellState.drawerDelayInterval
        onTriggered: ScreenshotEditorService.openFrozen(() => root.isCapturing = false)
    }

    // ── Public API ────────────────────────────────────────────────
    // mode: "full", "window" or "area"; after the delay, if one is set.
    function capture(mode) {
        if (root.isCapturing)
            return;
        if (root.delay > 0) {
            root.isCapturing = true;
            root._delayedMode = mode;
            _startCountdown.restart();
            return;
        }
        _captureNow(mode, false);
    }

    // The screen in use: grim alone would take all of them.
    function _shootScreen() {
        root._run(`grim -o '${HyprlandData.focusedMonitor?.name ?? ""}' '${root.lastCapture}'`);
    }
    // The focused window, or the whole screen when there is none.
    function _shootWindow() {
        HyprlandData.readActiveWindowArea(a => {
            // Cancelled meanwhile.
            if (!root.isCapturing)
                return;
            if (a)
                root._run(`grim -g '${a.x},${a.y} ${a.width}x${a.height}' '${root.lastCapture}'`);
            else
                root._shootScreen();
        });
    }

    // `waited`: the dashboard is long gone, no need to wait for it.
    function _captureNow(mode, waited) {
        const run = shot => waited ? shot() : root._scheduleCapture(shot);
        switch (mode) {
        case "full":
            root.lastCapture = root._outputPath();
            run(root._shootScreen);
            break;
        case "area":
            // The screen freezes and the area is picked, and marked up, on
            // it (ScreenshotEditor), once the dashboard has gone.
            root.isCapturing = true;
            if (waited)
                ScreenshotEditorService.openFrozen(() => root.isCapturing = false);
            else
                _freezeTimer.restart();
            break;
        case "window":
            root.lastCapture = root._outputPath();
            run(root._shootWindow);
            break;
        }
    }

    function cancel() {
        _delayTimer.stop();
        _startCountdown.stop();
        _afterCountdown.stop();
        _freezeTimer.stop();
        _pendingCaptureTimer.stop();
        if (_captureProc.running)
            _captureProc.running = false;
        root.isCapturing = false;
        root.countdown = 0;
    }
}
