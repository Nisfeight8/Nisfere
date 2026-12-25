import QtQuick
import Qt5Compat.GraphicalEffects
import qs.core
import qs.services

// The user's picture, cut to a circle with a ring around it, or a user icon
// on a disc when there is none. In the styles with wavy meters (Material) a
// scalloped cookie of Material 3 Expressive takes the circle's place.
//
// Usage: Avatar { size: 56 * uiScale }
// Anything inside it (a ring that shows progress) is laid over it.
Item {
    id: root

    property real size: 48
    property string source: AvatarService.hasAvatar ? "file://" + AvatarService.avatarPath : ""
    property real iconSize: size * 0.5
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
        color: root.hasPicture ? "transparent" : Theme.backgroundAlt
        border.color: Theme.borderColor
        border.width: Theme.strongBorderWidth
    }
    MaterialShape {
        anchors.fill: parent
        visible: root._cookie
        shape: "cookie12"
        color: root.hasPicture ? "transparent" : Theme.backgroundAlt
        strokeColor: Theme.borderColor
        strokeWidth: Theme.strongBorderWidth
    }
    LucideIcon {
        anchors.centerIn: parent
        visible: !root.hasPicture
        icon: "user"
        size: root.iconSize
        color: Theme.foreground
    }
}
