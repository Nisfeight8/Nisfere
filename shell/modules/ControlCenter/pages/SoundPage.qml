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

    ColumnLayout {
        id: mainColumn
        width: parent.width
        spacing: 18 * root.uiScale

        // ── Header ───────────────────────────────────────────────
        PageHeader {
            Layout.fillWidth: true
            title: "Sound"
            uiScale: root.uiScale
            onBackRequested: root.backRequested()
        }

        // ── Output ───────────────────────────────────────────────
        // Each group as on the Wi-Fi page: its label, then a card for the
        // level and one per device.
        ColumnLayout {
            Layout.fillWidth: true
            spacing: 6 * root.uiScale

            SectionLabel {
                Layout.bottomMargin: 2 * root.uiScale
                text: "Output"
                uiScale: root.uiScale
            }
            Card {
                Layout.fillWidth: true
                implicitHeight: volume.implicitHeight + 20 * root.uiScale

                Volume {
                    id: volume
                    anchors {
                        verticalCenter: parent.verticalCenter
                        left: parent.left
                        right: parent.right
                        leftMargin: 12 * root.uiScale
                        rightMargin: 12 * root.uiScale
                    }
                    uiScale: root.uiScale
                }
            }
            Repeater {
                model: AudioService.outputs
                delegate: AudioDeviceRow {
                    required property var modelData
                    Layout.fillWidth: true
                    node: modelData
                    uiScale: root.uiScale
                    current: modelData === AudioService.sink
                    icon: (AudioService.deviceName(modelData) + modelData.name).toLowerCase().match(/headphone|headset|bluez/) ? "headphones" : "speaker"
                    onPicked: AudioService.setOutput(modelData)
                }
            }
            Text {
                Layout.topMargin: 2 * root.uiScale
                visible: AudioService.outputs.length === 0
                text: "No output device"
                color: Theme.foreground
                opacity: 0.5
                font.family: Theme.fontName
                font.pixelSize: Theme.fontCaption * root.uiScale
            }
        }

        // ── Input ────────────────────────────────────────────────
        ColumnLayout {
            Layout.fillWidth: true
            spacing: 6 * root.uiScale

            SectionLabel {
                Layout.bottomMargin: 2 * root.uiScale
                text: "Input"
                uiScale: root.uiScale
            }
            Card {
                Layout.fillWidth: true
                implicitHeight: mic.implicitHeight + 20 * root.uiScale

                Mic {
                    id: mic
                    anchors {
                        verticalCenter: parent.verticalCenter
                        left: parent.left
                        right: parent.right
                        leftMargin: 12 * root.uiScale
                        rightMargin: 12 * root.uiScale
                    }
                    uiScale: root.uiScale
                }
            }
            Repeater {
                model: AudioService.inputs
                delegate: AudioDeviceRow {
                    required property var modelData
                    Layout.fillWidth: true
                    node: modelData
                    uiScale: root.uiScale
                    current: modelData === AudioService.source
                    icon: "mic"
                    onPicked: AudioService.setInput(modelData)
                }
            }
            Text {
                Layout.topMargin: 2 * root.uiScale
                visible: AudioService.inputs.length === 0
                text: "No input device"
                color: Theme.foreground
                opacity: 0.5
                font.family: Theme.fontName
                font.pixelSize: Theme.fontCaption * root.uiScale
            }
        }

        // ── Apps ─────────────────────────────────────────────────
        ColumnLayout {
            Layout.fillWidth: true
            spacing: 6 * root.uiScale

            SectionLabel {
                Layout.bottomMargin: 2 * root.uiScale
                text: "Apps"
                uiScale: root.uiScale
            }
            Repeater {
                model: AudioService.streams
                delegate: Card {
                    id: app
                    required property var modelData
                    Layout.fillWidth: true
                    implicitHeight: appColumn.implicitHeight + 20 * root.uiScale

                    ColumnLayout {
                        id: appColumn
                        anchors {
                            verticalCenter: parent.verticalCenter
                            left: parent.left
                            right: parent.right
                            leftMargin: 12 * root.uiScale
                            rightMargin: 12 * root.uiScale
                        }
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
                            Layout.fillWidth: true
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
            }
            Text {
                Layout.topMargin: 2 * root.uiScale
                visible: AudioService.streams.length === 0
                text: "No app is playing sound"
                color: Theme.foreground
                opacity: 0.5
                font.family: Theme.fontName
                font.pixelSize: Theme.fontCaption * root.uiScale
            }
        }
    }
}
