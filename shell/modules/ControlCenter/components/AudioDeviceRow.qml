import QtQuick
import QtQuick.Layouts
import qs.core
import qs.services

// A sound device to pick on the Sound page, a card of its own like a Wi-Fi
// network: the current one is in the accent with a check and can't be
// picked again; the rest only strengthen their outline under the pointer,
// or lighten where the style has none.
Card {
    id: root

    required property var node
    property real uiScale: 1.0
    property bool current: false
    property string icon: "speaker"
    signal picked

    readonly property bool _hovered: hover.hovered && !current

    implicitHeight: 44 * uiScale
    active: current
    color: {
        if (active)
            return Qt.rgba(tone.r, tone.g, tone.b, Theme.enableWidgetBorders ? 0.16 : 0.28);
        if (_hovered && !Theme.enableWidgetBorders)
            return Qt.tint(Theme.cardColor, Qt.rgba(Theme.foreground.r, Theme.foreground.g, Theme.foreground.b, 0.05));
        return Theme.cardColor;
    }
    border.color: active ? tone : _hovered ? Qt.rgba(Theme.foreground.r, Theme.foreground.g, Theme.foreground.b, 0.4) : Theme.borderColor
    scale: tap.pressed ? 0.98 : 1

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
            type: Anim.Press
        }
    }

    RowLayout {
        anchors {
            fill: parent
            leftMargin: 14 * root.uiScale
            rightMargin: 14 * root.uiScale
        }
        spacing: 10 * root.uiScale

        LucideIcon {
            size: 16 * root.uiScale
            icon: root.icon
            color: root.current ? Theme.selected : Theme.foreground
            opacity: root.current ? 1.0 : 0.75
        }
        Text {
            Layout.fillWidth: true
            text: AudioService.deviceName(root.node)
            elide: Text.ElideRight
            color: Theme.foreground
            font.family: Theme.fontName
            font.pixelSize: Theme.fontBody * root.uiScale
            font.bold: root.current
        }
        LucideIcon {
            visible: root.current
            size: 16 * root.uiScale
            icon: "check"
            color: Theme.selected
        }
    }

    HoverHandler {
        id: hover
        enabled: !root.current
        cursorShape: Qt.PointingHandCursor
    }
    TapHandler {
        id: tap
        enabled: !root.current
        onTapped: root.picked()
    }
}
