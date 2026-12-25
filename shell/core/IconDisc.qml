import QtQuick
import qs.core

// An icon on a small disc of its own color: what a card, a row or a title
// is about. Round where the style rounds its buttons, softly square where
// it doesn't. text puts a short word or a letter in place of the icon.
// Usage: IconDisc { icon: "layers"; tone: Theme.color4; size: 28 * uiScale }
Rectangle {
    id: root

    property real uiScale: 1.0
    property string icon: ""
    property string text: ""
    property color tone: Theme.selected
    property real size: 28 * uiScale
    property real iconSize: Math.round(size * 0.53)

    implicitWidth: size
    implicitHeight: size
    radius: Theme.style.pillButtons ? width / 2 : Theme.radiusSmall
    color: Qt.rgba(tone.r, tone.g, tone.b, 0.16)

    LucideIcon {
        anchors.centerIn: parent
        visible: root.text === ""
        icon: root.icon
        size: root.iconSize
        color: root.tone
    }
    Text {
        anchors.centerIn: parent
        visible: root.text !== ""
        color: root.tone
        font.bold: true
        font.family: "monospace"
        font.pixelSize: root.iconSize
        text: root.text
    }
}
