import QtQuick
import QtQuick.Shapes

// A smooth filled wave through the values: from the bottom up, from the
// top down, or both ways from the middle. One shape, so it costs about the
// same however many values there are.
Item {
    id: root

    required property var levels
    required property string direction

    property color fillColor: "white"
    // When set, the fill goes from fillColor to this one, across.
    property color fillColor2: fillColor
    property real fillOpacity: 0.8
    property color strokeColor: "transparent"
    property real strokeWidth: 0
    // How much of the height the loudest value reaches.
    property real reach: 1

    readonly property string _path: _wave(levels, width, height)

    function _wave(levels, w, h) {
        const n = levels.length;
        if (n < 2 || w <= 0 || h <= 0)
            return "";
        const step = w / n;
        const amp = i => Math.max(2, (levels[i] ?? 0) * h * root.reach);
        // The edge it grows from, and which way.
        const base = direction === "up" ? h : direction === "down" ? 0 : h / 2;
        const sign = direction === "down" ? 1 : -1;
        const half = direction === "center" ? 0.5 : 1;

        // Through the middle of each step, with curves between: a point,
        // then halfway to the next one, using the point as the control.
        const side = (dir, order) => {
            let d = "";
            const pts = order.map(i => [(i + 0.5) * step, base + dir * amp(i) * half]);
            d += ` L ${pts[0][0].toFixed(1)} ${pts[0][1].toFixed(1)}`;
            for (let k = 1; k < pts.length - 1; k++) {
                const mx = (pts[k][0] + pts[k + 1][0]) / 2;
                const my = (pts[k][1] + pts[k + 1][1]) / 2;
                d += ` Q ${pts[k][0].toFixed(1)} ${pts[k][1].toFixed(1)} ${mx.toFixed(1)} ${my.toFixed(1)}`;
            }
            const last = pts[pts.length - 1];
            d += ` L ${last[0].toFixed(1)} ${last[1].toFixed(1)}`;
            return d;
        };
        const forward = [...Array(n).keys()];
        let d = `M 0 ${base}` + side(sign, forward) + ` L ${w} ${base}`;
        if (direction === "center")
            // Back along the other side.
            d += side(-sign, forward.slice().reverse()) + ` L 0 ${base}`;
        return d + " Z";
    }

    Shape {
        anchors.fill: parent
        preferredRendererType: Shape.CurveRenderer

        ShapePath {
            strokeColor: root.strokeColor
            strokeWidth: root.strokeWidth
            fillGradient: LinearGradient {
                x1: 0
                y1: 0
                x2: root.width
                y2: 0
                GradientStop {
                    position: 0
                    color: Qt.rgba(root.fillColor.r, root.fillColor.g, root.fillColor.b, root.fillOpacity)
                }
                GradientStop {
                    position: 0.5
                    color: Qt.rgba(root.fillColor2.r, root.fillColor2.g, root.fillColor2.b, root.fillOpacity)
                }
                GradientStop {
                    position: 1
                    color: Qt.rgba(root.fillColor.r, root.fillColor.g, root.fillColor.b, root.fillOpacity)
                }
            }

            PathSvg {
                path: root._path
            }
        }
    }
}
