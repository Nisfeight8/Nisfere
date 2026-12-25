import QtQuick
import QtQuick.Layouts
import qs.core
import qs.services

Item {
    id: root
    property real uiScale: 1.0

    implicitWidth: col.implicitWidth
    implicitHeight: col.implicitHeight

    ColumnLayout {
        id: col
        width: parent.width
        anchors.verticalCenter: parent.verticalCenter
        spacing: 10 * root.uiScale

        // ── User row ──────────────────────────────────────────────
        RowLayout {
            Layout.fillWidth: true
            spacing: 14 * root.uiScale

            Avatar {
                size: 56 * root.uiScale
            }

            // Username + uptime
            ColumnLayout {
                Layout.fillWidth: true
                spacing: 4 * root.uiScale
                Text {
                    text: SystemInfo.username
                    color: Theme.foreground
                    font.family: Theme.fontName
                    font.pixelSize: Theme.fontHeading * root.uiScale
                    font.bold: true
                }
                RowLayout {
                    spacing: 5 * root.uiScale
                    LucideIcon {
                        icon: "clock-3"
                        size: 12 * root.uiScale
                        color: Theme.foreground
                        opacity: 0.6
                    }
                    Text {
                        text: SystemInfo.uptime
                        color: Theme.foreground
                        font.family: Theme.fontName
                        font.pixelSize: Theme.fontBody * root.uiScale
                        opacity: 0.6
                    }
                }
            }

            Item {
                Layout.fillWidth: true
            }

            RowLayout {
                spacing: 10 * root.uiScale
                Layout.alignment: Qt.AlignRight | Qt.AlignVCenter

                IconButton {
                    icon: "settings"
                    size: 32 * root.uiScale
                    variant: IconButton.Filled
                    idleOpacity: 0.4
                    tooltipText: "Settings"
                    onTapped: {
                        ShellState.openDashboardComponent(ShellState.focusedScreenName, "settings");
                        ShellState.systemDrawerOpened = false;
                    }
                }

                IconButton {
                    icon: "power"
                    size: 32 * root.uiScale
                    variant: IconButton.Filled
                    accent: Theme.color1
                    idleOpacity: 0.4
                    tooltipText: "Power menu"
                    onTapped: ShellState.powerMenuOpened = true
                }
            }
        }

        // ── OS info strip ─────────────────────────────────────────
        Card {
            Layout.fillWidth: true
            implicitHeight: 32 * root.uiScale

            RowLayout {
                anchors {
                    fill: parent
                    leftMargin: 12 * root.uiScale
                    rightMargin: 12 * root.uiScale
                }
                spacing: 8 * root.uiScale
                LucideIcon {
                    icon: "box"
                    size: 18 * root.uiScale
                    color: Theme.foreground
                }
                Text {
                    text: SystemInfo.osName
                    color: Theme.foreground
                    font.family: Theme.fontName
                    font.pixelSize: Theme.fontBody * root.uiScale
                    opacity: 0.85
                }
                Rectangle {
                    width: 1
                    height: 10 * root.uiScale
                    color: Theme.dividerColor
                    opacity: 0.5
                }
                LucideIcon {
                    icon: "layout-dashboard"
                    size: 18 * root.uiScale
                    color: Theme.foreground
                }
                Text {
                    text: SystemInfo.windowManager
                    color: Theme.foreground
                    font.family: Theme.fontName
                    font.pixelSize: Theme.fontBody * root.uiScale
                    opacity: 0.85
                }
            }
        }
    }
}
