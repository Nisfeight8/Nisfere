//@ pragma IconTheme Papirus
// The icon theme is set here, not only in qtengine's config: Qt silently
// ignores the qtengine plugin after every Qt minor update until it is
// rebuilt, and without it most theme icons can't be found.
import QtQuick
import Quickshell
import qs.modules.ScreenBorder
import qs.modules.PowerMenu
import qs.modules.Shortcuts
import qs.modules.Locker
import qs.modules.PolkitDialog
import qs.modules.SharePicker
import qs.modules.AreaPicker
import qs.modules.Countdown
import qs.modules.ScreenshotEditor
import qs.modules.IpcHandlers

import qs.services
import qs.core

ShellRoot {
    id: root
    property var _internalNotif: InternalNotificationService

    IpcHandlers {}

    AreaPicker {}
    Countdown {}
    ScreenshotEditor {}
    ScreenBorder {}

    LazyLoader {
        id: powerMenuLoader

        activeAsync: ShellState.powerMenuOpened
        PowerMenu {}
    }

    LazyLoader {
        activeAsync: ShellState.shortcutsOpened
        Shortcuts {}
    }

    // Always instantiated: a lazily loaded Locker missed the lock signal
    // that created it, so PAM wasn't started on the first lock. The lock
    // surfaces themselves only exist while the session is locked.
    Locker {}

    // Asks for the password when an app needs root (pkexec, updates...).
    PolkitDialog {}

    // What to share when a program asks for the screen.
    SharePicker {}

    // Recording a shortcut's new keys (Shortcuts.qml) puts Hyprland in a
    // submap without shortcuts: if the shell went down meanwhile, back to
    // the normal ones.
    Component.onCompleted: Compositor.leaveSubmap("nisfere-capture")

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
    // Lock, screens off and suspend when idle, and the lock before sleep.
    property var _idle: IdleService
    property var _lockGuard: Compositor.nested ? null : LockGuard
    // Low and critical battery warnings, and Power Saver when low.
    property var _batteryAlerts: Compositor.nested ? null : BatteryAlerts
    // Pauses a video wallpaper while it can't be seen.
    property var _liveWallpaper: LiveWallpaper
}
