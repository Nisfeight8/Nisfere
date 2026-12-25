import QtQuick
import QtQuick.Controls
import QtQuick.Layouts
import qs.core
import qs.services

Item {
    id: root
    property real uiScale: 1.0

    property string _wallpaperSearch: ""
    property bool extractDynamicColors: true

    readonly property var filteredWallpapers: {
        if (root._wallpaperSearch === "")
            return ThemeActions.wallpapers;
        const q = root._wallpaperSearch.toLowerCase();
        return ThemeActions.wallpapers.filter(w => w.name.toLowerCase().includes(q));
    }

    Component.onCompleted: ThemeActions.fetchWallpapers()

    SettingsPage {
        anchors.fill: parent
        uiScale: root.uiScale

        // ── Colors ───────────────────────────────────────────
        SettingsSection {
            uiScale: root.uiScale

            // Light Mode lives in the Colors tab.
            SettingRow {
                uiScale: root.uiScale
                title: "Extract Dynamic Colors"
                description: "When on, picking a wallpaper below also re-extracts and applies its colors. When off, only the background image changes — your current color theme stays as-is."
                ToggleSwitch {
                    checked: root.extractDynamicColors
                    uiScale: root.uiScale
                    onToggled: root.extractDynamicColors = !checked
                }
            }
        }

        // ── Video wallpapers ─────────────────────────────────
        SettingsSection {
            id: live
            uiScale: root.uiScale
            readonly property bool on: ThemeState.shell.liveWallpapers ?? true

            SettingRow {
                uiScale: root.uiScale
                title: "Video Wallpapers"
                description: "Videos in ~/Pictures/Wallpapers play as the wallpaper, and pause while windows cover it. When off, a still frame is shown."
                ToggleSwitch {
                    checked: live.on
                    uiScale: root.uiScale
                    onToggled: ThemeActions.setSetting("liveWallpapers", !checked, "shell")
                }
            }
            ChoiceButtons {
                visible: live.on
                Layout.fillWidth: true
                uiScale: root.uiScale
                fill: true
                model: [
                    {
                        key: "30",
                        icon: "leaf",
                        label: "Battery Saver · 30 fps"
                    },
                    {
                        key: "60",
                        icon: "gauge",
                        label: "Smooth · 60 fps"
                    }
                ]
                current: (ThemeState.shell.liveFps ?? 30) >= 60 ? "60" : "30"
                onChosen: key => ThemeActions.setSetting("liveFps", Number(key), "shell")
            }
            SettingRow {
                visible: live.on
                uiScale: root.uiScale
                title: "Pause on battery"
                ToggleSwitch {
                    checked: ThemeState.shell.livePauseOnBattery ?? false
                    uiScale: root.uiScale
                    onToggled: ThemeActions.setSetting("livePauseOnBattery", !checked, "shell")
                }
            }
        }

        // ── Wallpaper grid ────────────────────────────────────
        SettingsSection {
            uiScale: root.uiScale
            title: "Wallpapers"

            SearchBar {
                Layout.fillWidth: true
                placeholderText: "Search wallpapers..."
                uiScale: root.uiScale
                onTextChanged: root._wallpaperSearch = text
            }
            EmptyState {
                readonly property bool noneAtAll: ThemeActions.wallpapers.length === 0

                Layout.fillWidth: true
                visible: root.filteredWallpapers.length === 0
                uiScale: root.uiScale
                icon: noneAtAll ? "image-off" : "search-x"
                title: noneAtAll ? "No wallpapers found" : "No matching wallpapers"
                hint: noneAtAll ? "Add some to ~/Pictures/Wallpapers" : "Try a different search"
            }
            GridView {
                id: wpGrid
                Layout.fillWidth: true
                Layout.preferredHeight: 420 * root.uiScale
                visible: root.filteredWallpapers.length > 0
                clip: true

                cellWidth: 120 * root.uiScale
                cellHeight: 100 * root.uiScale

                model: root.filteredWallpapers

                cacheBuffer: 200

                ScrollBar.vertical: CustomScrollBar {
                    uiScale: root.uiScale
                }

                delegate: Item {
                    id: wpDelegate
                    required property var modelData
                    readonly property bool isSelected: ThemeState.sourceType === "dynamic" && (modelData.video ? ThemeState.video : ThemeState.wallpaper) === modelData.path

                    width: wpGrid.cellWidth
                    height: wpGrid.cellHeight

                    ColumnLayout {
                        anchors.horizontalCenter: parent.horizontalCenter
                        spacing: 4 * root.uiScale
                        width: 110 * root.uiScale

                        ImagePick {
                            implicitWidth: 110 * root.uiScale
                            implicitHeight: 70 * root.uiScale
                            uiScale: root.uiScale
                            // A frame, for a video.
                            source: "file://" + (wpDelegate.modelData.thumb || wpDelegate.modelData.path)
                            video: wpDelegate.modelData.video ?? false
                            selected: wpDelegate.isSelected
                            onTapped: ThemeActions.setWallpaper(wpDelegate.modelData.path, root.extractDynamicColors, ThemeState.mode)
                        }
                        Text {
                            Layout.preferredWidth: 110 * root.uiScale
                            text: wpDelegate.modelData.name
                            color: wpDelegate.isSelected ? Theme.selected : Theme.foreground
                            font.family: Theme.fontName
                            font.pixelSize: Theme.fontCaption * root.uiScale
                            elide: Text.ElideRight
                            horizontalAlignment: Text.AlignHCenter
                        }
                    }
                }
            }
        }
    }
}
