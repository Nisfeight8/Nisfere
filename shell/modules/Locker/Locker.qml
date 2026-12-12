import QtQuick
import Quickshell
import Quickshell.Wayland
import qs.services

Scope {
    id: root

    // The password was right: the surfaces fade back to the wallpaper
    // before the session is released.
    property bool unlocking: false

    Connections {
        target: LockerService
        function onUnlocked() {
            root.unlocking = true;
            releaseTimer.restart();
        }
    }

    // A timer rather than the end of the animation: whatever happens to
    // the surfaces, a correct password must unlock.
    Timer {
        id: releaseTimer
        interval: 400
        onTriggered: {
            ShellState.isLocked = false;
            root.unlocking = false;
        }
    }

    WlSessionLock {
        locked: ShellState.isLocked

        WlSessionLockSurface {
            id: surface
            color: "black"

            LockContent {
                anchors.fill: parent
                focus: true
                screen: surface.screen
                unlocking: root.unlocking
            }
        }
    }
}
