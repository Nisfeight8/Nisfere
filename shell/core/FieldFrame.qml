import QtQuick
import qs.core

// A text field's frame. Where the style outlines, an outline that takes the
// accent once the field has the keys; where it doesn't, a faint fill that
// turns to the accent's tint instead. error turns it red (a wrong
// password). prominent is for the one field of a screen (the lock screen's
// password): a thick outline in every style.
Rectangle {
    property bool focused: false
    property bool error: false
    property bool prominent: false

    readonly property color _tone: error ? Theme.color1 : Theme.selected
    readonly property bool _outlined: prominent || Theme.enableWidgetBorders

    radius: Theme.radiusMedium
    color: {
        if (prominent)
            return Theme.backgroundAlt;
        if (_outlined)
            return "transparent";
        if (focused || error)
            return Qt.rgba(_tone.r, _tone.g, _tone.b, 0.14);
        return Qt.rgba(Theme.foreground.r, Theme.foreground.g, Theme.foreground.b, 0.06);
    }
    border.width: prominent ? Theme.strongBorderWidth : _outlined ? (focused || error ? Math.max(Theme.widgetBorderWidth, Theme.hoverBorderWidth) : Theme.widgetBorderWidth) : 0
    border.color: error || focused ? _tone : Theme.borderColor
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
