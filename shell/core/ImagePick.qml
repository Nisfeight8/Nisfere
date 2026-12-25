import QtQuick
import Qt5Compat.GraphicalEffects
import qs.core

// A picture to pick from many (a wallpaper, a theme): the picture cut to
// the style's corners, an outline that turns accent when it's the one
// picked, and a hover that shows in every style. Without a source it is
// only a frame of its color, for what goes inside (a theme's colors).
// video marks a picture that plays. Anything else (a ✓, a name) goes in
// as children, over the picture.
// Usage: ImagePick { source: "file://" + path; selected: path === current; onTapped: use(path) }
Rectangle {
    id: root

    property string source: ""
    property bool selected: false
    property bool hovered: hover.hovered
    // Where the arrow keys are, in a list that has them.
    property bool highlighted: false
    property bool video: false
    // Grows the picture inside its frame, for the one in focus.
    property real imageScale: 1
    property real uiScale: 1.0
    property alias image: image
    // The corners of the picture, for what lies over it.
    readonly property real innerRadius: Math.max(0, radius - border.width)
    default property alias content: overlay.data

    signal tapped

    radius: Theme.radius
    color: Theme.backgroundAlt
    border.width: selected ? Theme.strongBorderWidth : Theme.widgetBorderWidth
    border.color: {
        if (selected)
            return Theme.selected;
        if (hovered)
            return Theme.tint(Theme.borderColor, Theme.selected, 0.6);
        return highlighted ? Theme.tint(Theme.borderColor, Theme.foreground, 0.6) : Theme.borderColor;
    }
    Behavior on border.color {
        AnimColor {
            type: Anim.FastEffects
        }
    }

    Image {
        id: image
        anchors.fill: parent
        anchors.margins: root.border.width
        source: root.source
        fillMode: Image.PreserveAspectCrop
        asynchronous: true
        cache: true
        visible: false
        // Fixed, or it would load again whenever the frame changes size.
        sourceSize.width: root.implicitWidth * 2
        sourceSize.height: root.implicitHeight * 2
    }
    Rectangle {
        id: mask
        anchors.fill: image
        radius: root.innerRadius
        color: "black" // style-check: ok a mask, only its shape counts
        visible: false
    }
    OpacityMask {
        anchors.fill: image
        visible: root.source !== ""
        source: image
        maskSource: mask
        scale: root.imageScale
        Behavior on scale {
            Anim {
                type: Anim.FastToggle
            }
        }
    }

    // The hover, over the picture so it shows on any of them.
    Rectangle {
        anchors.fill: image
        radius: root.innerRadius
        color: Theme.selected
        opacity: root.hovered && !root.selected ? 0.12 : 0
        Behavior on opacity {
            Anim {
                type: Anim.FastEffects
            }
        }
    }

    Item {
        id: overlay
        anchors.fill: parent
    }

    // A video: it plays as the wallpaper.
    Rectangle {
        visible: root.video
        anchors.top: parent.top
        anchors.left: parent.left
        anchors.margins: Math.round(root.height * 0.07)
        width: Math.round(root.height * 0.26)
        height: width
        radius: width / 2
        color: Qt.rgba(0, 0, 0, 0.6) // style-check: ok over a picture

        LucideIcon {
            anchors.centerIn: parent
            icon: "play"
            size: Math.round(parent.width * 0.55)
            color: "white" // style-check: ok over a picture
        }
    }

    HardShadow {
        visible: Theme.hardShadow > 0 && root.hovered
        radius: parent.radius
    }

    HoverHandler {
        id: hover
        cursorShape: Qt.PointingHandCursor
    }
    TapHandler {
        onTapped: root.tapped()
    }
}
