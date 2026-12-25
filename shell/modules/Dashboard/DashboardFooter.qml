import QtQuick
import QtQuick.Layouts
import Quickshell
import Qt5Compat.GraphicalEffects
import qs.core
import qs.services

Item {
    id: root

    readonly property real uiScale: Theme.scaleFor(QsWindow.window?.screen)

    implicitHeight: parent.height

    readonly property bool nonTabsActive: ShellState.dashboardActiveComponent !== "tabs"
    readonly property alias contentRow: contentRow

    property bool moreExpanded: false

    RowLayout {
        id: contentRow
        anchors.centerIn: parent
        spacing: 12 * root.uiScale

        FooterButton {
            visible: ShellState.dashboardActiveComponent !== "search"
            icon: "search"
            tooltipText: "Search"
            onTapped: ShellState.openDashboardSearch(ShellState.activeScreenName, "apps")
        }

        FooterButton {
            visible: root.nonTabsActive
            icon: "layout-dashboard"
            tooltipText: "Back to Dashboard"
            onTapped: ShellState.openDashboardTabs(ShellState.activeScreenName)
        }

        // ── Username (center) ────────────────────────────────────
        Rectangle {
            implicitWidth: userRow.implicitWidth + (24 * root.uiScale)
            implicitHeight: 40 * root.uiScale
            radius: Theme.radius
            color: Theme.background
            border.width: Theme.widgetBorderWidth
            border.color: Theme.borderColor

            RowLayout {
                id: userRow
                anchors.centerIn: parent
                spacing: 8 * root.uiScale

                Item {
                    id: avatarBadge
                    width: 32 * root.uiScale
                    height: 32 * root.uiScale
                    Layout.alignment: Qt.AlignHCenter

                    readonly property string _avatarSource: AvatarService.hasAvatar ? "file://" + AvatarService.avatarPath : ""

                    Image {
                        id: avatarImage
                        anchors.fill: parent
                        fillMode: Image.PreserveAspectCrop
                        source: avatarBadge._avatarSource
                        asynchronous: true
                        cache: false
                        visible: false
                        sourceSize.width: width * 2
                        sourceSize.height: height * 2
                    }
                    Rectangle {
                        id: avatarCircleMask
                        anchors.fill: parent
                        color: "black"  // style-check: ok a mask, only its shape counts
                        radius: width / 2
                        visible: false
                    }
                    OpacityMask {
                        anchors.fill: parent
                        maskSource: avatarCircleMask
                        source: avatarImage
                        visible: avatarBadge._avatarSource !== ""
                    }
                    Rectangle {
                        anchors.fill: parent
                        border.color: Theme.borderColor
                        border.width: Theme.strongBorderWidth
                        color: "transparent"
                        radius: width / 2
                        visible: avatarBadge._avatarSource !== ""
                    }
                    Rectangle {
                        anchors.fill: parent
                        border.color: Theme.borderColor
                        border.width: Theme.strongBorderWidth
                        color: Theme.backgroundAlt
                        radius: width / 2
                        visible: avatarBadge._avatarSource === ""

                        LucideIcon {
                            anchors.centerIn: parent
                            icon: "user"
                            size: 32 * root.uiScale
                            color: Theme.foreground
                        }
                    }
                }
                Text {
                    text: SystemInfo.username
                    color: Theme.foreground
                    font.family: Theme.fontName
                    font.pixelSize: Theme.fontTitle * root.uiScale
                    font.bold: true
                    opacity: 0.75
                }
            }
        }

        // ── Resumable-tool indicator ──────────────────────────────
        FooterButton {
            readonly property var _icons: ({
                    "docker": "container",
                    "sysmon": "activity",
                    "settings": "settings",
                    "git": "git-branch"
                })

            visible: ShellState.dashboardHasResumableComponentActive
            icon: _icons[ShellState.dashboardResumableComponent] ?? "circle"
            iconColor: Theme.selected
            idleOpacity: 0.9
            tooltipText: "Resume " + ShellState.dashboardResumableComponent + " · right-click to dismiss"
            onTapped: ShellState.openDashboardComponent(ShellState.activeScreenName, ShellState.dashboardResumableComponent)
            onRightTapped: ShellState.forgetResumableComponent()
        }

        // ── "More" ─────────────────────────────────────────────────
        FooterButton {
            icon: "zap"
            isActive: root.moreExpanded
            tooltipText: "More"
            onTapped: root.moreExpanded = !root.moreExpanded
        }

        // ── Screenshot ─────────────────────────────────────────────
        FooterButton {
            visible: root.moreExpanded
            icon: "camera"
            tooltipText: "Screenshot"
            onTapped: {
                root.moreExpanded = false;
                ShellState.openScreenshot(ShellState.activeScreenName);
            }
        }

        // ── Record ─────────────────────────────────────────────────
        FooterButton {
            visible: root.moreExpanded
            icon: "circle-dot"
            tooltipText: "Record Screen"
            onTapped: {
                root.moreExpanded = false;
                ShellState.openRecord(ShellState.activeScreenName);
            }
        }

        // ── Color Picker ───────────────────────────────────────────
        FooterButton {
            visible: root.moreExpanded
            icon: "pipette"
            tooltipText: "Pick a Color"
            onTapped: {
                root.moreExpanded = false;
                ShellState.closeDashboard();
                SearchProviders.runColorPicker();
            }
        }
    }
}
