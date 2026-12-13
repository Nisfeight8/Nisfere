import QtQuick
import Quickshell.Widgets
import qs.core

// Was manually reimplementing margin + size-hugging via childrenRect —
// the exact pattern flagged in Quickshell's sizing docs as a latent
// binding-loop risk (implicit size derived from the child's ACTUAL
// geometry instead of its implicit size). Swapped for WrapperItem,
// the built-in component for exactly this job (single child, margin,
// size-hugging), which correctly flows implicit size UP instead.
Item {
    id: container
    property real uiScale: 1.0
    default property alias content: contentWrapper.child
    property int padding: 30 * uiScale
    property int minWidth: 150 * uiScale
    property int minHeight: 80 * uiScale

    // Off for consumers (BarPopup) that already drive opacity/y from
    // their own pre-animated offset — leaving this on for those would
    // double-animate (a Behavior smoothing values that are already
    // smooth just adds extra lag). BarTooltip leaves this at the
    // default (true) and keeps animating via these Behaviors as before.
    property bool selfAnimated: true

    // Whole pixels: PanelShape is drawn as an image, which would lose its
    // thin outline on one side.
    implicitWidth: Math.ceil(Math.max(minWidth, contentWrapper.implicitWidth))
    implicitHeight: Math.ceil(Math.max(minHeight, contentWrapper.implicitHeight))

    // Same motion split used by BaseDrawer/AnimLoader across the shell:
    // position (x, y) is a spatial move, opacity is a pure fade/effect —
    // each gets the matching Material-3-derived curve from our Anim system.
    Behavior on opacity {
        enabled: container.selfAnimated
        Anim {
            type: Anim.FastEffects
        }
    }
    Behavior on x {
        enabled: container.selfAnimated
        Anim {
            type: Anim.DefaultSpatial
        }
    }
    Behavior on y {
        enabled: container.selfAnimated
        Anim {
            type: Anim.DefaultSpatial
        }
    }

    // How much of a side is left empty around a floating panel: none at the
    // bar, and what PanelShape needs for its curves on the others.
    function _floatInset(edge) {
        if (edge === Theme.barEdge)
            return 0;
        const vertical = edge === Qt.LeftEdge || edge === Qt.RightEdge;
        return vertical === Theme.barVertical ? 13 : 16;
    }
    // Next to the bar, the same as on the other side of the content.
    function _margin(edge) {
        return Theme.floatingBar && edge === Theme.barEdge ? padding - 13 : padding;
    }

    PanelShape {
        anchors.fill: parent
        visible: !Theme.floatingBar
        edge: Theme.barEdge
    }
    FloatingPanel {
        anchors.fill: parent
        visible: Theme.floatingBar
        insetLeft: container._floatInset(Qt.LeftEdge)
        insetRight: container._floatInset(Qt.RightEdge)
        insetTop: container._floatInset(Qt.TopEdge)
        insetBottom: container._floatInset(Qt.BottomEdge)
    }

    WrapperItem {
        id: contentWrapper
        anchors.fill: parent
        leftMargin: container._margin(Qt.LeftEdge)
        rightMargin: container._margin(Qt.RightEdge)
        topMargin: container._margin(Qt.TopEdge)
        bottomMargin: container._margin(Qt.BottomEdge)
    }
}
