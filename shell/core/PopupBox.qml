import QtQuick
import qs.core

// A box that opens under the button that asked (flipped above it when
// there is no room) and closes on a click outside or Esc. What it shows
// goes inside, as its children.
Item {
    id: root

    property real uiScale: 1.0
    property bool isOpen: false
    property real boxWidth: 240 * uiScale
    // Its right edge under the button's right edge, else its left edge
    // under the button's left edge.
    property bool alignRight: false
    default property alias content: inner.data
    readonly property real innerWidth: box.width - box._pad * 2
    signal closed

    property real _ax: 0
    property real _ay: 0
    property real _aw: 0
    property real _ah: 0

    function open(anchor) {
        const p = anchor.mapToItem(root, 0, 0);
        _ax = p.x;
        _ay = p.y;
        _aw = anchor.width;
        _ah = anchor.height;
        isOpen = true;
    }
    // From a point in the window: the bottom right corner of the button
    // that asked, and how tall it is (to flip above it).
    function openAt(sceneX, sceneY, anchorHeight) {
        const p = root.mapFromItem(null, sceneX, sceneY);
        _ax = p.x;
        _aw = 0;
        _ay = p.y - anchorHeight;
        _ah = anchorHeight;
        isOpen = true;
    }
    function close() {
        if (!isOpen)
            return;
        isOpen = false;
        closed();
    }

    anchors.fill: parent
    visible: isOpen
    z: 90

    // Takes the pointer around the box; a click there closes it.
    MouseArea {
        anchors.fill: parent
        acceptedButtons: Qt.AllButtons
        onClicked: root.close()
        onWheel: wheel => root.close()
    }

    Rectangle {
        id: box
        // The entries' corners follow the box's: the gap around them is
        // what the box's radius has over theirs (Material's round boxes
        // need more room than square ones).
        readonly property real _pad: Math.max(4 * root.uiScale, Theme.radius - Theme.radiusMedium)
        readonly property real _gap: 4 * root.uiScale
        width: root.boxWidth
        height: inner.childrenRect.height + _pad * 2
        x: Math.max(0, Math.min(root.width - width, root.alignRight ? root._ax + root._aw - width : root._ax))
        y: root._ay + root._ah + _gap + height <= root.height ? root._ay + root._ah + _gap : Math.max(0, root._ay - height - _gap)
        radius: Theme.radius
        color: Theme.popupColor
        border.color: Theme.borderColor
        border.width: Theme.widgetBorderWidth

        MouseArea {
            anchors.fill: parent
            acceptedButtons: Qt.AllButtons
            onWheel: wheel => wheel.accepted = false
        }

        Item {
            id: inner
            x: box._pad
            y: box._pad
            width: parent.width - box._pad * 2
            height: childrenRect.height
        }
    }
}
