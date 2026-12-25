import QtQuick
import qs.core

// Something that floats over the screen on its own (a panel, the bar's
// island, the OSD, a notification, a toolbar): the background, the style's
// outline and corners, and the light or the shadow the style puts around
// it. What goes inside sits in a body that clipContent can clip, so the
// light and the shadow stay outside the cut.
// Usage: Surface { clipContent: true; ColumnLayout { ... } }
Rectangle {
    id: root

    property bool clipContent: false
    // To the other side where there is no room for the hard shadow.
    property bool shadowToLeft: false
    property bool shadowUpwards: false
    default property alias content: body.data

    radius: Theme.radius
    color: Theme.background
    border.width: Theme.widgetBorderWidth
    border.color: Theme.borderColor

    Glow {
        radius: root.radius
        surface: true
    }
    HardShadow {
        radius: root.radius
        toLeft: root.shadowToLeft
        upwards: root.shadowUpwards
    }

    Item {
        id: body
        anchors.fill: parent
        clip: root.clipContent
    }
}
