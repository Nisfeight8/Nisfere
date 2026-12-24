pragma Singleton
import QtQuick
import Quickshell
import Quickshell.Io
import Quickshell.Hyprland
import qs.services

// Screen recording with gpu-screen-recorder: the GPU encodes (VAAPI on
// AMD/Intel, NVENC on NVIDIA), so it stays smooth at 60 fps without
// loading the CPU. What it records: the screen in use, the focused
// window's area, or an area picked by hand. The sound, a countdown and
// where files go are settings (shell scope).
Singleton {
    id: root

    // ── State ─────────────────────────────────────────────────────
    property bool isRecording: false
    property string outputPath: ""
    property int duration: 0
    // Seconds left before it starts; 0 when not counting.
    property int countdown: 0

    // ── Settings ──────────────────────────────────────────────────
    // "none", "output" (what the computer plays), "input" (microphone)
    // or "both".
    readonly property string audio: ThemeState.shell.recordAudio ?? "output"
    // Seconds to wait before recording: 0 or 3.
    readonly property int delay: ThemeState.shell.recordDelay ?? 0

    function setAudio(value) {
        ThemeActions.setSetting("recordAudio", value, "shell");
    }
    function setDelay(seconds) {
        ThemeActions.setSetting("recordDelay", seconds, "shell");
    }

    // ── Signals ───────────────────────────────────────────────────
    signal started(string path)
    signal stopped(string path)
    signal failed(string error)

    onFailed: error => InternalNotificationService.send("Recording failed", error, "dialog-error", "critical")

    function _outputPath() {
        const dir = Quickshell.env("HOME") + "/Videos/Recordings";
        return dir + "/" + Qt.formatDateTime(new Date(), "yyyyMMdd_HHmmss") + ".mp4";
    }

    function _audioArgs() {
        switch (root.audio) {
        case "none":
            return [];
        case "input":
            return ["-a", "default_input"];
        case "both":
            // One track with both mixed in.
            return ["-a", "default_output|default_input"];
        default:
            return ["-a", "default_output"];
        }
    }

    // `target` is a monitor name or "region" (then `region` is WxH+X+Y,
    // in the same layout coordinates slurp gives).
    function _command(target, region) {
        const dir = root.outputPath.substring(0, root.outputPath.lastIndexOf("/"));
        const args = ["gpu-screen-recorder", "-w", target];
        if (region)
            args.push("-region", region);
        // h264 and aac: what every player, editor and site takes.
        args.push("-f", "60", "-k", "h264", "-ac", "aac", ...root._audioArgs(), "-v", "no", "-o", root.outputPath);
        // exec: the recorder takes the shell's place, so stop()'s signal
        // reaches it.
        return ["bash", "-c", 'mkdir -p -- "$1" && shift && exec "$@"', "_", dir, ...args];
    }

    // ── The recorder ──────────────────────────────────────────────
    property Process _recorderProc: Process {
        running: false
        stderr: StdioCollector {
            id: recorderErrors
        }
        onExited: code => {
            root.isRecording = false;
            root._durationTimer.stop();
            // SIGINT is how it's stopped: it saves and exits with 0.
            if (code === 0 && root.duration > 0) {
                InternalNotificationService.sendWithActions("Recording saved", root.outputPath.split("/").pop() + " · " + root.formatDuration(), "video", "normal", [
                    {
                        id: "open",
                        label: "Open Video",
                        command: ["xdg-open", root.outputPath]
                    },
                    {
                        id: "show",
                        label: "Show in Files",
                        command: ["dbus-send", "--session", "--dest=org.freedesktop.FileManager1", "--type=method_call", "/org/freedesktop/FileManager1", "org.freedesktop.FileManager1.ShowItems", `array:string:file://${root.outputPath}`, "string:"]
                    }
                ]);
                root.stopped(root.outputPath);
            } else {
                const lines = recorderErrors.text.trim().split("\n").filter(l => l.trim() !== "");
                const last = lines.length > 0 ? lines[lines.length - 1] : "";
                root.failed(code === 127 ? "gpu-screen-recorder is not installed" : last !== "" ? last : "gpu-screen-recorder stopped (exit " + code + ")");
            }
        }
    }

    property Timer _durationTimer: Timer {
        interval: 1000
        repeat: true
        onTriggered: root.duration++
    }

    // What waits to run: after the dashboard has slid away, and after
    // the countdown, if there is one.
    property var _pendingCommand: null

    // Gives the dashboard time to finish closing, so the first frames
    // don't show it on its way out. The same wait follows the countdown,
    // for its number to go.
    property Timer _pendingStartTimer: Timer {
        interval: ShellState.drawerDelayInterval
        onTriggered: {
            if (root.delay > 0 && root.countdown === 0 && !root._counted) {
                root._counted = true;
                root.countdown = root.delay;
                root._countdownTimer.start();
            } else {
                root._launch();
            }
        }
    }
    property bool _counted: false
    property Timer _countdownTimer: Timer {
        interval: 1000
        repeat: true
        onTriggered: {
            root.countdown--;
            if (root.countdown <= 0) {
                stop();
                root._pendingStartTimer.restart();
            }
        }
    }

    function _schedule(command) {
        root._pendingCommand = command;
        root._counted = false;
        _pendingStartTimer.restart();
    }

    function _launch() {
        const command = root._pendingCommand;
        root._pendingCommand = null;
        if (!command)
            return;
        root.duration = 0;
        root.isRecording = true;
        _recorderProc.command = command;
        _recorderProc.running = true;
        _durationTimer.start();
        root.started(root.outputPath);
    }

    // The focused window's area, read when recording is asked for.
    property Process _windowProc: Process {
        command: ["hyprctl", "activewindow", "-j"]
        stdout: StdioCollector {
            onStreamFinished: {
                let region = "";
                try {
                    const w = JSON.parse(text);
                    if (w.size && w.at)
                        region = `${w.size[0]}x${w.size[1]}+${w.at[0]}+${w.at[1]}`;
                } catch (e) {}
                // No window: the screen in use.
                root._schedule(region !== "" ? root._command("region", region) : root._command(root._monitor()));
            }
        }
    }

    function _monitor() {
        return Hyprland.focusedMonitor?.name ?? "screen";
    }

    // ── Public API ────────────────────────────────────────────────
    readonly property bool busy: isRecording || countdown > 0 || _pendingStartTimer.running || _windowProc.running

    function start(mode) {
        if (root.busy)
            return;
        root.outputPath = root._outputPath();

        switch (mode) {
        case "full":
            root._schedule(root._command(root._monitor()));
            break;
        case "window":
            _windowProc.running = true;
            break;
        case "area":
            AreaPickerService.request((x, y, w, h) => {
                root._schedule(root._command("region", `${Math.round(w)}x${Math.round(h)}+${Math.round(x)}+${Math.round(y)}`));
            }, () => {});
            break;
        }
    }

    // Stops a recording, or one still counting down.
    function stop() {
        if (root.countdown > 0 || _pendingStartTimer.running) {
            _countdownTimer.stop();
            _pendingStartTimer.stop();
            root.countdown = 0;
            root._pendingCommand = null;
            return;
        }
        if (!root.isRecording)
            return;
        // SIGINT: it finishes the file and exits.
        _recorderProc.signal(2);
    }

    function formatDuration() {
        let h = Math.floor(root.duration / 3600);
        let m = Math.floor((root.duration % 3600) / 60);
        let s = root.duration % 60;
        let pad = n => n.toString().padStart(2, "0");
        return h > 0 ? `${h}:${pad(m)}:${pad(s)}` : `${pad(m)}:${pad(s)}`;
    }
}
