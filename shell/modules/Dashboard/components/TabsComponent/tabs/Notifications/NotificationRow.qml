import QtQuick
import qs.core

// One row of the notification list: a card that can be swiped away, by
// dragging it or with two fingers on a touchpad. When it stands for a
// collapsed group, the edges of the cards below it show underneath, and
// closing it closes the whole group.
Item {
    id: root

    required property var notif
    property int groupCount: 1
    property bool leadsGroup: false // newest of several from the same app
    property bool expanded: false
    property bool hidesCritical: false
    property real cardHeight: 85
    property real iconSize: 40
    property real uiScale: 1.0

    // The list's, so that one touchpad swipe only ever moves one card,
    // even when the next one slides under the pointer.
    required property WheelGesture wheelGesture

    signal toggleRequested
    signal closeRequested

    readonly property bool _stacked: leadsGroup && !expanded
    readonly property real _peek: 6 * uiScale
    readonly property bool _leaving: leave.running

    height: cardHeight + (_stacked ? _peek * Math.min(2, groupCount - 1) : 0)

    Behavior on height {
        Anim {
            type: Anim.Resize
        }
    }

    function _settle() {
        if (Math.abs(content.x) > width * 0.3) {
            leave.to = content.x > 0 ? width : -width;
            leave.start();
        } else {
            back.start();
        }
    }

    Item {
        id: content
        width: root.width
        height: root.height
        opacity: 1 - Math.min(1, Math.abs(x) / root.width) * 0.8

        // ── Cards underneath ─────────────────────────────────────
        // Only the part below the front card is drawn: that one is
        // translucent, so they would show through it.
        Repeater {
            model: 2

            Item {
                id: layer
                required property int index
                readonly property real inset: (index + 1) * Math.max(8 * root.uiScale, Theme.radius * 0.8)

                x: inset
                y: root.cardHeight + index * root._peek
                width: root.width - inset * 2
                height: root._peek
                clip: true
                opacity: root._stacked && index < root.groupCount - 1 ? 0.8 - index * 0.35 : 0

                Behavior on opacity {
                    Anim {
                        type: Anim.FastEffects
                    }
                }

                Rectangle {
                    anchors.left: parent.left
                    anchors.right: parent.right
                    anchors.bottom: parent.bottom
                    height: Math.max(parent.height, radius * 2)
                    radius: Theme.radius
                    color: Theme.backgroundAlt
                    border.width: 1
                    border.color: Theme.borderColor
                }
            }
        }

        NotificationCard {
            id: card
            width: parent.width
            cardHeight: root.cardHeight
            iconSize: root.iconSize
            uiScale: root.uiScale
            notif: root.notif
            groupCount: root.leadsGroup ? root.groupCount : 1
            expanded: root.expanded
            hidesCritical: root.hidesCritical
            onToggleRequested: root.toggleRequested()
            onCloseRequested: root.closeRequested()
        }
    }

    // ── Swipe ────────────────────────────────────────────────────
    DragHandler {
        id: drag
        target: content
        enabled: !root._leaving
        yAxis.enabled: false
        cursorShape: active ? Qt.ClosedHandCursor : Qt.ArrowCursor
        onActiveChanged: {
            if (active)
                back.stop();
            else
                root._settle();
        }
    }

    WheelHandler {
        // Not blocking, and mostly vertical movement is left alone: that
        // one scrolls the list.
        target: null
        blocking: false
        orientation: Qt.Horizontal
        acceptedDevices: PointerDevice.TouchPad | PointerDevice.Mouse
        onWheel: event => {
            const dx = event.pixelDelta.x || event.angleDelta.x / 4;
            const dy = event.pixelDelta.y || event.angleDelta.y / 4;
            if (Math.abs(dx) <= Math.abs(dy) || !root.wheelGesture.claim(root) || root._leaving)
                return;
            back.stop();
            content.x += dx;
        }
    }
    Connections {
        target: root.wheelGesture
        function onFinished(owner) {
            if (owner === root && !root._leaving)
                root._settle();
        }
    }

    Anim {
        id: back
        target: content
        property: "x"
        to: 0
        type: Anim.StandardSmall
    }
    SequentialAnimation {
        id: leave
        property alias to: leaveX.to

        Anim {
            id: leaveX
            target: content
            property: "x"
            type: Anim.FastEffects
        }
        ScriptAction {
            script: root.closeRequested()
        }
    }
}
