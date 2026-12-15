import QtQuick
import Quickshell
import qs.core

Item {
    id: root
    
    required property PanelWindow hostWindow

    readonly property real _uiScale: Theme.scaleFor(hostWindow?.screen)
    readonly property int widgetHeight: Theme.barWidgetHeight(hostWindow?.screen)
    readonly property real iconSize: Math.max(13, widgetHeight * 0.55)
    readonly property real fontSize: Math.max(11, widgetHeight * 0.37)
    readonly property real smallFontSize: Math.max(9, widgetHeight * 0.31)
    readonly property alias contentRow: contentRow

    default property alias content: contentRow.data

    property color bgColor: Theme.backgroundAlt
    // Before and after the content, along the bar.
    property int padding: vertical ? 8 : 12
    property real spacing: vertical ? 4 : 8
    property bool useGradient: false

    // In a bar on the left or the right the content goes from top to bottom,
    // and text has to fit in the width of the bar.
    readonly property bool vertical: Theme.barVertical
    readonly property real textSize: vertical ? smallFontSize : fontSize

    // The widget's STABLE preferred content width — defaults to
    // contentRow.implicitWidth (fine for ordinary widgets whose
    // children never shrink, e.g. BatteryWidget/AudioWidget/etc, since
    // there's nothing there that varies live). Widgets that CAN shrink
    // (like ActiveWindow's title) must override this with a formula
    // based only on stable/natural sizes (Text.implicitWidth, which is
    // always the FULL unelided metric regardless of the text's actual
    // current `width` or `elide` state) — never based on
    // contentRow.width or any child's live/current width. Using a live
    // width here is what caused the flicker: it made root's own
    // "preferred size" depend on the very shrink decision that's
    // itself based on comparing against root's preferred size — a
    // genuine binding loop, not just a visual bug.
    property real naturalContentWidth: contentRow.implicitWidth

    // Computed from naturalContentWidth (stable) vs root.width
    // (assigned externally, top-down, by the outer RowLayout) — since
    // naturalContentWidth can no longer be affected by the outcome of
    // this comparison, this can't oscillate.
    readonly property bool _isConstrained: root.width > 0 && root.width < implicitWidth

    implicitHeight: bgRect.implicitHeight
    implicitWidth: bgRect.implicitWidth

    Rectangle {
        id: bgRect

        anchors.verticalCenter: parent.verticalCenter
        clip: true
        color: root.useGradient ? "transparent" : root.bgColor
        implicitHeight: root.vertical ? contentRow.implicitHeight + (root.padding * 2) : root.widgetHeight
        implicitWidth: root.vertical ? root.widgetHeight : root.naturalContentWidth + (root.padding * 2)
        width: root._isConstrained ? root.width : implicitWidth
        radius: Theme.radius

        Behavior on implicitWidth {
            enabled: !root.vertical
            Anim {
                type: Anim.Resize
            }
        }
        Behavior on implicitHeight {
            enabled: root.vertical
            Anim {
                type: Anim.Resize
            }
        }

        GlassBackground {
            visible: root.useGradient
            // Thick lines don't fit right inside those of an island.
            lineWidth: Theme.floatingBar && Theme.widgetBorderWidth > 1 ? 0 : Theme.widgetBorderWidth
        }

        Grid {
            id: contentRow
            anchors.centerIn: parent
            rows: root.vertical ? -1 : 1
            columns: root.vertical ? 1 : -1
            spacing: root.spacing
            horizontalItemAlignment: root.vertical ? Grid.AlignHCenter : Grid.AlignLeft
            verticalItemAlignment: Grid.AlignVCenter
            width: root.vertical ? implicitWidth : bgRect.width - (root.padding * 2)
        }
    }
}
