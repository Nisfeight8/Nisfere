import QtQuick
import QtQuick.Layouts
import qs.core
import qs.services

// Where the shell sits: its layout on the screen, the bar and the panels.
Item {
    id: root
    property real uiScale: 1.0

    readonly property var shared: ThemeState.shared
    readonly property var shell: ThemeState.shell

    function _debouncedSet(key, value, scope) {
        ThemeActions.setSettingDebounced(key, value, scope);
    }

    SettingsPage {
        anchors.fill: parent
        uiScale: root.uiScale

        // ── Shell layout (shell scope) ───────────────────────
        SettingsSection {
            uiScale: root.uiScale
            title: "Shell Layout"

            GridLayout {
                Layout.fillWidth: true
                columns: 2
                columnSpacing: 14 * root.uiScale
                rowSpacing: 14 * root.uiScale
                uniformCellWidths: true

                Repeater {
                    model: ScreenLayouts.names

                    ScreenLayoutPreview {
                        required property string modelData
                        Layout.fillWidth: true
                        name: modelData
                        uiScale: root.uiScale
                    }
                }
            }
            SettingRow {
                uiScale: root.uiScale
                title: "Floating Bar"
                description: "Separate islands and panels, without the frame around the screen"
                ToggleSwitch {
                    checked: Theme.floatingBar
                    uiScale: root.uiScale
                    onToggled: ThemeActions.setFloatingBar(!checked)
                }
            }
            SettingRow {
                uiScale: root.uiScale
                title: "Song in the Bar"
                description: "What's playing, next to the clock, in a bar across the screen"
                ToggleSwitch {
                    checked: root.shell.barShowSong ?? false
                    uiScale: root.uiScale
                    onToggled: ThemeActions.setSetting("barShowSong", !checked, "shell")
                }
            }
            SettingSlider {
                id: barHeightSlider
                uiScale: root.uiScale
                title: "Bar Height"
                unit: "px"
                from: 30
                to: 80
                stepSize: 1
                value: root.shell.barHeight ?? 50
                onMoved: root._debouncedSet("barHeight", Math.round(value), "shell")
            }
            SettingSlider {
                id: screenBorderSlider
                uiScale: root.uiScale
                title: Theme.floatingBar ? "Gap Around Panels" : "Screen Border Size"
                unit: "px"
                from: 1
                to: 20
                stepSize: 1
                value: root.shell.screenBorderSize ?? 10
                onMoved: root._debouncedSet("screenBorderSize", Math.round(value), "shell")
            }
            SettingSlider {
                id: widgetOpacitySlider
                uiScale: root.uiScale
                title: "Widget Opacity"
                valueText: widgetOpacitySlider.current.toFixed(2)
                from: 0.0
                to: 1.0
                value: root.shell.widgetOpacity ?? 1.0
                onMoved: ThemeActions.setOpacity(value)
            }
        }
    }
}
