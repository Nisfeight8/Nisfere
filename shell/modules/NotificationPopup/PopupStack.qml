pragma ComponentBehavior: Bound
import QtQuick
import Quickshell
import qs.core
import qs.services

// The cards of the popup, newest at the bottom. Everything is placed from
// the bottom up, so cards stay put while the panel grows above them.
Item {
    id: root

    required property var entries
    required property int openCount
    required property int hiddenCount // notifications without a place
    required property bool interactive

    readonly property real uiScale: Theme.scaleFor(QsWindow.window?.screen)
    readonly property alias hovered: hover.hovered

    readonly property real _margin: 7 * uiScale
    readonly property real _spacing: 8 * uiScale
    readonly property real _moreHeight: hiddenCount > 0 ? 24 * uiScale : 0

    // The first cards come in with the panel, which waits for them (see
    // DrawerContentHost). Only what changes after that is animated.
    readonly property bool contentReady: _animate
    property bool _animate: false
    Component.onCompleted: Qt.callLater(() => root._animate = true)

    // itemAt() alone doesn't tell bindings when cards come and go.
    property int _revision: 0

    // Height of the open cards after the given position.
    function _heightAfter(index) {
        _revision;
        let sum = 0;
        for (let i = 0; i < repeater.count; i++) {
            const card = repeater.itemAt(i);
            if (card && card.index > index && card.entry.open)
                sum += card.implicitHeight + _spacing;
        }
        return sum;
    }

    implicitWidth: 350 * uiScale
    implicitHeight: Math.max(0, _heightAfter(-1) - _spacing) + _moreHeight + _margin * 2

    HoverHandler {
        id: hover
    }

    WheelGesture {
        id: swipeGesture
    }

    Text {
        anchors.horizontalCenter: parent.horizontalCenter
        anchors.bottom: parent.bottom
        anchors.bottomMargin: root.implicitHeight - root._margin - implicitHeight
        text: "+" + root.hiddenCount + " more"
        color: Theme.foreground
        font.family: Theme.fontName
        font.pixelSize: Theme.fontCaption * root.uiScale
        opacity: root.hiddenCount > 0 ? 0.6 : 0

        Behavior on opacity {
            Anim {
                type: Anim.DefaultEffects
            }
        }
        Behavior on anchors.bottomMargin {
            enabled: root._animate
            Anim {
                type: Anim.DefaultSpatial
            }
        }
    }

    Repeater {
        id: repeater
        model: ScriptModel {
            values: root.entries
        }
        onItemAdded: root._revision++
        onItemRemoved: root._revision++

        delegate: SwipeDismiss {
            id: card
            required property int index
            required property var modelData
            readonly property PopupEntry entry: modelData

            // 1 = in place, 0 = gone.
            property bool _placed: false
            property real reveal: _placed && entry.open ? 1 : 0
            Component.onCompleted: _placed = true

            anchors {
                left: root.left
                right: root.right
                leftMargin: root._margin
                rightMargin: root._margin
                bottom: root.bottom
                bottomMargin: root._margin + root._heightAfter(index)
            }
            implicitHeight: content.implicitHeight
            height: implicitHeight
            opacity: reveal
            visible: reveal > 0
            enabled: entry.open && root.interactive
            transform: Translate {
                x: (1 - card.reveal) * 40 * root.uiScale
            }

            wheelGesture: swipeGesture
            onDismissed: NotificationService.dismissMany(entry.items)

            Behavior on reveal {
                enabled: root._animate
                Anim {
                    type: Anim.DefaultEffects
                }
            }
            Behavior on height {
                enabled: root._animate
                Anim {
                    type: Anim.DefaultSpatial
                }
            }
            Behavior on anchors.bottomMargin {
                enabled: root._animate
                Anim {
                    type: Anim.DefaultSpatial
                }
            }

            PopupCard {
                id: content
                width: parent.width
                height: parent.height
                uiScale: root.uiScale
                entry: card.entry
                compact: root.openCount > 1
                newest: root._heightAfter(card.index) === 0
            }
        }
    }
}
