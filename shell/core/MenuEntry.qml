import QtQuick
import QtQuick.Layouts
import qs.core

// One line of a menu: icon, words, and on the right a note or a mark.
Rectangle {
    id: root

    property real uiScale: 1.0
    property string icon: ""
    // A picture in the icon's place, for menus that bring their own.
    property string imageSource: ""
    // Keeps the icon's room when there is none, so the words line up.
    property bool reserveIcon: false
    // On the right: a check for the chosen one, a chevron for a submenu.
    property string trailingIcon: ""
    property string label: ""
    property string note: ""
    property bool danger: false
    property bool checked: false
    property bool mono: false
    readonly property bool hovered: hover.hovered
    // Lit as under the pointer; a menu that also moves by keys binds it
    // to its own current row instead.
    property bool highlighted: hovered
    signal tapped

    readonly property color tone: danger ? Theme.color1 : Theme.foreground

    implicitHeight: 32 * uiScale
    radius: Theme.radiusMedium
    opacity: enabled ? 1 : 0.45
    color: highlighted && enabled ? Theme.hoverFill(Theme.selected, Qt.rgba(tone.r, tone.g, tone.b, 0.10)) : checked ? Qt.rgba(Theme.selected.r, Theme.selected.g, Theme.selected.b, 0.12) : "transparent"

    RowLayout {
        anchors.fill: parent
        anchors.leftMargin: 10 * root.uiScale
        anchors.rightMargin: 10 * root.uiScale
        spacing: 10 * root.uiScale

        Item {
            visible: root.icon !== "" || root.imageSource !== "" || root.reserveIcon
            implicitWidth: 15 * root.uiScale
            implicitHeight: 15 * root.uiScale

            LucideIcon {
                anchors.centerIn: parent
                visible: root.icon !== "" && root.imageSource === ""
                icon: root.icon
                size: 15 * root.uiScale
                color: root.checked ? Theme.selected : root.tone
            }
            Image {
                anchors.fill: parent
                visible: root.imageSource !== ""
                source: root.imageSource
                sourceSize.width: 32
                sourceSize.height: 32
                fillMode: Image.PreserveAspectFit
            }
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
        LucideIcon {
            visible: root.trailingIcon !== ""
            icon: root.trailingIcon
            size: 14 * root.uiScale
            color: root.checked ? Theme.selected : Theme.foregroundAlt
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
