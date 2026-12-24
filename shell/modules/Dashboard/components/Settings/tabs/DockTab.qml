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

    // One app in a list: its icon and name, then buttons.
    component AppRow: RowLayout {
        id: row
        property string name: ""
        property string iconPath: ""
        property string note: ""
        default property alias buttons: buttonRow.data
        Layout.fillWidth: true
        Layout.leftMargin: 20 * root.uiScale
        Layout.rightMargin: 20 * root.uiScale
        spacing: 12 * root.uiScale

        Item {
            Layout.preferredWidth: 28 * root.uiScale
            Layout.preferredHeight: 28 * root.uiScale
            Image {
                anchors.fill: parent
                visible: row.iconPath !== ""
                source: row.iconPath
                sourceSize.width: 56
                sourceSize.height: 56
                fillMode: Image.PreserveAspectFit
                asynchronous: true
            }
            LucideIcon {
                anchors.centerIn: parent
                visible: row.iconPath === ""
                icon: "app-window"
                size: 20 * root.uiScale
                color: Theme.foreground
                opacity: 0.5
            }
        }
        ColumnLayout {
            Layout.fillWidth: true
            spacing: 0
            Text {
                Layout.fillWidth: true
                elide: Text.ElideRight
                text: row.name
                color: Theme.foreground
                font.family: Theme.fontName
                font.pixelSize: Theme.fontBody * root.uiScale
            }
            Text {
                visible: row.note !== ""
                text: row.note
                color: Theme.color1
                font.family: Theme.fontName
                font.pixelSize: Theme.fontCaption * root.uiScale
            }
        }
        Row {
            id: buttonRow
            spacing: 2 * root.uiScale
        }
    }

    CustomScrollView {
        anchors.fill: parent
        clip: true
        uiScale: root.uiScale

        ColumnLayout {
            width: parent.width
            spacing: 14 * root.uiScale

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
                    text: "Pinned Apps"
                    color: Theme.foreground
                    font.family: Theme.fontName
                    font.pixelSize: Theme.fontBody * root.uiScale
                    font.bold: true
                }
                Text {
                    Layout.fillWidth: true
                    text: "Always in the dock, in this order, open or not. Right-click an app in the dock to pin or unpin it there too."
                    color: Theme.foreground
                    wrapMode: Text.WordWrap
                    font.family: Theme.fontName
                    font.pixelSize: Theme.fontCaption * root.uiScale
                    opacity: 0.5
                }
            }

            Text {
                visible: DockApps.pins.length === 0
                Layout.leftMargin: 20 * root.uiScale
                text: "Nothing pinned yet: find apps below."
                color: Theme.foreground
                opacity: 0.5
                font.family: Theme.fontName
                font.pixelSize: Theme.fontBody * root.uiScale
            }

            Repeater {
                model: DockApps.pins
                delegate: AppRow {
                    id: pinRow
                    required property string modelData
                    required property int index
                    readonly property var entry: DockApps.entryOf(modelData)
                    name: entry ? entry.name : modelData
                    iconPath: DockApps.iconOf(entry)
                    note: entry ? "" : "Not installed"

                    IconButton {
                        icon: "chevron-up"
                        tooltipText: "Move up"
                        size: 30 * root.uiScale
                        enabled: pinRow.index > 0
                        opacity: enabled ? 1 : 0.3
                        onTapped: DockApps.move(pinRow.modelData, -1)
                    }
                    IconButton {
                        icon: "chevron-down"
                        tooltipText: "Move down"
                        size: 30 * root.uiScale
                        enabled: pinRow.index < DockApps.pins.length - 1
                        opacity: enabled ? 1 : 0.3
                        onTapped: DockApps.move(pinRow.modelData, 1)
                    }
                    IconButton {
                        icon: "x"
                        tooltipText: "Unpin"
                        size: 30 * root.uiScale
                        onTapped: DockApps.unpin(pinRow.modelData)
                    }
                }
            }

            // ── Adding ───────────────────────────────────────────
            SearchBar {
                id: search
                Layout.fillWidth: true
                Layout.leftMargin: 20 * root.uiScale
                Layout.rightMargin: 20 * root.uiScale
                placeholderText: "Find an app to pin…"
                uiScale: root.uiScale
            }
            Text {
                visible: search.text.trim() !== "" && root._addable.length === 0
                Layout.leftMargin: 20 * root.uiScale
                text: "No app to pin by that name"
                color: Theme.foreground
                opacity: 0.5
                font.family: Theme.fontName
                font.pixelSize: Theme.fontCaption * root.uiScale
            }
            Repeater {
                model: root._addable
                delegate: AppRow {
                    id: addRow
                    required property var modelData
                    name: modelData.name
                    iconPath: DockApps.iconOf(modelData)

                    IconButton {
                        icon: "plus"
                        tooltipText: "Pin to Dock"
                        size: 30 * root.uiScale
                        onTapped: DockApps.pin(addRow.modelData.id)
                    }
                }
            }

            InfoDivider {
                Layout.leftMargin: 20 * root.uiScale
                Layout.rightMargin: 20 * root.uiScale
            }

            RowLayout {
                Layout.fillWidth: true
                Layout.leftMargin: 20 * root.uiScale
                Layout.rightMargin: 20 * root.uiScale
                spacing: 12 * root.uiScale

                ColumnLayout {
                    Layout.fillWidth: true
                    spacing: 2 * root.uiScale
                    Text {
                        text: "Show open apps"
                        color: Theme.foreground
                        font.family: Theme.fontName
                        font.pixelSize: Theme.fontBody * root.uiScale
                    }
                    Text {
                        Layout.fillWidth: true
                        text: "Apps with a window open that aren't pinned, after the pinned ones"
                        color: Theme.foreground
                        wrapMode: Text.WordWrap
                        font.family: Theme.fontName
                        font.pixelSize: Theme.fontCaption * root.uiScale
                        opacity: 0.5
                    }
                }
                ToggleSwitch {
                    checked: DockApps.showRunning
                    uiScale: root.uiScale
                    onToggled: DockApps.setShowRunning(!checked)
                }
            }

            Item {
                Layout.fillWidth: true
                Layout.preferredHeight: 10 * root.uiScale
            }
        }
    }
}
