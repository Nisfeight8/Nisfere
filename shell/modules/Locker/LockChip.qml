import QtQuick
import QtQuick.Layouts
import qs.core

// Small icon and text in the footer of the lock screen, optionally a
// button.
Rectangle {
    id: root

    required property real uiScale
    property string icon: ""
    property color iconColor: Theme.foreground
    property string text: ""
    property bool clickable: false

    signal tapped

    readonly property bool _hovered: clickable && hover.hovered

    implicitWidth: Math.max(80 * uiScale, row.implicitWidth + 28 * uiScale)
    implicitHeight: 44 * uiScale
    radius: Theme.radius
    color: _hovered ? Theme.hoverFill(Theme.selected, Theme.tint(Theme.backgroundAlt, Theme.selected, 0.25)) : Theme.backgroundAlt
    border.width: Theme.hoverBorderWidth
    border.color: _hovered ? Theme.selected : "transparent"
    opacity: 0.9
    scale: tap.pressed ? 0.94 : 1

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
    Behavior on scale {
        Anim {
            type: Anim.FastEffects
        }
    }

    HoverHandler {
        id: hover
        enabled: root.clickable
        cursorShape: Qt.PointingHandCursor
    }
    TapHandler {
        id: tap
        enabled: root.clickable
        onTapped: root.tapped()
    }

    RowLayout {
        id: row
        anchors.centerIn: parent
        spacing: 8 * root.uiScale

        LucideIcon {
            icon: root.icon
            size: 18 * root.uiScale
            color: root.iconColor
        }
        Text {
            text: root.text
            color: Theme.foreground
            font.bold: true
            font.family: Theme.fontName
            font.pixelSize: Theme.fontTitle * root.uiScale
        }
    }
}
