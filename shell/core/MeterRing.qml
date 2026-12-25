import QtQuick
import QtQuick.Shapes
import qs.core

// A value drawn round a circle, the way the style draws values (its
// meter, see Styles): a smooth arc ("ring"), a thin line ("thin"), a thick
// see-through band with light edges ("frosted"), a fill inside an outline
// ("outlined"), lit marks with a glow ("glow"), an arc in the style's two
// colors ("gradient"), an ink stroke over a pencil circle ("sketch"), an
// open arc whose part done is a wave ("wavy", as in Material 3), or chunky
// outlined pieces with a hard shadow ("segments"). Only draws;
// CircularGauge and MiniGauge put it to use. The "text" meter has no
// ring: they draw that themselves.
Item {
    id: root

    property real value: 0 // 0 to 1
    property color color: Theme.selected
    property color trackColor: Theme.backgroundAlt
    property real thickness: 8
    property string kind: Theme.style.meter ?? "ring"
    // Fewer, thinner-edged pieces and no shadow, for a small one.
    property bool small: false

    readonly property real _v: Math.max(0, Math.min(1, value))
    readonly property real _cx: width / 2
    readonly property real _cy: height / 2
    readonly property real _size: Math.min(width, height)

    // A band along the circle from one angle to another, with round ends.
    function _band(radius, width, from, to) {
        const sweep = Math.min(359.8, to - from);
        if (sweep <= 0.2 || width <= 0)
            return "";
        const end = from + sweep;
        const outer = radius + width / 2;
        const inner = Math.max(0.5, radius - width / 2);
        const cap = width / 2;
        const large = sweep > 180 ? 1 : 0;
        return `M ${_point(outer, from)} A ${outer} ${outer} 0 ${large} 1 ${_point(outer, end)}` + ` A ${cap} ${cap} 0 0 1 ${_point(inner, end)}` + ` A ${inner} ${inner} 0 ${large} 0 ${_point(inner, from)}` + ` A ${cap} ${cap} 0 0 1 ${_point(outer, from)} Z`;
    }

    // Short strokes across the circle, from one radius to another, at
    // these angles.
    function _marks(from, to, angles) {
        let d = "";
        for (const a of angles)
            d += `M ${_point(from, a)} L ${_point(to, a)} `;
        return d;
    }

    readonly property color _faint: Qt.rgba(Theme.foreground.r, Theme.foreground.g, Theme.foreground.b, 0.14)

    function _point(radius, degrees) {
        const a = degrees * Math.PI / 180;
        return `${(_cx + radius * Math.cos(a)).toFixed(2)} ${(_cy + radius * Math.sin(a)).toFixed(2)}`;
    }

    // ── Ring ──────────────────────────────────────────────────────
    Shape {
        id: ring
        anchors.fill: parent
        visible: root.kind === "ring" || root.kind === "thin" || !["wavy", "segments", "frosted", "outlined", "glow", "gradient", "sketch"].includes(root.kind)
        layer.enabled: visible
        layer.samples: 4

        // A thin line, in the "thin" meter.
        readonly property bool _thin: root.kind === "thin"
        readonly property real _width: _thin ? Math.max(2.5, root.thickness * 0.45) : root.thickness
        readonly property real _radius: (root._size - _width) / 2

        ShapePath {
            capStyle: ShapePath.RoundCap
            fillColor: "transparent"
            strokeColor: ring._thin ? root._faint : root.trackColor
            strokeWidth: ring._width
            PathAngleArc {
                centerX: root._cx
                centerY: root._cy
                radiusX: ring._radius
                radiusY: ring._radius
                startAngle: 0
                sweepAngle: 360
            }
        }
        ShapePath {
            capStyle: ShapePath.RoundCap
            fillColor: "transparent"
            strokeColor: root.color
            strokeWidth: ring._width
            PathAngleArc {
                centerX: root._cx
                centerY: root._cy
                radiusX: ring._radius
                radiusY: ring._radius
                startAngle: 135
                sweepAngle: root._v * 360
            }
        }
    }

    // ── Frosted: a thick see-through band with light edges ────────
    Loader {
        anchors.fill: parent
        active: root.kind === "frosted"
        sourceComponent: Component {
            Shape {
                id: frosted
                preferredRendererType: Shape.CurveRenderer

                readonly property real band: root.thickness * (root.small ? 1.2 : 1.6)
                readonly property real radius: (root._size - band) / 2 - 1
                readonly property color edge: Qt.rgba(1, 1, 1, 0.35)

                // The whole band: between two circles.
                ShapePath {
                    fillColor: Qt.rgba(1, 1, 1, 0.07)
                    fillRule: ShapePath.OddEvenFill
                    strokeColor: frosted.edge
                    strokeWidth: 1
                    PathAngleArc {
                        centerX: root._cx
                        centerY: root._cy
                        radiusX: frosted.radius + frosted.band / 2
                        radiusY: radiusX
                        sweepAngle: 360
                    }
                    PathAngleArc {
                        centerX: root._cx
                        centerY: root._cy
                        radiusX: frosted.radius - frosted.band / 2
                        radiusY: radiusX
                        sweepAngle: 360
                    }
                }
                ShapePath {
                    fillColor: Qt.rgba(root.color.r, root.color.g, root.color.b, 0.6)
                    strokeColor: Qt.rgba(1, 1, 1, 0.5)
                    strokeWidth: 1
                    PathSvg {
                        path: root._band(frosted.radius, frosted.band, -90, -90 + root._v * 360)
                    }
                }
            }
        }
    }

    // ── Outlined: an outlined band, filled inside with a margin ───
    Loader {
        anchors.fill: parent
        active: root.kind === "outlined"
        sourceComponent: Component {
            Shape {
                id: outlined
                preferredRendererType: Shape.CurveRenderer

                readonly property real line: root.small ? 1 : 1.5
                readonly property real band: root.thickness * (root.small ? 1.4 : 1.5)
                readonly property real inset: root.small ? 1.5 : 3
                readonly property real radius: (root._size - band - line) / 2

                ShapePath {
                    fillColor: "transparent"
                    strokeColor: Qt.rgba(Theme.foreground.r, Theme.foreground.g, Theme.foreground.b, 0.45)
                    strokeWidth: outlined.line
                    PathAngleArc {
                        centerX: root._cx
                        centerY: root._cy
                        radiusX: outlined.radius + outlined.band / 2
                        radiusY: radiusX
                        sweepAngle: 360
                    }
                    PathAngleArc {
                        centerX: root._cx
                        centerY: root._cy
                        radiusX: outlined.radius - outlined.band / 2
                        radiusY: radiusX
                        sweepAngle: 360
                    }
                }
                ShapePath {
                    fillColor: "transparent"
                    strokeColor: root.color
                    strokeWidth: Math.max(1, outlined.band - outlined.inset * 2 - outlined.line)
                    capStyle: ShapePath.RoundCap
                    PathAngleArc {
                        centerX: root._cx
                        centerY: root._cy
                        radiusX: outlined.radius
                        radiusY: radiusX
                        startAngle: -90
                        sweepAngle: root._v * 360
                    }
                }
            }
        }
    }

    // ── Glow: marks all round, lit as far as the value ────────────
    Loader {
        anchors.fill: parent
        active: root.kind === "glow"
        sourceComponent: Component {
            Shape {
                id: glow
                preferredRendererType: Shape.CurveRenderer

                readonly property int count: root.small ? 16 : 40
                readonly property real line: root.small ? 1.5 : 2.5
                readonly property real outer: root._size / 2 - (root.small ? 1 : 4)
                readonly property real inner: outer - root.thickness * (root.small ? 1.2 : 1.4)
                readonly property int lit: Math.round(root._v * count)
                readonly property var angles: [...Array(count).keys()].map(i => -90 + i * 360 / count)
                readonly property string litPath: root._marks(inner, outer, angles.slice(0, lit))

                ShapePath {
                    fillColor: "transparent"
                    strokeColor: root._faint
                    strokeWidth: glow.line
                    capStyle: ShapePath.RoundCap
                    PathSvg {
                        path: root._marks(glow.inner, glow.outer, glow.angles.slice(glow.lit))
                    }
                }
                // The light, then the marks.
                ShapePath {
                    fillColor: "transparent"
                    strokeColor: Qt.rgba(root.color.r, root.color.g, root.color.b, 0.22)
                    strokeWidth: glow.line * 3.5
                    capStyle: ShapePath.RoundCap
                    PathSvg {
                        path: glow.litPath
                    }
                }
                ShapePath {
                    fillColor: "transparent"
                    strokeColor: Qt.tint(root.color, Qt.rgba(1, 1, 1, 0.35))
                    strokeWidth: glow.line
                    capStyle: ShapePath.RoundCap
                    PathSvg {
                        path: glow.litPath
                    }
                }
            }
        }
    }

    // ── Gradient: in the two colors of the style, softly lit ──────
    Loader {
        anchors.fill: parent
        active: root.kind === "gradient"
        sourceComponent: Component {
            Shape {
                id: gradient
                preferredRendererType: Shape.CurveRenderer

                readonly property real band: root.thickness
                readonly property real radius: (root._size - band * 2) / 2
                readonly property real end: -90 + root._v * 360

                ShapePath {
                    fillColor: "transparent"
                    strokeColor: root.trackColor
                    strokeWidth: gradient.band
                    PathAngleArc {
                        centerX: root._cx
                        centerY: root._cy
                        radiusX: gradient.radius
                        radiusY: radiusX
                        sweepAngle: 360
                    }
                }
                // A soft light under it.
                ShapePath {
                    fillColor: Qt.rgba(Theme.accent2.r, Theme.accent2.g, Theme.accent2.b, 0.18)
                    strokeColor: "transparent"
                    PathSvg {
                        path: root._band(gradient.radius, gradient.band * 2, -90, gradient.end)
                    }
                }
                ShapePath {
                    strokeColor: "transparent"
                    fillGradient: ConicalGradient {
                        centerX: root._cx
                        centerY: root._cy
                        angle: 90
                        GradientStop {
                            position: 0
                            color: root.color
                        }
                        GradientStop {
                            position: 0.5
                            color: Theme.accent2
                        }
                        GradientStop {
                            position: 1
                            color: root.color
                        }
                    }
                    PathSvg {
                        path: root._band(gradient.radius, gradient.band, -90, gradient.end)
                    }
                }
            }
        }
    }

    // ── Sketch: an ink stroke over a pencil circle ────────────────
    Loader {
        anchors.fill: parent
        active: root.kind === "sketch"
        sourceComponent: Component {
            Shape {
                id: sketch
                preferredRendererType: Shape.CurveRenderer

                readonly property real ink: root.thickness * (root.small ? 0.8 : 0.9)
                readonly property real radius: (root._size - ink) / 2 - 1
                readonly property color pencil: Theme.foreground

                // A circle drawn by hand: never quite round, and never
                // quite where the last one was.
                function wobbly(radius, wobble, phase, dx, dy) {
                    let d = "";
                    for (let i = 0; i <= 72; i++) {
                        const a = i * 5;
                        const t = a * Math.PI / 180;
                        const r = radius + wobble * Math.sin(3 * t + phase) + wobble * 0.5 * Math.sin(5 * t + phase * 2);
                        d += (i === 0 ? "M " : " L ") + (root._cx + dx + r * Math.cos(t)).toFixed(2) + " " + (root._cy + dy + r * Math.sin(t)).toFixed(2);
                    }
                    return d;
                }

                ShapePath {
                    fillColor: "transparent"
                    strokeColor: Qt.rgba(sketch.pencil.r, sketch.pencil.g, sketch.pencil.b, 0.4)
                    strokeWidth: 1
                    PathSvg {
                        path: sketch.wobbly(sketch.radius, root.small ? 0.4 : 0.8, 0.6, 0, 0)
                    }
                }
                ShapePath {
                    fillColor: "transparent"
                    strokeColor: root.small ? "transparent" : Qt.rgba(sketch.pencil.r, sketch.pencil.g, sketch.pencil.b, 0.22)
                    strokeWidth: 1
                    PathSvg {
                        path: root.small ? "" : sketch.wobbly(sketch.radius + 1.5, 1, 2.1, 0.8, -0.6)
                    }
                }
                // The ink, with a thin second stroke beside it, as a brush
                // leaves.
                ShapePath {
                    fillColor: "transparent"
                    strokeColor: root.color
                    strokeWidth: sketch.ink
                    capStyle: ShapePath.RoundCap
                    PathAngleArc {
                        centerX: root._cx
                        centerY: root._cy
                        radiusX: sketch.radius
                        radiusY: radiusX
                        startAngle: -90
                        sweepAngle: root._v * 360
                    }
                }
                ShapePath {
                    fillColor: "transparent"
                    strokeColor: Qt.rgba(root.color.r, root.color.g, root.color.b, 0.55)
                    strokeWidth: Math.max(1, sketch.ink * 0.3)
                    capStyle: ShapePath.RoundCap
                    PathAngleArc {
                        centerX: root._cx
                        centerY: root._cy
                        radiusX: sketch.radius + sketch.ink * 0.55
                        radiusY: radiusX
                        startAngle: -86
                        sweepAngle: Math.max(0, root._v * 360 - 10)
                    }
                }
            }
        }
    }

    // ── Wavy: an open arc; the part done is a wave, then a gap, then ─
    // ── the rest of the track, with a dot at its end ──────────────
    Loader {
        anchors.fill: parent
        active: root.kind === "wavy"
        sourceComponent: Component {
            Shape {
                id: wavy
                preferredRendererType: Shape.CurveRenderer

                readonly property real line: Math.max(1.5, root.thickness * 0.5)
                // The wave stays inside the circle.
                readonly property real amplitude: root.thickness * 0.3
                readonly property real radius: (root._size - line) / 2 - amplitude
                // Open at the bottom, as Material's gauges are.
                readonly property real start: 135
                readonly property real total: 270
                // As many waves as fit a little over two thicknesses
                // each: short and tight, as in Material 3.
                readonly property int waves: Math.max(4, Math.round(total / 360 * 2 * Math.PI * radius / Math.max(6, root.thickness * 2.4)))
                readonly property real gap: (line + 3) / radius * 180 / Math.PI
                readonly property real sweep: root._v * total

                readonly property string wavePath: {
                    if (sweep <= 0.5)
                        return "";
                    // Flat near empty and full, as Material does.
                    const flat = Math.min(1, root._v / 0.1, (1 - root._v) / 0.1);
                    const steps = Math.max(8, Math.ceil(sweep / 2));
                    const k = waves * 2 * Math.PI / (total * Math.PI / 180);
                    let d = "";
                    for (let i = 0; i <= steps; i++) {
                        const deg = start + sweep * i / steps;
                        const along = (deg - start) * Math.PI / 180;
                        const r = radius + amplitude * flat * Math.sin(along * k);
                        d += (i === 0 ? "M " : " L ") + root._point(r, deg);
                    }
                    return d;
                }
                readonly property real trackFrom: start + sweep + (sweep > 0.5 ? gap : 0)
                readonly property real end: start + total
                readonly property string trackPath: {
                    if (end - trackFrom < 1)
                        return "";
                    const large = end - trackFrom > 180 ? 1 : 0;
                    return `M ${root._point(radius, trackFrom)} A ${radius} ${radius} 0 ${large} 1 ${root._point(radius, end)}`;
                }

                ShapePath {
                    capStyle: ShapePath.RoundCap
                    fillColor: "transparent"
                    strokeColor: root.trackColor
                    strokeWidth: wavy.line
                    PathSvg {
                        path: wavy.trackPath
                    }
                }
                ShapePath {
                    capStyle: ShapePath.RoundCap
                    joinStyle: ShapePath.RoundJoin
                    fillColor: "transparent"
                    strokeColor: root.color
                    strokeWidth: wavy.line
                    PathSvg {
                        path: wavy.wavePath
                    }
                }
                // The dot at the end of the track.
                ShapePath {
                    fillColor: root._v < 0.98 ? root.color : "transparent"
                    strokeColor: "transparent"
                    PathAngleArc {
                        centerX: root._cx + wavy.radius * Math.cos(wavy.end * Math.PI / 180)
                        centerY: root._cy + wavy.radius * Math.sin(wavy.end * Math.PI / 180)
                        radiusX: Math.max(1, wavy.line * 0.35)
                        radiusY: radiusX
                        sweepAngle: 360
                    }
                }
            }
        }
    }

    // ── Segments: outlined pieces, filled as far as the value ─────
    Loader {
        anchors.fill: parent
        active: root.kind === "segments"
        sourceComponent: Component {
            Item {
                id: pieces

                readonly property int count: root.small ? 8 : 10
                readonly property real gap: root.small ? 16 : 9
                readonly property real edge: root.small ? 1 : 2
                readonly property real shadow: root.small ? 0 : Math.min(3, Theme.style.hardShadow ?? 0)
                readonly property real outer: (root._size - shadow) / 2 - edge
                readonly property real inner: Math.max(2, outer - root.thickness * 0.9)
                // Any value shows at least one piece.
                readonly property int filled: root._v <= 0.01 ? 0 : Math.max(1, Math.round(root._v * count))

                function sectors(from, to) {
                    let d = "";
                    const step = 360 / count;
                    for (let i = from; i < to; i++) {
                        const a0 = -90 + i * step + gap / 2;
                        const a1 = -90 + (i + 1) * step - gap / 2;
                        d += `M ${root._point(outer, a0)} A ${outer} ${outer} 0 0 1 ${root._point(outer, a1)}`;
                        d += ` L ${root._point(inner, a1)} A ${inner} ${inner} 0 0 0 ${root._point(inner, a0)} Z `;
                    }
                    return d;
                }
                readonly property string all: sectors(0, count)

                Shape {
                    visible: pieces.shadow > 0
                    x: pieces.shadow
                    y: pieces.shadow
                    width: parent.width
                    height: parent.height
                    preferredRendererType: Shape.CurveRenderer
                    ShapePath {
                        fillColor: Theme.shadowColor
                        strokeColor: "transparent"
                        PathSvg {
                            path: pieces.all
                        }
                    }
                }
                Shape {
                    anchors.fill: parent
                    preferredRendererType: Shape.CurveRenderer
                    ShapePath {
                        fillColor: root.trackColor
                        strokeColor: Theme.borderColor
                        strokeWidth: pieces.edge
                        joinStyle: ShapePath.MiterJoin
                        PathSvg {
                            path: pieces.sectors(pieces.filled, pieces.count)
                        }
                    }
                    ShapePath {
                        fillColor: root.color
                        strokeColor: Theme.borderColor
                        strokeWidth: pieces.edge
                        joinStyle: ShapePath.MiterJoin
                        PathSvg {
                            path: pieces.sectors(0, pieces.filled)
                        }
                    }
                }
            }
        }
    }
}
