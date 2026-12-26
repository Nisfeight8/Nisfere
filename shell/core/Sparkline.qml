import QtQuick
import qs.core

// A small history chart, the way the style draws values (its meter, see
// Styles and ProgressLine): a smooth line over a fading area ("ring", the
// plain one), a thick tonal one ("wavy"), a thin line ("thin"), a line over
// an outlined area ("outlined"), a see-through line with a light edge
// ("frosted"), a lit line ("glow"), the style's two colors ("gradient"), an
// ink stroke over pencil and hatching ("sketch"), outlined bars with a hard
// shadow ("segments") or block characters ("text").
//
// Usage:
//   Sparkline {
//       width: 120; height: 32
//       values: SystemStatsService.cpuHistory   // 0 to 1, oldest first
//       lineColor: Theme.selected
//   }
//
// It scales to the values it shows, but never to less than a fifth of the
// whole range, so a little noise stays little.
Item {
    id: root

    property var values: []
    property color lineColor: Theme.selected
    property real uiScale: 1
    property string kind: Theme.style.meter ?? "ring"

    // At least this much of 0–1 from the bottom to the top.
    readonly property real minRange: 0.2

    // The window shown, as [low, high].
    readonly property var _range: {
        const v = root.values ?? [];
        if (v.length === 0)
            return [0, 1];
        let lo = Math.min(...v), hi = Math.max(...v);
        if (hi - lo < minRange) {
            const mid = (lo + hi) / 2;
            lo = Math.max(0, Math.min(1 - minRange, mid - minRange / 2));
            hi = lo + minRange;
        }
        return [lo, hi];
    }

    implicitWidth: 120 * uiScale
    implicitHeight: 32 * uiScale

    Canvas {
        id: canvas
        anchors.fill: parent
        visible: root.kind !== "text"
        antialiasing: true

        onPaint: root._paint(getContext("2d"))
    }

    // ── Text: block characters, one a value ─────────────────────────
    Text {
        id: blocks
        anchors.fill: parent
        visible: root.kind === "text"
        verticalAlignment: Text.AlignBottom
        horizontalAlignment: Text.AlignRight
        color: root.lineColor
        font.family: "monospace"
        // One line, as a terminal prints it: small enough for a few dozen
        // values across.
        font.pixelSize: Math.max(8, Math.min(root.height, 16 * root.uiScale))
        text: {
            const v = root.values ?? [];
            const cols = Math.max(1, Math.floor(root.width / Math.max(1, metrics.averageCharacterWidth)));
            const shown = v.slice(Math.max(0, v.length - cols));
            const bars = "▁▂▃▄▅▆▇█";
            const [lo, hi] = root._range;
            return shown.map(x => bars[Math.max(0, Math.min(7, Math.round((x - lo) / (hi - lo) * 7)))]).join("");
        }

        FontMetrics {
            id: metrics
            font: blocks.font
        }
    }

    function _repaint() {
        if (kind !== "text")
            canvas.requestPaint();
    }
    onValuesChanged: _repaint()
    onLineColorChanged: _repaint()
    onKindChanged: _repaint()
    onWidthChanged: _repaint()
    onHeightChanged: _repaint()
    Connections {
        target: Theme
        function onAccent2Changed() {
            root._repaint();
        }
        function onForegroundChanged() {
            root._repaint();
        }
    }

    function _rgba(c, a) {
        return Qt.rgba(c.r, c.g, c.b, a);
    }

    // The points to draw, each [x, y], kept inside the line's width.
    function _points(pad) {
        const v = values ?? [];
        const [lo, hi] = _range;
        const top = pad, bottom = height - pad;
        const step = v.length > 1 ? width / (v.length - 1) : 0;
        return v.map((x, i) => [i * step, bottom - (x - lo) / (hi - lo) * (bottom - top)]);
    }

    // The line through the points, straight or smooth (through the middles
    // between them, so it never overshoots a value).
    function _trace(ctx, pts, smooth) {
        ctx.moveTo(pts[0][0], pts[0][1]);
        if (!smooth) {
            for (let i = 1; i < pts.length; i++)
                ctx.lineTo(pts[i][0], pts[i][1]);
            return;
        }
        for (let i = 1; i < pts.length - 1; i++) {
            const mx = (pts[i][0] + pts[i + 1][0]) / 2, my = (pts[i][1] + pts[i + 1][1]) / 2;
            ctx.quadraticCurveTo(pts[i][0], pts[i][1], mx, my);
        }
        const last = pts[pts.length - 1];
        ctx.lineTo(last[0], last[1]);
    }

    // The area under the line, as a path left open for fill or stroke.
    function _area(ctx, pts, smooth) {
        ctx.beginPath();
        _trace(ctx, pts, smooth);
        ctx.lineTo(width, height);
        ctx.lineTo(0, height);
        ctx.closePath();
    }

    function _stroke(ctx, pts, smooth, style, w) {
        ctx.beginPath();
        _trace(ctx, pts, smooth);
        ctx.strokeStyle = style;
        ctx.lineWidth = w;
        ctx.lineJoin = "round";
        ctx.lineCap = "round";
        ctx.stroke();
    }

    function _fade(ctx, from, to) {
        const g = ctx.createLinearGradient(0, 0, 0, height);
        g.addColorStop(0, from);
        g.addColorStop(1, to);
        return g;
    }

    function _paint(ctx) {
        ctx.reset();
        const v = values ?? [];
        if (v.length < 2 || width <= 0 || height <= 0)
            return;

        const s = uiScale;
        const c = lineColor;

        switch (kind) {
        case "thin":
            {
                const pts = _points(1);
                _stroke(ctx, pts, false, c, Math.max(1.75, 1.75 * s));
                break;
            }
        case "wavy":
            {
                const pts = _points(2 * s);
                _area(ctx, pts, true);
                ctx.fillStyle = _fade(ctx, _rgba(c, 0.32), _rgba(c, 0.08));
                ctx.fill();
                _stroke(ctx, pts, true, c, 3 * s);
                break;
            }
        case "outlined":
            {
                const pts = _points(1.5 * s);
                _area(ctx, pts, false);
                ctx.strokeStyle = _rgba(Theme.foreground, 0.35);
                ctx.lineWidth = 1;
                ctx.stroke();
                _stroke(ctx, pts, false, c, 2 * s);
                break;
            }
        case "frosted":
            {
                const pts = _points(2 * s);
                _area(ctx, pts, true);
                ctx.fillStyle = "rgba(255, 255, 255, 0.07)"; // style-check: ok frosted glass is white light
                ctx.fill();
                _stroke(ctx, pts, true, _rgba(c, 0.6), 3.5 * s);
                // The light edge along its top.
                _stroke(ctx, pts.map(p => [p[0], p[1] - 1.25 * s]), true, "rgba(255, 255, 255, 0.5)", 1); // style-check: ok frosted glass is white light
                break;
            }
        case "glow":
            {
                const pts = _points(4 * s);
                ctx.save();
                ctx.shadowColor = _rgba(c, 0.8);
                ctx.shadowBlur = 8 * s;
                _stroke(ctx, pts, true, Qt.tint(c, Qt.rgba(1, 1, 1, 0.35)), 2 * s); // style-check: ok lit, as ProgressLine's glow
                ctx.restore();
                break;
            }
        case "gradient":
            {
                const pts = _points(1.5 * s);
                const across = (a) => {
                    const g = ctx.createLinearGradient(0, 0, width, 0);
                    g.addColorStop(0, _rgba(c, a));
                    g.addColorStop(1, _rgba(Theme.accent2, a));
                    return g;
                };
                _area(ctx, pts, true);
                ctx.fillStyle = across(0.3);
                ctx.fill();
                // Faded toward the bottom, so the fill has no hard edges.
                ctx.globalCompositeOperation = "destination-in";
                ctx.fillStyle = _fade(ctx, "black", "transparent");
                ctx.fillRect(0, 0, width, height);
                ctx.globalCompositeOperation = "source-over";
                _stroke(ctx, pts, true, across(1), 2.5 * s);
                break;
            }
        case "sketch":
            {
                const pts = _points(3 * s);
                // Hatching under the line, in the ink.
                ctx.save();
                _area(ctx, pts, false);
                ctx.clip();
                ctx.beginPath();
                const gap = 6 * s;
                for (let x = -height; x < width; x += gap) {
                    ctx.moveTo(x, height);
                    ctx.lineTo(x + height, 0);
                }
                ctx.strokeStyle = _rgba(c, 0.35);
                ctx.lineWidth = 1;
                ctx.stroke();
                ctx.restore();
                // A pencil line under the ink, a little off; the ink wobbles
                // the same way every time, so it doesn't shimmer.
                _stroke(ctx, pts.map(p => [p[0], p[1] + 1.5 * s]), false, _rgba(Theme.foreground, 0.4), 1);
                const wobble = pts.map((p, i) => [p[0], p[1] + Math.sin(i * 12.9898) * 0.8 * s]);
                _stroke(ctx, wobble, false, c, 2.5 * s);
                break;
            }
        case "segments":
            {
                const shadow = 2 * s, gap = 2 * s, line = Math.max(1, 1.5 * s);
                const barWidth = 6 * s;
                const count = Math.max(1, Math.min(v.length, Math.floor((width - shadow + gap) / (barWidth + gap))));
                const shown = v.slice(v.length - count);
                const w = (width - shadow - gap * (count - 1)) / count;
                const [lo, hi] = _range;
                const usable = height - shadow;
                for (let i = 0; i < count; i++) {
                    const h = Math.max(line * 2, (shown[i] - lo) / (hi - lo) * usable);
                    const x = i * (w + gap), y = usable - h;
                    ctx.fillStyle = Theme.shadowColor;
                    ctx.fillRect(x + shadow, y + shadow, w, h);
                    ctx.fillStyle = c;
                    ctx.fillRect(x, y, w, h);
                    ctx.strokeStyle = Theme.borderColor;
                    ctx.lineWidth = line;
                    ctx.strokeRect(x + line / 2, y + line / 2, w - line, h - line);
                }
                break;
            }
        default:
            {
                // "ring": a smooth line over an area that fades out.
                const pts = _points(1.5 * s);
                _area(ctx, pts, true);
                ctx.fillStyle = _fade(ctx, _rgba(c, 0.28), _rgba(c, 0));
                ctx.fill();
                _stroke(ctx, pts, true, c, 2 * s);
            }
        }
    }
}
