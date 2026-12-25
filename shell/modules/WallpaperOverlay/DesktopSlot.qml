import QtQuick
import qs.core
import qs.services

// One desktop widget, where the user put it (see DesktopWidgets.position).
// While the desktop is being arranged it can be dragged: it snaps to the
// edges and the middle of the room it has, or else to a small grid.
Item {
    id: root

    required property string key
    property alias sourceComponent: loader.sourceComponent
    property alias active: loader.active
    readonly property alias item: loader.item
    property bool editing: false
    // The room it may use, inside the bar and the frame.
    property rect area
    // Open see-through panels: under one, it steps aside, as Hyprland
    // can't blur it there (see ScreenBorder).
    property var covers: []
    readonly property bool covered: !editing && covers.some(r => r.x < x + width && x < r.x + r.width && r.y < y + height && y < r.y + r.height)

    // Where it was dropped, until the setting comes back from the daemon.
    property point _dropped: Qt.point(-1, -1)
    readonly property point _saved: DesktopWidgets.position(key)
    readonly property point _place: _dropped.x >= 0 ? _dropped : _saved
    readonly property real _roomX: Math.max(0, area.width - width)
    readonly property real _roomY: Math.max(0, area.height - height)

    // While dragging: the top left corner, in the parent.
    property bool _dragging: false
    property real _dragX: 0
    property real _dragY: 0

    readonly property real _snap: 16
    readonly property real _grid: 8

    width: loader.width
    height: loader.height
    x: _dragging ? _dragX : area.x + _place.x * _roomX
    y: _dragging ? _dragY : area.y + _place.y * _roomY
    z: _dragging ? 1 : 0
    opacity: covered ? 0 : 1
    visible: opacity > 0
    Behavior on opacity {
        Anim {
            type: Anim.FastEffects
        }
    }

    on_SavedChanged: {
        if (Math.abs(_saved.x - _dropped.x) < 1e-4 && Math.abs(_saved.y - _dropped.y) < 1e-4)
            _dropped = Qt.point(-1, -1);
    }

    Connections {
        target: DesktopWidgets
        function onPositionsReset() {
            root._dropped = Qt.point(-1, -1);
        }
    }

    // The clock picks its color from what is behind it.
    onXChanged: loader.item?._measureLater?.()
    onYChanged: loader.item?._measureLater?.()

    Loader {
        id: loader
    }

    // ── Arranging ─────────────────────────────────────────────────
    Rectangle {
        anchors.fill: parent
        anchors.margins: -6
        visible: root.editing && loader.item !== null
        radius: Theme.radius + 6
        color: Qt.rgba(Theme.selected.r, Theme.selected.g, Theme.selected.b, area_.containsMouse || root._dragging ? 0.18 : 0.08)
        border.width: Theme.strongBorderWidth
        border.color: Theme.selected
        opacity: root._dragging ? 1 : 0.8
    }

    // Over the widget while arranging, so that a drag never presses one of
    // its buttons.
    MouseArea {
        id: area_
        anchors.fill: parent
        anchors.margins: -6
        enabled: root.editing && loader.item !== null
        visible: enabled
        hoverEnabled: true
        cursorShape: root._dragging ? Qt.ClosedHandCursor : Qt.OpenHandCursor

        property point _start
        property point _grab

        onPressed: mouse => {
            _start = Qt.point(root.x, root.y);
            _grab = mapToItem(root.parent, mouse.x, mouse.y);
            root._dragX = root.x;
            root._dragY = root.y;
            root._dragging = true;
        }
        onPositionChanged: mouse => {
            if (!root._dragging)
                return;
            const now = mapToItem(root.parent, mouse.x, mouse.y);
            root._dragX = Math.max(root.area.x, Math.min(root.area.x + root._roomX, _start.x + now.x - _grab.x));
            root._dragY = Math.max(root.area.y, Math.min(root.area.y + root._roomY, _start.y + now.y - _grab.y));
        }
        onReleased: root._drop()
        onCanceled: root._drop()
    }

    function _snapped(offset, room) {
        if (offset < _snap)
            return 0;
        if (room - offset < _snap)
            return room;
        if (Math.abs(offset - room / 2) < _snap)
            return room / 2;
        return Math.round(offset / _grid) * _grid;
    }

    function _drop() {
        if (!_dragging)
            return;
        const px = _roomX > 0 ? _snapped(_dragX - area.x, _roomX) / _roomX : 0.5;
        const py = _roomY > 0 ? _snapped(_dragY - area.y, _roomY) / _roomY : 0.5;
        _dropped = Qt.point(px, py);
        _dragging = false;
        DesktopWidgets.setPosition(key, px, py);
    }
}
