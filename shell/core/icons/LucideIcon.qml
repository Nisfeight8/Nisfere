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
Item {
    id: root

    property string icon: "activity"
    property int size: 24
    property color color: "white"

    implicitWidth: size
    implicitHeight: size

    IconImage {
        id: image
        anchors.fill: parent
        source: root.icon ? Quickshell.shellDir + "/assets/icons/" + root.icon + ".svg" : ""
        sourceSize.width: root.size
        sourceSize.height: root.size

        // Cached: many buttons show the same SVGs.
        asynchronous: true
        cache: true
    }

    Binding {
        target: image
        property: "color"
        value: root.color
        when: root.visible && root.icon !== ""
        restoreMode: Binding.RestoreNone
    }
}
