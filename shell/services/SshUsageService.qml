pragma Singleton
import QtQuick
import Quickshell
import qs.services

// The SSH hosts connected to lately and how often (see UsageLog).
Singleton {
    readonly property UsageLog _log: UsageLog {
        file: "ssh_usage.json"
        field: "alias"
    }

    readonly property var recentAliases: _log.recentIds

    function recordConnect(alias) {
        _log.record(alias);
    }
    function usageCount(alias) {
        return _log.usageCount(alias);
    }
}
