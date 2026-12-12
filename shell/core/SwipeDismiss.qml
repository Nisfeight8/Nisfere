import QtQuick
import qs.core

// Holds content that can be swiped away sideways, by dragging it or with
// two fingers on a touchpad. Past a third of its width it slides out and
// emits `dismissed`, otherwise it returns to its place.
Item {
    id: root

    default property alias contentData: content.data

    // Shared by all items of a list, so that one touchpad swipe only ever
    // moves one of them, even when the next one slides under the pointer.
    required property WheelGesture wheelGesture

    readonly property bool _leaving: leave.running

    signal dismissed

    function _settle() {
        if (Math.abs(content.x) > width * 0.3) {
            leaveX.to = content.x > 0 ? width : -width;
            leave.start();
        } else {
            back.start();
        }
    }

    Item {
        id: content
        width: root.width
        height: root.height
        opacity: 1 - Math.min(1, Math.abs(x) / Math.max(1, root.width)) * 0.8
    }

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

        Anim {
            id: leaveX
            target: content
            property: "x"
            type: Anim.FastEffects
        }
        ScriptAction {
            script: root.dismissed()
        }
    }
}
