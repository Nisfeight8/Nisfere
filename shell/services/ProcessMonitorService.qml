pragma Singleton
import QtQuick
import Quickshell
import Quickshell.Io

import qs.services

// Polls the daemon for the process list — but ONLY while `polling` is
// true (the System Monitor tool sets this on open/close). Same lesson
// learned from AudioVisualizer: don't do expensive periodic work when
// nobody's looking at the result.
Singleton {
    id: root

    property var processes: []
    property bool polling: false
    property int swapUsedMb: 0
    property int swapTotalMb: 0

    // The name of what is being ended (a process or a group), "" when
    // nothing is.
    property string ending: ""
    // After an end: what is still running and can be force killed
    // ({name, targets}), or what went wrong ({name, message}). One at a
    // time, until dismissed or replaced.
    property var survivors: null
    property var endError: null
    signal endFinished(string name)

    // Stops the automatic refresh, refresh() still works. Not saved: the
    // list is live again the next time the tool opens.
    property bool paused: false
    onPollingChanged: paused = false

    readonly property var intervalChoices: [1, 3, 5, 10]
    property int intervalSeconds: 3

    function cycleInterval() {
        const next = root.intervalChoices.indexOf(root.intervalSeconds) + 1;
        root.intervalSeconds = root.intervalChoices[next % root.intervalChoices.length];
        _intervalFile.setText(String(root.intervalSeconds));
        root.paused = false;
    }

    property FileView _intervalFile: FileView {
        blockLoading: true
        path: Quickshell.env("HOME") + "/.cache/nisfere/process_refresh_interval"
        onLoaded: {
            const saved = parseInt(text());
            if (root.intervalChoices.includes(saved))
                root.intervalSeconds = saved;
        }
    }

    property Timer _pollTimer: Timer {
        interval: root.intervalSeconds * 1000
        repeat: true
        running: root.polling && !root.paused
        triggeredOnStart: true
        onTriggered: root.refresh()
    }

    function refresh() {
        SocketService.sendCommand("processes", "get_processes", {});
    }

    // targets: [{pid, start}], the start telling a process apart from a
    // later one with the same pid. force: SIGKILL instead of SIGTERM.
    function end(name, targets, force) {
        if (root.ending !== "" || targets.length === 0)
            return;
        root.survivors = null;
        root.endError = null;
        root.ending = name;
        _endTimeout.restart();
        SocketService.sendCommand("processes", "end", {
            name: name,
            targets: targets,
            force: !!force
        });
    }
    function dismissEndMessage() {
        root.survivors = null;
        root.endError = null;
    }

    // The daemon answers within a few seconds; this only covers no answer.
    property Timer _endTimeout: Timer {
        interval: 15000
        onTriggered: {
            root.endError = {
                name: root.ending,
                message: "No answer from the daemon: is it running?"
            };
            root.ending = "";
        }
    }

    property Connections _conn: Connections {
        target: SocketService
        function onMessageReceived(type, payload) {
            if (type === "process_end_result") {
                root._endTimeout.stop();
                const name = payload.name ?? root.ending;
                root.ending = "";
                const failed = payload.failed ?? [];
                const alive = payload.stillRunning ?? [];
                if (failed.length > 0) {
                    const reasons = [...new Set(failed.map(f => f.reason))];
                    root.endError = {
                        name: name,
                        message: (failed.length === 1 ? "1 process wasn't ended: " : failed.length + " processes weren't ended: ") + reasons.join(", ")
                    };
                } else if (alive.length > 0) {
                    root.survivors = {
                        name: name,
                        targets: alive,
                        force: !!payload.force
                    };
                }
                root.endFinished(name);
                root.refresh();
                return;
            }
            if (type !== "process_list")
                return;
            root.processes = payload.processes ?? [];
            root.swapUsedMb = payload.swapUsedMb ?? 0;
            root.swapTotalMb = payload.swapTotalMb ?? 0;
        }
    }
}
