pragma ComponentBehavior: Bound
import QtQuick
import QtQuick.Layouts
import qs.core
import qs.services
import "../components"
import "../widgets/SlidersCard/widgets"

// Where sound goes and comes from, and how loud each app is.
Item {
    id: root
    property real uiScale: 1.0

    signal backRequested

    implicitHeight: mainColumn.implicitHeight

    // A device to pick: the current one is marked and can't be picked again.
    component DeviceRow: Item {
        id: row
        required property var modelData
        readonly property var node: modelData
        property bool current: false
        property string icon: "speaker"
        signal picked

        Layout.fillWidth: true
        implicitHeight: 40 * root.uiScale

        Rectangle {
            anchors.fill: parent
            radius: Theme.radius
            color: row.current ? Qt.rgba(Theme.selected.r, Theme.selected.g, Theme.selected.b, 0.15) : hover.hovered ? Theme.backgroundAlt : "transparent"
            border.color: row.current ? Theme.selected : "transparent"
            border.width: Theme.widgetBorderWidth

            Behavior on color {
                AnimColor {
                    type: Anim.FastEffects
                }
            }
        }

        RowLayout {
            anchors.fill: parent
            anchors.leftMargin: 12 * root.uiScale
            anchors.rightMargin: 12 * root.uiScale
            spacing: 12 * root.uiScale

            LucideIcon {
                size: 18 * root.uiScale
                icon: row.icon
                color: row.current ? Theme.selected : Theme.foreground
            }
            Text {
                Layout.fillWidth: true
                text: AudioService.deviceName(row.node)
                elide: Text.ElideRight
                color: Theme.foreground
                font.family: Theme.fontName
                font.pixelSize: Theme.fontBody * root.uiScale
                font.bold: row.current
            }
            LucideIcon {
                visible: row.current
                size: 16 * root.uiScale
                icon: "check"
                color: Theme.selected
            }
        }

        HoverHandler {
            id: hover
            enabled: !row.current
            cursorShape: Qt.PointingHandCursor
        }
        TapHandler {
            enabled: !row.current
            onTapped: row.picked()
        }
    }

    ColumnLayout {
        id: mainColumn
        width: parent.width
        spacing: 20 * root.uiScale

        // ── Header ───────────────────────────────────────────────
        PageHeader {
            Layout.fillWidth: true
            title: "Sound"
            uiScale: root.uiScale
            onBackRequested: root.backRequested()
        }

        // ── Output ───────────────────────────────────────────────
        GlassCard {
            Layout.fillWidth: true
            implicitHeight: outputLayout.implicitHeight + (30 * root.uiScale)

            ColumnLayout {
                id: outputLayout
                anchors.fill: parent
                anchors.margins: 15 * root.uiScale
                spacing: 6 * root.uiScale

                SectionLabel {
                    text: "Output"
                    uiScale: root.uiScale
                }
                Volume {
                    uiScale: root.uiScale
                    Layout.bottomMargin: 4 * root.uiScale
                }
                Repeater {
                    model: AudioService.outputs
                    delegate: DeviceRow {
                        current: node === AudioService.sink
                        icon: (AudioService.deviceName(node) + node.name).toLowerCase().match(/headphone|headset|bluez/) ? "headphones" : "speaker"
                        onPicked: AudioService.setOutput(node)
                    }
                }
                Text {
                    visible: AudioService.outputs.length === 0
                    text: "No output device"
                    color: Theme.foreground
                    opacity: 0.6
                    font.pixelSize: Theme.fontBody * root.uiScale
                }
            }
        }

        // ── Input ────────────────────────────────────────────────
        GlassCard {
            Layout.fillWidth: true
            implicitHeight: inputLayout.implicitHeight + (30 * root.uiScale)

            ColumnLayout {
                id: inputLayout
                anchors.fill: parent
                anchors.margins: 15 * root.uiScale
                spacing: 6 * root.uiScale

                SectionLabel {
                    text: "Input"
                    uiScale: root.uiScale
                }
                Mic {
                    uiScale: root.uiScale
                    Layout.bottomMargin: 4 * root.uiScale
                }
                Repeater {
                    model: AudioService.inputs
                    delegate: DeviceRow {
                        current: node === AudioService.source
                        icon: "mic"
                        onPicked: AudioService.setInput(node)
                    }
                }
                Text {
                    visible: AudioService.inputs.length === 0
                    text: "No input device"
                    color: Theme.foreground
                    opacity: 0.6
                    font.pixelSize: Theme.fontBody * root.uiScale
                }
            }
        }

        // ── Apps ─────────────────────────────────────────────────
        GlassCard {
            Layout.fillWidth: true
            implicitHeight: appsLayout.implicitHeight + (30 * root.uiScale)

            ColumnLayout {
                id: appsLayout
                anchors.fill: parent
                anchors.margins: 15 * root.uiScale
                spacing: 10 * root.uiScale

                SectionLabel {
                    text: "Apps"
                    uiScale: root.uiScale
                }
                Repeater {
                    model: AudioService.streams
                    delegate: ColumnLayout {
                        id: app
                        required property var modelData
                        Layout.fillWidth: true
                        spacing: 2 * root.uiScale

                        Text {
                            Layout.fillWidth: true
                            text: {
                                const media = AudioService.appMedia(app.modelData);
                                const name = AudioService.appName(app.modelData);
                                return media !== "" && media !== name ? name + "  ·  " + media : name;
                            }
                            elide: Text.ElideRight
                            color: Theme.foreground
                            opacity: 0.8
                            font.family: Theme.fontName
                            font.pixelSize: Theme.fontCaption * root.uiScale
                        }
                        SliderRow {
                            uiScale: root.uiScale
                            imageSource: AudioService.appIcon(app.modelData)
                            activeIcon: "app-window"
                            mutedIcon: "volume-x"
                            isMuteable: true
                            isMuted: !!app.modelData.audio?.muted
                            value: app.modelData.audio?.volume ?? 0.0
                            onToggleMuteClicked: AudioService.toggleNodeMute(app.modelData)
                            onLiveValueMoved: newValue => AudioService.setNodeVolume(app.modelData, newValue)
                        }
                    }
                }
                Text {
                    visible: AudioService.streams.length === 0
                    text: "No app is playing sound"
                    color: Theme.foreground
                    opacity: 0.6
                    font.pixelSize: Theme.fontBody * root.uiScale
                }
            }
        }
    }
}
