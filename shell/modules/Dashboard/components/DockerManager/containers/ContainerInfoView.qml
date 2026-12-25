import QtQuick
import QtQuick.Layouts
import qs.core
import qs.services
import "../components"

// What a container is made of, from inspect: how it runs, its ports,
// networks, mounts and environment. Values can be selected and copied.
CustomScrollView {
    id: root

    property real uiScale: 1.0
    property var details: null

    // ISO time as local "2026-12-25 14:03"; Docker's zero time is "".
    function _when(iso) {
        if (!iso || iso.startsWith("0001-"))
            return "";
        const d = new Date(iso);
        return isNaN(d) ? "" : Qt.formatDateTime(d, "yyyy-MM-dd HH:mm");
    }

    readonly property var _general: {
        const d = details;
        if (!d)
            return [];
        const rows = [["Image", d.image], ["Command", d.command], ["Created", _when(d.created)]];
        if (d.status === "running")
            rows.push(["Started", _when(d.startedAt)]);
        else {
            rows.push(["Exit code", String(d.exitCode ?? "")]);
            rows.push(["Finished", _when(d.finishedAt)]);
        }
        rows.push(["Restart policy", d.restartPolicy]);
        if (d.health)
            rows.push(["Health", d.health]);
        if (d.project)
            rows.push(["Compose", d.project + " · " + d.service]);
        rows.push(["Working dir", d.workingDir]);
        rows.push(["ID", d.id]);
        return rows.filter(r => (r[1] ?? "") !== "");
    }

    Column {
        width: parent.width
        spacing: 6 * root.uiScale

        Text {
            color: Theme.foreground
            font.bold: true
            font.family: Theme.fontName
            font.pixelSize: Theme.fontBody * root.uiScale
            text: "General"
        }
        Repeater {
            model: root._general
            delegate: RowLayout {
                required property var modelData
                width: parent.width
                spacing: 10 * root.uiScale

                Text {
                    color: Theme.foregroundAlt
                    font.family: Theme.fontName
                    font.pixelSize: Theme.fontCaption * root.uiScale
                    Layout.preferredWidth: 110 * root.uiScale
                    Layout.alignment: Qt.AlignTop
                    text: modelData[0]
                }
                TextEdit {
                    Layout.fillWidth: true
                    font.family: Theme.fontName
                    font.pixelSize: Theme.fontCaption * root.uiScale
                    readOnly: true
                    selectByMouse: true
                    wrapMode: Text.WrapAnywhere
                    text: modelData[1]
                    color: modelData[0] === "Health" ? (modelData[1] === "healthy" ? Theme.color10 : modelData[1] === "unhealthy" ? Theme.color1 : Theme.color3) : modelData[0] === "Exit code" && modelData[1] !== "0" ? Theme.color1 : Theme.foreground
                }
            }
        }

        Text {
            color: Theme.foreground
            font.bold: true
            font.family: Theme.fontName
            font.pixelSize: Theme.fontBody * root.uiScale
            topPadding: 6 * root.uiScale
            text: "Ports"
        }
        Flow {
            width: parent.width
            spacing: 6 * root.uiScale
            visible: (root.details?.ports ?? []).length > 0

            Repeater {
                model: root.details?.ports ?? []
                delegate: PortChip {
                    required property var modelData
                    uiScale: root.uiScale
                    port: modelData
                    implicitHeight: 22 * root.uiScale
                }
            }
        }
        Text {
            color: Theme.foregroundAlt
            font.family: Theme.fontName
            font.pixelSize: Theme.fontCaption * root.uiScale
            visible: (root.details?.ports ?? []).length === 0
            text: "No ports"
        }

        Text {
            color: Theme.foreground
            font.bold: true
            font.family: Theme.fontName
            font.pixelSize: Theme.fontBody * root.uiScale
            topPadding: 6 * root.uiScale
            text: "Networks"
        }
        Repeater {
            model: root.details?.networks ?? []
            delegate: TextEdit {
                required property var modelData
                width: parent.width
                color: Theme.foreground
                font.family: Theme.fontName
                font.pixelSize: Theme.fontCaption * root.uiScale
                readOnly: true
                selectByMouse: true
                wrapMode: Text.WrapAnywhere
                text: modelData.name + (modelData.ip ? "  ·  " + modelData.ip : "")
            }
        }
        Text {
            color: Theme.foregroundAlt
            font.family: Theme.fontName
            font.pixelSize: Theme.fontCaption * root.uiScale
            visible: (root.details?.networks ?? []).length === 0
            text: "No networks"
        }

        Text {
            color: Theme.foreground
            font.bold: true
            font.family: Theme.fontName
            font.pixelSize: Theme.fontBody * root.uiScale
            topPadding: 6 * root.uiScale
            text: "Mounts"
        }
        Repeater {
            model: root.details?.mounts ?? []
            delegate: TextEdit {
                required property var modelData
                width: parent.width
                color: Theme.foreground
                font.family: Theme.fontName
                font.pixelSize: Theme.fontCaption * root.uiScale
                readOnly: true
                selectByMouse: true
                wrapMode: Text.WrapAnywhere
                text: modelData.type + "  ·  " + modelData.source + "  →  " + modelData.destination + (modelData.rw ? "" : "  (read-only)")
            }
        }
        Text {
            color: Theme.foregroundAlt
            font.family: Theme.fontName
            font.pixelSize: Theme.fontCaption * root.uiScale
            visible: (root.details?.mounts ?? []).length === 0
            text: "No mounts"
        }

        Text {
            color: Theme.foreground
            font.bold: true
            font.family: Theme.fontName
            font.pixelSize: Theme.fontBody * root.uiScale
            topPadding: 6 * root.uiScale
            text: "Environment"
        }
        TextEdit {
            width: parent.width
            visible: (root.details?.env ?? []).length > 0
            font.pixelSize: Theme.fontCaption * root.uiScale
            readOnly: true
            selectByMouse: true
            wrapMode: Text.WrapAnywhere
            font.family: "Monospace"
            color: Theme.color2
            text: (root.details?.env ?? []).join("\n")
        }
        Text {
            color: Theme.foregroundAlt
            font.family: Theme.fontName
            font.pixelSize: Theme.fontCaption * root.uiScale
            visible: (root.details?.env ?? []).length === 0
            text: "No variables"
        }
    }
}
