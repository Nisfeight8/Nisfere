import QtQuick
import qs.core

// The face of something to pick from a few (PreviewCard, the Settings
// choices): an outline that turns accent when it's the one picked, and a
// hover that shows in every style. The arrow keys' one looks the same as
// the one under the pointer.
Rectangle {
    id: root

    property bool selected: false
    property bool hovered: false
    // Where the arrow keys are, in a list that has them.
    property bool highlighted: false

    radius: Theme.radiusMedium
    // Thick outlines look the same under the pointer, so there the fill
    // and the shadow have to show it.
    readonly property bool _bold: Theme.style.lineWidth > 1
    readonly property bool _lit: hovered || highlighted
    color: {
        if (_bold && _lit)
            return Theme.tint(Theme.background, Theme.selected, 0.28);
        if (selected || !_lit)
            return Theme.background;
        return Theme.tint(Theme.background, Theme.selected, _bold ? 0.1 : 0.08);
    }
    border.width: Theme.innerLineWidth + (selected ? 1 : 0)
    border.color: {
        if (selected)
            return Theme.selected;
        return _lit ? Theme.tint(Theme.borderColor, Theme.selected, 0.6) : Theme.borderColor;
    }

    HardShadow {
        visible: Theme.hardShadow > 0 && root._lit
        radius: parent.radius
    }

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
