import QtQuick
import QtQuick.Layouts
import QtQuick.Controls
import qs.core
import qs.services

Item {
    id: root
    property real uiScale: 1.0

    readonly property var hypr: ThemeState.hyprland
    // Nisfere's own window manager has one layout, and river neither blurs nor
    // fades windows: what it can't do doesn't show there.
    readonly property bool onHyprland: Compositor.onHyprland

    function _debouncedSet(key, value) {
        ThemeActions.setSettingDebounced(key, value, "hyprland");
    }

    SettingsPage {
        anchors.fill: parent
        uiScale: root.uiScale

        // ── Layout ───────────────────────────────────────────
        SettingsSection {
            visible: root.onHyprland
            uiScale: root.uiScale
            title: "Window Layout"

            GridLayout {
                Layout.fillWidth: true
                columns: 2
                columnSpacing: 14 * root.uiScale
                rowSpacing: 14 * root.uiScale
                uniformCellWidths: true

                Repeater {
                    model: WindowLayouts.names

                    LayoutPreview {
                        required property string modelData
                        Layout.fillWidth: true
                        name: modelData
                        uiScale: root.uiScale
                    }
                }
            }
        }

        SettingsSection {
            visible: !root.onHyprland
            uiScale: root.uiScale
            title: "Window Layout"

            SettingSlider {
                id: anchorSlider
                uiScale: root.uiScale
                title: "Anchor Width"
                valueText: Math.round(anchorSlider.current * 100) + "%"
                from: 0.2
                to: 0.8
                stepSize: 0.05
                value: root.hypr.anchorWidth ?? 0.5
                onMoved: root._debouncedSet("anchorWidth", Math.round(value * 100) / 100)
            }
        }

        // ── Gaps ─────────────────────────────────────────────
        SettingsSection {
            uiScale: root.uiScale
            title: "Gaps"

            SettingSlider {
                id: workspaceGapsSlider
                uiScale: root.uiScale
                title: "Workspace Gaps"
                unit: "px"
                from: 0
                to: 100
                stepSize: 2
                value: root.hypr.workspaceGaps ?? 20
                onMoved: root._debouncedSet("workspaceGaps", Math.round(value))
            }
            SettingSlider {
                id: gapsInSlider
                uiScale: root.uiScale
                title: "Window Gaps (Inner)"
                unit: "px"
                from: 0
                to: 30
                stepSize: 1
                value: root.hypr.windowGapsIn ?? 6
                onMoved: root._debouncedSet("windowGapsIn", Math.round(value))
            }
            SettingSlider {
                id: gapsOutSlider
                uiScale: root.uiScale
                title: "Window Gaps (Outer)"
                unit: "px"
                from: 0
                to: 50
                stepSize: 2
                value: root.hypr.windowGapsOut ?? 20
                onMoved: root._debouncedSet("windowGapsOut", Math.round(value))
            }
        }

        // ── Borders ──────────────────────────────────────────
        SettingsSection {
            uiScale: root.uiScale
            title: "Borders"

            SettingSlider {
                id: borderSizeSlider
                uiScale: root.uiScale
                title: "Border Size"
                unit: "px"
                from: 0
                to: 10
                stepSize: 1
                value: root.hypr.windowBorderSize ?? 2
                onMoved: root._debouncedSet("windowBorderSize", Math.round(value))
            }
        }

        // ── Opacity ──────────────────────────────────────────
        SettingsSection {
            visible: root.onHyprland
            uiScale: root.uiScale
            title: "Opacity"

            SettingSlider {
                id: opacityActiveSlider
                uiScale: root.uiScale
                title: "Active Window"
                valueText: opacityActiveSlider.current.toFixed(2)
                // Lower values make windows practically invisible.
                from: 0.3
                to: 1.0
                value: root.hypr.opacityActive ?? 0.95
                onMoved: root._debouncedSet("opacityActive", value)
            }
            SettingSlider {
                id: opacityInactiveSlider
                uiScale: root.uiScale
                title: "Inactive Window"
                valueText: opacityInactiveSlider.current.toFixed(2)
                // Lower values make windows practically invisible.
                from: 0.3
                to: 1.0
                value: root.hypr.opacityInactive ?? 0.85
                onMoved: root._debouncedSet("opacityInactive", value)
            }
            SettingSlider {
                id: opacityFullscreenSlider
                uiScale: root.uiScale
                title: "Fullscreen Window"
                valueText: opacityFullscreenSlider.current.toFixed(2)
                // Lower values make windows practically invisible.
                from: 0.3
                to: 1.0
                value: root.hypr.opacityFullscreen ?? 1.0
                onMoved: root._debouncedSet("opacityFullscreen", value)
            }
        }

        // ── Blur ─────────────────────────────────────────────
        SettingsSection {
            visible: root.onHyprland
            uiScale: root.uiScale

            SettingRow {
                uiScale: root.uiScale
                title: "Blur"
                ToggleSwitch {
                    checked: root.hypr.blurEnabled ?? true
                    uiScale: root.uiScale
                    onToggled: ThemeActions.setSetting("blurEnabled", !checked, "hyprland")
                }
            }
            ColumnLayout {
                Layout.fillWidth: true
                spacing: 14 * root.uiScale
                enabled: root.hypr.blurEnabled ?? true
                opacity: enabled ? 1.0 : 0.4

                SettingSlider {
                    id: blurSizeSlider
                    uiScale: root.uiScale
                    title: "Blur Size"
                    from: 0
                    to: 20
                    stepSize: 1
                    value: root.hypr.blurSize ?? 8
                    onMoved: root._debouncedSet("blurSize", Math.round(value))
                }

                SettingSlider {
                    id: blurPassesSlider
                    uiScale: root.uiScale
                    title: "Blur Passes"
                    from: 1
                    to: 5
                    stepSize: 1
                    value: root.hypr.blurPasses ?? 3
                    onMoved: root._debouncedSet("blurPasses", Math.round(value))
                }

                SettingRow {
                    uiScale: root.uiScale
                    title: "Blur Popups"
                    ToggleSwitch {
                        checked: root.hypr.blurPopups ?? true
                        uiScale: root.uiScale
                        onToggled: ThemeActions.setSetting("blurPopups", !checked, "hyprland")
                    }
                }
            }
        }

        // ── Shadow ───────────────────────────────────────────
        SettingsSection {
            uiScale: root.uiScale

            SettingRow {
                uiScale: root.uiScale
                title: "Shadow"
                ToggleSwitch {
                    checked: root.hypr.shadowEnabled ?? true
                    uiScale: root.uiScale
                    onToggled: ThemeActions.setSetting("shadowEnabled", !checked, "hyprland")
                }
            }
            SettingSlider {
                id: glowSlider
                uiScale: root.uiScale
                title: "Window Glow"
                valueText: glowSlider.current > 0 ? Math.round(glowSlider.current) + "px" : "Off"
                from: 0
                to: 40
                stepSize: 1
                value: root.hypr.windowGlow ?? 0
                onMoved: root._debouncedSet("windowGlow", Math.round(value))
            }
            ColumnLayout {
                Layout.fillWidth: true
                spacing: 14 * root.uiScale
                enabled: root.hypr.shadowEnabled ?? true
                opacity: enabled ? 1.0 : 0.4

                SettingSlider {
                    id: shadowOffsetSlider
                    uiScale: root.uiScale
                    title: "Hard Shadow"
                    valueText: shadowOffsetSlider.current > 0 ? Math.round(shadowOffsetSlider.current) + "px" : "Off"
                    from: 0
                    to: 20
                    stepSize: 1
                    value: root.hypr.shadowOffset ?? 0
                    onMoved: root._debouncedSet("shadowOffset", Math.round(value))
                }

                SettingSlider {
                    id: shadowRangeSlider
                    enabled: !(root.hypr.shadowOffset > 0)
                    opacity: enabled ? 1 : 0.4
                    uiScale: root.uiScale
                    title: "Shadow Range"
                    unit: "px"
                    from: 0
                    to: 50
                    stepSize: 1
                    value: root.hypr.shadowRange ?? 15
                    onMoved: root._debouncedSet("shadowRange", Math.round(value))
                }

                SettingSlider {
                    id: shadowPowerSlider
                    enabled: !(root.hypr.shadowOffset > 0)
                    opacity: enabled ? 1 : 0.4
                    uiScale: root.uiScale
                    title: "Shadow Render Power"
                    from: 1
                    to: 4
                    stepSize: 1
                    value: root.hypr.shadowRenderPower ?? 4
                    onMoved: root._debouncedSet("shadowRenderPower", Math.round(value))
                }
            }
        }

        // ── Games ────────────────────────────────────────────
        SettingsSection {
            visible: Compositor.canTear
            uiScale: root.uiScale
            title: "Games"

            SettingRow {
                uiScale: root.uiScale
                title: "Tearing"
                description: "Fullscreen games answer sooner, but the picture can look torn. Turn off VSync in the game too"
                ToggleSwitch {
                    checked: root.hypr.gameTearing ?? false
                    uiScale: root.uiScale
                    onToggled: ThemeActions.setSetting("gameTearing", !checked, "hyprland")
                }
            }
        }

        // ── Cursor ───────────────────────────────────────────
        SettingsSection {
            uiScale: root.uiScale
            title: "Cursor"
            description: "The theme is picked for contrast with the current mode"

            InfoRow {
                Layout.fillWidth: true
                label: "Cursor Theme"
                value: root.hypr.cursorTheme ?? "—"
                uiScale: root.uiScale
            }
            SettingSlider {
                id: cursorSizeSlider
                uiScale: root.uiScale
                title: "Cursor Size"
                from: 16
                to: 48
                stepSize: 4
                value: root.hypr.cursorSize ?? 24
                onMoved: root._debouncedSet("cursorSize", Math.round(value))
            }
        }
    }
}
