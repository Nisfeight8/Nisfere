pragma Singleton
import QtQuick
import Quickshell
import qs.services

// The Docker entries acted on lately and how often (see UsageLog). It
// keeps two kinds in one file, so callers prefix their keys
// ("compose:<name>", "container:<name>").
Singleton {
    readonly property UsageLog _log: UsageLog {
        file: "docker_usage.json"
        field: "key"
    }

    readonly property var recentKeys: _log.recentIds

    function recordUse(key) {
        _log.record(key);
    }
    function usageCount(key) {
        return _log.usageCount(key);
    }
}
