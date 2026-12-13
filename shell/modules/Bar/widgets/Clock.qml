import QtQuick
import QtQuick.Layouts
import Quickshell
import qs.core
import qs.services

BarWidget {
    id: clockWidget
    bgColor: "transparent"
    spacing: vertical ? 2 : 8

    property bool opened: false

    // ── Main click zone: calendar + date/time → toggle Tabs ────────
    Item {
        id: mainArea
        implicitWidth: mainRow.implicitWidth
        implicitHeight: mainRow.implicitHeight

        GridLayout {
            id: mainRow
            anchors.fill: parent
            columns: clockWidget.vertical ? 1 : -1
            rowSpacing: 4
            columnSpacing: 8

            LucideIcon {
                Layout.alignment: Qt.AlignCenter
                color: Theme.selected
                size: clockWidget.iconSize
                icon: "calendar"
            }

            Text {
                Layout.alignment: Qt.AlignCenter
                horizontalAlignment: Text.AlignHCenter
                color: Theme.foreground
                font.bold: true
                font.family: Theme.fontName
                font.pixelSize: clockWidget.vertical ? clockWidget.iconSize * 0.85 : clockWidget.fontSize
                text: Qt.formatDateTime(TimeService.date, clockWidget.vertical ? "HH\nmm" : "ddd dd MMM • HH:mm")
            }
            Text {
                visible: clockWidget.vertical
                Layout.alignment: Qt.AlignCenter
                horizontalAlignment: Text.AlignHCenter
                color: Theme.foreground
                opacity: 0.75
                font.family: Theme.fontName
                font.pixelSize: clockWidget.smallFontSize
                text: Qt.formatDateTime(TimeService.date, "ddd\ndd")
            }
        }

        HoverHandler {
            cursorShape: Qt.PointingHandCursor
        }
        TapHandler {
            onTapped: {
                const screenName = QsWindow.window?.screen?.name ?? "";
                ShellState.toggleDashboardTabs(screenName);
            }
        }
    }

    Item {
        height: 1
        width: 4
    }

    // ── Status icon cluster ─────────────────────────────────────────
    GridLayout {
        columns: clockWidget.vertical ? 1 : -1
        rowSpacing: 4
        columnSpacing: 8

        // Media playing indicator
        Item {
            Layout.alignment: Qt.AlignVCenter
            visible: MediaService.isPlaying
            height: clockWidget.iconSize + 4
            width: clockWidget.iconSize + 4

            LucideIcon {
                anchors.centerIn: parent
                color: Theme.selected
                size: clockWidget.iconSize
                icon: "music"
            }

            HoverHandler {
                cursorShape: Qt.PointingHandCursor
            }
            TapHandler {
                onTapped: {
                    const screenName = QsWindow.window?.screen?.name ?? "";
                    ShellState.toggleDashboardTab(screenName, 1); // Media tab
                }
            }
        }

        // "You left something open" indicator
        Item {
            id: resumableIndicator
            Layout.alignment: Qt.AlignVCenter
            visible: ShellState.dashboardHasResumableComponentActive
            height: clockWidget.iconSize + 4
            width: clockWidget.iconSize + 4

            readonly property var _icons: ({
                    "docker": "container",
                    "sysmon": "activity",
                    "settings": "settings",
                    "git": "git-branch"
                })

            LucideIcon {
                anchors.centerIn: parent
                color: Theme.selected
                size: clockWidget.iconSize
                icon: resumableIndicator._icons[ShellState.dashboardResumableComponent] ?? "circle"
            }

            HoverHandler {
                cursorShape: Qt.PointingHandCursor
            }
            TapHandler {
                acceptedButtons: Qt.LeftButton
                onTapped: {
                    const screenName = QsWindow.window?.screen?.name ?? "";
                    ShellState.toggleDashboardComponent(screenName, ShellState.dashboardResumableComponent);
                }
            }
            TapHandler {
                acceptedButtons: Qt.RightButton
                onTapped: ShellState.forgetResumableComponent()
            }
        }

        // Notification bell
        Item {
            Layout.alignment: Qt.AlignVCenter
            visible: NotificationService.notifications.length > 0
            height: clockWidget.iconSize + 4
            width: clockWidget.iconSize + 4

            LucideIcon {
                anchors.centerIn: parent
                color: Theme.selected
                size: clockWidget.iconSize
                icon: "bell"
            }

            Rectangle {
                anchors.right: parent.right
                anchors.rightMargin: -6
                anchors.top: parent.top
                anchors.topMargin: -4
                color: Theme.color1
                height: clockWidget.smallFontSize + 5
                radius: height / 2
                width: height

                Text {
                    anchors.centerIn: parent
                    color: Theme.accentText
                    font.bold: true
                    font.pixelSize: clockWidget.smallFontSize
                    text: NotificationService.notifications.length
                }
            }

            HoverHandler {
                cursorShape: Qt.PointingHandCursor
            }
            TapHandler {
                onTapped: {
                    const screenName = QsWindow.window?.screen?.name ?? "";
                    ShellState.toggleDashboardTab(screenName, 3); // Notifications tab
                }
            }
        }
    }
}
