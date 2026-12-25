import QtQuick
import QtQuick.Layouts
import qs.core

// One line of a PopupBox: icon, words, and on the right a note or a mark.
Rectangle {
    id: root

    property real uiScale: 1.0
    property string icon: ""
    property string label: ""
    property string note: ""
    property bool danger: false
    property bool checked: false
    property bool mono: false
    signal tapped

    readonly property color tone: danger ? Theme.color1 : Theme.foreground

    implicitHeight: 32 * uiScale
    radius: Theme.radiusMedium
    opacity: enabled ? 1 : 0.45
    color: hover.hovered && enabled ? Theme.hoverFill(Theme.selected, Qt.rgba(tone.r, tone.g, tone.b, 0.10)) : checked ? Qt.rgba(Theme.selected.r, Theme.selected.g, Theme.selected.b, 0.12) : "transparent"

    RowLayout {
        anchors.fill: parent
        anchors.leftMargin: 10 * root.uiScale
        anchors.rightMargin: 10 * root.uiScale
        spacing: 10 * root.uiScale

        LucideIcon {
            visible: root.icon !== ""
            icon: root.icon
            size: 15 * root.uiScale
            color: root.checked ? Theme.selected : root.tone
        }
        Text {
            Layout.fillWidth: true
            color: root.checked ? Theme.selected : root.tone
            elide: Text.ElideMiddle
            font.bold: root.checked
            font.family: root.mono ? "monospace" : Theme.fontName
            font.pixelSize: Theme.fontCaption * root.uiScale
            text: root.label
        }
        Text {
            visible: root.note !== ""
            color: Theme.foregroundAlt
            font.family: Theme.fontName
            font.pixelSize: Theme.fontCaption * 0.9 * root.uiScale
            text: root.note
        }
    }
    HoverHandler {
        id: hover
        cursorShape: Qt.PointingHandCursor
    }
    TapHandler {
        onTapped: root.tapped()
    }
}
