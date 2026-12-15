import QtQuick
import QtQuick.Shapes

Item {
    id: root

    property color bgColor: Theme.background
    property color borderColor: Theme.borderColor
    property int edge: Qt.RightEdge
    property int invRadius: 16
    property int normalRadius: Theme.radius

    property int bottomOffset: 0

    // NEW — the path below is hardcoded with the free/rounded corner
    // at the BOTTOM (correct for top-anchored corner drawers like
    // SystemDrawer/ControlCenter, cornerSecondaryEdge=TopEdge). For
    // bottom-anchored corners (cornerSecondaryEdge=BottomEdge, e.g.
    // OSD/NotificationPopup), the free corner needs to be at the TOP
    // instead — a vertical flip, same principle as the existing
    // horizontal xScale flip for Left/Right.
    property bool cornerAtTop: true

    Shape {
        id: theShape
        anchors.fill: parent
        layer.enabled: true

        transformOrigin: Item.Center
        transform: Scale {
            origin.x: root.width / 2
            origin.y: root.height / 2
            xScale: root.edge === Qt.LeftEdge ? -1 : 1
            yScale: root.cornerAtTop ? 1 : -1
        }

        // Around the panel itself, without the curves that join it to the edge.
        Glow {
            anchors.fill: undefined
            x: root.invRadius
            y: -Theme.haloReach
            width: parent.width - x + Theme.haloReach
            height: parent.height - root.invRadius - root.bottomOffset - y
            radius: root.normalRadius
            surface: true
        }

        // ── FILL ──────────────────────────────────────────────────────
        ShapePath {
            fillColor: root.bgColor
            startX: 0
            startY: 0
            strokeColor: "transparent"

            PathArc {
                radiusX: root.invRadius
                radiusY: root.invRadius
                x: root.invRadius
                y: root.invRadius
            }
            PathLine {
                x: root.invRadius
                y: theShape.height - root.invRadius - root.normalRadius - root.bottomOffset
            }
            PathArc {
                direction: PathArc.Counterclockwise
                radiusX: root.normalRadius
                radiusY: root.normalRadius
                x: root.invRadius + root.normalRadius
                y: theShape.height - root.invRadius - root.bottomOffset
            }
            PathLine {
                x: theShape.width - root.invRadius
                y: theShape.height - root.invRadius - root.bottomOffset
            }
            PathArc {
                direction: PathArc.Clockwise
                radiusX: root.invRadius
                radiusY: root.invRadius
                x: theShape.width
                y: theShape.height - root.bottomOffset
            }
            PathLine {
                x: theShape.width
                y: 0
            }
            PathLine {
                x: 0
                y: 0
            }
        }

        // ── BORDER ────────────────────────────────────────────────────
        ShapePath {
            capStyle: ShapePath.RoundCap
            joinStyle: ShapePath.RoundJoin
            fillColor: "transparent"
            startX: 0
            startY: 0
            strokeColor: root.borderColor
            strokeWidth: Theme.widgetBorderWidth

            PathArc {
                radiusX: root.invRadius
                radiusY: root.invRadius
                x: root.invRadius
                y: root.invRadius
            }
            PathLine {
                x: root.invRadius
                y: theShape.height - root.invRadius - root.normalRadius - root.bottomOffset
            }
            PathArc {
                direction: PathArc.Counterclockwise
                radiusX: root.normalRadius
                radiusY: root.normalRadius
                x: root.invRadius + root.normalRadius
                y: theShape.height - root.invRadius - root.bottomOffset
            }
            PathLine {
                x: theShape.width - root.invRadius
                y: theShape.height - root.invRadius - root.bottomOffset
            }
            PathArc {
                direction: PathArc.Clockwise
                radiusX: root.invRadius
                radiusY: root.invRadius
                x: theShape.width
                y: theShape.height - root.bottomOffset
            }
        }
    }
}
