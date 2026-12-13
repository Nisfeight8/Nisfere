import QtQuick
import QtQuick.Shapes
import Quickshell
import qs.core
import qs.services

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
    property real topBarHeight: Theme.scaledBarHeight(QsWindow.window?.screen)

    // Panels that may sit on top of the lines and corners, which then make
    // room for them (see EdgeLine). Not needed while they are opaque.
    property var panels: []
    readonly property var _covers: StyleSettings.widgetOpacity < 1 ? panels.filter(p => p) : []

    readonly property alias topHovered: topBorderHover.hovered
    readonly property alias bottomHovered: bottomBorderHover.hovered
    readonly property alias leftHovered: leftBorderHover.hovered
    readonly property alias rightHovered: rightBorderHover.hovered

    // Exposed so ScreenBorder.qml's mask can reference these items
    // directly (Region { item: borderBezels.topBorderItem }, etc.)
    readonly property alias topBorderItem: topBorderLine
    readonly property alias bottomBorderItem: bottomBorderLine
    readonly property alias leftBorderItem: leftBorderLine
    readonly property alias rightBorderItem: rightBorderLine

    anchors.fill: parent

    // --- Top Border ---
    Rectangle {
        id: topBorderLine

        anchors.left: parent.left
        anchors.leftMargin: root.bezelSize + Theme.radius
        anchors.right: parent.right
        anchors.rightMargin: root.bezelSize + Theme.radius
        anchors.top: parent.top
        anchors.topMargin: root.topBarHeight
        color: "transparent" // only here for the hover, EdgeLine draws it
        height: Theme.widgetBorderWidth

        EdgeLine {
            visible: root.framed
            anchors.fill: parent
            color: root.borderLineColor
            covers: root._covers
            origin: Qt.point(parent.x, parent.y)
        }

        HoverHandler {
            id: topBorderHover
        }
    }

    // --- Bottom Bezel ---
    Rectangle {
        id: bottomBorderLine

        anchors.bottom: parent.bottom
        anchors.left: parent.left
        anchors.right: parent.right
        color: root.framed ? Theme.background : "transparent"
        height: root.bezelSize

        HoverHandler {
            id: bottomBorderHover
        }

        EdgeLine {
            visible: root.framed
            covers: root._covers
            origin: Qt.point(parent.x + x, parent.y + y)
            anchors.bottom: parent.top
            anchors.left: parent.left
            anchors.right: parent.right
            anchors.leftMargin: Theme.radius
            anchors.rightMargin: Theme.radius
            color: root.borderLineColor
            height: Theme.widgetBorderWidth
        }
    }

    // --- Left Bezel ---
    Rectangle {
        id: leftBorderLine

        anchors.bottom: parent.bottom
        anchors.bottomMargin: root.bezelSize
        anchors.left: parent.left
        anchors.top: parent.top
        anchors.topMargin: root.topBarHeight
        color: root.framed ? Theme.background : "transparent"
        width: root.bezelSize

        HoverHandler {
            id: leftBorderHover
        }

        EdgeLine {
            visible: root.framed
            vertical: true
            covers: root._covers
            origin: Qt.point(parent.x + x, parent.y + y)
            anchors.bottom: parent.bottom
            anchors.left: parent.right
            anchors.top: parent.top
            anchors.bottomMargin: Theme.radius
            anchors.topMargin: Theme.radius
            color: root.borderLineColor
            width: Theme.widgetBorderWidth
        }
    }

    // --- Right Bezel ---
    Rectangle {
        id: rightBorderLine

        anchors.bottom: parent.bottom
        anchors.bottomMargin: root.bezelSize
        anchors.right: parent.right
        anchors.top: parent.top
        anchors.topMargin: root.topBarHeight
        color: root.framed ? Theme.background : "transparent"
        width: root.bezelSize

        HoverHandler {
            id: rightBorderHover
        }

        EdgeLine {
            visible: root.framed
            vertical: true
            covers: root._covers
            origin: Qt.point(parent.x + x, parent.y + y)
            anchors.bottom: parent.bottom
            anchors.bottomMargin: Theme.radius
            anchors.topMargin: Theme.radius
            anchors.right: parent.left
            anchors.top: parent.top
            color: root.borderLineColor
            width: Theme.widgetBorderWidth
        }
    }

    ScreenCorner {
        anchors.left: parent.left
        anchors.leftMargin: root.bezelSize
        anchors.top: parent.top
        anchors.topMargin: root.topBarHeight
    }
    ScreenCorner {
        anchors.right: parent.right
        anchors.rightMargin: root.bezelSize
        anchors.top: parent.top
        anchors.topMargin: root.topBarHeight
        rotation: 90
    }
    ScreenCorner {
        anchors.bottom: parent.bottom
        anchors.bottomMargin: root.bezelSize
        anchors.right: parent.right
        anchors.rightMargin: root.bezelSize
        rotation: 180
    }
    ScreenCorner {
        anchors.bottom: parent.bottom
        anchors.bottomMargin: root.bezelSize
        anchors.left: parent.left
        anchors.leftMargin: root.bezelSize
        rotation: 270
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
