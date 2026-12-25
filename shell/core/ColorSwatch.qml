import QtQuick
import qs.core

// A color to pick: a dot of it, with a ring around the picked one, so the
// ring shows whatever the color. Grows under the pointer. With an icon
// instead of a color it stands for a choice that is no color of its own
// ("from the theme").
// Usage: ColorSwatch { swatch: c; selected: c === current; onTapped: current = c }
Item {
    id: root

    property real uiScale: 1.0
    property color swatch: "transparent"
    property string icon: ""
    property bool selected: false
    property string tooltipText: ""
    property real size: 28 * uiScale

    signal tapped

    implicitWidth: size
    implicitHeight: size
    scale: tap.pressed ? 0.9 : hover.hovered ? 1.1 : 1
    Behavior on scale {
        Anim {
            type: Anim.Press
        }
    }

    Rectangle {
        anchors.fill: parent
        radius: width / 2
        color: "transparent"
        border.width: Theme.strongBorderWidth
        border.color: root.selected ? Theme.foreground : "transparent"
        Behavior on border.color {
            AnimColor {
                type: Anim.FastEffects
            }
        }
    }

    Rectangle {
        anchors.centerIn: parent
        width: Math.round(root.size * 0.64)
        height: width
        radius: width / 2
        color: root.icon !== "" ? "transparent" : root.swatch
        // A light color on a light panel still has an edge.
        border.width: root.icon !== "" ? Theme.style.lineWidth : Theme.widgetBorderWidth
        border.color: root.icon !== "" ? Theme.foregroundAlt : Theme.borderColor

        LucideIcon {
            anchors.centerIn: parent
            visible: root.icon !== ""
            icon: root.icon
            size: Math.round(parent.width * 0.55)
            color: Theme.foreground
        }
    }

    HoverHandler {
        id: hover
        cursorShape: Qt.PointingHandCursor
    }
    TapHandler {
        id: tap
        onTapped: root.tapped()
    }
    StyledToolTip {
        visible: hover.hovered && root.tooltipText !== ""
        text: root.tooltipText
    }
}
