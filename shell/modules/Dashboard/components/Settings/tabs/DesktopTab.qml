import QtQuick
import QtQuick.Layouts
import qs.core
import qs.services

// Which widgets are on the desktop, and how big. They show while no window
// covers the wallpaper.
Item {
    id: root
    property real uiScale: 1.0

    readonly property var _sizes: [
        {
            key: "small",
            icon: "minimize-2",
            label: "Small"
        },
        {
            key: "large",
            icon: "maximize-2",
            label: "Large"
        }
    ]

    SettingsPage {
        anchors.fill: parent
        uiScale: root.uiScale

        SettingsSection {
            uiScale: root.uiScale
            title: "Desktop Widgets"
            description: "Shown on the wallpaper while no window covers it"

            // Closes the dashboard so the desktop can be seen, then lets
            // the widgets be dragged around (see WallpaperOverlay).
            SettingRow {
                uiScale: root.uiScale
                title: "Arrange"
                description: "Drag them where you want them, on the desktop itself"
                TextButton {
                    compact: false
                    variant: TextButton.Primary
                    uiScale: root.uiScale
                    icon: "move"
                    label: "Arrange on Desktop"
                    onTapped: {
                        ShellState.closeDashboard();
                        ShellState.desktopEditing = true;
                    }
                }
            }

            Repeater {
                model: DesktopWidgets.kinds

                ColumnLayout {
                    id: entry
                    required property var modelData
                    required property int index
                    readonly property bool on: DesktopWidgets.isOn(modelData.key)

                    Layout.fillWidth: true
                    spacing: 10 * root.uiScale

                    InfoDivider {}

                    RowLayout {
                        Layout.fillWidth: true
                        spacing: 12 * root.uiScale

                        LucideIcon {
                            icon: entry.modelData.icon
                            size: 20 * root.uiScale
                            color: entry.on ? Theme.selected : Theme.foreground
                            opacity: entry.on ? 1 : 0.5
                        }
                        ColumnLayout {
                            Layout.fillWidth: true
                            spacing: 2 * root.uiScale
                            Text {
                                text: entry.modelData.title
                                color: Theme.foreground
                                font.family: Theme.fontName
                                font.pixelSize: Theme.fontBody * root.uiScale
                            }
                            Text {
                                Layout.fillWidth: true
                                text: entry.modelData.hint
                                color: Theme.foreground
                                elide: Text.ElideRight
                                font.family: Theme.fontName
                                font.pixelSize: Theme.fontCaption * root.uiScale
                                opacity: 0.5
                            }
                        }
                        ToggleSwitch {
                            checked: entry.on
                            uiScale: root.uiScale
                            onToggled: DesktopWidgets.setOn(entry.modelData.key, !checked)
                        }
                    }

                    ChoiceButtons {
                        visible: entry.modelData.sizes && entry.on
                        Layout.leftMargin: 32 * root.uiScale
                        uiScale: root.uiScale
                        buttonWidth: 100 * root.uiScale
                        model: root._sizes
                        current: DesktopWidgets.isLarge(entry.modelData.key) ? "large" : "small"
                        onChosen: key => DesktopWidgets.setLarge(entry.modelData.key, key === "large")
                    }
                }
            }
        }
    }
}
