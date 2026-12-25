import QtQuick
import QtQuick.Shapes
import Quickshell
import qs.core
import qs.services

// style-check: draws the screen's border, its bezels and corners

// Visual border decoration (the 4 bezel lines + rounded corners) and
// their hover detection. Deliberately knows NOTHING about drawers —
// just exposes each edge's hover state as a readonly alias, so
// ScreenBorder.qml decides what opening each edge should trigger,
// keeping this component reusable/decoupled.
Item {
    id: root

    // With a floating bar there is no frame, only thin strips along the
    // edges for the hover.
    readonly property bool framed: !Theme.floatingBar
    property real bezelSize: framed ? Theme.screenBorderSize : 3
    property color borderLineColor: Theme.borderColor
    property int cornerRadius: Theme.radius
    property real barSize: Theme.scaledBarHeight(QsWindow.window?.screen)

    // Panels that may sit on top of the lines and corners, which then make
    // room for them (see EdgeLine). Not needed while they are opaque.
    property var panels: []
    readonly property var _covers: StyleSettings.widgetOpacity < 1 ? panels.filter(p => p) : []

    function isHovered(edge) {
        switch (edge) {
        case Qt.TopEdge:
            return topBorder.hovered;
        case Qt.BottomEdge:
            return bottomBorder.hovered;
        case Qt.LeftEdge:
            return leftBorder.hovered;
        default:
            return rightBorder.hovered;
        }
    }
    signal hoverChanged(int edge)

    // Exposed so ScreenBorder.qml's mask can reference these items
    // directly (Region { item: borderBezels.topBorderItem }, etc.)
    readonly property alias topBorderItem: topBorder
    readonly property alias bottomBorderItem: bottomBorder
    readonly property alias leftBorderItem: leftBorder
    readonly property alias rightBorderItem: rightBorder

    // Where the desktop starts on each side.
    function _inset(edge) {
        return edge === Theme.barEdge ? barSize : bezelSize;
    }
    readonly property real _insetTop: _inset(Qt.TopEdge)
    readonly property real _insetBottom: _inset(Qt.BottomEdge)
    readonly property real _insetLeft: _inset(Qt.LeftEdge)
    readonly property real _insetRight: _inset(Qt.RightEdge)

    anchors.fill: parent

    HorizontalBorder {
        id: topBorder
        edge: Qt.TopEdge
    }
    HorizontalBorder {
        id: bottomBorder
        edge: Qt.BottomEdge
    }
    VerticalBorder {
        id: leftBorder
        edge: Qt.LeftEdge
    }
    VerticalBorder {
        id: rightBorder
        edge: Qt.RightEdge
    }

    ScreenCorner {
        x: root._insetLeft
        y: root._insetTop
    }
    ScreenCorner {
        x: root.width - root._insetRight - width
        y: root._insetTop
        rotation: 90
    }
    ScreenCorner {
        x: root.width - root._insetRight - width
        y: root.height - root._insetBottom - height
        rotation: 180
    }
    ScreenCorner {
        x: root._insetLeft
        y: root.height - root._insetBottom - height
        rotation: 270
    }

    // The frame on one side, with the line where the desktop starts. Next to
    // the bar there is only the line: the rest is the bar's own. The sides
    // on the left and the right end where the other two begin, and those
    // two stop at a bar that is on the left or the right.
    component HorizontalBorder: Rectangle {
        id: horizontal
        required property int edge
        readonly property bool _isBar: edge === Theme.barEdge
        readonly property bool _atTop: edge === Qt.TopEdge
        readonly property alias hovered: horizontalHover.hovered
        onHoveredChanged: root.hoverChanged(edge)

        // Between the corners.
        readonly property real _lineLeft: root._insetLeft + Theme.radius
        readonly property real _lineRight: root.width - root._insetRight - Theme.radius

        readonly property real _right: _isBar ? _lineRight : root.width - (Theme.barEdge === Qt.RightEdge ? root.barSize : 0)
        x: _isBar ? _lineLeft : Theme.barEdge === Qt.LeftEdge ? root.barSize : 0
        width: _right - x
        height: _isBar ? Theme.widgetBorderWidth : root.bezelSize
        y: {
            const inset = _isBar ? root.barSize : 0;
            return _atTop ? inset : root.height - inset - height;
        }
        color: root.framed && !_isBar ? Theme.background : "transparent"

        HoverHandler {
            id: horizontalHover
        }
        EdgeLine {
            visible: root.framed
            x: horizontal._lineLeft - horizontal.x
            y: horizontal._isBar ? 0 : horizontal._atTop ? horizontal.height : -height
            width: horizontal._lineRight - horizontal._lineLeft
            height: Theme.widgetBorderWidth
            color: root.borderLineColor
            covers: root._covers
            origin: Qt.point(horizontal.x + x, horizontal.y + y)
            desktopAfter: horizontal._atTop
        }
    }

    component VerticalBorder: Rectangle {
        id: vertical
        required property int edge
        readonly property bool _isBar: edge === Theme.barEdge
        readonly property bool _atLeft: edge === Qt.LeftEdge
        readonly property alias hovered: verticalHover.hovered
        onHoveredChanged: root.hoverChanged(edge)

        x: {
            const inset = _isBar ? root.barSize : 0;
            return _atLeft ? inset : root.width - inset - width;
        }
        y: root._insetTop + (_isBar ? Theme.radius : 0)
        width: _isBar ? Theme.widgetBorderWidth : root.bezelSize
        height: root.height - y - root._insetBottom - (_isBar ? Theme.radius : 0)
        color: root.framed && !_isBar ? Theme.background : "transparent"

        HoverHandler {
            id: verticalHover
        }
        EdgeLine {
            visible: root.framed
            vertical: true
            x: vertical._isBar ? 0 : vertical._atLeft ? vertical.width : -width
            y: vertical._isBar ? 0 : Theme.radius
            width: Theme.widgetBorderWidth
            height: vertical.height - y * 2
            color: root.borderLineColor
            covers: root._covers
            origin: Qt.point(vertical.x + x, vertical.y + y)
            desktopAfter: vertical._atLeft
        }
    }

    component ScreenCorner: Shape {
        property real bw: Theme.widgetBorderWidth
        property real offset: bw / 2.0
        property int r: root.cornerRadius

        antialiasing: true
        height: r
        preferredRendererType: Shape.CurveRenderer
        width: r

        // A panel in this corner brings its own.
        readonly property point _middle: Qt.point(x + width / 2, y + height / 2)
        visible: root.framed && !root._covers.some(p => p.visible && _middle.x > p.x && _middle.x < p.x + p.width && _middle.y > p.y && _middle.y < p.y + p.height)

        ShapePath {
            fillColor: Theme.background
            startX: 0
            startY: 0
            strokeColor: "transparent"

            PathLine {
                x: r
                y: 0
            }
            PathArc {
                direction: PathArc.Counterclockwise
                radiusX: r
                radiusY: r
                x: 0
                y: r
            }
            PathLine {
                x: 0
                y: 0
            }
        }
        // The same light as along the lines, around the curve.
        ShapePath {
            strokeColor: "transparent"
            startX: r
            startY: 0
            fillGradient: RadialGradient {
                centerX: r
                centerY: r
                focalX: r
                focalY: r
                centerRadius: r
                GradientStop {
                    position: 0
                    color: "transparent"
                }
                GradientStop {
                    position: Math.max(0, 1 - Theme.glow / Math.max(1, r))
                    color: Qt.alpha(Theme.glowColor, 0)
                }
                GradientStop {
                    position: 1
                    color: Theme.glow > 0 ? Theme.glowColor : "transparent"
                }
            }

            PathArc {
                direction: PathArc.Counterclockwise
                radiusX: r
                radiusY: r
                x: 0
                y: r
            }
            PathLine {
                x: r
                y: r
            }
        }
        ShapePath {
            fillColor: "transparent"
            startX: r
            startY: offset
            strokeColor: root.borderLineColor
            strokeWidth: bw

            PathArc {
                direction: PathArc.Counterclockwise
                radiusX: r - offset
                radiusY: r - offset
                x: offset
                y: r
            }
        }
    }
}
