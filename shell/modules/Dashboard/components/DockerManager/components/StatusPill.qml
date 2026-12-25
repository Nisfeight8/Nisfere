import QtQuick
import qs.core

// A container's state and how long: "Running · 2 hours",
// "Exited 137 · 3 minutes ago". Red for a failed exit.
Tag {
    id: root

    property string status: ""      // running, exited, ...
    property string statusText: ""  // Docker's "Up 2 hours (healthy)"

    readonly property var _parts: {
        const text = statusText.replace(/\s*\((healthy|unhealthy|health: starting)\)/, "");
        if (status === "running")
            return ["Running", text.replace(/^Up\s+/, "")];
        const exited = /^Exited \((-?\d+)\)\s*(.*)$/.exec(text);
        if (exited)
            return [exited[1] === "0" ? "Exited" : "Exited " + exited[1], exited[2]];
        return [status.charAt(0).toUpperCase() + status.slice(1), ""];
    }
    readonly property bool failed: status === "dead" || (status === "exited" && _parts[0] !== "Exited")
    readonly property color tone: status === "running" ? Theme.color10 : failed ? Theme.color1 : status === "restarting" ? Theme.color3 : status === "paused" ? Theme.color11 : status === "created" ? Theme.color6 : Theme.foregroundAlt

    implicitHeight: 18 * uiScale
    tint: tone
    dot: true
    bold: true
    text: _parts[0]
    detail: _parts[1]
}
