pragma Singleton
import QtQuick
import Quickshell
import qs.services

// The git repos opened lately and how often (see UsageLog).
Singleton {
    readonly property UsageLog _log: UsageLog {
        file: "git_usage.json"
        field: "path"
    }

    readonly property var recentPaths: _log.recentIds

    function recordOpen(path) {
        _log.record(path);
    }
    function usageCount(path) {
        return _log.usageCount(path);
    }
}
