import QtQuick
import QtQuick.Controls
import QtQuick.Layouts
import Qt5Compat.GraphicalEffects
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

            // ── Mode ─────────────────────────────────────────────
            RowLayout {
                Layout.fillWidth: true
                Layout.leftMargin: 20 * root.uiScale
                Layout.rightMargin: 20 * root.uiScale

                Text {
                    Layout.fillWidth: true
                    text: "Light Mode"
                    color: Theme.foreground
                    font.family: Theme.fontName
                    font.pixelSize: Theme.fontBody * root.uiScale
                    font.bold: true
                }
                ToggleSwitch {
                    checked: ThemeState.mode === "light"
                    uiScale: root.uiScale
                    onToggled: ThemeActions.toggleMode()
                }
            }

            InfoDivider {
                Layout.leftMargin: 20 * root.uiScale
                Layout.rightMargin: 20 * root.uiScale
            }

            // ── Extract Dynamic Colors toggle ────────────────────
            RowLayout {
                Layout.fillWidth: true
                Layout.leftMargin: 20 * root.uiScale
                Layout.rightMargin: 20 * root.uiScale

                ColumnLayout {
                    Layout.fillWidth: true
                    spacing: 2 * root.uiScale

                    Text {
                        text: "Extract Dynamic Colors"
                        color: Theme.foreground
                        font.family: Theme.fontName
                        font.pixelSize: Theme.fontBody * root.uiScale
                        font.bold: true
                    }
                    Text {
                        Layout.fillWidth: true
                        text: "When on, picking a wallpaper below also re-extracts and applies its colors. When off, only the background image changes — your current color theme stays as-is."
                        color: Theme.foreground
                        opacity: 0.5
                        font.family: Theme.fontName
                        font.pixelSize: Theme.fontCaption * root.uiScale
                        wrapMode: Text.Wrap
                    }
                }
                ToggleSwitch {
                    checked: root.extractDynamicColors
                    uiScale: root.uiScale
                    onToggled: root.extractDynamicColors = !checked
                }
            }

            InfoDivider {
                Layout.leftMargin: 20 * root.uiScale
                Layout.rightMargin: 20 * root.uiScale
            }

            // ── Video wallpapers ─────────────────────────────────
            ColumnLayout {
                id: live
                readonly property bool on: ThemeState.shell.liveWallpapers ?? true

                Layout.fillWidth: true
                Layout.leftMargin: 20 * root.uiScale
                Layout.rightMargin: 20 * root.uiScale
                spacing: 12 * root.uiScale

                RowLayout {
                    Layout.fillWidth: true

                    ColumnLayout {
                        Layout.fillWidth: true
                        spacing: 2 * root.uiScale

                        Text {
                            text: "Video Wallpapers"
                            color: Theme.foreground
                            font.family: Theme.fontName
                            font.pixelSize: Theme.fontBody * root.uiScale
                            font.bold: true
                        }
                        Text {
                            Layout.fillWidth: true
                            text: "Videos in ~/Pictures/Wallpapers play as the wallpaper, and pause while windows cover it. When off, a still frame is shown."
                            color: Theme.foreground
                            opacity: 0.5
                            font.family: Theme.fontName
                            font.pixelSize: Theme.fontCaption * root.uiScale
                            wrapMode: Text.Wrap
                        }
                    }
                    ToggleSwitch {
                        checked: live.on
                        uiScale: root.uiScale
                        onToggled: ThemeActions.setSetting("liveWallpapers", !checked, "shell")
                    }
                }

                NavTabs {
                    visible: live.on
                    Layout.fillWidth: true
                    uiScale: root.uiScale
                    tabModel: [
                        {
                            icon: "leaf",
                            title: "Battery Saver · 30 fps"
                        },
                        {
                            icon: "gauge",
                            title: "Smooth · 60 fps"
                        }
                    ]
                    currentIndex: (ThemeState.shell.liveFps ?? 30) >= 60 ? 1 : 0
                    onTabClicked: tabIndex => ThemeActions.setSetting("liveFps", tabIndex === 1 ? 60 : 30, "shell")
                }

                RowLayout {
                    visible: live.on
                    Layout.fillWidth: true

                    Text {
                        Layout.fillWidth: true
                        text: "Pause on battery"
                        color: Theme.foreground
                        font.family: Theme.fontName
                        font.pixelSize: Theme.fontBody * root.uiScale
                    }
                    ToggleSwitch {
                        checked: ThemeState.shell.livePauseOnBattery ?? false
                        uiScale: root.uiScale
                        onToggled: ThemeActions.setSetting("livePauseOnBattery", !checked, "shell")
                    }
                }
            }

            InfoDivider {
                Layout.leftMargin: 20 * root.uiScale
                Layout.rightMargin: 20 * root.uiScale
            }

            // ── Wallpaper grid ────────────────────────────────────
            ColumnLayout {
                Layout.fillWidth: true
                Layout.leftMargin: 20 * root.uiScale
                Layout.rightMargin: 20 * root.uiScale
                spacing: 10 * root.uiScale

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

                            Rectangle {
                                id: card
                                Layout.preferredWidth: 110 * root.uiScale
                                Layout.preferredHeight: 70 * root.uiScale
                                radius: Theme.radius
                                color: Theme.backgroundAlt
                                border.width: wpDelegate.isSelected ? 2 : 1
                                border.color: wpDelegate.isSelected ? Theme.selected : Theme.borderColor

                                Image {
                                    id: wpImage
                                    anchors.fill: parent
                                    anchors.margins: card.border.width
                                    // A frame, for a video.
                                    source: "file://" + (wpDelegate.modelData.thumb || wpDelegate.modelData.path)
                                    fillMode: Image.PreserveAspectCrop
                                    asynchronous: true
                                    cache: true
                                    visible: false
                                    sourceSize.width: 110 * root.uiScale * 2
                                    sourceSize.height: 70 * root.uiScale * 2
                                }
                                Rectangle {
                                    id: wpImageMask
                                    anchors.fill: wpImage
                                    radius: parent.radius
                                    visible: false
                                }
                                OpacityMask {
                                    anchors.fill: wpImage
                                    source: wpImage
                                    maskSource: wpImageMask
                                }

                                HoverHandler {
                                    id: wpHover
                                    cursorShape: Qt.PointingHandCursor
                                }
                                TapHandler {
                                    onTapped: ThemeActions.setWallpaper(wpDelegate.modelData.path, root.extractDynamicColors, ThemeState.mode)
                                }

                                // A video: it plays as the wallpaper.
                                Rectangle {
                                    visible: wpDelegate.modelData.video ?? false
                                    anchors.top: parent.top
                                    anchors.left: parent.left
                                    anchors.topMargin: 5 * root.uiScale
                                    anchors.leftMargin: 5 * root.uiScale
                                    width: 18 * root.uiScale
                                    height: 18 * root.uiScale
                                    radius: width / 2
                                    color: Qt.rgba(0, 0, 0, 0.6)

                                    LucideIcon {
                                        anchors.centerIn: parent
                                        icon: "play"
                                        size: 10 * root.uiScale
                                        color: "white"
                                    }
                                }
                                Rectangle {
                                    anchors.fill: parent
                                    radius: parent.radius
                                    color: Theme.selected
                                    opacity: wpHover.hovered && !wpDelegate.isSelected ? 0.12 : 0
                                    Behavior on opacity {
                                        Anim {
                                            type: Anim.FastEffects
                                        }
                                    }
                                }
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

            Item {
                Layout.fillWidth: true
                Layout.preferredHeight: 12 * root.uiScale
            }
        }
    }
}
