import QtQuick
import qs.core

// One row of the notification list: a card that can be swiped away. When
// it stands for a collapsed group, the edges of the cards below it show
// underneath, and closing it closes the whole group.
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

    required property WheelGesture wheelGesture

    signal toggleRequested
    signal closeRequested

    readonly property bool _stacked: leadsGroup && !expanded
    readonly property real _peek: 6 * uiScale

    height: cardHeight + (_stacked ? _peek * Math.min(2, groupCount - 1) : 0)

    Behavior on height {
        Anim {
            type: Anim.Resize
        }
    }

    SwipeDismiss {
        anchors.fill: parent
        wheelGesture: root.wheelGesture
        onDismissed: root.closeRequested()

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
                    border.width: Theme.widgetBorderWidth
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
}
