import QtQuick
import QtQuick.Shapes
import qs.core

// One of the playful shapes of Material 3 Expressive: a cookie with
// scalloped edges ("cookie4", "cookie7", "cookie9", "cookie12"), a clover,
// a sun or a flower. Drawn from one formula round the middle, so it costs
// no more than a circle; it can turn slowly. Fills its square, centered.
// Usage: MaterialShape { width: 60; height: 60; shape: "cookie9"; color: Theme.selected }
Shape {
    id: root

    property string shape: "cookie9"
    property color color: Theme.selected
    property color strokeColor: "transparent"
    property real strokeWidth: 0
    // Turns once a minute, while shown.
    property bool spinning: false

    preferredRendererType: Shape.CurveRenderer

    // [how many lobes, how deep they go as a part of the radius]
    readonly property var _shapes: ({
            cookie4: [4, 0.16],
            cookie7: [7, 0.1],
            cookie9: [9, 0.08],
            cookie12: [12, 0.06],
            clover: [4, 0.34],
            sunny: [8, 0.05],
            flower: [6, 0.22]
        })
    readonly property var _spec: _shapes[shape] ?? _shapes.cookie9

    readonly property string _path: {
        const size = Math.min(width, height);
        if (size <= 0)
            return "";
        const lobes = _spec[0];
        const depth = _spec[1];
        const outer = (size - strokeWidth) / 2;
        const cx = width / 2;
        const cy = height / 2;
        const steps = Math.max(96, lobes * 16);
        let d = "";
        for (let i = 0; i <= steps; i++) {
            const t = i / steps * 2 * Math.PI;
            // Full at each lobe, in by `depth` between them.
            const r = outer * (1 - depth * (1 - Math.cos(lobes * t)) / 2);
            d += (i === 0 ? "M " : " L ") + (cx + r * Math.sin(t)).toFixed(2) + " " + (cy - r * Math.cos(t)).toFixed(2);
        }
        return d + " Z";
    }

    RotationAnimation on rotation {
        running: root.spinning && root.visible
        from: 0
        to: 360
        duration: 60000
        loops: Animation.Infinite
    }

    ShapePath {
        fillColor: root.color
        strokeColor: root.strokeColor
        strokeWidth: root.strokeWidth
        PathSvg {
            path: root._path
        }
    }
}
