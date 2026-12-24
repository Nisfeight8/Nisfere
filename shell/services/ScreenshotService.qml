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
                InternalNotificationService.sendWithActions("Screenshot saved", root.lastCapture.split("/").pop() + " · copied", root.lastCapture, "normal", [
                    {
                        id: "open",
                        label: "Open Image",
                        command: ["xdg-open", root.lastCapture]
                    },
                    {
                        id: "show",
                        label: "Show in Files",
                        command: ["dbus-send", "--session", "--dest=org.freedesktop.FileManager1", "--type=method_call", "/org/freedesktop/FileManager1", "org.freedesktop.FileManager1.ShowItems", `array:string:file://${root.lastCapture}`, "string:"]
                    }
                ]);
            } else {
                root.failed("grim failed (exit " + code + ")");
            }
        }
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
        property string pendingCmd: ""
        onTriggered: root._run(pendingCmd)
    }

    function _scheduleCapture(bashCmd) {
        root.isCapturing = true;
        _pendingCaptureTimer.pendingCmd = bashCmd;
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

    property bool areaPickerActive: false

    property Timer _areaCaptureTimer: Timer {
        interval: 60
        property string geom
        onTriggered: {
            root.lastCapture = root._outputPath();
            root._run(`grim -g "${geom}" '${root.lastCapture}'`);
        }
    }

    function _runAreaCapture(x, y, w, h) {
        _areaCaptureTimer.geom = `${Math.round(x)},${Math.round(y)} ${Math.round(w)}x${Math.round(h)}`;
        _areaCaptureTimer.start();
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

    // `waited`: the dashboard is long gone, no need to wait for it.
    function _captureNow(mode, waited) {
        const run = command => waited ? root._run(command) : root._scheduleCapture(command);
        switch (mode) {
        case "full":
            root.lastCapture = root._outputPath();
            // The screen in use: grim alone would take all of them.
            run(`grim -o "$(hyprctl activeworkspace -j | jq -r '.monitor')" '${root.lastCapture}'`);
            break;
        case "area":
            root.isCapturing = true;
            AreaPickerService.request((x, y, w, h) => root._runAreaCapture(x, y, w, h), () => {
                root.isCapturing = false;
            });
            break;
        case "window":
            root.lastCapture = root._outputPath();
            // Falls back to the whole monitor when no window is focused.
            run(`geom=$(hyprctl activewindow -j | jq -r 'select(.size) | "\\(.at[0]),\\(.at[1]) \\(.size[0])x\\(.size[1])"')
if [ -n "$geom" ]; then
    grim -g "$geom" '${root.lastCapture}'
else
    grim -o "$(hyprctl activeworkspace -j | jq -r '.monitor')" '${root.lastCapture}'
fi`);
            break;
        }
    }

    function cancel() {
        _delayTimer.stop();
        _startCountdown.stop();
        _afterCountdown.stop();
        _pendingCaptureTimer.stop();
        if (_captureProc.running)
            _captureProc.running = false;
        root.isCapturing = false;
        root.countdown = 0;
    }
}
