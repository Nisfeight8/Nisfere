import QtQuick
import QtQuick.Layouts
import qs.core
import qs.services
import "tabs"

Item {
    id: root
    property real uiScale: 1.0

    implicitWidth: 760 * uiScale
    implicitHeight: 560 * uiScale
    focus: true
    anchors.fill: parent

    // Tab/Shift+Tab or Ctrl+arrows switch tabs and wrap around; the
    // menu stands upright, so Ctrl+Up/Down work as well as Left/Right.
    function _switchTab(delta) {
        const count = tabModel.length;
        ShellState.settingsTab = tabModel[(currentIndex + delta + count) % count].key;
    }
    Keys.onPressed: event => {
        const ctrl = event.modifiers & Qt.ControlModifier;
        if (event.key === Qt.Key_Escape)
            ShellState.closeDashboard();
        else if (event.key === Qt.Key_Tab || (ctrl && (event.key === Qt.Key_Right || event.key === Qt.Key_Down)))
            _switchTab(1);
        else if (event.key === Qt.Key_Backtab || (ctrl && (event.key === Qt.Key_Left || event.key === Qt.Key_Up)))
            _switchTab(-1);
        else
            return;
        event.accepted = true;
    }

    readonly property var tabModel: [
        {
            icon: "palette",
            title: "Appearance",
            key: "appearance"
        },
        {
            icon: "wand-sparkles",
            title: "Themes",
            key: "looks"
        },
        {
            icon: "layout-grid",
            title: "Hyprland",
            key: "hyprland"
        },
        {
            icon: "keyboard",
            title: "Shortcuts",
            key: "shortcuts"
        },
        {
            icon: "monitor-cog",
            title: "Displays",
            key: "displays"
        },
        {
            icon: "app-window",
            title: "Default Apps",
            key: "apps"
        },
        {
            icon: "dock",
            title: "Dock",
            key: "dock"
        },
        {
            icon: "monitor",
            title: "Desktop",
            key: "desktop"
        },
        {
            icon: "moon",
            title: "Power",
            key: "power"
        },
        {
            icon: "sliders-vertical",
            title: "Chroma",
            key: "chroma"
        },
        {
            icon: "swatch-book",
            title: "Palette",
            key: "palette"
        },
        {
            icon: "image",
            title: "Wallpapers",
            key: "wallpapers"
        },
        {
            icon: "paintbrush",
            title: "Colors",
            key: "source"
        },
    ]

    // Remembered, so it comes back where it was.
    readonly property int currentIndex: Math.max(0, root.tabModel.findIndex(tab => tab.key === ShellState.settingsTab))
    readonly property var currentTab: root.tabModel[root.currentIndex] ?? null
    readonly property string currentKey: root.currentTab ? root.currentTab.key : ""

    ColumnLayout {
        anchors.fill: parent
        spacing: 10 * root.uiScale

        RowLayout {
            Layout.fillWidth: true
            Layout.preferredHeight: 28 * root.uiScale

            Item {
                Layout.fillWidth: true
            }

            IconButton {
                icon: "x"
                size: 28 * root.uiScale
                variant: IconButton.Filled
                accent: Theme.color1
                tooltipText: "Close"
                onTapped: ShellState.closeResumableComponent()
            }
        }

        RowLayout {
            id: bodyRow
            Layout.fillWidth: true
            Layout.fillHeight: true
            spacing: 10 * root.uiScale

            SideMenu {
                Layout.fillHeight: true
                // Same cap-with-floor pattern as Productivity.qml/
                // AppLauncherPanel's SideMenu.
                Layout.preferredWidth: Math.max(140 * root.uiScale, Math.min(implicitWidth, bodyRow.width * 0.25))
                menuModel: root.tabModel
                currentIndex: root.currentIndex
                uiScale: root.uiScale
                onTabClicked: index => ShellState.settingsTab = root.tabModel[index].key
            }

            // ── Content area — one Loader per tab, keyed on currentKey ──
            Item {
                Layout.fillWidth: true
                Layout.fillHeight: true

                Loader {
                    anchors.fill: parent
                    active: root.currentKey === "chroma"
                    visible: active
                    sourceComponent: Component {
                        ChromaTab {
                            uiScale: root.uiScale
                        }
                    }
                }
                Loader {
                    anchors.fill: parent
                    active: root.currentKey === "palette"
                    visible: active
                    sourceComponent: Component {
                        PaletteTab {
                            uiScale: root.uiScale
                        }
                    }
                }
                Loader {
                    anchors.fill: parent
                    active: root.currentKey === "desktop"
                    visible: active
                    sourceComponent: Component {
                        DesktopTab {
                            uiScale: root.uiScale
                        }
                    }
                }
                Loader {
                    anchors.fill: parent
                    active: root.currentKey === "power"
                    visible: active
                    sourceComponent: Component {
                        PowerTab {
                            uiScale: root.uiScale
                        }
                    }
                }
                Loader {
                    anchors.fill: parent
                    active: root.currentKey === "dock"
                    visible: active
                    sourceComponent: Component {
                        DockTab {
                            uiScale: root.uiScale
                        }
                    }
                }
                Loader {
                    anchors.fill: parent
                    active: root.currentKey === "apps"
                    visible: active
                    sourceComponent: Component {
                        DefaultAppsTab {
                            uiScale: root.uiScale
                        }
                    }
                }
                Loader {
                    anchors.fill: parent
                    active: root.currentKey === "displays"
                    visible: active
                    sourceComponent: Component {
                        DisplaysTab {
                            uiScale: root.uiScale
                        }
                    }
                }
                Loader {
                    anchors.fill: parent
                    active: root.currentKey === "shortcuts"
                    visible: active
                    sourceComponent: Component {
                        ShortcutsTab {
                            uiScale: root.uiScale
                        }
                    }
                }
                Loader {
                    anchors.fill: parent
                    active: root.currentKey === "hyprland"
                    visible: active
                    sourceComponent: Component {
                        HyprlandTab {
                            uiScale: root.uiScale
                        }
                    }
                }
                Loader {
                    anchors.fill: parent
                    active: root.currentKey === "appearance"
                    visible: active
                    sourceComponent: Component {
                        AppearanceTab {
                            uiScale: root.uiScale
                        }
                    }
                }
                Loader {
                    anchors.fill: parent
                    active: root.currentKey === "looks"
                    visible: active
                    sourceComponent: Component {
                        LooksTab {
                            uiScale: root.uiScale
                        }
                    }
                }
                Loader {
                    anchors.fill: parent
                    active: root.currentKey === "wallpapers"
                    visible: active
                    sourceComponent: Component {
                        WallpapersTab {
                            uiScale: root.uiScale
                        }
                    }
                }
                Loader {
                    anchors.fill: parent
                    active: root.currentKey === "source"
                    visible: active
                    sourceComponent: Component {
                        ThemeSourceTab {
                            uiScale: root.uiScale
                        }
                    }
                }
            }
        }
    }
}
