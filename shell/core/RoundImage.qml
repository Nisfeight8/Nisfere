import QtQuick
import Qt5Compat.GraphicalEffects
import qs.core

// A picture cut to a circle with a ring around it, or an icon on a disc
// when there is none: the user (Avatar), a song's cover. In the styles with
// wavy meters (Material) a scalloped cookie of Material 3 Expressive takes
// the circle's place.
//
// Usage: RoundImage { size: 56 * uiScale; source: cover; icon: "music" }
// Anything inside it (a ring that shows progress) is laid over it.
Item {
    id: root

    property real size: 48
    property string source: ""
    property string icon: "image"
    property real iconSize: size * 0.5
    property real iconOpacity: 1
    property color placeholderColor: Theme.backgroundAlt
    readonly property bool hasPicture: source !== ""

    readonly property bool _cookie: Theme.style.meter === "wavy"

    implicitWidth: size
    implicitHeight: size

    // A rounded clip only clips to the bounding box, so the picture is cut
    // with a mask instead.
    Image {
        id: picture
        anchors.fill: parent
        fillMode: Image.PreserveAspectCrop
        source: root.source
        asynchronous: true
        cache: false
        visible: false
        sourceSize.width: width * 2
        sourceSize.height: height * 2
    }
    Item {
        id: mask
        anchors.fill: parent
        visible: false

        Rectangle {
            anchors.fill: parent
            visible: !root._cookie
            radius: width / 2
            color: "black" // style-check: ok a mask, only its shape counts
        }
        MaterialShape {
            anchors.fill: parent
            visible: root._cookie
            shape: "cookie12"
            color: "black" // style-check: ok a mask, only its shape counts
        }
    }
    OpacityMask {
        anchors.fill: parent
        maskSource: mask
        source: picture
        visible: root.hasPicture
    }

    // The ring, over the picture or around the icon's disc.
    Rectangle {
        anchors.fill: parent
        visible: !root._cookie
        radius: width / 2
        color: root.hasPicture ? "transparent" : root.placeholderColor
        border.color: Theme.borderColor
        border.width: Theme.strongBorderWidth
    }
    MaterialShape {
        anchors.fill: parent
        visible: root._cookie
        shape: "cookie12"
        color: root.hasPicture ? "transparent" : root.placeholderColor
        strokeColor: Theme.borderColor
        strokeWidth: Theme.strongBorderWidth
    }
    LucideIcon {
        anchors.centerIn: parent
        visible: !root.hasPicture
        icon: root.icon
        size: root.iconSize
        color: Theme.foreground
        opacity: root.iconOpacity
    }
}
