import QtQuick
import Qt5Compat.GraphicalEffects
import qs.core
import qs.services

// A notification's picture or app icon, in a box with the style's corners;
// a bell, or a warning for a critical one, while it has neither. A picture
// (a photo, a cover) fills the box; an app icon sits inside it.
// Usage: NotificationIcon { notif: n; critical: n.isCritical; size: 40 * uiScale }
Rectangle {
    id: root

    required property var notif
    property real uiScale: 1.0
    property bool critical: false
    property color accent: critical ? Theme.color1 : Theme.selected
    property real size: 40 * uiScale

    readonly property string source: NotificationService.imageFor(notif)
    readonly property bool picture: NotificationService.hasPicture(notif)
    readonly property real _inset: picture ? 0 : Math.round(size * 0.12)

    implicitWidth: size
    implicitHeight: size
    radius: Theme.radius
    color: Theme.backgroundAlt
    border.width: Theme.widgetBorderWidth
    border.color: Theme.borderColor

    LucideIcon {
        anchors.centerIn: parent
        visible: image.status !== Image.Ready
        icon: root.critical ? "triangle-alert" : "bell"
        color: root.accent
        size: Math.round(root.size * 0.55)
    }

    // A rounded clip only clips to the bounding box, so the image is cut
    // with a mask instead.
    Image {
        id: image
        anchors.fill: parent
        anchors.margins: root._inset
        fillMode: root.picture ? Image.PreserveAspectCrop : Image.PreserveAspectFit
        source: root.source
        asynchronous: true
        visible: false
        // Fixed, or it would load again whenever the box changes size.
        sourceSize.width: 80 * root.uiScale
        sourceSize.height: 80 * root.uiScale
    }
    Rectangle {
        id: mask
        anchors.fill: image
        radius: Math.max(0, root.radius - root._inset)
        color: "black" // style-check: ok a mask, only its shape counts
        visible: false
    }
    OpacityMask {
        anchors.fill: image
        source: image
        maskSource: mask
        opacity: image.status === Image.Ready ? 1 : 0
        Behavior on opacity {
            Anim {
                type: Anim.FastEffects
            }
        }
    }
}
