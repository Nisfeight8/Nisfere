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
            icon: "minimize-2",
            title: "Small"
        },
        {
            icon: "maximize-2",
            title: "Large"
        }
    ]

    CustomScrollView {
        anchors.fill: parent
        clip: true
        uiScale: root.uiScale

        ColumnLayout {
            width: parent.width
            spacing: 18 * root.uiScale

            Item {
                Layout.fillWidth: true
                Layout.preferredHeight: 4 * root.uiScale
            }

            ColumnLayout {
                Layout.fillWidth: true
                Layout.leftMargin: 20 * root.uiScale
                Layout.rightMargin: 20 * root.uiScale
                spacing: 2 * root.uiScale

                Text {
                    text: "Desktop Widgets"
                    color: Theme.foreground
                    font.family: Theme.fontName
                    font.pixelSize: Theme.fontBody * root.uiScale
                    font.bold: true
                }
                Text {
                    Layout.fillWidth: true
                    text: "Shown on the wallpaper while no window covers it"
                    color: Theme.foreground
                    wrapMode: Text.WordWrap
                    font.family: Theme.fontName
                    font.pixelSize: Theme.fontCaption * root.uiScale
                    opacity: 0.5
                }
            }

            // Closes the dashboard so the desktop can be seen, then lets
            // the widgets be dragged around (see WallpaperOverlay).
            TextButton {
                compact: false
                variant: TextButton.Primary
                Layout.leftMargin: 20 * root.uiScale
                uiScale: root.uiScale
                label: "Arrange on Desktop"
                onTapped: {
                    ShellState.closeDashboard();
                    ShellState.desktopEditing = true;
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
                    Layout.leftMargin: 20 * root.uiScale
                    Layout.rightMargin: 20 * root.uiScale
                    spacing: 10 * root.uiScale

                    InfoDivider {
                        visible: entry.index > 0
                        Layout.fillWidth: true
                    }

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

                    NavTabs {
                        visible: entry.modelData.sizes && entry.on
                        Layout.fillWidth: true
                        Layout.leftMargin: 32 * root.uiScale
                        uiScale: root.uiScale
                        tabModel: root._sizes
                        currentIndex: DesktopWidgets.isLarge(entry.modelData.key) ? 1 : 0
                        onTabClicked: tabIndex => DesktopWidgets.setLarge(entry.modelData.key, tabIndex === 1)
                    }
                }
            }

            Item {
                Layout.fillWidth: true
                Layout.preferredHeight: 10 * root.uiScale
            }
        }
    }
}
