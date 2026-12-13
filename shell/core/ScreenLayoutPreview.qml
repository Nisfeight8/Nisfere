import QtQuick
import qs.core
import qs.services

// One of the screen layouts to pick (see ScreenLayouts), drawn as a small
// screen with the bar and the panels where they would open.
PreviewCard {
    id: root

    required property string name
    readonly property var _layout: ScreenLayouts.presets[name]

    label: _layout.label
    hint: _layout.hint
    selected: ScreenLayouts.currentName === name
    onTapped: ScreenLayouts.set(name)

    Rectangle {
        id: screen
        anchors.fill: parent
        radius: Math.min(Theme.radiusSmall, 6) * root.uiScale
        color: Theme.tint(Theme.popupColor, Theme.foreground, 0.04)
        border.width: 1
        border.color: Theme.tint(Theme.popupColor, Theme.foreground, 0.2)

        readonly property real _bar: 9 * root.uiScale
        readonly property real _gap: 3 * root.uiScale

        Part {
            edge: root._layout.bar
            isBar: true
            along: 1
            thickness: screen._bar
        }
        Part {
            edge: root._layout.dashboard
            along: 0.36
            thickness: screen.height * 0.4
        }
        Part {
            edge: root._layout.systemDrawer
            along: 1
            thickness: screen.width * 0.13
        }
        Part {
            edge: root._layout.controlCenter.edge
            corner: root._layout.controlCenter.corner
            along: 0.48
            thickness: screen.width * 0.17
        }
        Part {
            edge: root._layout.dock
            along: 0.26
            thickness: screen.height * 0.13
        }
        Part {
            edge: root._layout.popups.edge
            corner: root._layout.popups.corner
            along: 0.17
            thickness: screen.width * 0.17
        }
    }

    // Like the real thing: it starts where the bar ends, or a small gap
    // away from the side.
    component Part: Rectangle {
        required property int edge
        property int corner: 0
        property bool isBar: false
        // How long it is, as a part of the side, and how far it comes out.
        property real along
        property real thickness

        readonly property bool _vertical: edge === Qt.LeftEdge || edge === Qt.RightEdge
        function _inset(side) {
            return isBar ? 0 : side === root._layout.bar ? screen._bar + screen._gap : screen._gap;
        }
        readonly property real _left: _inset(Qt.LeftEdge)
        readonly property real _top: _inset(Qt.TopEdge)
        readonly property real _freeWidth: screen.width - _left - _inset(Qt.RightEdge)
        readonly property real _freeHeight: screen.height - _top - _inset(Qt.BottomEdge)

        width: _vertical ? thickness : _freeWidth * along
        height: _vertical ? _freeHeight * along : thickness
        x: {
            const side = _vertical ? edge : corner;
            const free = _freeWidth - width;
            return _left + (side === Qt.LeftEdge ? 0 : side === Qt.RightEdge ? free : free / 2);
        }
        y: {
            const side = _vertical ? corner : edge;
            const free = _freeHeight - height;
            return _top + (side === Qt.TopEdge ? 0 : side === Qt.BottomEdge ? free : free / 2);
        }
        radius: isBar ? screen.radius : 2 * root.uiScale
        color: isBar && root.selected ? Theme.selected : Theme.tint(Theme.popupColor, Theme.foreground, isBar ? 0.5 : 0.16)
    }
}
