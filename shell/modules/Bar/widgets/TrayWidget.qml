import QtQuick
import QtQuick.Layouts
import QtQuick.Controls.impl
import Quickshell
import Quickshell.Io
import Quickshell.Hyprland
import Quickshell.Services.SystemTray
import qs.core
import qs.services

BarWidget {
    id: trayWidget
    useGradient: true
    visible: trayRepeater.count > 0

    // The menu shown, and the ones it was opened from (a submenu goes on
    // top, Back takes it off). Empty when no menu is open.
    property var menuStack: []
    readonly property var activeMenuHandle: menuStack.length > 0 ? menuStack[menuStack.length - 1] : null
    // Whose menu it is, so the same icon closes it again.
    property var menuOwner: null

    function toggleMenu(item) {
        if (menuOwner === item) {
            closeMenu();
            return;
        }
        menuOwner = item;
        menuStack = [item.menu];
    }
    function closeMenu() {
        menuStack = [];
        menuOwner = null;
    }

    // Left and right: the menu, which starts with Open for the app's
    // window. Apps made with Ayatana AppIndicator (nm-applet and many GTK
    // ones) do nothing on a plain activate, so a click that only did that
    // would do nothing for them. Middle: the app's second action.
    Component.onCompleted: _readWatcherSoon.restart()

    function clicked(item, button) {
        if (button === Qt.MiddleButton) {
            item.secondaryActivate();
        } else if (item.hasMenu) {
            toggleMenu(item);
        } else {
            closeMenu();
            item.activate();
        }
    }
    // The app behind a tray icon, by its desktop entry. Applets (NoDisplay
    // entries, like nm-applet) don't count: they are no window to open.
    function appEntryOf(item) {
        const entry = DesktopEntryService.lookup(item.id) ?? (item.title !== "" ? DesktopEntryService.lookup(item.title) : null);
        return entry && !entry.noDisplay ? entry : null;
    }
    // The name to show for an app in the tray.
    function nameOf(item) {
        return appEntryOf(item)?.name || item.title || item.id;
    }

    // Icons made with Ayatana AppIndicator (Spotify, nm-applet and many GTK
    // apps) ignore activate. They sit at /org/ayatana/NotificationItem/<id>
    // on the bus, with the id's other characters made "_", which is how
    // they're told apart: the watcher lists each icon's service and path.
    property var _ayatanaIds: []
    function isAyatana(item) {
        return _ayatanaIds.includes(item.id.replace(/[^A-Za-z0-9_]/g, "_"));
    }
    Process {
        id: watcherReader
        command: ["busctl", "--user", "-j", "get-property", "org.kde.StatusNotifierWatcher", "/StatusNotifierWatcher", "org.kde.StatusNotifierWatcher", "RegisteredStatusNotifierItems"]
        stdout: StdioCollector {
            onStreamFinished: {
                try {
                    const marker = "/org/ayatana/NotificationItem/";
                    trayWidget._ayatanaIds = (JSON.parse(text).data ?? []).filter(e => e.includes(marker)).map(e => e.slice(e.indexOf(marker) + marker.length));
                } catch (e) {
                    trayWidget._ayatanaIds = [];
                }
            }
        }
    }
    Timer {
        id: _readWatcherSoon
        interval: 500
        onTriggered: watcherReader.running = true
    }

    // Whether Open can do anything: activate for most apps; for Ayatana
    // ones, only through their desktop entry.
    function canOpen(item) {
        return !item.onlyMenu && (!isAyatana(item) || appEntryOf(item) !== null);
    }
    function openOwner() {
        const item = menuOwner;
        closeMenu();
        if (!item)
            return;
        const entry = isAyatana(item) ? appEntryOf(item) : null;
        if (!entry) {
            item.activate();
            return;
        }
        // Its window if it has one, else start it: apps like Spotify run
        // once, so starting it again shows the one already running.
        const win = HyprlandData.windowList.find(w => w.mapped && DesktopEntryService.lookup(w.class) === entry);
        if (win)
            Hyprland.dispatch(`hl.dsp.focus({ window = "address:${win.address}" })`);
        else
            entry.execute();
    }

    // An entry of the open menu picked: into its submenu, or done.
    function picked(entry) {
        if (entry.hasChildren) {
            menuStack = menuStack.concat([entry]);
            return;
        }
        entry.triggered();
        closeMenu();
    }

    Repeater {
        id: trayRepeater

        model: SystemTray.items

        delegate: Item {
            id: trayItem
            required property SystemTrayItem modelData
            height: 20
            width: 20

            readonly property bool isHovered: iconHover.hovered

            // The app's own icon, in its colors. Tray icons from the icon
            // theme are drawn for one bar color (Papirus' are light grey),
            // so they vanish on a light bar; the app's icon reads on both.
            // Applets (NoDisplay entries, like nm-applet) have no icon of
            // their own worth showing, so they keep the tray's.
            readonly property var _entry: trayWidget.appEntryOf(modelData)
            readonly property string _appIcon: _entry ? DesktopEntryService.resolveIconPath(_entry.icon, _entry.id) : ""
            // A tray icon named from the theme is a one-color status icon:
            // painted in the bar's text color, so it follows dark and light.
            // One the app draws itself (a pixmap) keeps its colors.
            readonly property bool _tinted: _appIcon === "" && modelData.icon.startsWith("image://icon/")

            IconImage {
                anchors.fill: parent
                fillMode: Image.PreserveAspectFit
                smooth: true
                mipmap: true
                // Sharp on a scaled screen too.
                sourceSize.width: 64
                sourceSize.height: 64
                source: trayItem._appIcon !== "" ? trayItem._appIcon : trayItem.modelData.icon
                color: trayItem._tinted ? Theme.foreground : "transparent"
                opacity: trayItem.isHovered ? 0.7 : 1.0

                Behavior on opacity {
                    Anim {
                        type: Anim.FastEffects
                    }
                }
            }

            HoverHandler {
                id: iconHover
                cursorShape: Qt.PointingHandCursor
            }
            BarTooltip {
                showPopup: trayItem.isHovered && trayWidget.menuOwner !== trayItem.modelData && text !== ""
                targetItem: trayItem
                text: trayItem.modelData.tooltipTitle || trayItem.modelData.title || ""
            }
            TapHandler {
                acceptedButtons: Qt.LeftButton | Qt.RightButton | Qt.MiddleButton
                onTapped: (eventPoint, button) => trayWidget.clicked(trayItem.modelData, button)
            }
            // WheelHandler proved unreliable in AudioWidget — same
            // fallback here: plain MouseArea just for wheel scroll,
            // acceptedButtons: Qt.NoButton so it never competes with
            // the TapHandler above for clicks.
            MouseArea {
                anchors.fill: parent
                acceptedButtons: Qt.NoButton
                cursorShape: Qt.PointingHandCursor
                onWheel: wheel => {
                    const delta = wheel.angleDelta.y > 0 ? 1 : -1;
                    trayItem.modelData.scroll(delta, false);
                }
            }
        }
    }
    // An app that goes away takes its open menu with it.
    Connections {
        target: SystemTray.items
        function onValuesChanged() {
            _readWatcherSoon.restart();
            if (trayWidget.menuOwner && !SystemTray.items.values.includes(trayWidget.menuOwner))
                trayWidget.closeMenu();
        }
    }
    // One opener for each menu in the stack: a submenu's entries only
    // stay loaded while the menu it is in is still held open.
    Instantiator {
        id: openers
        model: trayWidget.menuStack
        delegate: QsMenuOpener {
            required property var modelData
            menu: modelData
        }
    }
    readonly property var _openEntries: {
        const opener = openers.count > 0 ? openers.objectAt(openers.count - 1) : null;
        return opener ? opener.children : null;
    }
    BarPopup {
        id: customMenuPopup

        showPopup: trayWidget.activeMenuHandle !== null
        targetItem: trayWidget
        hostWindow: trayWidget.hostWindow

        ColumnLayout {
            // Content of PopupContainer's WrapperItem: it sizes this from
            // the implicit size, so no width/height of its own here.
            implicitWidth: 220
            spacing: 4

            // The app's window, for apps that have one besides the menu.
            Rectangle {
                visible: trayWidget.menuStack.length === 1 && trayWidget.menuOwner !== null && trayWidget.canOpen(trayWidget.menuOwner)
                Layout.fillWidth: true
                Layout.preferredHeight: 30
                radius: Theme.radiusSmall
                color: openHover.hovered ? Theme.backgroundAlt : "transparent"

                RowLayout {
                    anchors.fill: parent
                    anchors.leftMargin: 10
                    anchors.rightMargin: 10
                    spacing: 8
                    LucideIcon {
                        icon: "app-window"
                        size: 16
                        color: Theme.selected
                    }
                    Text {
                        Layout.fillWidth: true
                        elide: Text.ElideRight
                        text: trayWidget.menuOwner ? "Open " + trayWidget.nameOf(trayWidget.menuOwner) : ""
                        color: Theme.foreground
                        font.family: Theme.fontName
                        font.pixelSize: Theme.fontBody
                        font.bold: true
                    }
                }
                HoverHandler {
                    id: openHover
                    cursorShape: Qt.PointingHandCursor
                }
                TapHandler {
                    onTapped: trayWidget.openOwner()
                }
            }

            // Back out of a submenu.
            Rectangle {
                visible: trayWidget.menuStack.length > 1
                Layout.fillWidth: true
                Layout.preferredHeight: 30
                radius: Theme.radiusSmall
                color: backHover.hovered ? Theme.backgroundAlt : "transparent"

                RowLayout {
                    anchors.fill: parent
                    anchors.leftMargin: 10
                    anchors.rightMargin: 10
                    spacing: 8
                    LucideIcon {
                        icon: "chevron-left"
                        size: 16
                        color: Theme.foreground
                    }
                    Text {
                        Layout.fillWidth: true
                        text: "Back"
                        color: Theme.foreground
                        opacity: 0.7
                        font.family: Theme.fontName
                        font.pixelSize: Theme.fontBody
                    }
                }
                HoverHandler {
                    id: backHover
                    cursorShape: Qt.PointingHandCursor
                }
                TapHandler {
                    onTapped: trayWidget.menuStack = trayWidget.menuStack.slice(0, -1)
                }
            }

            ListView {
                id: menuList
                Layout.fillWidth: true
                implicitWidth: 220
                implicitHeight: contentHeight
                interactive: false
                model: trayWidget._openEntries
                spacing: 4

                delegate: Rectangle {
                    id: menuDelegate
                    required property var modelData
                    readonly property bool isHovered: itemHover.hovered
                    readonly property bool usable: !modelData.isSeparator && modelData.enabled
                    // QsMenuButtonType: 1 a check box, 2 a radio button.
                    readonly property int buttonType: modelData.buttonType ?? 0
                    readonly property bool checked: modelData.checkState === Qt.Checked

                    color: modelData.isSeparator ? Theme.borderColor : (isHovered && usable ? Theme.backgroundAlt : "transparent")
                    height: modelData.isSeparator ? 1 : 30
                    radius: modelData.isSeparator ? 0 : Theme.radiusSmall
                    width: menuList.width

                    Behavior on color {
                        AnimColor {
                            type: Anim.FastEffects
                        }
                    }

                    RowLayout {
                        anchors.fill: parent
                        anchors.leftMargin: 10
                        anchors.rightMargin: 10
                        spacing: 8
                        visible: !menuDelegate.modelData.isSeparator
                        opacity: menuDelegate.modelData.enabled ? 1 : 0.4

                        // A check box or radio button, else the entry's icon.
                        LucideIcon {
                            visible: menuDelegate.buttonType !== 0
                            Layout.preferredWidth: 16
                            icon: menuDelegate.buttonType === 2 ? (menuDelegate.checked ? "circle-dot" : "circle") : (menuDelegate.checked ? "square-check" : "square")
                            size: 16
                            color: menuDelegate.checked ? Theme.selected : Theme.foreground
                        }
                        Image {
                            visible: menuDelegate.buttonType === 0
                            Layout.preferredHeight: 16
                            Layout.preferredWidth: 16
                            sourceSize.width: 32
                            sourceSize.height: 32
                            opacity: (menuDelegate.modelData.icon ?? "") !== "" ? 1 : 0
                            source: menuDelegate.modelData.icon || ""
                        }
                        Text {
                            Layout.fillWidth: true
                            color: Theme.foreground
                            elide: Text.ElideRight
                            font.family: Theme.fontName
                            font.pixelSize: Theme.fontBody
                            // DBus menus mark the mnemonic with "_".
                            text: (menuDelegate.modelData.text || "").replace(/_(?!_)/g, "").replace(/__/g, "_")
                        }
                        LucideIcon {
                            visible: menuDelegate.modelData.hasChildren
                            icon: "chevron-right"
                            size: 14
                            color: Theme.foreground
                            opacity: 0.6
                        }
                    }

                    HoverHandler {
                        id: itemHover
                        enabled: menuDelegate.usable
                        cursorShape: Qt.PointingHandCursor
                    }
                    TapHandler {
                        enabled: menuDelegate.usable
                        onTapped: trayWidget.picked(menuDelegate.modelData)
                    }
                }
            }
        }
    }
}
