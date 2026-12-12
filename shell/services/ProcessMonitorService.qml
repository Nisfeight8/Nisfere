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

    property Connections _conn: Connections {
        target: SocketService
        function onMessageReceived(type, payload) {
            if (type !== "process_list")
                return;
            root.processes = payload.processes ?? [];
        }
    }
}
