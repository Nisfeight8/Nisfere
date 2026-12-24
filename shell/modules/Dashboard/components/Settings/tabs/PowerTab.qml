import QtQuick
import QtQuick.Layouts
import QtQuick.Controls
import qs.core
import qs.services

// When the computer locks, turns its screens off and sleeps by itself, and
// what holds that back. The work is done by IdleService and LockGuard.
Item {
    id: root
    property real uiScale: 1.0

    function _minutes(m) {
        if (m === 0)
            return "Never";
        if (m >= 60 && m % 60 === 0)
            return (m / 60) + (m === 60 ? " hour" : " hours");
        return m + " min";
    }
    // The choice nearest to a saved value, so any number finds its place.
    function _indexOf(choices, value) {
        let best = 0;
        for (let i = 1; i < choices.length; i++)
            if (Math.abs(choices[i] - value) < Math.abs(choices[best] - value))
                best = i;
        return best;
    }

    readonly property var _timers: [
        {
            key: "idleLockMinutes",
            title: "Lock the screen",
            icon: "lock",
            choices: IdleService.lockChoices,
            value: IdleService.lockMinutes
        },
        {
            key: "idleScreenOffMinutes",
            title: "Turn the screens off",
            icon: "monitor-off",
            choices: IdleService.screenOffChoices,
            value: IdleService.screenOffMinutes
        },
        {
            key: "idleSuspendMinutes",
            title: "Suspend",
            icon: "moon",
            choices: IdleService.suspendChoices,
            value: IdleService.suspendMinutes
        }
    ]

    readonly property var _switches: [
        {
            key: "idleLockBeforeSleep",
            title: "Lock before sleeping",
            hint: "However it goes to sleep: by itself, from the power menu or the lid",
            on: LockGuard.lockBeforeSleep
        },
        {
            key: "idleKeepAwakeForMedia",
            title: "Stay awake while media plays",
            hint: "Music or a video playing holds all three back",
            on: IdleService.keepAwakeForMedia
        },
        {
            key: "idleSuspendOnAC",
            title: "Suspend when plugged in",
            hint: "Off: it only sleeps by itself on battery",
            on: IdleService.suspendOnAC
        }
    ]

    readonly property var _batteryLevels: [
        {
            key: "batteryLowPercent",
            title: "Warn when low",
            icon: "battery-low",
            percent: true,
            choices: BatteryAlerts.lowChoices,
            value: BatteryAlerts.lowPercent
        },
        {
            key: "batteryCriticalPercent",
            title: "Warn when critical",
            icon: "battery-warning",
            percent: true,
            choices: BatteryAlerts.criticalChoices,
            value: BatteryAlerts.criticalPercent
        }
    ]
    readonly property var _batterySwitches: [
        {
            key: "batteryAutoSaver",
            title: "Power Saver when low",
            hint: "Back to the profile it had once you plug in",
            on: BatteryAlerts.autoSaver
        }
    ]

    // One row with a slider over a list of choices, and one with a switch;
    // both read their modelData from the lists above.
    Component {
        id: sliderRow

        ColumnLayout {
            id: timer
            required property var modelData
            readonly property int _chosen: modelData.choices[Math.round(slider.value)]
            Layout.fillWidth: true
            Layout.leftMargin: 20 * root.uiScale
            Layout.rightMargin: 20 * root.uiScale
            spacing: 4 * root.uiScale

            RowLayout {
                Layout.fillWidth: true
                spacing: 10 * root.uiScale

                LucideIcon {
                    icon: timer.modelData.icon
                    size: 18 * root.uiScale
                    color: timer._chosen > 0 ? Theme.selected : Theme.foreground
                    opacity: timer._chosen > 0 ? 1 : 0.5
                }
                Text {
                    Layout.fillWidth: true
                    text: timer.modelData.title
                    color: Theme.foreground
                    font.family: Theme.fontName
                    font.pixelSize: Theme.fontBody * root.uiScale
                }
                Text {
                    text: timer.modelData.percent ? timer._chosen + "%" : root._minutes(timer._chosen)
                    color: Theme.selected
                    font.family: Theme.fontName
                    font.pixelSize: Theme.fontBody * root.uiScale
                    font.bold: true
                }
            }
            CustomSlider {
                id: slider
                Layout.fillWidth: true
                uiScale: root.uiScale
                from: 0
                to: timer.modelData.choices.length - 1
                stepSize: 1
                snapMode: Slider.SnapAlways
                value: root._indexOf(timer.modelData.choices, timer.modelData.value)
                onMoved: ThemeActions.setSettingDebounced(timer.modelData.key, timer._chosen, "shell")
            }
        }
    }

    Component {
        id: switchRow

        RowLayout {
            id: toggle
            required property var modelData
            Layout.fillWidth: true
            Layout.leftMargin: 20 * root.uiScale
            Layout.rightMargin: 20 * root.uiScale
            spacing: 12 * root.uiScale

            ColumnLayout {
                Layout.fillWidth: true
                spacing: 2 * root.uiScale
                Text {
                    text: toggle.modelData.title
                    color: Theme.foreground
                    font.family: Theme.fontName
                    font.pixelSize: Theme.fontBody * root.uiScale
                }
                Text {
                    Layout.fillWidth: true
                    text: toggle.modelData.hint
                    color: Theme.foreground
                    wrapMode: Text.WordWrap
                    font.family: Theme.fontName
                    font.pixelSize: Theme.fontCaption * root.uiScale
                    opacity: 0.5
                }
            }
            ToggleSwitch {
                checked: toggle.modelData.on
                uiScale: root.uiScale
                onToggled: ThemeActions.setSetting(toggle.modelData.key, !checked, "shell")
            }
        }
    }

    CustomScrollView {
        anchors.fill: parent
        clip: true
        uiScale: root.uiScale

        ColumnLayout {
            width: parent.width
            spacing: 18 * root.uiScale

            Item {
                Layout.fillWidth: true
                Layout.preferredHeight: 4 * root.uiScale
            }

            ColumnLayout {
                Layout.fillWidth: true
                Layout.leftMargin: 20 * root.uiScale
                Layout.rightMargin: 20 * root.uiScale
                spacing: 2 * root.uiScale

                Text {
                    text: "When Idle"
                    color: Theme.foreground
                    font.family: Theme.fontName
                    font.pixelSize: Theme.fontBody * root.uiScale
                    font.bold: true
                }
                Text {
                    Layout.fillWidth: true
                    text: "Each one counts from the last key press or mouse move. Apps that ask to stay awake, like a video or a game, hold them back."
                    color: Theme.foreground
                    wrapMode: Text.WordWrap
                    font.family: Theme.fontName
                    font.pixelSize: Theme.fontCaption * root.uiScale
                    opacity: 0.5
                }
            }

            Repeater {
                model: root._timers
                delegate: sliderRow
            }

            InfoDivider {
                Layout.leftMargin: 20 * root.uiScale
                Layout.rightMargin: 20 * root.uiScale
            }

            Repeater {
                model: root._switches
                delegate: switchRow
            }

            // ── Battery, on computers that have one ──────────────
            InfoDivider {
                visible: BatteryService.hasBattery
                Layout.leftMargin: 20 * root.uiScale
                Layout.rightMargin: 20 * root.uiScale
            }

            ColumnLayout {
                visible: BatteryService.hasBattery
                Layout.fillWidth: true
                Layout.leftMargin: 20 * root.uiScale
                Layout.rightMargin: 20 * root.uiScale
                spacing: 2 * root.uiScale

                Text {
                    text: "Battery"
                    color: Theme.foreground
                    font.family: Theme.fontName
                    font.pixelSize: Theme.fontBody * root.uiScale
                    font.bold: true
                }
                Text {
                    Layout.fillWidth: true
                    text: "A notification at each mark while it runs down; the critical one stays until dismissed, even in Do Not Disturb."
                    color: Theme.foreground
                    wrapMode: Text.WordWrap
                    font.family: Theme.fontName
                    font.pixelSize: Theme.fontCaption * root.uiScale
                    opacity: 0.5
                }
            }

            Repeater {
                model: BatteryService.hasBattery ? root._batteryLevels : []
                delegate: sliderRow
            }

            Repeater {
                model: BatteryService.hasBattery ? root._batterySwitches : []
                delegate: switchRow
            }

            Item {
                Layout.fillWidth: true
                Layout.preferredHeight: 10 * root.uiScale
            }
        }
    }
}
