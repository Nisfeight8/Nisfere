pragma Singleton
import QtQuick
import Quickshell

import qs.services

Singleton {
    id: root

    property var updates: []
    property int count: 0
    property bool loading: false
    property bool updateRunning: false
    property var updateLog: []
    // Time of the last successful check, empty if there hasn't been one.
    property string lastCheck: ""
    // Why the last check failed, empty if it didn't.
    property string checkError: ""

    // pacman prints a lot of progress lines, keep only the newest ones.
    readonly property int _maxLogLines: 500
    function _appendLog(line) {
        root.updateLog = [...root.updateLog, line].slice(-root._maxLogLines);
    }

    // The daemon remembers the last check, so it can be from another day.
    function _formatCheckTime(date) {
        const isToday = date.toDateString() === new Date().toDateString();
        return Qt.formatDateTime(date, isToday ? "HH:mm" : "d MMM HH:mm");
    }

    signal updatesLoaded(int count)
    signal updateLogLine(string line, string status)

    property Connections _conn: Connections {
        target: SocketService

        function onMessageReceived(type, payload) {
            switch (type) {
            case "arch_updates":
                root.updates = payload.updates ?? [];
                root.count = payload.count ?? 0;
                root.updateRunning = payload.updateRunning ?? false;
                root.lastCheck = payload.checkedAt ? root._formatCheckTime(new Date(payload.checkedAt * 1000)) : "";
                // A cached answer is not the result of a check.
                if (!payload.cached) {
                    root.loading = false;
                    root.checkError = payload.error ?? "";
                }
                root.updatesLoaded(root.count);
                break;
            case "update_stream":
                let line = payload.line ?? "";
                let status = payload.status ?? "running";

                if (status === "start") {
                    root.updateLog = [line];
                    root.updateRunning = true;
                } else if (status === "done" || status === "error") {
                    root._appendLog(line);
                    root.updateRunning = false;
                } else {
                    root._appendLog(line);
                }
                root.updateLogLine(line, status);
                break;
            }
        }

        // The answer to a check or the end of an update is lost if the
        // daemon restarts meanwhile, so ask again what is really going on.
        function onConnected() {
            root.loading = false;
            root.loadCached();
        }
    }

    function loadCached() {
        SocketService.sendCommand("updates", "get_cached_updates", {});
    }

    function refresh() {
        root.loading = true;
        SocketService.sendCommand("updates", "check_updates", {});
    }

    function runUpdates() {
        root.updateLog = [];
        root.updateRunning = true;
        SocketService.sendCommand("updates", "run_updates", {});
    }

    function clearLog() {
        root.updateLog = [];
    }
}
