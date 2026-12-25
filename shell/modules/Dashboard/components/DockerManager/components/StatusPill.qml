import QtQuick
import qs.core

// A container's state and how long: "Running · 2 hours",
// "Exited 137 · 3 minutes ago". Red for a failed exit.
Rectangle {
    id: root

    property real uiScale: 1.0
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

    implicitWidth: label.implicitWidth + 14 * uiScale
    implicitHeight: 18 * uiScale
    radius: Theme.roundEnds(height)
    color: Qt.rgba(tone.r, tone.g, tone.b, Theme.enableWidgetBorders ? 0.14 : 0.22)
    border.width: Theme.widgetBorderWidth > 0 ? 1 : 0
    border.color: Qt.rgba(tone.r, tone.g, tone.b, 0.35)

    Row {
        id: label
        anchors.centerIn: parent
        spacing: 5 * root.uiScale

        Rectangle {
            anchors.verticalCenter: parent.verticalCenter
            width: 6 * root.uiScale
            height: width
            radius: width / 2
            color: root.tone
        }
        Text {
            color: root.tone
            font.bold: true
            font.family: Theme.fontName
            font.pixelSize: Theme.fontCaption * 0.85 * root.uiScale
            text: root._parts[0]
        }
        Text {
            visible: root._parts[1] !== ""
            color: root.tone
            opacity: 0.8
            font.family: Theme.fontName
            font.pixelSize: Theme.fontCaption * 0.85 * root.uiScale
            text: "· " + root._parts[1]
        }
    }
}
