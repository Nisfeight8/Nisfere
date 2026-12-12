import QtQuick
import Quickshell
import qs.modules.ScreenBorder
import qs.modules.PowerMenu
import qs.modules.Locker
import qs.modules.AreaPicker
import qs.modules.IpcHandlers

import qs.services
import qs.core

ShellRoot {
    id: root
    property var _internalNotif: InternalNotificationService

    IpcHandlers {}

    AreaPicker {}
    ScreenBorder {}

    LazyLoader {
        id: powerMenuLoader

        activeAsync: ShellState.powerMenuOpened
        PowerMenu {}
    }

    // Always instantiated: a lazily loaded Locker missed the lock signal
    // that created it, so PAM wasn't started on the first lock. The lock
    // surfaces themselves only exist while the session is locked.
    Locker {}

    Connections {
        target: ShellState

        function onIsLockedChanged() {
            if (ShellState.isLocked)
                LockerService.start();
            else
                LockerService.stop();
        }
    }

    property var _desktopEntryWarmup: DesktopEntryService
    // Loaded at startup to restore the saved night light state.
    property var _nightLight: NightLightService
}
