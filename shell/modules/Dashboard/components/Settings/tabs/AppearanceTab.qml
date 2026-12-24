import QtQuick
import QtQuick.Layouts
import QtQuick.Controls
import QtQuick.Dialogs
import Quickshell
import qs.core
import qs.services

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

    CustomScrollView {
        anchors.fill: parent
        clip: true
        uiScale: root.uiScale

        ColumnLayout {
            width: parent.width
            spacing: 24 * root.uiScale

            Item {
                Layout.fillWidth: true
                Layout.preferredHeight: 4 * root.uiScale
            }

            // ── Profile ──────────────────────────────────────────
            ColumnLayout {
                Layout.fillWidth: true
                Layout.leftMargin: 20 * root.uiScale
                Layout.rightMargin: 20 * root.uiScale
                spacing: 12 * root.uiScale

                Text {
                    text: "Profile"
                    color: Theme.foreground
                    font.family: Theme.fontName
                    font.pixelSize: Theme.fontBody * root.uiScale
                    font.bold: true
                }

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

                            NavTile {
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

            InfoDivider {
                Layout.leftMargin: 20 * root.uiScale
                Layout.rightMargin: 20 * root.uiScale
            }

            // ── Style ─────────────────────────────────────────────
            ColumnLayout {
                Layout.fillWidth: true
                Layout.leftMargin: 20 * root.uiScale
                Layout.rightMargin: 20 * root.uiScale
                spacing: 14 * root.uiScale

                Text {
                    text: "Style"
                    color: Theme.foreground
                    font.family: Theme.fontName
                    font.pixelSize: Theme.fontBody * root.uiScale
                    font.bold: true
                }

                GridLayout {
                    Layout.fillWidth: true
                    columns: 2
                    columnSpacing: 14 * root.uiScale
                    rowSpacing: 14 * root.uiScale

                    Repeater {
                        model: Styles.names

                        StylePreview {
                            required property string modelData
                            Layout.fillWidth: true
                            preset: Styles.get(modelData)
                            selected: StyleSettings.style === modelData
                            uiScale: root.uiScale
                            onTapped: ThemeActions.setStyle(modelData)
                        }
                    }
                }

                ColumnLayout {
                    Layout.fillWidth: true
                    spacing: 4 * root.uiScale
                    RowLayout {
                        Layout.fillWidth: true
                        Text {
                            Layout.fillWidth: true
                            text: "Corner Radius"
                            color: Theme.foreground
                            font.family: Theme.fontName
                            font.pixelSize: Theme.fontBody * root.uiScale
                        }
                        Text {
                            text: Math.round(radiusSlider.value) + "px"
                            color: Theme.selected
                            font.family: Theme.fontName
                            font.pixelSize: Theme.fontBody * root.uiScale
                            font.bold: true
                        }
                    }
                    CustomSlider {
                        id: radiusSlider
                        Layout.fillWidth: true
                        from: 0
                        to: 40
                        stepSize: 1
                        uiScale: root.uiScale
                        value: root.shared.radius ?? 20
                        onMoved: root._debouncedSet("radius", Math.round(value), "shared")
                    }
                }

                RowLayout {
                    Layout.fillWidth: true
                    Text {
                        Layout.fillWidth: true
                        text: "Widget Outlines"
                        color: Theme.foreground
                        font.family: Theme.fontName
                        font.pixelSize: Theme.fontBody * root.uiScale
                    }
                    ToggleSwitch {
                        checked: root.shell.enableWidgetBorders ?? true
                        uiScale: root.uiScale
                        onToggled: ThemeActions.setSetting("enableWidgetBorders", !checked, "shell")
                    }
                }

                OutlineColorPicker {
                    Layout.fillWidth: true
                    enabled: StyleSettings.enableWidgetBorders
                    uiScale: root.uiScale
                }

                RowLayout {
                    Layout.fillWidth: true
                    ColumnLayout {
                        Layout.fillWidth: true
                        spacing: 2 * root.uiScale
                        Text {
                            text: "Windows Follow Style"
                            color: Theme.foreground
                            font.family: Theme.fontName
                            font.pixelSize: Theme.fontBody * root.uiScale
                        }
                        Text {
                            Layout.fillWidth: true
                            text: "Borders, gaps, shadows and how they move"
                            color: Theme.foreground
                            elide: Text.ElideRight
                            font.family: Theme.fontName
                            font.pixelSize: Theme.fontCaption * root.uiScale
                            opacity: 0.5
                        }
                    }
                    ToggleSwitch {
                        checked: ThemeActions.windowsFollowStyle
                        uiScale: root.uiScale
                        onToggled: ThemeActions.setWindowsFollowStyle(!checked)
                    }
                }
            }

            InfoDivider {
                Layout.leftMargin: 20 * root.uiScale
                Layout.rightMargin: 20 * root.uiScale
            }

            // ── Motion (shared scope: Hyprland uses it too) ─────
            ColumnLayout {
                Layout.fillWidth: true
                Layout.leftMargin: 20 * root.uiScale
                Layout.rightMargin: 20 * root.uiScale
                spacing: 12 * root.uiScale

                RowLayout {
                    Layout.fillWidth: true
                    Text {
                        Layout.fillWidth: true
                        text: "Animations"
                        color: Theme.foreground
                        font.family: Theme.fontName
                        font.pixelSize: Theme.fontBody * root.uiScale
                        font.bold: true
                    }
                    ToggleSwitch {
                        checked: root.shared.animationsEnabled ?? true
                        uiScale: root.uiScale
                        onToggled: ThemeActions.setSetting("animationsEnabled", !checked, "shared")
                    }
                }

                ColumnLayout {
                    Layout.fillWidth: true
                    spacing: 4 * root.uiScale
                    enabled: root.shared.animationsEnabled ?? true
                    opacity: enabled ? 1 : 0.4

                    RowLayout {
                        Layout.fillWidth: true
                        Text {
                            Layout.fillWidth: true
                            text: "Animation Speed"
                            color: Theme.foreground
                            font.family: Theme.fontName
                            font.pixelSize: Theme.fontBody * root.uiScale
                        }
                        Text {
                            text: speedSlider.value.toFixed(1) + "x"
                            color: Theme.selected
                            font.family: Theme.fontName
                            font.pixelSize: Theme.fontBody * root.uiScale
                            font.bold: true
                        }
                    }
                    CustomSlider {
                        id: speedSlider
                        Layout.fillWidth: true
                        from: 0.5
                        to: 2
                        stepSize: 0.1
                        uiScale: root.uiScale
                        value: root.shared.animationSpeed ?? 1
                        onMoved: root._debouncedSet("animationSpeed", Math.round(value * 10) / 10, "shared")
                    }
                }
            }

            InfoDivider {
                Layout.leftMargin: 20 * root.uiScale
                Layout.rightMargin: 20 * root.uiScale
            }

            // ── General (shared scope) ──────────────────────────
            ColumnLayout {
                Layout.fillWidth: true
                Layout.leftMargin: 20 * root.uiScale
                Layout.rightMargin: 20 * root.uiScale
                spacing: 12 * root.uiScale

                Text {
                    text: "General"
                    color: Theme.foreground
                    font.family: Theme.fontName
                    font.pixelSize: Theme.fontBody * root.uiScale
                    font.bold: true
                }

                ColumnLayout {
                    Layout.fillWidth: true
                    spacing: 4 * root.uiScale
                    RowLayout {
                        Layout.fillWidth: true
                        Text {
                            Layout.fillWidth: true
                            text: "Workspaces Per Monitor"
                            color: Theme.foreground
                            font.family: Theme.fontName
                            font.pixelSize: Theme.fontBody * root.uiScale
                        }
                        Text {
                            text: Math.round(workspacesSlider.value)
                            color: Theme.selected
                            font.family: Theme.fontName
                            font.pixelSize: Theme.fontBody * root.uiScale
                            font.bold: true
                        }
                    }
                    CustomSlider {
                        id: workspacesSlider
                        Layout.fillWidth: true
                        from: 1
                        to: 20
                        stepSize: 1
                        uiScale: root.uiScale

                        value: root.shared.workspacesPerMonitor ?? 10
                        onMoved: root._debouncedSet("workspacesPerMonitor", Math.round(value), "shared")
                    }
                }

                ColumnLayout {
                    Layout.fillWidth: true
                    spacing: 6 * root.uiScale
                    Text {
                        text: "Font"
                        color: Theme.foreground
                        font.family: Theme.fontName
                        font.pixelSize: Theme.fontBody * root.uiScale
                    }
                    TextField {
                        id: fontField
                        Layout.fillWidth: true
                        text: root.shared.fontName ?? ""
                        color: Theme.foreground
                        font.family: Theme.fontName
                        font.pixelSize: Theme.fontBody * root.uiScale
                        selectByMouse: true

                        background: Rectangle {
                            color: Theme.backgroundAlt
                            radius: Theme.radius / 2
                            border.width: fontField.activeFocus ? Theme.style.lineWidth : Theme.widgetBorderWidth
                            border.color: fontField.activeFocus ? Theme.selected : Theme.borderColor

                            Behavior on border.color {
                                AnimColor {
                                    type: Anim.FastEffects
                                }
                            }
                        }

                        onEditingFinished: ThemeActions.setSetting("fontName", text, "shared")
                    }
                }
            }

            InfoDivider {
                Layout.leftMargin: 20 * root.uiScale
                Layout.rightMargin: 20 * root.uiScale
            }

            // ── Shell layout (shell scope) ───────────────────────
            ColumnLayout {
                Layout.fillWidth: true
                Layout.leftMargin: 20 * root.uiScale
                Layout.rightMargin: 20 * root.uiScale
                spacing: 12 * root.uiScale

                Text {
                    text: "Shell Layout"
                    color: Theme.foreground
                    font.family: Theme.fontName
                    font.pixelSize: Theme.fontBody * root.uiScale
                    font.bold: true
                }

                GridLayout {
                    Layout.fillWidth: true
                    columns: 2
                    columnSpacing: 14 * root.uiScale
                    rowSpacing: 14 * root.uiScale
                    uniformCellWidths: true

                    Repeater {
                        model: ScreenLayouts.names

                        ScreenLayoutPreview {
                            required property string modelData
                            Layout.fillWidth: true
                            name: modelData
                            uiScale: root.uiScale
                        }
                    }
                }

                RowLayout {
                    Layout.fillWidth: true
                    ColumnLayout {
                        Layout.fillWidth: true
                        spacing: 2 * root.uiScale
                        Text {
                            text: "Floating Bar"
                            color: Theme.foreground
                            font.family: Theme.fontName
                            font.pixelSize: Theme.fontBody * root.uiScale
                        }
                        Text {
                            Layout.fillWidth: true
                            text: "Separate islands and panels, without the frame around the screen"
                            color: Theme.foreground
                            elide: Text.ElideRight
                            font.family: Theme.fontName
                            font.pixelSize: Theme.fontCaption * root.uiScale
                            opacity: 0.5
                        }
                    }
                    ToggleSwitch {
                        checked: Theme.floatingBar
                        uiScale: root.uiScale
                        onToggled: ThemeActions.setFloatingBar(!checked)
                    }
                }

                RowLayout {
                    Layout.fillWidth: true
                    ColumnLayout {
                        Layout.fillWidth: true
                        spacing: 2 * root.uiScale
                        Text {
                            text: "Song in the Bar"
                            color: Theme.foreground
                            font.family: Theme.fontName
                            font.pixelSize: Theme.fontBody * root.uiScale
                        }
                        Text {
                            Layout.fillWidth: true
                            text: "What's playing, next to the clock, in a bar across the screen"
                            color: Theme.foreground
                            elide: Text.ElideRight
                            font.family: Theme.fontName
                            font.pixelSize: Theme.fontCaption * root.uiScale
                            opacity: 0.5
                        }
                    }
                    ToggleSwitch {
                        checked: root.shell.barShowSong ?? false
                        uiScale: root.uiScale
                        onToggled: ThemeActions.setSetting("barShowSong", !checked, "shell")
                    }
                }

                ColumnLayout {
                    Layout.fillWidth: true
                    spacing: 4 * root.uiScale
                    RowLayout {
                        Layout.fillWidth: true
                        Text {
                            Layout.fillWidth: true
                            text: "Bar Height"
                            color: Theme.foreground
                            font.family: Theme.fontName
                            font.pixelSize: Theme.fontBody * root.uiScale
                        }
                        Text {
                            text: Math.round(barHeightSlider.value) + "px"
                            color: Theme.selected
                            font.family: Theme.fontName
                            font.pixelSize: Theme.fontBody * root.uiScale
                            font.bold: true
                        }
                    }
                    CustomSlider {
                        id: barHeightSlider
                        Layout.fillWidth: true
                        from: 30
                        to: 80
                        stepSize: 1
                        uiScale: root.uiScale

                        value: root.shell.barHeight ?? 50
                        onMoved: root._debouncedSet("barHeight", Math.round(value), "shell")
                    }
                }

                ColumnLayout {
                    Layout.fillWidth: true
                    spacing: 4 * root.uiScale
                    opacity: enabled ? 1.0 : 0.4

                    RowLayout {
                        Layout.fillWidth: true
                        Text {
                            Layout.fillWidth: true
                            text: Theme.floatingBar ? "Gap Around Panels" : "Screen Border Size"
                            color: Theme.foreground
                            font.family: Theme.fontName
                            font.pixelSize: Theme.fontBody * root.uiScale
                        }
                        Text {
                            text: Math.round(screenBorderSlider.value) + "px"
                            color: Theme.selected
                            font.family: Theme.fontName
                            font.pixelSize: Theme.fontBody * root.uiScale
                            font.bold: true
                        }
                    }
                    CustomSlider {
                        id: screenBorderSlider
                        Layout.fillWidth: true
                        from: 1
                        to: 20
                        stepSize: 1
                        uiScale: root.uiScale

                        value: root.shell.screenBorderSize ?? 10
                        onMoved: root._debouncedSet("screenBorderSize", Math.round(value), "shell")
                    }
                }

                ColumnLayout {
                    Layout.fillWidth: true
                    spacing: 4 * root.uiScale
                    RowLayout {
                        Layout.fillWidth: true
                        Text {
                            Layout.fillWidth: true
                            text: "Widget Opacity"
                            color: Theme.foreground
                            font.family: Theme.fontName
                            font.pixelSize: Theme.fontBody * root.uiScale
                        }
                        Text {
                            text: widgetOpacitySlider.value.toFixed(2)
                            color: Theme.selected
                            font.family: Theme.fontName
                            font.pixelSize: Theme.fontBody * root.uiScale
                            font.bold: true
                        }
                    }
                    CustomSlider {
                        id: widgetOpacitySlider
                        Layout.fillWidth: true
                        from: 0.0
                        to: 1.0
                        uiScale: root.uiScale
                        value: root.shell.widgetOpacity ?? 1.0
                        onMoved: ThemeActions.setOpacity(value)
                    }
                }
            }

            Item {
                Layout.fillWidth: true
                Layout.preferredHeight: 12 * root.uiScale
            }
        }
    }
}
