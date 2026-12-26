import QtQuick
import QtQuick.Layouts
import qs.core
import qs.services

// How busy the computer is. Small: bars. Large: gauges, temperature and the
// network. The daemon sends these every few seconds anyway, for the bar.
Tile {
    id: root

    property bool large: false

    strength: DesktopWidgets.cardStrength

    readonly property real _pad: 16
    readonly property real _disk: (parseFloat(SystemStatsService.diskUsage) || 0) / 100
    readonly property var _meters: [
        {
            icon: "cpu",
            label: "CPU",
            value: SystemStatsService.cpuUsage,
            color: Theme.selected
        },
        {
            icon: "memory-stick",
            label: "RAM",
            value: SystemStatsService.ramUsage,
            color: Theme.color2
        },
        {
            icon: "hard-drive",
            label: "Disk",
            value: root._disk,
            color: Theme.color3
        }
    ]

    implicitWidth: large ? 340 : 240
    implicitHeight: (large ? largeContent.implicitHeight : smallContent.implicitHeight) + _pad * 2

    // ── Small: one bar each ───────────────────────────────────────
    ColumnLayout {
        id: smallContent
        visible: !root.large
        anchors.fill: parent
        anchors.margins: root._pad
        spacing: 10

        Repeater {
            // A count, not the list: the list is new with every reading,
            // and the rows would be made again each time.
            model: root._meters.length

            RowLayout {
                required property int index
                readonly property var modelData: root._meters[index]
                Layout.fillWidth: true
                spacing: 8

                LucideIcon {
                    icon: modelData.icon
                    color: modelData.color
                    size: 16
                }
                Text {
                    Layout.preferredWidth: 34
                    text: modelData.label
                    color: Theme.foreground
                    font.family: Theme.fontName
                    font.pixelSize: Theme.fontBody
                }
                Rectangle {
                    Layout.fillWidth: true
                    Layout.preferredHeight: 6
                    radius: Theme.roundEnds(height)
                    color: Qt.rgba(Theme.foreground.r, Theme.foreground.g, Theme.foreground.b, 0.12)

                    Rectangle {
                        width: parent.width * Math.max(0, Math.min(1, modelData.value))
                        height: parent.height
                        radius: parent.radius
                        color: modelData.color

                        Behavior on width {
                            Anim {
                                type: Anim.DataReveal
                            }
                        }
                    }
                }
                Text {
                    Layout.preferredWidth: 36
                    horizontalAlignment: Text.AlignRight
                    text: Math.round(modelData.value * 100) + "%"
                    color: Theme.foreground
                    font.family: Theme.fontName
                    font.pixelSize: Theme.fontBody
                    font.bold: true
                }
            }
        }
    }

    // ── Large: gauges and more ────────────────────────────────────
    ColumnLayout {
        id: largeContent
        visible: root.large
        anchors.fill: parent
        anchors.margins: root._pad
        spacing: 14

        RowLayout {
            Layout.fillWidth: true
            spacing: 8

            Repeater {
                model: root._meters.length // as above

                ColumnLayout {
                    required property int index
                    readonly property var modelData: root._meters[index]
                    // Equal columns over the whole width: the label fills,
                    // or the column could not grow.
                    Layout.fillWidth: true
                    Layout.preferredWidth: 1
                    spacing: 6

                    Item {
                        Layout.alignment: Qt.AlignHCenter
                        implicitWidth: 72
                        implicitHeight: 72

                        MiniGauge {
                            anchors.fill: parent
                            value: modelData.value
                            progressColor: modelData.color
                            strokeWidth: 6 // style-check: ok the gauge's thickness, a size
                        }
                        Text {
                            anchors.centerIn: parent
                            text: Math.round(modelData.value * 100) + "%"
                            color: Theme.foreground
                            font.family: Theme.fontName
                            font.pixelSize: Theme.fontTitle
                            font.bold: true
                        }
                    }
                    Text {
                        Layout.fillWidth: true
                        horizontalAlignment: Text.AlignHCenter
                        text: modelData.label
                        color: Theme.foreground
                        opacity: 0.7
                        font.family: Theme.fontName
                        font.pixelSize: Theme.fontBody
                    }
                }
            }
        }

        Rectangle {
            Layout.fillWidth: true
            Layout.preferredHeight: 1
            color: Theme.foreground
            opacity: 0.1
        }

        RowLayout {
            Layout.fillWidth: true
            spacing: 8

            Repeater {
                model: [
                    {
                        icon: "thermometer",
                        text: SystemStatsService.cpuTempText
                    },
                    {
                        icon: "arrow-down",
                        text: SystemStatsService.netDownText
                    },
                    {
                        icon: "arrow-up",
                        text: SystemStatsService.netUpText
                    }
                ]

                RowLayout {
                    required property var modelData
                    Layout.fillWidth: true
                    Layout.preferredWidth: 1
                    spacing: 6

                    LucideIcon {
                        icon: modelData.icon
                        color: Theme.selected
                        size: 16
                    }
                    Text {
                        Layout.fillWidth: true
                        text: modelData.text
                        elide: Text.ElideRight
                        color: Theme.foreground
                        font.family: Theme.fontName
                        font.pixelSize: Theme.fontBody
                    }
                }
            }
        }
    }
}
