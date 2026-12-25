import QtQuick
import qs.core

Rectangle {
    id: root

    property bool checked: false
    property real uiScale: 1.0
    signal toggled

    readonly property bool isHovered: hover.hovered

    width: 44 * uiScale
    height: 24 * uiScale
    radius: Theme.roundEnds(height)
    // Off, a shade of the text: the card it sits on is backgroundAlt too.
    color: checked ? Theme.selected : Theme.wash(Theme.foreground, 0.1)
    gradient: Theme.style.twoTone && root.checked ? accentFill : null

    AccentGradient {
        id: accentFill
    }
    border.width: checked ? 0 : Theme.innerLineWidth
    border.color: isHovered ? Theme.selected : Theme.borderColor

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

    Glow {
        radius: root.radius
        on: root.checked
    }
    Rectangle {
        // Smaller while off, in the styles with filled controls.
        width: root.height * (root.checked || !Theme.filledControls ? 0.75 : 0.5)
        height: width
        radius: Theme.roundEnds(width)
        y: (parent.height - height) / 2
        x: root.checked ? parent.width - width - (3 * root.uiScale) : (root.height - height) / 2
        color: root.checked ? Theme.accentText : Theme.foreground

        Behavior on width {
            Anim {
                type: Anim.FastToggle
            }
        }
        Behavior on x {
            Anim {
                type: Anim.FastToggle
            }
        }
        Behavior on color {
            AnimColor {
                type: Anim.FastEffects
            }
        }
    }

    HoverHandler {
        id: hover
        cursorShape: Qt.PointingHandCursor
    }
    TapHandler {
        onTapped: root.toggled()
    }
}
