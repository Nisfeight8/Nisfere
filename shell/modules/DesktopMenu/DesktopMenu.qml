import QtQuick
import QtQuick.Layouts
import qs.core
import qs.services

// The desktop's menu: a right click on the bare desktop opens it where the
// pointer is (see DesktopClickLayer), with what one changes about the
// desktop: the wallpaper, the theme, the style, the widgets and where they
// are, the settings. It closes once something is picked, a moment after
// the pointer leaves it, or on a click elsewhere on the desktop.
//
// While open it has the keyboard: every arrow moves (back with left and
// up, on with right and down, round past the ends), Enter or Space picks,
// Esc closes. The pointer and the keys move the same highlight.
//
// It goes in the shell's window of its screen, which must be as big as
// the screen, so the click's place is its place.
Item {
    id: root

    required property string screenName
    property real uiScale: 1

    readonly property var _menu: ShellState.desktopMenu
    readonly property bool _open: _menu !== null && _menu.screen === screenName && !ShellState.desktopEditing

    // What it offers, top to bottom; an empty entry is a line between.
    readonly property var _rows: [
        {
            icon: "image",
            label: "Change Wallpaper",
            run: () => ShellState.openDashboardSearch(root.screenName, "wallpapers")
        },
        {
            icon: "swatch-book",
            label: "Themes",
            run: () => ShellState.openDashboardSearch(root.screenName, "looks")
        },
        {
            icon: "paintbrush",
            label: "Shell Style",
            run: () => ShellState.openDashboardSearch(root.screenName, "style")
        },
        {},
        {
            icon: "move",
            label: "Arrange Widgets",
            run: () => ShellState.desktopEditing = true
        },
        {
            icon: "layout-grid",
            label: "Desktop Widgets",
            run: () => {
                ShellState.settingsTab = "desktop";
                ShellState.openDashboardComponent(root.screenName, "settings");
            }
        },
        {},
        {
            icon: "terminal",
            label: "Terminal",
            run: () => ShellState.openTerminalDrawer(root.screenName)
        },
        {
            icon: "settings",
            label: "Settings",
            run: () => ShellState.openDashboardComponent(root.screenName, "settings")
        }
    ]

    function _pick(row) {
        ShellState.closeDesktopMenu();
        row.run();
    }

    // The row highlighted, by the pointer or the keys; -1 for none.
    property int _current: -1
    // The keys were used: it stays open without the pointer on it.
    property bool _keys: false

    function _step(delta) {
        const count = _rows.length;
        let i = _current < 0 ? (delta > 0 ? -1 : count) : _current;
        for (let n = 0; n < count; n++) {
            i = (i + delta + count) % count;
            if (_rows[i].label) {
                _current = i;
                return;
            }
        }
    }

    on_OpenChanged: {
        _current = -1;
        _keys = false;
        if (_open)
            Qt.callLater(() => keys.forceActiveFocus());
    }

    Item {
        id: keys
        focus: root._open
        Keys.onPressed: event => {
            if (!root._open)
                return;
            switch (event.key) {
            case Qt.Key_Up:
            case Qt.Key_Left:
                root._keys = true;
                root._step(-1);
                break;
            case Qt.Key_Down:
            case Qt.Key_Right:
                root._keys = true;
                root._step(1);
                break;
            case Qt.Key_Return:
            case Qt.Key_Enter:
            case Qt.Key_Space:
                if (root._current >= 0)
                    root._pick(root._rows[root._current]);
                break;
            case Qt.Key_Escape:
                ShellState.closeDesktopMenu();
                break;
            default:
                return;
            }
            event.accepted = true;
        }
    }

    // Where it was asked for, kept while it fades out.
    property point _at: Qt.point(0, 0)
    on_MenuChanged: {
        if (_menu && _menu.screen === screenName)
            _at = Qt.point(_menu.x, _menu.y);
    }

    anchors.fill: parent

    GlassCard {
        id: card

        readonly property real _margin: 8 * root.uiScale
        // Down and to the right of the pointer, unless that leaves the
        // screen: then up, or to the left.
        readonly property bool _up: root._at.y + height + _margin > root.height
        readonly property bool _left: root._at.x + width + _margin > root.width

        x: Math.max(_margin, _left ? root._at.x - width : root._at.x)
        y: Math.max(_margin, _up ? root._at.y - height : root._at.y)
        width: 220 * root.uiScale
        height: rows.implicitHeight + 12 * root.uiScale
        radius: Theme.radius
        // Solid, to read over any wallpaper; and only a solid card has
        // the style's edge and shadow (see GlassBackground).
        strength: 1

        opacity: root._open ? 1 : 0
        scale: root._open ? 1 : 0.92
        visible: opacity > 0.01
        transformOrigin: _up ? (_left ? Item.BottomRight : Item.BottomLeft) : (_left ? Item.TopRight : Item.TopLeft)

        Behavior on opacity {
            Anim {
                type: Anim.FastEffects
            }
        }
        Behavior on scale {
            Anim {
                type: Anim.Press
            }
        }

        // Takes the pointer only while open (see ScreenBorder's mask).
        onVisibleChanged: {
            if (visible && root._open)
                ShellState.registerPopup(card);
            else
                ShellState.unregisterPopup(card);
        }
        Connections {
            target: root
            function on_OpenChanged() {
                if (!root._open)
                    ShellState.unregisterPopup(card);
                else if (card.visible)
                    ShellState.registerPopup(card);
            }
        }
        Component.onDestruction: ShellState.unregisterPopup(card)

        HoverHandler {
            id: hover
        }
        // Gone a moment after the pointer leaves it, or soon if it never
        // comes.
        property bool _visited: false
        Connections {
            target: hover
            function onHoveredChanged() {
                if (hover.hovered)
                    card._visited = true;
            }
        }
        Connections {
            target: root
            function on_OpenChanged() {
                card._visited = false;
            }
        }
        Timer {
            running: root._open && !hover.hovered && !root._keys
            interval: card._visited ? 600 : 4000
            onTriggered: ShellState.closeDesktopMenu()
        }

        ColumnLayout {
            id: rows
            anchors.left: parent.left
            anchors.right: parent.right
            anchors.top: parent.top
            anchors.margins: 6 * root.uiScale
            spacing: 0

            Repeater {
                model: root._rows

                Item {
                    id: row

                    required property var modelData
                    required property int index
                    readonly property bool _line: !modelData.label
                    readonly property bool _lit: root._current === index

                    Layout.fillWidth: true
                    Layout.preferredHeight: (_line ? 9 : 36) * root.uiScale

                    Rectangle {
                        visible: row._line
                        anchors.centerIn: parent
                        width: parent.width - 16 * root.uiScale
                        height: 1
                        color: Theme.dividerColor
                    }

                    Rectangle {
                        anchors.fill: parent
                        visible: !row._line
                        radius: Theme.radius - 4 * root.uiScale > 0 ? Theme.radius - 4 * root.uiScale : 0
                        color: Theme.filledControls ? Theme.selected : Theme.foreground
                        opacity: row._lit ? (Theme.filledControls ? 0.18 : 0.08) : 0

                        Behavior on opacity {
                            Anim {
                                type: Anim.FastEffects
                            }
                        }
                    }

                    RowLayout {
                        visible: !row._line
                        anchors.fill: parent
                        anchors.leftMargin: 12 * root.uiScale
                        anchors.rightMargin: 12 * root.uiScale
                        spacing: 12 * root.uiScale

                        LucideIcon {
                            icon: row.modelData.icon ?? ""
                            size: 16 * root.uiScale
                            color: row._lit ? Theme.selected : Theme.foreground
                        }
                        Text {
                            Layout.fillWidth: true
                            text: row.modelData.label ?? ""
                            color: Theme.foreground
                            font.family: Theme.fontName
                            font.pixelSize: Theme.fontBody * root.uiScale
                            elide: Text.ElideRight
                        }
                    }

                    HoverHandler {
                        id: rowHover
                        enabled: !row._line
                        cursorShape: Qt.PointingHandCursor
                        onHoveredChanged: {
                            if (hovered)
                                root._current = row.index;
                            else if (root._current === row.index && !root._keys)
                                root._current = -1;
                        }
                    }
                    TapHandler {
                        enabled: !row._line
                        onTapped: root._pick(row.modelData)
                    }
                }
            }
        }
    }
}
