import QtQuick
import QtQuick.Layouts
import qs.core
import qs.services
import "../components"

// What a container is made of, from inspect, as cards: how it runs, its
// ports, networks, mounts and environment. Values can be selected and copied.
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
    readonly property var _ports: details?.ports ?? []
    readonly property var _networks: details?.networks ?? []
    readonly property var _mounts: details?.mounts ?? []
    readonly property var _env: details?.env ?? []

    Column {
        width: parent.width
        spacing: 8 * root.uiScale

        // ── How it runs ──
        Rectangle {
            width: parent.width
            height: general.implicitHeight + 20 * root.uiScale
            radius: Theme.radius
            color: Theme.cardColor
            border.color: Theme.borderColor
            border.width: Theme.widgetBorderWidth

            Column {
                id: general
                x: 12 * root.uiScale
                y: 10 * root.uiScale
                width: parent.width - 24 * root.uiScale
                spacing: 5 * root.uiScale

                Repeater {
                    model: root._general
                    delegate: RowLayout {
                        required property var modelData
                        width: parent.width
                        spacing: 10 * root.uiScale

                        Text {
                            Layout.preferredWidth: 110 * root.uiScale
                            Layout.alignment: Qt.AlignTop
                            color: Theme.foregroundAlt
                            font.family: Theme.fontName
                            font.pixelSize: Theme.fontCaption * root.uiScale
                            text: modelData[0]
                        }
                        TextEdit {
                            Layout.fillWidth: true
                            color: modelData[0] === "Health" ? (modelData[1] === "healthy" ? Theme.color10 : modelData[1] === "unhealthy" ? Theme.color1 : Theme.color3) : modelData[0] === "Exit code" && modelData[1] !== "0" ? Theme.color1 : Theme.foreground
                            font.family: Theme.fontName
                            font.pixelSize: Theme.fontCaption * root.uiScale
                            readOnly: true
                            selectByMouse: true
                            wrapMode: Text.WrapAnywhere
                            text: modelData[1]
                        }
                    }
                }
            }
        }

        // ── Ports, networks and mounts, side by side as space allows ──
        Flow {
            width: parent.width
            spacing: 8 * root.uiScale

            Repeater {
                model: ["Ports", "Networks", "Mounts"]
                delegate: Rectangle {
                    id: card
                    required property string modelData
                    readonly property var lines: modelData === "Networks" ? root._networks.map(n => n.name + (n.ip ? "  ·  " + n.ip : "")) : modelData === "Mounts" ? root._mounts.map(m => m.type + "  ·  " + m.source + "  →  " + m.destination + (m.rw ? "" : "  (read-only)")) : []
                    readonly property bool empty: modelData === "Ports" ? root._ports.length === 0 : lines.length === 0
                    // Mounts are long: a full row. The others share one.
                    width: modelData === "Mounts" ? parent.width : (parent.width - 8 * root.uiScale) / 2
                    height: cardBody.implicitHeight + 20 * root.uiScale
                    radius: Theme.radius
                    color: Theme.cardColor
                    border.color: Theme.borderColor
                    border.width: Theme.widgetBorderWidth

                    Column {
                        id: cardBody
                        x: 12 * root.uiScale
                        y: 10 * root.uiScale
                        width: parent.width - 24 * root.uiScale
                        spacing: 6 * root.uiScale

                        Row {
                            spacing: 6 * root.uiScale
                            LucideIcon {
                                anchors.verticalCenter: parent.verticalCenter
                                icon: card.modelData === "Ports" ? "plug" : card.modelData === "Networks" ? "network" : "hard-drive"
                                size: 13 * root.uiScale
                                color: Theme.selected
                            }
                            Text {
                                anchors.verticalCenter: parent.verticalCenter
                                color: Theme.foreground
                                font.bold: true
                                font.family: Theme.fontName
                                font.pixelSize: Theme.fontBody * root.uiScale
                                text: card.modelData
                            }
                        }
                        Flow {
                            visible: card.modelData === "Ports" && !card.empty
                            width: parent.width
                            spacing: 6 * root.uiScale
                            Repeater {
                                model: card.modelData === "Ports" ? root._ports : []
                                delegate: PortChip {
                                    required property var modelData
                                    uiScale: root.uiScale
                                    port: modelData
                                    implicitHeight: 22 * root.uiScale
                                }
                            }
                        }
                        Repeater {
                            model: card.lines
                            delegate: TextEdit {
                                required property string modelData
                                width: cardBody.width
                                color: Theme.foreground
                                font.family: Theme.fontName
                                font.pixelSize: Theme.fontCaption * root.uiScale
                                readOnly: true
                                selectByMouse: true
                                wrapMode: Text.WrapAnywhere
                                text: modelData
                            }
                        }
                        Text {
                            visible: card.empty
                            color: Theme.foregroundAlt
                            font.family: Theme.fontName
                            font.pixelSize: Theme.fontCaption * root.uiScale
                            text: "None"
                        }
                    }
                }
            }
        }

        // ── Environment ──
        Rectangle {
            width: parent.width
            height: envBody.implicitHeight + 20 * root.uiScale
            radius: Theme.radius
            color: Theme.cardColor
            border.color: Theme.borderColor
            border.width: Theme.widgetBorderWidth

            Column {
                id: envBody
                x: 12 * root.uiScale
                y: 10 * root.uiScale
                width: parent.width - 24 * root.uiScale
                spacing: 6 * root.uiScale

                Row {
                    spacing: 6 * root.uiScale
                    LucideIcon {
                        anchors.verticalCenter: parent.verticalCenter
                        icon: "variable"
                        size: 13 * root.uiScale
                        color: Theme.selected
                    }
                    Text {
                        anchors.verticalCenter: parent.verticalCenter
                        color: Theme.foreground
                        font.bold: true
                        font.family: Theme.fontName
                        font.pixelSize: Theme.fontBody * root.uiScale
                        text: "Environment"
                    }
                }
                TextEdit {
                    width: parent.width
                    visible: root._env.length > 0
                    color: Theme.color2
                    font.family: "Monospace"
                    font.pixelSize: Theme.fontCaption * root.uiScale
                    readOnly: true
                    selectByMouse: true
                    wrapMode: Text.WrapAnywhere
                    text: root._env.join("\n")
                }
                Text {
                    visible: root._env.length === 0
                    color: Theme.foregroundAlt
                    font.family: Theme.fontName
                    font.pixelSize: Theme.fontCaption * root.uiScale
                    text: "None"
                }
            }
        }
    }
}
