import QtQuick
import qs.core

// The drawer's visible background shape. Switches between a straight
// panel edge or a rounded corner shape, and animates the border color
// in/out with the open state. Purely visual — no geometry math here.
Item {
    id: root

    property int edge: Qt.LeftEdge
    property bool cornerMode: false
    property bool sidePanelMode: false
    property int cornerSecondaryEdge: Qt.TopEdge
    property bool opened: false
    property color bgColor: Theme.background

    readonly property color _borderColor: opened ? Theme.borderColor : "transparent"

    Loader {
        anchors.fill: parent
        sourceComponent: {
            if (Theme.floatingBar) return floatingComp;
            if (root.cornerMode) return cornerShapeComp;
            if (root.sidePanelMode) return sidePanelShapeComp;
            return panelShapeComp;
        }
    }

    Component {
        id: floatingComp
        FloatingPanel {
            readonly property bool _horizontal: root.edge === Qt.LeftEdge || root.edge === Qt.RightEdge
            // The sides where the other shapes have their curves.
            readonly property int _curve: 16
            readonly property int _end: root.cornerMode || root.sidePanelMode ? 16 : 13
            readonly property int _across: root.sidePanelMode ? 0 : _curve

            anchors.fill: parent
            bgColor: root.bgColor
            borderColor: root._borderColor
            insetLeft: root.edge === Qt.LeftEdge ? 0 : root.edge === Qt.RightEdge ? _end : _across
            insetRight: root.edge === Qt.RightEdge ? 0 : root.edge === Qt.LeftEdge ? _end : _across
            insetTop: root.edge === Qt.TopEdge || (root.cornerMode && root.cornerSecondaryEdge === Qt.TopEdge) ? 0 : _horizontal ? _across : _end
            insetBottom: root.edge === Qt.BottomEdge || (root.cornerMode && root.cornerSecondaryEdge === Qt.BottomEdge) ? 0 : _horizontal ? _across : _end
        }
    }
    Component {
        id: panelShapeComp
        PanelShape {
            anchors.fill: parent
            bgColor: root.bgColor
            borderColor: root._borderColor
            edge: root.edge
            Behavior on borderColor {
                AnimColor {
                    type: Anim.DefaultEffects
                }
            }
        }
    }
    Component {
        id: sidePanelShapeComp
        SidePanelShape {
            anchors.fill: parent
            bgColor: root.bgColor
            borderColor: root._borderColor
            edge: root.edge
            Behavior on borderColor {
                AnimColor {
                    type: Anim.DefaultEffects
                }
            }
        }
    }
    Component {
        id: cornerShapeComp
        CornerShape {
            anchors.fill: parent
            bgColor: root.bgColor
            borderColor: root._borderColor
            edge: root.edge
            cornerAtTop: root.cornerSecondaryEdge === Qt.TopEdge
            Behavior on borderColor {
                AnimColor {
                    type: Anim.DefaultEffects
                }
            }
        }
    }
}
