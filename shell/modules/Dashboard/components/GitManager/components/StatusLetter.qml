import QtQuick
import qs.core

// What happened to a file, as git writes it: M modified, A added,
// D deleted, R renamed, C copied, T type changed, U conflict, ? untracked.
IconDisc {
    id: root

    property string letter: "M"

    tone: {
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
    size: 18 * uiScale
    iconSize: Math.round(Theme.fontCaption * 0.9 * uiScale)
    text: letter
}
