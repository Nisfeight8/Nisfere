import QtQuick
import QtQuick.Shapes

// style-check: draws the music visualizer's strokes

// Lightning: sharp zigzags through the values, a wide faint stroke for the
// glow and a thin bright one for the bolt. A second, weaker bolt crosses
// the first, and both shake a little, so it crackles even when the sound
// holds still.
Item {
    id: root

    required property var levels
    required property string direction

    property color color: "white"
    property color color2: color
    property real reach: 0.95

    readonly property string _bolt: _zigzag(levels, width, height, 0, 1)
    readonly property string _bolt2: _zigzag(levels, width, height, 1, 0.6)

    function _zigzag(levels, w, h, phase, strength) {
        const n = levels.length;
        if (n < 2 || w <= 0 || h <= 0)
            return "";
        const step = w / n;
        const base = direction === "up" ? h - 4 : direction === "down" ? 4 : h / 2;
        let d = "";
        for (let i = 0; i < n; i++) {
            const amp = Math.max(3, (levels[i] ?? 0) * h * reach * strength);
            // Every other point the other way: center swings both sides,
            // an edge only away from it, short and long.
            const odd = (i + phase) % 2 === 1;
            let y;
            if (direction === "center")
                y = base + (odd ? 1 : -1) * amp / 2;
            else
                y = base + (direction === "down" ? 1 : -1) * amp * (odd ? 1 : 0.35);
            const jitter = (Math.random() - 0.5) * 6;
            d += `${i === 0 ? "M" : " L"} ${((i + 0.5) * step).toFixed(1)} ${(y + jitter).toFixed(1)}`;
        }
        return d;
    }

    component Stroke: ShapePath {
        fillColor: "transparent"
        joinStyle: ShapePath.MiterJoin
        capStyle: ShapePath.RoundCap
    }

    Shape {
        anchors.fill: parent
        preferredRendererType: Shape.CurveRenderer

        // Glow, then the bolt: the second one under the first.
        Stroke {
            strokeColor: Qt.rgba(root.color2.r, root.color2.g, root.color2.b, 0.18)
            strokeWidth: 8
            PathSvg {
                path: root._bolt2
            }
        }
        Stroke {
            strokeColor: Qt.rgba(root.color2.r, root.color2.g, root.color2.b, 0.8)
            strokeWidth: 1.5
            PathSvg {
                path: root._bolt2
            }
        }
        Stroke {
            strokeColor: Qt.rgba(root.color.r, root.color.g, root.color.b, 0.15)
            strokeWidth: 16
            PathSvg {
                path: root._bolt
            }
        }
        Stroke {
            strokeColor: Qt.rgba(root.color.r, root.color.g, root.color.b, 0.45)
            strokeWidth: 6
            PathSvg {
                path: root._bolt
            }
        }
        Stroke {
            // The core, near white.
            strokeColor: Qt.tint(root.color, Qt.rgba(1, 1, 1, 0.7))
            strokeWidth: 2
            PathSvg {
                path: root._bolt
            }
        }
    }
}
