import QtQuick

// style-check: draws the music visualizer's tiles

// Bars made of small tiles: blocks, like a level meter, or dots, like
// print. Each bar shows as much of a still column of tiles as it reaches,
// in whole tiles, so the tiles never slide.
Item {
    id: root

    required property var levels
    required property string direction

    // "blocks" or "dots".
    property string shape: "blocks"
    property color color: "white"
    property real fillOpacity: 1
    property real minBarWidth: 6
    property real maxBarWidth: 18
    property real spacing: 4
    property real gap: 3

    readonly property int _count: levels.length
    readonly property int _barWidth: {
        if (_count === 0)
            return minBarWidth;
        const room = (width - spacing * (_count - 1)) / _count;
        return Math.round(Math.max(minBarWidth, Math.min(maxBarWidth, room)));
    }
    // At least `spacing`, more when the bars are at their widest, so
    // that they always reach from one edge to the other.
    readonly property real _spacing: _count > 1 ? Math.max(spacing, (width - _count * _barWidth) / (_count - 1)) : 0

    // One tile and the gap after it.
    readonly property int _tile: shape === "dots" ? _barWidth + gap : Math.max(4, Math.round(_barWidth * 0.5)) + gap
    // Whole tiles only, so they line up with the edge they grow from.
    readonly property int _rows: Math.max(1, Math.floor(height / _tile))
    readonly property real _columnHeight: _rows * _tile

    readonly property string _tileSource: {
        const w = _barWidth;
        const t = _tile;
        const fill = "%23" + color.toString().slice(-6);
        const body = shape === "dots" ? `<circle cx='${w / 2}' cy='${(t - gap) / 2}' r='${w / 2 - 0.5}' fill='${fill}'/>` : `<rect width='${w}' height='${t - gap}' rx='1' fill='${fill}'/>`;
        return `data:image/svg+xml;utf8,<svg xmlns='http://www.w3.org/2000/svg' width='${w}' height='${t}'>${body}</svg>`;
    }

    Row {
        anchors.centerIn: parent
        height: root._columnHeight
        spacing: root._spacing
        opacity: root.fillOpacity

        Repeater {
            model: root._count

            Item {
                id: bar

                required property int index
                readonly property int tiles: Math.max(1, Math.round((root.levels[index] ?? 0) * root._rows))
                readonly property real shownHeight: tiles * root._tile
                readonly property real tileTop: root.direction === "up" ? parent.height - shownHeight : root.direction === "down" ? 0 : Math.round((root._rows - tiles) / 2) * root._tile

                width: root._barWidth
                height: parent.height

                Item {
                    y: bar.tileTop
                    width: parent.width
                    height: bar.shownHeight
                    clip: true

                    Image {
                        // Still: only the window over it moves.
                        y: -bar.tileTop
                        width: parent.width
                        height: root._columnHeight
                        source: root._tileSource
                        fillMode: Image.Tile
                        smooth: false
                    }
                }
            }
        }
    }
}
