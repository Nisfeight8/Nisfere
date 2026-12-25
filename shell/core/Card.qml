import QtQuick
import qs.core

// The frame every card shares: the style's corners, card color and outline.
// active outlines it in its tone and, where the style has no outlines,
// tints it instead.
//
// A card that is a row to act on (a network, a device) sets hoverable: under
// the pointer it lightens and strengthens its outline, and lifts where the
// style has hard shadows, so the accent stays for the active card and for
// the buttons on it. highlighted holds that look without the pointer: the
// arrow keys' row, an open prompt.
//
// flat is for rows in a list (a file, a commit): nothing shows until the
// pointer or the arrow keys are on it (Theme.litFill), or it is active.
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
            return Theme.wash(tone, 0.16);
        if (flat)
            return _lit ? Theme.litFill : "transparent";
        if (_lit)
            return Qt.tint(Theme.cardColor, Theme.wash(Theme.foreground, 0.07));
        return Theme.cardColor;
    }
    border.width: active ? Theme.hoverBorderWidth : flat ? 0 : Theme.innerBorderWidth
    border.color: active ? tone : _lit ? Theme.tint(Theme.borderColor, Theme.foreground, 0.6) : Theme.borderColor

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

    // Lifted, where the style has hard shadows.
    HardShadow {
        visible: Theme.hardShadow > 0 && root._lit && !root.flat
        radius: root.radius
    }

    HoverHandler {
        id: hover
        enabled: root.hoverable
    }
}
