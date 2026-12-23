import QtQuick
import Quickshell
import Quickshell.Wayland
import qs.services

// A see-through layer over the wallpaper and under the windows, as big as
// the screen: only what reaches the bare desktop lands on it. A right
// click there opens the desktop's menu (see DesktopMenu); any other click
// closes it. It never takes the keyboard.
PanelWindow {
    id: root

    color: "transparent"
    exclusionMode: ExclusionMode.Ignore
    anchors {
        top: true
        bottom: true
        left: true
        right: true
    }
    WlrLayershell.namespace: "nisfere-desktop"
    WlrLayershell.layer: WlrLayer.Bottom
    WlrLayershell.keyboardFocus: WlrKeyboardFocus.None

    MouseArea {
        anchors.fill: parent
        acceptedButtons: Qt.LeftButton | Qt.RightButton | Qt.MiddleButton
        onPressed: mouse => {
            if (mouse.button === Qt.RightButton && !ShellState.desktopEditing)
                ShellState.openDesktopMenu(root.screen.name, mouse.x, mouse.y);
            else
                ShellState.closeDesktopMenu();
        }
    }
}
