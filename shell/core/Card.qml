import QtQuick
import qs.core

// The frame every card shares: the style's corners, card color and outline.
// active outlines it in its tone and, where the style has no outlines,
// tints it instead.
Rectangle {
    property color tone: Theme.selected
    property bool active: false

    radius: Theme.radius
    color: active ? Qt.rgba(tone.r, tone.g, tone.b, Theme.enableWidgetBorders ? 0.16 : 0.28) : Theme.cardColor
    border.width: active ? Theme.hoverBorderWidth : Theme.widgetBorderWidth
    border.color: active ? tone : Theme.borderColor
}
