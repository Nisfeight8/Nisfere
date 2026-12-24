pragma Singleton
import QtQuick
import Quickshell
import Quickshell.Services.UPower

// Warns while the battery runs down: once when it gets low, once more when
// it gets critical (that one stays until dismissed), and can turn Power
// Saver on at the low mark. Plugging in takes the warnings away and puts
// back the profile it had, unless it was changed since.
//
// The last step is UPower's own: at its PercentageAction (2% by default,
// /etc/UPower/UPower.conf) it sleeps or powers off, and LockGuard locks first.
//
// Shell settings: batteryLowPercent (20), batteryCriticalPercent (10),
// batteryAutoSaver (on).
Singleton {
    id: root

    readonly property var lowChoices: [10, 15, 20, 25, 30, 35, 40]
    readonly property var criticalChoices: [3, 5, 7, 10, 15]

    readonly property int lowPercent: ThemeState.shell.batteryLowPercent ?? 20
    // Always under the low mark, so there are two steps.
    readonly property int criticalPercent: Math.min(ThemeState.shell.batteryCriticalPercent ?? 10, lowPercent - 1)
    readonly property bool autoSaver: ThemeState.shell.batteryAutoSaver ?? true

    // Only once UPower has a real reading: before that the level reads 0.
    readonly property bool _known: BatteryService.hasBattery && (BatteryService.displayDev?.ready ?? false) && BatteryService.percentage > 0
    readonly property bool _onBattery: _known && UPower.onBattery
    readonly property int _level: BatteryService.percentage

    // 0 nothing said yet, 1 warned low, 2 warned critical.
    property int _stage: 0
    // The profile before Power Saver was turned on here; -1 when it wasn't.
    property int _profileBefore: -1

    on_OnBatteryChanged: _check()
    on_LevelChanged: _check()
    onLowPercentChanged: _check()
    onCriticalPercentChanged: _check()

    function _check() {
        if (!_known)
            return;
        if (!_onBattery) {
            _pluggedIn();
            return;
        }
        if (_level <= criticalPercent && _stage < 2) {
            _stage = 2;
            _saver();
            _notify("Battery critical", _level + "% left. Plug in now: the computer goes to sleep when it runs out.", "battery-caution", "critical");
        } else if (_level <= lowPercent && _stage < 1) {
            _stage = 1;
            const saved = _saver();
            _notify("Battery low", _level + "% left." + (saved ? " Power Saver is on until you plug in." : ""), "battery-low", "normal");
        }
    }

    // Turns Power Saver on, if wanted and not on already. True when it is on.
    function _saver() {
        if (PowerProfiles.profile === PowerProfile.PowerSaver)
            return _profileBefore !== -1;
        if (!autoSaver)
            return false;
        _profileBefore = PowerProfiles.profile;
        PowerProfiles.profile = PowerProfile.PowerSaver;
        return true;
    }

    function _pluggedIn() {
        if (_stage > 0)
            _dismiss();
        _stage = 0;
        // Back to what it was, unless someone picked another profile since.
        if (_profileBefore !== -1 && PowerProfiles.profile === PowerProfile.PowerSaver)
            PowerProfiles.profile = _profileBefore;
        _profileBefore = -1;
    }

    // One battery warning at a time: a new one, or plugging in, takes the
    // earlier one away.
    function _dismiss() {
        NotificationService.dismissMany(NotificationService.notifications.filter(n => n.nAppName === "Nisfere" && (n.nSummary ?? "").startsWith("Battery ")));
    }
    function _notify(title, body, icon, urgency) {
        _dismiss();
        if (PowerProfiles.profile === PowerProfile.PowerSaver)
            InternalNotificationService.send(title, body, icon, urgency);
        else
            InternalNotificationService.sendWithActions(title, body, icon, urgency, [
                {
                    id: "saver",
                    label: "Power Saver",
                    command: ["powerprofilesctl", "set", "power-saver"]
                }
            ]);
    }
}
