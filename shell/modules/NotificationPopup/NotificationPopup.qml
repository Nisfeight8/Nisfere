import QtQuick
import Quickshell
import qs.core
import qs.services

Item {
    id: root
    anchors.fill: parent

    readonly property real uiScale: Theme.scaleFor(QsWindow.window?.screen)

    property bool hasFullscreen: false

    readonly property Item panelItem: modeLoader.item ? modeLoader.item.panelItem : null

    property var currentNotif: null
    property real notifProgress: 1.0

    readonly property bool hasNotif: currentNotif !== null
    readonly property bool isCritical: hasNotif && currentNotif.isCritical
    readonly property bool hasImage: NotificationService.hasPicture(currentNotif)
    readonly property bool hasActions: hasNotif && currentNotif.actions && currentNotif.actions.length > 0

    // Separate from currentNotif, which is kept after dismissal so the
    // popup doesn't go blank while it is still closing.
    property bool shown: false

    Connections {
        target: NotificationService
        function onShowPopup(notifData) {
            // An update of the one on screen replaces it in place.
            if (!root.shown || root.currentNotif.uid === notifData.uid) {
                root._show(notifData);
                return;
            }
            const queue = root._queue.filter(n => n.uid !== notifData.uid).concat([notifData]);
            // A burst shouldn't play for minutes. Everything is in the
            // notification list anyway, so drop the oldest normal ones.
            while (queue.length > root._maxQueued) {
                const i = queue.findIndex(n => !n.isCritical);
                queue.splice(i === -1 ? 0 : i, 1);
            }
            root._queue = queue;
            // A critical one has no countdown until something waits.
            if (root.isCritical && !hideTimer.running)
                root._startCountdown();
        }
        // Dismissed elsewhere or closed by the app that sent it.
        function onNotificationsChanged() {
            const alive = n => NotificationService.notifications.some(x => x.uid === n.uid);
            root._queue = root._queue.filter(alive);
            if (root.shown && !alive(root.currentNotif))
                root._next();
        }
    }

    // Notifications waiting for their turn.
    property var _queue: []
    readonly property int _maxQueued: 5

    function _show(notifData) {
        root.currentNotif = notifData;
        root.shown = true;
        hideTimer.stop();
        progressAnim.stop();
        root.notifProgress = 1.0;
        // Critical ones stay until dismissed, unless others are waiting.
        if (!notifData.isCritical || root._queue.length > 0)
            root._startCountdown();
    }
    function _startCountdown() {
        hideTimer.restart();
        progressAnim.restart();
    }
    function _next() {
        if (root._queue.length === 0) {
            hideTimer.stop();
            progressAnim.stop();
            root.shown = false;
            return;
        }
        const next = root._queue[0];
        root._queue = root._queue.slice(1);
        root._show(next);
    }

    // Removing it from the service usually advances already (see
    // onNotificationsChanged), so only advance if it is still showing.
    function _dismissed(notif) {
        if (root.shown && root.currentNotif === notif)
            root._next();
    }

    Timer {
        id: hideTimer
        interval: 5000
        onTriggered: {
            // A critical one gives way, but comes back after the others.
            if (root.isCritical && root._queue.length > 0)
                root._queue = root._queue.concat([root.currentNotif]);
            root._next();
        }
    }

    NumberAnimation {
        id: progressAnim
        target: root
        property: "notifProgress"
        from: 1.0
        to: 0.0
        duration: 5000
        easing.type: Easing.Linear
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
            edge: Qt.RightEdge
            cornerSecondaryEdge: Qt.BottomEdge
            toggleOnHover: false
            openedRequest: root.shown

            contentComponent: Component {
                NotificationContent {
                    currentNotif: root.currentNotif
                    notifProgress: root.notifProgress
                    isCritical: root.isCritical
                    hasImage: root.hasImage
                    hasActions: root.hasActions

                    onDismissRequested: notif => root._dismissed(notif)
                    onActionInvoked: action => {
                        if (!root.shown)
                            return;
                        const notif = root.currentNotif;
                        action.invoke();
                        root._dismissed(notif);
                    }
                }
            }
        }
    }

    // ── Mode 2: fullscreen — simple floating popup, no drawer chrome ─────
    Component {
        id: popupModeComp
        Item {
            id: popupWrapper
            anchors.fill: parent
            readonly property alias panelItem: card

            Rectangle {
                id: card
                anchors {
                    bottom: parent.bottom
                    right: parent.right
                    bottomMargin: Theme.screenBorderSize + (20 * root.uiScale)
                    rightMargin: Theme.screenBorderSize + (20 * root.uiScale)
                }
                width: 450 * root.uiScale
                height: contentInner.implicitHeight
                radius: Theme.radius
                clip: true
                color: Theme.background
                border.color: Theme.borderColor
                border.width: Theme.widgetBorderWidth

                opacity: root.shown ? 1.0 : 0.0
                transform: Translate {
                    y: root.shown ? 0 : 30 * root.uiScale
                    Behavior on y {
                        Anim {
                            type: Anim.FastToggle
                        }
                    }
                }
                Behavior on opacity {
                    Anim {
                        type: Anim.DefaultEffects
                    }
                }

                NotificationContent {
                    id: contentInner
                    anchors.fill: parent
                    currentNotif: root.currentNotif
                    notifProgress: root.notifProgress
                    isCritical: root.isCritical
                    hasImage: root.hasImage
                    hasActions: root.hasActions

                    onDismissRequested: notif => root._dismissed(notif)
                    onActionInvoked: action => {
                        if (!root.shown)
                            return;
                        const notif = root.currentNotif;
                        action.invoke();
                        root._dismissed(notif);
                    }
                }
            }
        }
    }
}
