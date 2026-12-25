import QtQuick
import qs.core

// A value as block characters, for the "text" meter (see Styles):
// [██████░░░░]. As many cells as given, or as fit the width when cells is
// 0. The part done is in the color, the rest faint.
Row {
    id: root

    property real value: 0 // 0 to 1
    property color color: Theme.selected
    property color restColor: Qt.rgba(Theme.foreground.r, Theme.foreground.g, Theme.foreground.b, 0.3)
    property int cells: 10
    property real pixelSize: Theme.fontBody
    property bool brackets: true

    readonly property string fontFamily: "NotoSansM Nerd Font Mono"
    // At least one cell, even before the width is known (0 or too narrow
    // for the brackets): repeat() throws on a negative count.
    readonly property int _cells: {
        if (cells > 0)
            return cells;
        const fit = Math.floor(width / Math.max(1, metrics.advanceWidth("█"))) - (brackets ? 2 : 0);
        return isFinite(fit) ? Math.max(1, fit) : 1;
    }
    readonly property int _done: Math.round(Math.max(0, Math.min(1, isFinite(value) ? value : 0)) * _cells)

    FontMetrics {
        id: metrics
        font.family: root.fontFamily
        font.pixelSize: root.pixelSize
    }

    component Cell: Text {
        font.family: root.fontFamily
        font.pixelSize: root.pixelSize
    }

    Cell {
        visible: root.brackets
        text: "["
        color: root.restColor
    }
    Cell {
        text: "█".repeat(root._done)
        color: root.color
    }
    Cell {
        // Not below 0 while the width changes: _cells may be new and
        // _done not yet.
        text: "░".repeat(Math.max(0, root._cells - root._done))
        color: root.restColor
    }
    Cell {
        visible: root.brackets
        text: "]"
        color: root.restColor
    }
}
