import QtQuick
import qs.core
import qs.services

// Shows while Keep Awake is on, so it isn't forgotten; a click turns it off.
BarWidget {
    id: root
    visible: IdleService.keepAwake
    bgColor: hover.hovered ? Qt.rgba(Theme.selected.r, Theme.selected.g, Theme.selected.b, 0.12) : "transparent"

    Behavior on bgColor {
        AnimColor {
            type: Anim.FastEffects
        }
    }

    LucideIcon {
        icon: "coffee"
        size: root.iconSize
        color: Theme.selected
    }

    HoverHandler {
        id: hover
        parent: root
        cursorShape: Qt.PointingHandCursor
    }
    TapHandler {
        parent: root
        onTapped: IdleService.keepAwake = false
    }

    BarTooltip {
        showPopup: hover.hovered
        targetItem: root
        text: "Keep Awake is on — click to turn it off"
    }
}
