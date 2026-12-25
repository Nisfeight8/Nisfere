import QtQuick
import QtQuick.Shapes

// style-check: draws the music visualizer's hatched bars

// Bars drawn as on paper: an ink outline that is not quite straight and
// runs a little past the corners, with pencil hatching inside. Each bar
// shows a piece of a still hatching, which stays put while the bar moves
// and costs nothing per frame; only the outline is drawn again. Bars are
// never narrower than minBarWidth, so there is room for the hatching:
// neighbouring values are put together where there are too many.
Item {
    id: root

    // 0..1 each, see WallpaperVisualizer.
    required property var levels
    // "up" from the bottom, "down" from the top, or "center".
    required property string direction

    property color inkColor: "black"
    property color hatchColor: "black"
    property real inkWidth: 1.6
    property real hatchWidth: 1.2
    // How far apart the hatching's lines are.
    property real hatchGap: 5
    property real minBarWidth: 12
    property real maxBarWidth: 22
    property real spacing: 6

    // The values, as many as fit: neighbours averaged, from the middle
    // out, so the bass stays in the middle.
    readonly property var _levels: {
        const n = levels.length;
        const fit = Math.max(1, Math.floor((width + spacing) / (minBarWidth + spacing)));
        const k = Math.ceil(n / fit);
        if (k <= 1)
            return levels;
        const half = Math.floor(n / 2);
        const right = [];
        for (let i = half; i < n; i += k) {
            let sum = 0;
            let count = 0;
            for (let j = i; j < Math.min(i + k, n); j++, count++)
                sum += levels[j];
            right.push(sum / count);
        }
        const left = [];
        for (let i = half - 1; i >= 0; i -= k) {
            let sum = 0;
            let count = 0;
            for (let j = i; j > Math.max(i - k, -1); j--, count++)
                sum += levels[j];
            left.push(sum / count);
        }
        return left.reverse().concat(right);
    }

    readonly property int _count: _levels.length
    readonly property real _barWidth: {
        if (_count === 0)
            return minBarWidth;
        const room = (width - spacing * (_count - 1)) / _count;
        return Math.max(minBarWidth, Math.min(maxBarWidth, room));
    }
    // As in VisBars: wider gaps when the bars are at their widest, so they
    // reach from one edge to the other.
    readonly property real _spacing: _count > 1 ? Math.max(spacing, (width - _count * _barWidth) / (_count - 1)) : 0
    readonly property real _start: (width - (_count * _barWidth + (_count - 1) * _spacing)) / 2

    function _barX(i) {
        return _start + i * (_barWidth + _spacing);
    }
    function _barHeight(i) {
        return Math.max(4, (_levels[i] ?? 0) * height);
    }
    function _barY(h) {
        return direction === "up" ? height - h : direction === "down" ? 0 : (height - h) / 2;
    }

    // The same small shake for a bar's corner every frame, so the outline
    // looks drawn by hand but does not tremble.
    function _shake(i, k) {
        const s = Math.sin(i * 12.9898 + k * 78.233) * 43758.5453;
        return (s - Math.floor(s) - 0.5) * 1.6;
    }

    // Each side its own stroke, a little past the corners.
    function _outline() {
        const over = 2;
        let d = "";
        for (let i = 0; i < _count; i++) {
            const h = _barHeight(i);
            const x0 = _barX(i) + _shake(i, 0);
            const x1 = _barX(i) + _barWidth + _shake(i, 1);
            const y0 = _barY(h) + _shake(i, 2);
            const y1 = _barY(h) + h + _shake(i, 3);
            const t = _shake(i, 4) * 0.6;
            d += `M ${(x0 - over).toFixed(1)} ${(y0 + t).toFixed(1)} L ${(x1 + over).toFixed(1)} ${(y0 - t).toFixed(1)} `;
            d += `M ${(x0 - over).toFixed(1)} ${(y1 - t).toFixed(1)} L ${(x1 + over).toFixed(1)} ${(y1 + t).toFixed(1)} `;
            d += `M ${(x0 + t).toFixed(1)} ${(y0 - over).toFixed(1)} L ${(x0 - t).toFixed(1)} ${(y1 + over).toFixed(1)} `;
            d += `M ${(x1 - t).toFixed(1)} ${(y0 - over).toFixed(1)} L ${(x1 + t).toFixed(1)} ${(y1 + over).toFixed(1)} `;
        }
        return d;
    }

    // Lines at 45 degrees, as wide as a bar and as high as the whole area,
    // drawn again only when that size changes.
    readonly property string _hatch: {
        const w = _barWidth;
        const h = height;
        let d = "";
        for (let k = hatchGap / 2; k < w + h; k += hatchGap) {
            const xa = Math.max(0, k - h);
            const xb = Math.min(w, k);
            d += `M ${xa.toFixed(1)} ${(k - xa).toFixed(1)} L ${xb.toFixed(1)} ${(k - xb).toFixed(1)} `;
        }
        return d;
    }

    // Each bar shows the hatching where it is, a little inside its outline.
    Repeater {
        model: root._count

        Item {
            id: bar

            required property int index
            readonly property real _h: root._barHeight(index)

            x: root._barX(index) + 1.5
            y: root._barY(_h) + 1.5
            width: Math.max(0, root._barWidth - 3)
            height: Math.max(0, _h - 3)
            clip: true

            Shape {
                // Still on the screen: the bar only shows more or less of it.
                x: -1.5
                y: -bar.y
                width: root._barWidth
                height: root.height

                ShapePath {
                    strokeColor: root.hatchColor
                    strokeWidth: root.hatchWidth
                    fillColor: "transparent"
                    capStyle: ShapePath.FlatCap

                    PathSvg {
                        path: root._hatch
                    }
                }
            }
        }
    }

    Shape {
        anchors.fill: parent

        ShapePath {
            strokeColor: root.inkColor
            strokeWidth: root.inkWidth
            fillColor: "transparent"
            capStyle: ShapePath.RoundCap

            PathSvg {
                path: root._outline()
            }
        }
    }
}
