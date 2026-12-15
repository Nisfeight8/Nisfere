import QtQuick
import qs.core

// Icon-only button. Pick a variant, and an accent when it isn't the usual
// highlight color; everything else has a sensible default:
//
//   IconButton { icon: "x"; onTapped: ... }
//   IconButton { icon: "x"; variant: IconButton.Filled; accent: Theme.color1 }
//
// Hover tints the button with the accent, isActive fills it solid.
Rectangle {
    id: root

    enum Variant {
        Ghost,  // no background until hovered
        Filled, // own background and outline, for use on any surface
        Tonal,  // faint accent background with an accent colored icon
        Flat    // icon only, never a background or outline
    }

    property string icon: ""
    property string tooltipText: ""
    property int variant: IconButton.Ghost
    property int size: 32
    property int iconSize: Math.round(size / 2)

    // ── State ────────────────────────────────────────────────────
    // Item's own `enabled` works too: it dims the icon and ignores input.
    property bool isActive: false
    property bool spinning: false   // loading: shows a rotating spinner

    // ── Look ─────────────────────────────────────────────────────
    property color accent: Theme.selected
    property bool solidHover: false // hover fills solid, like isActive
    property bool outlined: variant === IconButton.Filled || (variant === IconButton.Tonal && Theme.style.activeOutline)
    property color outlineColor: Theme.borderColor
    property color iconColor: variant === IconButton.Tonal ? accent : Theme.foreground
    property real idleOpacity: 0.6  // icon only, when not hovered or active
    property color fillColor: {
        if (variant === IconButton.Filled)
            return Theme.buttonFill(Theme.selected, Theme.backgroundAlt);
        if (variant === IconButton.Tonal)
            return Theme.buttonFill(accent, Qt.rgba(accent.r, accent.g, accent.b, 0.10));
        return "transparent";
    }

    readonly property bool isHovered: enabled && hover.hovered
    readonly property bool pressed: tap.pressed

    signal tapped
    signal rightTapped

    readonly property bool _flat: variant === IconButton.Flat
    readonly property bool _solid: !_flat && (isActive || (isHovered && solidHover))

    implicitWidth: size
    implicitHeight: size
    // Where buttons are round, they get squarer while pressed.
    radius: !Theme.style.pillButtons ? Theme.radius : pressed ? size * 0.3 : size / 2
    scale: pressed ? 0.92 : 1

    color: {
        if (_flat)
            return "transparent";
        if (_solid)
            return accent;
        return isHovered ? Theme.hoverFill(accent, Theme.tint(fillColor, accent, 0.4)) : fillColor;
    }
    border.width: {
        if (_flat)
            return 0;
        if (isActive || isHovered)
            return Theme.hoverBorderWidth;
        return outlined ? Theme.widgetBorderWidth : 0;
    }
    border.color: isActive || isHovered ? accent : outlineColor
    gradient: Theme.style.twoTone && _solid && Qt.colorEqual(accent, Theme.selected) ? accentFill : null

    AccentGradient {
        id: accentFill
    }

    Behavior on radius {
        Anim {
            type: Anim.FastEffects
        }
    }
    Behavior on scale {
        Anim {
            type: Anim.Press
        }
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

    LucideIcon {
        id: iconItem
        anchors.centerIn: parent
        // A dedicated glyph while spinning: most icons look wrong at
        // almost every angle, this one doesn't.
        icon: root.spinning ? "loader-circle" : root.icon
        size: root.iconSize

        color: {
            if (root._solid)
                return Theme.accentText;
            return root.isHovered ? Theme.hoverText(root.accent) : root.iconColor;
        }
        opacity: {
            if (root.spinning)
                return 0.5;
            if (!root.enabled)
                return 0.25;
            return root.isActive || root.isHovered ? 1 : root.idleOpacity;
        }

        Behavior on color {
            AnimColor {
                type: Anim.FastEffects
            }
        }
        Behavior on opacity {
            Anim {
                type: Anim.FastEffects
            }
        }

        // Not a RotationAnimator: that runs on the render thread and races
        // with resetting the rotation below.
        NumberAnimation {
            target: iconItem
            property: "rotation"
            from: 0
            to: 360
            duration: 900
            loops: Animation.Infinite
            running: root.spinning
            onRunningChanged: {
                if (!running)
                    iconItem.rotation = 0;
            }
        }
    }

    HoverHandler {
        id: hover
        cursorShape: root.enabled ? Qt.PointingHandCursor : Qt.ArrowCursor
    }
    TapHandler {
        id: tap
        onTapped: root.tapped()
    }
    TapHandler {
        acceptedButtons: Qt.RightButton
        onTapped: root.rightTapped()
    }
    StyledToolTip {
        // Disabled buttons still explain themselves.
        visible: hover.hovered && root.tooltipText !== ""
        text: root.tooltipText
    }
}
