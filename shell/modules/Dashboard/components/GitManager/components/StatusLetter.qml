import QtQuick
import qs.core

// What happened to a file, as git writes it: M modified, A added,
// D deleted, R renamed, C copied, T type changed, U conflict, ? untracked.
Rectangle {
    id: root

    property real uiScale: 1.0
    property string letter: "M"

    readonly property color tone: {
        switch (letter) {
        case "A":
            return Theme.color10;
        case "D":
        case "U":
            return Theme.color1;
        case "R":
        case "C":
            return Theme.color4;
        case "?":
            return Theme.color6;
        default:
            return Theme.color3;
        }
    }

    implicitWidth: 18 * uiScale
    implicitHeight: 18 * uiScale
    radius: Theme.style.pillButtons ? width / 2 : Theme.radiusSmall
    color: Qt.rgba(tone.r, tone.g, tone.b, Theme.enableWidgetBorders ? 0.16 : 0.24)

    Text {
        anchors.centerIn: parent
        color: root.tone
        font.bold: true
        font.family: "monospace"
        font.pixelSize: Theme.fontCaption * 0.9 * root.uiScale
        text: root.letter
    }
}
