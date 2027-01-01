import QtQuick
import Quickshell
import Quickshell.Wayland
import qs.core
import qs.services

// A window over the whole screen with the desktop dimmed behind it: the power
// menu, the shortcuts, the password, what to share. What goes in it comes and
// goes as the style moves (AnimTokens.overlayScale and overlayRise), by itself:
// Hyprland is told not to (decoration.lua), and river can't.
//
//     OverlayLoader {
//         opened: ShellState.powerMenuOpened
//         PowerMenu {}      // an OverlayWindow { opened: the same ... }
//     }
PanelWindow {
    id: root

    property bool opened: false
    // Off for what has nothing left to show once it is closed.
    property bool animateClose: true
    // Until it has gone: it can't be unloaded before.
    readonly property bool showing: opened || animateClose && motion.offset < 1
    readonly property real uiScale: Theme.scaleFor(screen)
    default property alias content: body.data

    // A click next to what is in it.
    signal clickedOutside

    visible: showing
    color: "transparent"
    exclusionMode: ExclusionMode.Ignore

    WlrLayershell.namespace: "nisfere-shell" // for the rules in decoration.lua
    WlrLayershell.layer: WlrLayer.Overlay
    // On its way out it is in nobody's way.
    WlrLayershell.keyboardFocus: opened ? WlrKeyboardFocus.Exclusive : WlrKeyboardFocus.None
    mask: opened ? null : _nothing
    anchors {
        top: true
        bottom: true
        left: true
        right: true
    }

    property Region _nothing: Region {}

    OpenCloseOffset {
        id: motion
        // Not before it is on the screen, or the start would be missed.
        opened: root.opened && root.backingWindowVisible
        animType: Anim.Overlay
    }

    TileBackground {
        anchors.fill: parent
        opacity: 1 - motion.offset
        strength: 0.65 // the desktop stays visible in every style
        Rectangle {
            anchors.fill: parent
            color: Theme.scrim
            opacity: 0.4
        }
    }
    MouseArea {
        anchors.fill: parent
        onClicked: root.clickedOutside()
    }

    Item {
        id: body
        anchors.fill: parent
        opacity: 1 - motion.offset
        scale: 1 - (1 - AnimTokens.overlayScale) * motion.offset
        transform: Translate {
            y: root.height * AnimTokens.overlayRise * motion.offset
        }
    }
}
