import QtQuick
import qs.core

// style-check: draws a line along the screen's edge

// The thin line along one edge of the desktop area. It leaves a gap
// wherever one of `covers` sits on it: see-through panels don't hide
// what is behind them.
//
// The covers have to share this item's coordinates, through a parent that
// fills the window.
Item {
    id: root

    property var covers: []
    property color color: Theme.borderColor
    property bool vertical: false
    // Where this item is in the window.
    required property point origin
    // Whether the desktop is below or to the right of it, for the light.
    property bool desktopAfter: true

    readonly property real _length: vertical ? height : width

    // What is left of the line, as [start, end] pairs.
    readonly property var _parts: {
        const from = vertical ? origin.y : origin.x;
        const across = (vertical ? origin.x : origin.y) + 0.5;
        const gaps = [];
        for (const c of covers) {
            if (!c || !c.visible)
                continue;
            const side = vertical ? c.x : c.y;
            if (across < side || across > side + (vertical ? c.width : c.height))
                continue;
            const start = (vertical ? c.y : c.x) - from;
            gaps.push([start, start + (vertical ? c.height : c.width)]);
        }
        gaps.sort((a, b) => a[0] - b[0]);

        const parts = [];
        let pos = 0;
        for (const [start, end] of gaps) {
            if (start > pos)
                parts.push([pos, Math.min(start, _length)]);
            pos = Math.max(pos, end);
        }
        parts.push([pos, _length]);
        return parts;
    }

    Repeater {
        // A fixed number, so nothing is recreated while a panel moves.
        model: root.covers.length + 1

        Rectangle {
            required property int index
            readonly property var _part: root._parts[index] ?? [0, 0]
            readonly property real _size: Math.max(0, _part[1] - _part[0])

            color: root.color
            visible: _size > 0
            x: root.vertical ? 0 : _part[0]
            y: root.vertical ? _part[0] : 0
            width: root.vertical ? root.width : _size
            height: root.vertical ? _size : root.height

            Rectangle {
                visible: Theme.glow > 0
                x: !root.vertical ? 0 : root.desktopAfter ? parent.width : -width
                y: root.vertical ? 0 : root.desktopAfter ? parent.height : -height
                width: root.vertical ? Theme.glow : parent.width
                height: root.vertical ? parent.height : Theme.glow
                gradient: Gradient {
                    orientation: root.vertical ? Gradient.Horizontal : Gradient.Vertical
                    GradientStop {
                        position: root.desktopAfter ? 0 : 1
                        color: Theme.glowColor
                    }
                    GradientStop {
                        position: root.desktopAfter ? 1 : 0
                        color: Qt.alpha(Theme.glowColor, 0)
                    }
                }
            }
        }
    }
}
