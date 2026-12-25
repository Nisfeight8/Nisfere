import QtQuick
import QtQuick.Layouts
import qs.core
import qs.services

Item {
    id: root
    property real uiScale: 1.0

    readonly property var shared: ThemeState.shared

    readonly property var specialColors: [
        {
            key: "background",
            label: "Background"
        },
        {
            key: "foreground",
            label: "Foreground"
        },
        {
            key: "backgroundAlt",
            label: "Background Alt"
        },
        {
            key: "foregroundAlt",
            label: "Foreground Alt"
        },
        {
            key: "accent",
            label: "Accent"
        },
        {
            key: "cursor",
            label: "Cursor"
        },
        {
            key: "borderColor",
            label: "Border"
        },
    ]

    readonly property string _sourceLabel: ThemeState.sourceType === "static" ? "Color Scheme" : "Dynamic (Wallpaper)"
    readonly property string _sourceValue: ThemeState.sourceType === "static" ? (ThemeState.sourceName || "—") : (ThemeState.wallpaper ? ThemeState.wallpaper.split("/").pop() : "—")

    SettingsPage {
        anchors.fill: parent
        uiScale: root.uiScale

        // ── Current source info ──────────────────────────────────
        SettingsSection {
            uiScale: root.uiScale
            title: "Source"
            spacing: 6 * root.uiScale

            InfoRow {
                Layout.fillWidth: true
                uiScale: root.uiScale
                label: "Source"
                value: root._sourceLabel
                valueColor: Theme.selected
            }
            InfoRow {
                Layout.fillWidth: true
                uiScale: root.uiScale
                label: ThemeState.sourceType === "static" ? "Name" : "Wallpaper"
                value: root._sourceValue
            }
            InfoRow {
                Layout.fillWidth: true
                uiScale: root.uiScale
                label: "Mode"
                value: ThemeState.mode === "dark" ? "Dark" : "Light"
            }
        }

        // ── 16-color palette ──────────────────────────────────────
        SettingsSection {
            uiScale: root.uiScale
            title: "Palette"

            GridLayout {
                Layout.fillWidth: true
                columns: 8
                rowSpacing: 12 * root.uiScale
                columnSpacing: 8 * root.uiScale

                Repeater {
                    model: 16

                    delegate: ColumnLayout {
                        required property int index
                        readonly property string hex: root.shared["color" + index] ?? "#000000" // style-check: ok a missing color, not a style

                        spacing: 4 * root.uiScale

                        Rectangle {
                            Layout.preferredWidth: 40 * root.uiScale
                            Layout.preferredHeight: 40 * root.uiScale
                            Layout.alignment: Qt.AlignHCenter
                            radius: Theme.radius / 2
                            color: parent.hex
                            border.width: Theme.widgetBorderWidth
                            border.color: Theme.borderColor
                        }
                        Text {
                            Layout.alignment: Qt.AlignHCenter
                            text: index
                            color: Theme.foreground
                            opacity: 0.6
                            font.family: Theme.fontName
                            font.pixelSize: Theme.fontCaption * root.uiScale
                        }
                    }
                }
            }
        }

        // ── Special colors ────────────────────────────────────────
        SettingsSection {
            uiScale: root.uiScale
            title: "Special"

            GridLayout {
                Layout.fillWidth: true
                columns: 4
                rowSpacing: 14 * root.uiScale
                columnSpacing: 12 * root.uiScale

                Repeater {
                    model: root.specialColors

                    delegate: ColumnLayout {
                        required property var modelData
                        readonly property string hex: root.shared[modelData.key] ?? "#000000" // style-check: ok a missing color, not a style

                        spacing: 4 * root.uiScale

                        Rectangle {
                            Layout.preferredWidth: 48 * root.uiScale
                            Layout.preferredHeight: 48 * root.uiScale
                            Layout.alignment: Qt.AlignHCenter
                            radius: Theme.radius / 2
                            color: parent.hex
                            border.width: Theme.widgetBorderWidth
                            border.color: Theme.borderColor
                        }
                        Text {
                            Layout.alignment: Qt.AlignHCenter
                            text: modelData.label
                            color: Theme.foreground
                            opacity: 0.75
                            font.family: Theme.fontName
                            font.pixelSize: Theme.fontCaption * root.uiScale
                            horizontalAlignment: Text.AlignHCenter
                        }
                        Text {
                            Layout.alignment: Qt.AlignHCenter
                            text: hex
                            color: Theme.foreground
                            opacity: 0.4
                            font.family: Theme.fontName
                            font.pixelSize: Theme.fontCaption * root.uiScale
                        }
                    }
                }
            }
        }
    }
}
