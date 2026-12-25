import QtQuick
import QtQuick.Layouts
import qs.core
import qs.services
import "tabs"

// Every setting, in tabs grouped by what they change. The field in the
// header finds a setting by its name or what it does (Ctrl+F); picking
// one opens its tab, scrolls to it and lights it a moment.
Item {
    id: root
    property real uiScale: 1.0

    implicitWidth: 920 * uiScale
    implicitHeight: 680 * uiScale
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
        else if (ctrl && event.key === Qt.Key_F)
            search.input.forceActiveFocus();
        else if (event.key === Qt.Key_Tab || (ctrl && (event.key === Qt.Key_Right || event.key === Qt.Key_Down)))
            _switchTab(1);
        else if (event.key === Qt.Key_Backtab || (ctrl && (event.key === Qt.Key_Left || event.key === Qt.Key_Up)))
            _switchTab(-1);
        else
            return;
        event.accepted = true;
    }

    // In groups, each with a heading in the menu: how it looks, the
    // shell's own parts, and the system around it. file is the tab's page
    // in tabs/, read by the search; keywords find it by what its lists
    // hold.
    readonly property var tabModel: [
        {
            group: "Look",
            icon: "wand-sparkles",
            title: "Themes",
            key: "looks",
            file: "LooksTab.qml",
            keywords: "theme themes save import export ready-made catalog"
        },
        {
            group: "Look",
            icon: "paintbrush",
            title: "Colors",
            key: "source",
            file: "ThemeSourceTab.qml",
            keywords: "color scheme schemes light dark mode static"
        },
        {
            group: "Look",
            icon: "image",
            title: "Wallpapers",
            key: "wallpapers",
            file: "WallpapersTab.qml",
            keywords: "wallpaper background image video live fps extract dynamic colors"
        },
        {
            group: "Look",
            icon: "swatch-book",
            title: "Palette",
            key: "palette",
            file: "PaletteTab.qml",
            keywords: "colors hex accent foreground background"
        },
        {
            group: "Look",
            icon: "sliders-vertical",
            title: "Color Extraction",
            key: "chroma",
            file: "ChromaTab.qml",
            keywords: "chroma saturation contrast algorithm sample resolution dynamic"
        },
        {
            group: "Shell",
            icon: "palette",
            title: "Style",
            key: "style",
            file: "StyleTab.qml",
            keywords: "radius corners outlines borders animations motion speed font"
        },
        {
            group: "Shell",
            icon: "panel-top",
            title: "Bar",
            key: "bar",
            file: "BarTab.qml",
            keywords: "layout floating bar height song screen border gap opacity panels"
        },
        {
            group: "Shell",
            icon: "dock",
            title: "Dock",
            key: "dock",
            file: "DockTab.qml",
            keywords: "pin pinned apps running"
        },
        {
            group: "Shell",
            icon: "monitor",
            title: "Desktop",
            key: "desktop",
            file: "DesktopTab.qml",
            keywords: "widgets clock weather system arrange"
        },
        {
            group: "System",
            icon: "user",
            title: "General",
            key: "general",
            file: "GeneralTab.qml",
            keywords: "profile picture avatar workspaces"
        },
        {
            group: "System",
            icon: "monitor-cog",
            title: "Displays",
            key: "displays",
            file: "DisplaysTab.qml",
            keywords: "monitor screen resolution refresh rate scale rotation mirror arrangement"
        },
        {
            group: "System",
            icon: "layout-grid",
            title: "Hyprland",
            key: "hyprland",
            file: "HyprlandTab.qml",
            keywords: "windows gaps borders blur shadow opacity cursor layout"
        },
        {
            group: "System",
            icon: "keyboard",
            title: "Shortcuts",
            key: "shortcuts",
            file: "ShortcutsTab.qml",
            keywords: "keybinds keys hotkeys bindings"
        },
        {
            group: "System",
            icon: "app-window",
            title: "Default Apps",
            key: "apps",
            file: "DefaultAppsTab.qml",
            keywords: "default browser file manager terminal open with mime"
        },
        {
            group: "System",
            icon: "moon",
            title: "Power",
            key: "power",
            file: "PowerTab.qml",
            keywords: "idle lock suspend sleep screen off battery media low critical power saver"
        }
    ]

    // Remembered, so it comes back where it was.
    readonly property int currentIndex: Math.max(0, root.tabModel.findIndex(tab => tab.key === ShellState.settingsTab))
    readonly property var currentTab: root.tabModel[root.currentIndex] ?? null
    readonly property string currentKey: root.currentTab ? root.currentTab.key : ""

    // ── Search ───────────────────────────────────────────────────────
    readonly property string _query: search.text.trim()
    readonly property bool _searching: _query !== ""
    readonly property var _results: _searching ? settingsIndex.search(_query) : []
    property int _selected: 0
    on_ResultsChanged: _selected = 0

    // The setting to show once its tab is in place.
    property string _target: ""

    function _open(result) {
        if (!result)
            return;
        search.text = "";
        root.forceActiveFocus();
        _target = result.target;
        ShellState.settingsTab = result.tab.key;
        revealTimer.restart();
    }

    // The item of the open tab titled so: a section, a row or a slider.
    function _find(item, title) {
        if (!item)
            return null;
        if (item.title === title && item.description !== undefined && item.uiScale !== undefined && item.visible)
            return item;
        for (const child of item.children) {
            const found = _find(child, title);
            if (found)
                return found;
        }
        return null;
    }
    function _reveal() {
        const title = _target;
        _target = "";
        if (title === "")
            return;
        const item = _find(tabLoader.item, title);
        if (!item)
            return;
        // Scrolled into view: its page is the nearest ancestor that flicks.
        let page = item.parent;
        while (page && page.contentY === undefined)
            page = page.parent;
        if (page) {
            const y = item.mapToItem(page.contentItem, 0, 0).y;
            page.contentY = Math.max(0, Math.min(y - 12 * root.uiScale, page.contentHeight - page.height));
        }
        const p = item.mapToItem(contentArea, 0, 0);
        const pad = 6 * root.uiScale;
        flash.x = p.x - pad;
        flash.y = p.y - pad;
        flash.width = item.width + pad * 2;
        flash.height = item.height + pad * 2;
        flashAnim.restart();
    }
    // Once the tab has loaded and laid itself out.
    Timer {
        id: revealTimer
        interval: 80
        onTriggered: root._reveal()
    }

    SettingsIndex {
        id: settingsIndex
        tabs: root.tabModel
    }

    ColumnLayout {
        anchors.fill: parent
        spacing: 10 * root.uiScale

        // ── Title, search and close ──────────────────────────────────
        RowLayout {
            Layout.fillWidth: true
            spacing: 8 * root.uiScale

            Card {
                id: titleCard
                Layout.fillWidth: true
                Layout.preferredHeight: 48 * root.uiScale

                RowLayout {
                    anchors.fill: parent
                    anchors.leftMargin: 10 * root.uiScale
                    anchors.rightMargin: 8 * root.uiScale
                    spacing: 10 * root.uiScale

                    Rectangle {
                        Layout.preferredWidth: 30 * root.uiScale
                        Layout.preferredHeight: 30 * root.uiScale
                        radius: Theme.style.pillButtons ? width / 2 : Theme.radiusSmall
                        color: Qt.rgba(Theme.selected.r, Theme.selected.g, Theme.selected.b, 0.16)
                        LucideIcon {
                            anchors.centerIn: parent
                            icon: root._searching ? "search" : (root.currentTab?.icon ?? "settings")
                            size: 16 * root.uiScale
                            color: Theme.selected
                        }
                    }
                    Text {
                        color: Theme.foreground
                        font.bold: true
                        font.family: Theme.fontName
                        font.pixelSize: Theme.fontTitle * root.uiScale
                        text: root._searching ? "Search" : (root.currentTab?.title ?? "Settings")
                    }
                    Text {
                        Layout.fillWidth: true
                        color: Theme.foregroundAlt
                        elide: Text.ElideRight
                        font.family: Theme.fontName
                        font.pixelSize: Theme.fontCaption * root.uiScale
                        text: root._searching ? root._results.length + (root._results.length === 1 ? " match" : " matches") : "Settings · " + (root.currentTab?.group ?? "")
                    }
                    SearchBar {
                        id: search
                        Layout.preferredWidth: 240 * root.uiScale
                        Layout.preferredHeight: 34 * root.uiScale
                        placeholderText: "Find a setting…"
                        uiScale: root.uiScale
                        onAccepted: root._open(root._results[root._selected])
                        onKeyPressed: event => {
                            if (event.key === Qt.Key_Escape) {
                                if (search.text !== "")
                                    search.text = "";
                                root.forceActiveFocus();
                            } else if (event.key === Qt.Key_Down && root._results.length > 0) {
                                root._selected = Math.min(root._results.length - 1, root._selected + 1);
                                resultList.positionViewAtIndex(root._selected, ListView.Contain);
                            } else if (event.key === Qt.Key_Up && root._results.length > 0) {
                                root._selected = Math.max(0, root._selected - 1);
                                resultList.positionViewAtIndex(root._selected, ListView.Contain);
                            } else {
                                return;
                            }
                            event.accepted = true;
                        }
                    }
                }
            }
            IconButton {
                icon: "x"
                size: titleCard.height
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
                currentIndex: root._searching ? -1 : root.currentIndex
                uiScale: root.uiScale
                onTabClicked: index => {
                    search.text = "";
                    ShellState.settingsTab = root.tabModel[index].key;
                }
            }

            // ── The open tab, or what the search found ──────────────
            Item {
                id: contentArea
                Layout.fillWidth: true
                Layout.fillHeight: true

                // Made from here, not loaded by its URL: a tab then finds
                // the files beside it (DockAppRow, DisplayChoices...).
                Loader {
                    id: tabLoader
                    anchors.fill: parent
                    visible: !root._searching
                    sourceComponent: ({
                            looks: looksTab,
                            source: sourceTab,
                            wallpapers: wallpapersTab,
                            palette: paletteTab,
                            chroma: chromaTab,
                            style: styleTab,
                            bar: barTab,
                            dock: dockTab,
                            desktop: desktopTab,
                            general: generalTab,
                            displays: displaysTab,
                            hyprland: hyprlandTab,
                            shortcuts: shortcutsTab,
                            apps: appsTab,
                            power: powerTab
                        })[root.currentKey] ?? null
                }
                Component {
                    id: looksTab
                    LooksTab {
                        uiScale: root.uiScale
                    }
                }
                Component {
                    id: sourceTab
                    ThemeSourceTab {
                        uiScale: root.uiScale
                    }
                }
                Component {
                    id: wallpapersTab
                    WallpapersTab {
                        uiScale: root.uiScale
                    }
                }
                Component {
                    id: paletteTab
                    PaletteTab {
                        uiScale: root.uiScale
                    }
                }
                Component {
                    id: chromaTab
                    ChromaTab {
                        uiScale: root.uiScale
                    }
                }
                Component {
                    id: styleTab
                    StyleTab {
                        uiScale: root.uiScale
                    }
                }
                Component {
                    id: barTab
                    BarTab {
                        uiScale: root.uiScale
                    }
                }
                Component {
                    id: dockTab
                    DockTab {
                        uiScale: root.uiScale
                    }
                }
                Component {
                    id: desktopTab
                    DesktopTab {
                        uiScale: root.uiScale
                    }
                }
                Component {
                    id: generalTab
                    GeneralTab {
                        uiScale: root.uiScale
                    }
                }
                Component {
                    id: displaysTab
                    DisplaysTab {
                        uiScale: root.uiScale
                    }
                }
                Component {
                    id: hyprlandTab
                    HyprlandTab {
                        uiScale: root.uiScale
                    }
                }
                Component {
                    id: shortcutsTab
                    ShortcutsTab {
                        uiScale: root.uiScale
                    }
                }
                Component {
                    id: appsTab
                    DefaultAppsTab {
                        uiScale: root.uiScale
                    }
                }
                Component {
                    id: powerTab
                    PowerTab {
                        uiScale: root.uiScale
                    }
                }

                // Lights the setting a search led to.
                Rectangle {
                    id: flash
                    z: 10
                    opacity: 0
                    color: Qt.rgba(Theme.selected.r, Theme.selected.g, Theme.selected.b, 0.10)
                    radius: Theme.radiusMedium
                    border.width: Theme.strongBorderWidth
                    border.color: Theme.selected

                    SequentialAnimation {
                        id: flashAnim
                        NumberAnimation {
                            target: flash
                            property: "opacity"
                            to: 1
                            duration: 150
                        }
                        PauseAnimation {
                            duration: 900
                        }
                        NumberAnimation {
                            target: flash
                            property: "opacity"
                            to: 0
                            duration: 450
                        }
                    }
                }

                Card {
                    anchors.fill: parent
                    anchors.rightMargin: 12 * root.uiScale
                    visible: root._searching

                    ListView {
                        id: resultList
                        anchors.fill: parent
                        anchors.margins: 6 * root.uiScale
                        clip: true
                        spacing: 2 * root.uiScale
                        model: root._results
                        boundsBehavior: Flickable.StopAtBounds

                        delegate: SearchResultRow {
                            required property var modelData
                            required property int index
                            uiScale: root.uiScale
                            height: 52 * root.uiScale
                            isSelected: index === root._selected
                            result: ({
                                    title: modelData.title,
                                    subtitle: [modelData.tab.group, modelData.tab.title, modelData.section].filter(x => x).join(" › ") + (modelData.description ? " · " + modelData.description : ""),
                                    icon: modelData.tab.icon
                                })
                            onActivated: root._open(modelData)

                            Rectangle {
                                anchors.fill: parent
                                z: -1
                                visible: parent.isSelected
                                radius: Theme.radius
                                color: Theme.selected
                                opacity: 0.14
                            }
                        }
                    }

                    EmptyState {
                        anchors.centerIn: parent
                        width: parent.width
                        visible: root._results.length === 0
                        uiScale: root.uiScale
                        icon: "search-x"
                        title: "No setting matches"
                        hint: "Try another word, like blur, font or battery"
                    }
                }
            }
        }
    }
}
