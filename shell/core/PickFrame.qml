import QtQuick
import qs.core

// The face of something to pick from a few (PreviewCard, the Sound page's
// devices): an outline that turns accent when it's the one picked, and a
// hover that shows in every style.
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
    color: {
        if (_bold && hovered)
            return Theme.tint(Theme.background, Theme.selected, 0.28);
        if (selected || !(hovered || highlighted))
            return Theme.background;
        return Theme.tint(Theme.background, Theme.selected, _bold ? 0.1 : 0.08);
    }
    border.width: Theme.style.lineWidth + (selected ? 1 : 0)
    border.color: {
        if (selected)
            return Theme.selected;
        if (hovered)
            return Theme.tint(Theme.borderColor, Theme.selected, 0.6);
        return highlighted ? Theme.tint(Theme.borderColor, Theme.foreground, 0.6) : Theme.borderColor;
    }

    HardShadow {
        visible: Theme.hardShadow > 0 && root.hovered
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
