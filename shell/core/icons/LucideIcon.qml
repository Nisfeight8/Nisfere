import QtQuick
import Quickshell
import QtQuick.Controls.impl

// A Lucide icon from assets/icons, drawn in one color.
//
// The color reaches the image only while the icon shows: IconImage reloads
// and recolors its picture, and lays itself out again, on every color
// change, even hidden or empty. Every theme fade step changes the colors,
// and the hidden icons of closed menus alone cost ~15 ms a step, more than
// a frame, so the fade stuttered.
//
// Without an icon there is no image at all: an IconImage with no source
// takes ~3 ms to make, thirty times one with an SVG, and every Tag and
// many buttons carry an empty one, so a list of rows was slow to build.
Item {
    id: root

    property string icon: "activity"
    property int size: 24
    property color color: "white"

    implicitWidth: size
    implicitHeight: size

    Loader {
        id: loader
        anchors.fill: parent
        active: root.icon !== ""
        sourceComponent: IconImage {
            source: Quickshell.shellDir + "/assets/icons/" + root.icon + ".svg"
            sourceSize.width: root.size
            sourceSize.height: root.size

            // Cached: many buttons show the same SVGs.
            asynchronous: true
            cache: true
        }
    }

    Binding {
        target: loader.item
        property: "color"
        value: root.color
        when: root.visible && loader.item !== null
        restoreMode: Binding.RestoreNone
    }
}
