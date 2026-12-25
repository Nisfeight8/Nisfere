import QtQuick
import qs.core

// Background of a panel that floats on its own, with a floating bar (see
// Theme.floatingBar). It takes the place of PanelShape, CornerShape and
// SidePanelShape, and keeps the room they need for the curves that join
// them to the bar, so the content fits the same way in both.
Item {
    id: root

    property color bgColor: Theme.background
    property color borderColor: Theme.borderColor
    property real insetTop: 0
    property real insetBottom: 0
    property real insetLeft: 0
    property real insetRight: 0

    Surface {
        anchors.fill: parent
        anchors.topMargin: root.insetTop
        anchors.bottomMargin: root.insetBottom
        anchors.leftMargin: root.insetLeft
        anchors.rightMargin: root.insetRight
        color: root.bgColor
        border.color: root.borderColor
        shadowToLeft: root.insetRight < Theme.hardShadow
        shadowUpwards: root.insetBottom < Theme.hardShadow
    }
}
