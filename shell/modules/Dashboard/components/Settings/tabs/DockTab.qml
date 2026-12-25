import QtQuick
import QtQuick.Layouts
import Quickshell
import qs.core
import qs.services

// The apps pinned to the dock, their order, and what else it shows. The
// work is done by DockApps.
Item {
    id: root
    property real uiScale: 1.0

    // Installed apps that can be pinned, by the filter.
    readonly property var _addable: {
        const query = search.text.trim().toLowerCase();
        if (query === "")
            return [];
        return DesktopEntries.applications.values.filter(e => !e.noDisplay && !DockApps.isPinned(e.id) && (e.name.toLowerCase().includes(query) || (e.genericName ?? "").toLowerCase().includes(query) || e.id.toLowerCase().includes(query))).sort((a, b) => a.name.localeCompare(b.name)).slice(0, 12);
    }

    SettingsPage {
        anchors.fill: parent
        uiScale: root.uiScale

        SettingsSection {
            uiScale: root.uiScale
            title: "Pinned Apps"
            description: "Always in the dock, in this order, open or not. Right-click an app in the dock to pin or unpin it there too."
            spacing: 8 * root.uiScale

            Text {
                visible: DockApps.pins.length === 0
                text: "Nothing pinned yet: find apps below."
                color: Theme.foreground
                opacity: 0.5
                font.family: Theme.fontName
                font.pixelSize: Theme.fontBody * root.uiScale
            }

            Repeater {
                model: DockApps.pins
                delegate: DockAppRow {
                    id: pinRow
                    required property string modelData
                    required property int index
                    readonly property var entry: DockApps.entryOf(modelData)
                    uiScale: root.uiScale
                    name: entry ? entry.name : modelData
                    iconPath: DockApps.iconOf(entry)
                    note: entry ? "" : "Not installed"

                    RowAction {
                        uiScale: root.uiScale
                        size: 30 * root.uiScale
                        icon: "chevron-up"
                        tooltipText: "Move up"
                        enabled: pinRow.index > 0
                        opacity: enabled ? 1 : 0.3
                        onTapped: DockApps.move(pinRow.modelData, -1)
                    }
                    RowAction {
                        uiScale: root.uiScale
                        size: 30 * root.uiScale
                        icon: "chevron-down"
                        tooltipText: "Move down"
                        enabled: pinRow.index < DockApps.pins.length - 1
                        opacity: enabled ? 1 : 0.3
                        onTapped: DockApps.move(pinRow.modelData, 1)
                    }
                    RowAction {
                        uiScale: root.uiScale
                        size: 30 * root.uiScale
                        icon: "pin-off"
                        tooltipText: "Unpin"
                        accent: Theme.color1
                        onTapped: DockApps.unpin(pinRow.modelData)
                    }
                }
            }

            // ── Adding ───────────────────────────────────────────
            SearchBar {
                id: search
                Layout.fillWidth: true
                Layout.topMargin: 6 * root.uiScale
                placeholderText: "Find an app to pin…"
                uiScale: root.uiScale
            }

            Text {
                visible: search.text.trim() !== "" && root._addable.length === 0
                text: "No app to pin by that name"
                color: Theme.foreground
                opacity: 0.5
                font.family: Theme.fontName
                font.pixelSize: Theme.fontCaption * root.uiScale
            }

            Repeater {
                model: root._addable
                delegate: DockAppRow {
                    id: addRow
                    required property var modelData
                    uiScale: root.uiScale
                    name: modelData.name
                    iconPath: DockApps.iconOf(modelData)

                    RowAction {
                        uiScale: root.uiScale
                        size: 30 * root.uiScale
                        icon: "pin"
                        tooltipText: "Pin to Dock"
                        onTapped: DockApps.pin(addRow.modelData.id)
                    }
                }
            }
        }

        SettingsSection {
            uiScale: root.uiScale

            SettingRow {
                uiScale: root.uiScale
                title: "Show open apps"
                description: "Apps with a window open that aren't pinned, after the pinned ones"
                ToggleSwitch {
                    checked: DockApps.showRunning
                    uiScale: root.uiScale
                    onToggled: DockApps.setShowRunning(!checked)
                }
            }
        }
    }
}
