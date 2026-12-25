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
        id: sessionLock
        locked: ShellState.isLocked
        // LockGuard waits for this before letting the computer sleep.
        onSecureChanged: ShellState.lockSecure = secure

        WlSessionLockSurface {
            id: surface
            color: "black" // style-check: ok until the lock screen draws

            LockContent {
                anchors.fill: parent
                focus: true
                screen: surface.screen
                unlocking: root.unlocking
            }
        }
    }
}
