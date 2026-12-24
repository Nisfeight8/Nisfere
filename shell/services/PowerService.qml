pragma Singleton
import Quickshell

// System power actions — reboot/suspend/poweroff via systemd, logout via
// hyprshutdown, lock by the shell itself. Quickshell.execDetached is
// fire-and-forget (no stdout/lifecycle to track, unlike Process), which
// is all any of these need — the shell doesn't stick around to see the
// result anyway. Adjust the commands below if your setup needs
// something else.
Singleton {
    id: root

    function reboot() {
        Quickshell.execDetached(["systemctl", "reboot"]);
    }

    function suspend() {
        Quickshell.execDetached(["systemctl", "suspend"]);
    }

    function poweroff() {
        Quickshell.execDetached(["systemctl", "poweroff"]);
    }

    function lock() {
        // Straight to the shell's own lock; `loginctl lock-session` gets
        // here too, through LockGuard.
        ShellState.isLocked = true;
    }

    function logout() {
        Quickshell.execDetached(["hyprshutdown"]);
    }
}
