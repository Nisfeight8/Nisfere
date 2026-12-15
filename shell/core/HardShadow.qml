import QtQuick
import qs.core

// The shadow without blur that some styles have (see Styles.qml). Goes
// inside what casts it, which must not clip.
Rectangle {
    // To the other side where there is no room for it.
    property bool toLeft: false
    property bool upwards: false

    x: toLeft ? -Theme.hardShadow : Theme.hardShadow
    y: upwards ? -Theme.hardShadow : Theme.hardShadow
    z: -1
    width: parent.width
    height: parent.height
    visible: Theme.hardShadow > 0
    color: Theme.shadowColor
}
