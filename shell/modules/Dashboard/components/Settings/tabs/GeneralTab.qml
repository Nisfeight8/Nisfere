import QtQuick
import QtQuick.Layouts
import QtQuick.Dialogs
import Quickshell
import qs.core
import qs.services

// The user's picture, and how many workspaces each screen has.
Item {
    id: root
    property real uiScale: 1.0

    readonly property var shared: ThemeState.shared
    readonly property var shell: ThemeState.shell

    function _debouncedSet(key, value, scope) {
        ThemeActions.setSettingDebounced(key, value, scope);
    }

    // Native OS file picker for choosing an avatar image — see chat
    // for why a real FileDialog rather than reusing the shell's own
    // @files search provider here. selectedFile comes back as a
    // file:// URL, not a plain path; AvatarService.setAvatarFromUrl
    // handles that conversion.
    FileDialog {
        id: avatarDialog
        title: "Choose profile picture"
        currentFolder: "file://" + Quickshell.env("HOME") + "/Pictures"
        nameFilters: ["Images (*.png *.jpg *.jpeg *.webp)"]
        fileMode: FileDialog.OpenFile
        onAccepted: AvatarService.setAvatarFromUrl(selectedFile)
    }

    SettingsPage {
        anchors.fill: parent
        uiScale: root.uiScale

        // ── Profile ──────────────────────────────────────────
        SettingsSection {
            uiScale: root.uiScale
            title: "Profile"

            RowLayout {
                Layout.fillWidth: true
                spacing: 14 * root.uiScale

                Rectangle {
                    width: 64 * root.uiScale
                    height: 64 * root.uiScale
                    radius: width / 2
                    color: Theme.backgroundAlt
                    border.width: Theme.widgetBorderWidth
                    border.color: Theme.borderColor
                    clip: true

                    Image {
                        anchors.fill: parent
                        visible: AvatarService.hasAvatar
                        source: AvatarService.hasAvatar ? AvatarService.avatarPath : ""
                        fillMode: Image.PreserveAspectCrop
                        // Decode near the shown size, not the photo's full size.
                        sourceSize.width: width * 2
                        sourceSize.height: height * 2
                        asynchronous: true
                    }
                    LucideIcon {
                        anchors.centerIn: parent
                        visible: !AvatarService.hasAvatar
                        icon: "user"
                        size: 28 * root.uiScale
                        color: Theme.foreground
                        opacity: 0.4
                    }
                }

                ColumnLayout {
                    spacing: 6 * root.uiScale

                    Text {
                        text: "Profile Picture"
                        color: Theme.foreground
                        font.family: Theme.fontName
                        font.pixelSize: Theme.fontBody * root.uiScale
                    }
                    Text {
                        text: "Shown on the lock screen and system drawer"
                        color: Theme.foreground
                        font.family: Theme.fontName
                        font.pixelSize: Theme.fontCaption * root.uiScale
                        opacity: 0.5
                    }
                    RowLayout {
                        spacing: 8 * root.uiScale

                        TextButton {
                            compact: false
                            icon: "image"
                            label: "Choose..."
                            uiScale: root.uiScale
                            Layout.preferredWidth: 110 * root.uiScale
                            Layout.preferredHeight: 32 * root.uiScale
                            onTapped: {
                                avatarDialog.open();
                            }
                        }
                        IconButton {
                            icon: "x"
                            size: 32 * root.uiScale
                            iconSize: 14 * root.uiScale
                            variant: IconButton.Filled
                            accent: Theme.color1
                            visible: AvatarService.hasAvatar
                            tooltipText: "Remove"
                            onTapped: AvatarService.clearAvatar()
                        }
                    }
                }
                Item {
                    Layout.fillWidth: true
                }
            }
        }

        // ── Workspaces (shared scope) ───────────────────────
        SettingsSection {
            uiScale: root.uiScale
            title: "Workspaces"

            SettingSlider {
                id: workspacesSlider
                uiScale: root.uiScale
                title: "Workspaces Per Monitor"
                from: 1
                to: 20
                stepSize: 1
                value: root.shared.workspacesPerMonitor ?? 10
                onMoved: root._debouncedSet("workspacesPerMonitor", Math.round(value), "shared")
            }
        }
    }
}
