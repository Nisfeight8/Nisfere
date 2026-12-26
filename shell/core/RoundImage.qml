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
    // A picture that will not load shows the icon, not an empty disc.
    readonly property bool hasPicture: source !== "" && picture.status !== Image.Error

    readonly property bool _cookie: Theme.style.meter === "wavy"

    implicitWidth: size
    implicitHeight: size

    // A rounded clip only clips to the bounding box, so the picture is cut
    // with a mask, as its own layer: the cut is drawn again whenever the
    // picture changes, so one that loads late never leaves an empty disc.
    Image {
        id: picture
        anchors.fill: parent
        fillMode: Image.PreserveAspectCrop
        source: root.source
        asynchronous: true
        cache: false
        visible: root.hasPicture
        // From size, known when it is made, not from the width a layout
        // gives it later: a size that changes while the picture loads
        // starts the load over.
        sourceSize.width: Math.ceil(root.size * 2)
        sourceSize.height: Math.ceil(root.size * 2)
        layer.enabled: true
        layer.effect: OpacityMask {
            maskSource: mask
        }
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
