pragma ComponentBehavior: Bound
import QtQuick
import Quickshell
import qs.core
import qs.services

// New notifications in the corner, one card per app. Each card leaves on
// its own after a while; everything stays in the dashboard's list.
Item {
    id: root
    anchors.fill: parent

    readonly property real uiScale: Theme.scaleFor(QsWindow.window?.screen)

    property bool hasFullscreen: false

    readonly property Item panelItem: modeLoader.item ? modeLoader.item.panelItem : null

    property bool shown: false

    readonly property int _maxOpen: hasFullscreen ? 1 : 3
    readonly property int _maxEntries: 12 // including those without a place
    on_MaxOpenChanged: _arrange()

    // PopupEntry objects, newest last. After closing they are kept until
    // the next one, so the panel doesn't go blank while it slides out.
    property var _entries: []
    property int _openCount: 0
    property int _hiddenCount: 0

    // The pointer is over the cards: nothing expires under it.
    property bool _hold: false

    Connections {
        target: NotificationService
        function onShowPopup(notifData) {
            root._add(notifData);
        }
        // Dismissed, here or elsewhere, or closed by the app that sent it.
        function onNotificationsChanged() {
            root._sync();
        }
    }

    Component {
        id: entryComp
        PopupEntry {
            id: entry
            hold: root._hold
            onExpired: root._remove([entry])
        }
    }

    function _live() {
        return _entries.filter(e => !e.leaving);
    }

    function _add(notif) {
        // Leftovers of the previous time.
        if (!shown)
            _discard(_entries);

        // Critical ones get a card each, so nothing newer covers them.
        const key = notif.isCritical ? "critical/" + notif.uid : "app/" + notif.nAppName;
        const has = e => e.items.some(n => n.uid === notif.uid);
        // An update can turn a normal one critical, or back.
        const emptied = [];
        for (const other of _live().filter(e => e.key !== key && has(e))) {
            if (other.items.length > 1)
                other.items = other.items.filter(n => n.uid !== notif.uid);
            else
                emptied.push(other);
        }

        let entry = _live().find(e => e.key === key);
        // An update of one already here stays where it is.
        const moves = !entry || !has(entry);
        if (entry) {
            entry.items = [notif].concat(entry.items.filter(n => n.uid !== notif.uid));
        } else {
            entry = entryComp.createObject(root, {
                key: key,
                items: [notif]
            });
        }
        if (moves)
            _entries = _entries.filter(e => e !== entry).concat([entry]);
        entry.restart();
        shown = true;

        // A flood of apps: let go of the oldest, normal ones first.
        const live = _live().filter(e => !emptied.includes(e));
        if (live.length > _maxEntries)
            emptied.push(live.find(e => !e.isCritical && e !== entry) ?? live[0]);
        _remove(emptied);
    }

    // Takes over changes to the notifications on screen.
    function _sync() {
        if (!shown)
            return;
        const current = new Map(NotificationService.notifications.map(n => [n.uid, n]));
        const gone = [];
        for (const entry of _live()) {
            const items = entry.items.filter(n => current.has(n.uid)).map(n => current.get(n.uid));
            if (items.length === 0)
                gone.push(entry);
            else if (items.length !== entry.items.length || items.some((n, i) => n !== entry.items[i]))
                entry.items = items;
        }
        if (gone.length > 0)
            _remove(gone);
    }

    function _remove(entries) {
        if (!shown)
            return;
        entries.forEach(e => e.stop());
        if (_live().every(e => entries.includes(e))) {
            shown = false;
            return;
        }
        entries.forEach(e => e.leaving = true);
        if (entries.length > 0)
            discardTimer.restart();
        _arrange();
    }

    // Decides which cards get a place: the newest always, then critical
    // ones, then by age.
    function _arrange() {
        if (!shown)
            return;
        const live = _live().reverse();
        const rest = live.slice(1);
        const open = live.slice(0, 1).concat(rest.filter(e => e.isCritical), rest.filter(e => !e.isCritical)).slice(0, _maxOpen);
        _entries.forEach(e => e.open = open.includes(e));
        _openCount = open.length;
        _hiddenCount = live.reduce((sum, e) => sum + (e.open ? 0 : e.items.length), 0);
    }

    function _discard(entries) {
        _entries = _entries.filter(e => !entries.includes(e));
        // Not right away: their cards are only just going.
        entries.forEach(e => {
            e.stop();
            e.destroy(1000);
        });
    }

    // Once the cards have faded out.
    Timer {
        id: discardTimer
        interval: AnimTokens.durationDefaultEffects + 100
        onTriggered: root._discard(root._entries.filter(e => e.leaving))
    }

    Component {
        id: stackComp
        PopupStack {
            entries: root._entries
            openCount: root._openCount
            hiddenCount: root._hiddenCount
            interactive: root.shown
            fromTop: ScreenLayouts.current.popups.corner === Qt.TopEdge
            fromLeft: ScreenLayouts.current.popups.edge === Qt.LeftEdge
            onHoveredChanged: root._hold = hovered
            Component.onDestruction: root._hold = false
        }
    }

    // ── Mode switch — only ONE of these is ever instantiated ──────────────
    Loader {
        id: modeLoader
        anchors.fill: parent
        sourceComponent: root.hasFullscreen ? popupModeComp : drawerModeComp
    }

    // ── Mode 1: NOT fullscreen — BaseDrawer, cornerMode bottom-right ──────
    Component {
        id: drawerModeComp
        BaseDrawer {
            cornerMode: true
            edge: ScreenLayouts.current.popups.edge
            cornerSecondaryEdge: ScreenLayouts.current.popups.corner
            toggleOnHover: false
            openedRequest: root.shown
            contentComponent: stackComp
        }
    }

    // ── Mode 2: fullscreen — simple floating popup, no drawer chrome ─────
    Component {
        id: popupModeComp
        Item {
            // Only while visible, or it would catch clicks meant for the
            // fullscreen window.
            readonly property Item panelItem: card.opacity > 0 ? card : null

            Rectangle {
                id: card
                readonly property real _margin: Theme.edgeGap + (20 * root.uiScale)
                readonly property bool _atTop: ScreenLayouts.current.popups.corner === Qt.TopEdge
                x: ScreenLayouts.current.popups.edge === Qt.LeftEdge ? _margin : parent.width - width - _margin
                y: _atTop ? _margin : parent.height - height - _margin
                width: 450 * root.uiScale
                height: stackLoader.item?.implicitHeight ?? 0
                radius: Theme.radius
                clip: true
                color: Theme.background
                border.color: Theme.borderColor
                border.width: Theme.widgetBorderWidth

                visible: opacity > 0
                opacity: root.shown ? 1.0 : 0.0
                transform: Translate {
                    y: root.shown ? 0 : (card._atTop ? -30 : 30) * root.uiScale
                    Behavior on y {
                        Anim {
                            type: Anim.FastToggle
                        }
                    }
                }
                Behavior on height {
                    enabled: card.opacity > 0
                    Anim {
                        type: Anim.DefaultSpatial
                    }
                }
                Behavior on opacity {
                    Anim {
                        type: Anim.DefaultEffects
                    }
                }

                Loader {
                    id: stackLoader
                    anchors.fill: parent
                    sourceComponent: stackComp
                }
            }
        }
    }
}
