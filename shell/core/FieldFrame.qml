import QtQuick
import qs.core

// A text field's frame. Where the style outlines, an outline that takes the
// accent once the field has the keys; where it doesn't, a faint fill that
// turns to the accent's tint instead.
Rectangle {
    property bool focused: false
    radius: Theme.radiusMedium
    color: Theme.enableWidgetBorders ? "transparent" : focused ? Qt.rgba(Theme.selected.r, Theme.selected.g, Theme.selected.b, 0.14) : Qt.rgba(Theme.foreground.r, Theme.foreground.g, Theme.foreground.b, 0.06)
    border.width: Theme.enableWidgetBorders ? (focused ? Math.max(Theme.widgetBorderWidth, Theme.hoverBorderWidth) : Theme.widgetBorderWidth) : 0
    border.color: focused ? Theme.selected : Theme.borderColor

    Behavior on color {
        AnimColor {
            type: Anim.FastEffects
        }
    }
    Behavior on border.color {
        AnimColor {
            type: Anim.FastEffects
        }
    }
}
