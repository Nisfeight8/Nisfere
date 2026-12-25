import QtQuick
import qs.core

// The frame every card shares: the style's corners, card color and outline.
// active outlines it in its tone and, where the style has no outlines,
// tints it instead.
//
// A card that is a row to act on (a network, a device) sets hoverable: under
// the pointer it only strengthens its outline, or lightens where the style
// has none, so the accent stays for the active card and for the buttons on
// it. highlighted holds that look without the pointer (an open prompt).
//
// flat is for rows in a list (a file, a commit): nothing shows until the
// pointer is over it, when it lightens, or it is active.
Rectangle {
    id: root

    property color tone: Theme.selected
    property bool active: false
    property bool hoverable: false
    property bool highlighted: false
    property bool flat: false
    property alias cursorShape: hover.cursorShape
    readonly property bool hovered: hoverable && hover.hovered

    readonly property bool _lit: !active && (hovered || highlighted)

    radius: Theme.radius
    color: {
        if (active)
            return Qt.rgba(tone.r, tone.g, tone.b, Theme.enableWidgetBorders ? 0.16 : 0.28);
        if (flat)
            return _lit ? Qt.rgba(Theme.foreground.r, Theme.foreground.g, Theme.foreground.b, 0.05) : "transparent";
        if (_lit && !Theme.enableWidgetBorders)
            return Qt.tint(Theme.cardColor, Qt.rgba(Theme.foreground.r, Theme.foreground.g, Theme.foreground.b, 0.05));
        return Theme.cardColor;
    }
    border.width: active ? Theme.hoverBorderWidth : flat ? 0 : Theme.widgetBorderWidth
    border.color: active ? tone : _lit ? Qt.rgba(Theme.foreground.r, Theme.foreground.g, Theme.foreground.b, 0.4) : Theme.borderColor

    // Only cards that change under the pointer fade; the rest change with
    // the theme at once, as before.
    Behavior on color {
        enabled: root.hoverable || root.highlighted
        AnimColor {
            type: Anim.FastEffects
        }
    }
    Behavior on border.color {
        enabled: root.hoverable || root.highlighted
        AnimColor {
            type: Anim.FastEffects
        }
    }

    HoverHandler {
        id: hover
        enabled: root.hoverable
    }
}
