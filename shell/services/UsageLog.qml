import QtQuick
import Quickshell.Io
import qs.services

// What was used lately and how often, kept in a JSON file in the cache:
// the SSH hosts, git repos and Docker entries the search ranks first.
// Each entry names its thing under field ("alias", "path", "key"), so
// the files written before this keep working.
// Usage: UsageLog { file: "ssh_usage.json"; field: "alias" }
QtObject {
    id: root

    required property string file
    property string field: "key"
    property int maxRecent: 10

    property var recent: []        // [{<field>, timestamp}, ...], newest first
    property var usageCounts: ({}) // {id: count}

    readonly property var recentIds: recent.map(r => r[field])

    function usageCount(id) {
        return usageCounts[id] ?? 0;
    }

    // Call when the thing is really used (not when it's only shown):
    // moves it to the front of recent and counts it.
    function record(id) {
        const filtered = recent.filter(r => r[field] !== id);
        const entry = {
            timestamp: Date.now()
        };
        entry[field] = id;
        filtered.unshift(entry);
        recent = filtered.slice(0, maxRecent);

        const counts = Object.assign({}, usageCounts);
        counts[id] = (counts[id] ?? 0) + 1;
        usageCounts = counts;

        jsonAdapter.recent = recent;
        jsonAdapter.usageCounts = usageCounts;
    }

    property FileView _store: FileView {
        path: Paths.cacheFile(root.file)
        blockLoading: true

        adapter: JsonAdapter {
            id: jsonAdapter
            property var recent: []
            property var usageCounts: ({})
        }

        onAdapterUpdated: writeAdapter()
        onLoaded: {
            root.recent = jsonAdapter.recent ?? [];
            root.usageCounts = jsonAdapter.usageCounts ?? ({});
        }
        onLoadFailed: {
            root.recent = [];
            root.usageCounts = ({});
        }
    }
}
