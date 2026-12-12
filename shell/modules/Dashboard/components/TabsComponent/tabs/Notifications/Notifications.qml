import QtQuick
import QtQuick.Layouts
import QtQuick.Controls
import Quickshell
import qs.core
import qs.services

Item {
    id: root
    property real uiScale: 1.0

    // The two fixed pieces that make up this tab's height — matches
    // "Row size + scroll box size" exactly: the header's own height
    // (45, same number the header RowLayout below already uses via
    // Layout.preferredHeight) plus a deliberate target height for the
    // notification list. The list is a clipped, scrollable ListView —
    // it doesn't have (and doesn't need) a "natural" content height,
    // so this is a real design decision, not a measurement.
    readonly property real headerHeight: 45 * uiScale
    readonly property real listTargetHeight: 300 * uiScale
    readonly property real contentMargin: Math.max(15, 25 * uiScale)
    readonly property real contentSpacing: Math.max(10, 15 * uiScale)

    readonly property real cardHeight: Math.max(75, 85 * uiScale)
    readonly property real iconSize: Math.max(50, 40 * uiScale)

    // ── Groups ───────────────────────────────────────────────────
    // Several notifications from one app show as a single card, until
    // the group is opened. Groups are ordered by their newest one.
    property var _expandedApps: ({})

    function _toggleGroup(app) {
        const copy = Object.assign({}, _expandedApps);
        copy[app] = !copy[app];
        _expandedApps = copy;
    }

    // The visible rows: their uids in order, and by uid
    // { notif, items (the whole group), leads, expanded }.
    readonly property var _view: {
        const groups = new Map();
        for (const n of NotificationService.notifications) {
            if (!groups.has(n.nAppName))
                groups.set(n.nAppName, []);
            groups.get(n.nAppName).push(n);
        }
        const uids = [];
        const byUid = {};
        for (const [app, items] of groups) {
            const expanded = items.length > 1 && !!_expandedApps[app];
            (expanded ? items : items.slice(0, 1)).forEach((n, i) => {
                uids.push(n.uid);
                byUid[n.uid] = {
                    notif: n,
                    items: items,
                    leads: i === 0 && items.length > 1,
                    expanded: expanded
                };
            });
        }
        return {
            uids: uids,
            byUid: byUid
        };
    }

    // No implicitWidth — this tab doesn't need an opinion on the
    // drawer's width (same reasoning as Overview.qml). implicitHeight
    // IS needed (tabsLoader depends on it) — composed bottom-up from
    // the fixed constants above, never from root's own live size (see
    // the historical note this used to carry: binding a scale factor
    // to root.height while implicitHeight is itself derived FROM that
    // scale factor is self-referential and collapses toward 0 the
    // moment implicitHeight is momentarily unresolved. uiScale here
    // comes from Theme.scaleFor(QsWindow.window?.screen) — the
    // physical monitor, not this component's own live layout size —
    // so that loop can't happen.)
    implicitHeight: headerHeight + contentSpacing + listTargetHeight + contentMargin * 2

    ColumnLayout {
        anchors.fill: parent
        anchors.margins: root.contentMargin
        spacing: root.contentSpacing

        // ── Header ────────────────────────────────────────────────
        RowLayout {
            Layout.fillWidth: true
            Layout.preferredHeight: root.headerHeight

            RowLayout {
                spacing: 10 * root.uiScale

                Text {
                    text: "Notifications"
                    color: Theme.foreground
                    font.bold: true
                    font.family: Theme.fontName
                    font.pixelSize: Theme.fontHeading * root.uiScale
                }
                Rectangle {
                    color: Theme.selected
                    height: 22 * root.uiScale
                    opacity: 0.9
                    radius: Theme.radius
                    visible: NotificationService.notifications.length > 0
                    width: Math.max(22 * root.uiScale, notifCountText.implicitWidth + (12 * root.uiScale))

                    Text {
                        id: notifCountText
                        anchors.centerIn: parent
                        text: NotificationService.notifications.length
                        color: Theme.accentText
                        font.bold: true
                        font.family: Theme.fontName
                        font.pixelSize: Theme.fontBody * root.uiScale
                    }
                }
            }

            Item {
                Layout.fillWidth: true
            }

            // ── DND toggle ────────────────────────────────────────
            IconButton {
                icon: Icons.getDndIcon(NotificationService.dndEnabled)
                size: 40 * root.uiScale
                variant: IconButton.Filled
                idleOpacity: 1
                isActive: NotificationService.dndEnabled
                onTapped: NotificationService.toggleDnd()
            }

            // ── Clear all ─────────────────────────────────────────
            IconButton {
                icon: "trash"
                size: 40 * root.uiScale
                variant: IconButton.Filled
                accent: Theme.color1
                iconColor: accent
                idleOpacity: 1
                visible: NotificationService.notifications.length > 0
                onTapped: NotificationService.clearAll()
            }
        }

        // ── Content ───────────────────────────────────────────────
        Item {
            Layout.fillHeight: true
            Layout.fillWidth: true

            EmptyState {
                anchors.centerIn: parent
                visible: NotificationService.notifications.length === 0
                uiScale: root.uiScale
                icon: Icons.getDndIcon(NotificationService.dndEnabled)
                title: NotificationService.dndEnabled ? "Do Not Disturb is on" : "No new notifications"
                hint: NotificationService.dndEnabled ? "New ones are kept here without a popup" : "You're all caught up"
            }

            // Notification list
            ListView {
                id: notifListView
                anchors.fill: parent
                clip: true
                spacing: 10 * root.uiScale
                // By uid: with the objects themselves every change would
                // rebuild the whole list, and nothing could be animated.
                model: ScriptModel {
                    values: root._view.uids
                }
                visible: NotificationService.notifications.length > 0

                ScrollBar.vertical: CustomScrollBar {
                    uiScale: root.uiScale
                }

                add: Transition {
                    Anim {
                        properties: "opacity,scale"
                        from: 0
                        to: 1
                        type: Anim.DefaultEffects
                    }
                }
                displaced: Transition {
                    Anim {
                        property: "y"
                        type: Anim.Resize
                    }
                    // Finishes an `add` that this one interrupted.
                    Anim {
                        properties: "opacity,scale"
                        to: 1
                        type: Anim.DefaultEffects
                    }
                }
                remove: Transition {
                    Anim {
                        properties: "opacity,scale"
                        to: 0
                        type: Anim.DefaultEffects
                    }
                }

                delegate: NotificationRow {
                    required property string modelData

                    // Updated by hand: a binding would lose its content
                    // when removed, while the row is still fading out.
                    property var info: root._view.byUid[modelData]
                    Component.onCompleted: info = info
                    Connections {
                        target: root
                        function on_ViewChanged() {
                            const row = root._view.byUid[modelData];
                            if (row)
                                info = row;
                        }
                    }

                    width: notifListView.width
                    notif: info.notif
                    groupCount: info.items.length
                    leadsGroup: info.leads
                    expanded: info.expanded
                    hidesCritical: info.items.some(n => n.isCritical)
                    wheelGesture: swipeGesture
                    uiScale: root.uiScale
                    cardHeight: root.cardHeight
                    iconSize: root.iconSize
                    onToggleRequested: root._toggleGroup(info.notif.nAppName)
                    onCloseRequested: {
                        if (info.leads && !info.expanded)
                            NotificationService.dismissMany(info.items);
                        else
                            NotificationService.dismissNotification(info.notif);
                    }
                }
            }

            WheelGesture {
                id: swipeGesture
            }
        }
    }
}
