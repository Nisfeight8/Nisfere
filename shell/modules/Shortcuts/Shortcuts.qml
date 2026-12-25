pragma ComponentBehavior: Bound
import QtQuick
import QtQuick.Layouts
import Quickshell
import Quickshell.Wayland
import qs.core
import qs.services

// Every shortcut, as Hyprland has them (see Keybinds.qml). Changed keys
// show in the accent color; Edit goes to Settings > Shortcuts.
PanelWindow {
    id: win

    screen: Quickshell.screens.find(s => s.name === ShellState.activeScreenName) ?? Quickshell.screens[0]
    color: "transparent"
    exclusionMode: ExclusionMode.Ignore

    readonly property real uiScale: Theme.scaleFor(screen)
    Component.onCompleted: Keybinds.refresh()

    WlrLayershell.namespace: "nisfere-shell" // for the blur rule in decoration.lua
    WlrLayershell.layer: WlrLayer.Overlay
    WlrLayershell.keyboardFocus: WlrKeyboardFocus.Exclusive
    anchors {
        top: true
        bottom: true
        left: true
        right: true
    }

    Shortcut {
        sequence: "Escape"
        onActivated: ShellState.closeShortcuts()
    }

    readonly property var shown: Keybinds.filtered(search.text)
    readonly property int columnCount: 3
    // Each group goes to the shortest column so far.
    readonly property var columns: {
        const cols = [];
        const heights = [];
        for (let i = 0; i < columnCount; i++) {
            cols.push([]);
            heights.push(0);
        }
        for (const group of shown) {
            const i = heights.indexOf(Math.min(...heights));
            cols[i].push(group);
            heights[i] += group.rows.length + 2;
        }
        return cols;
    }

    GlassBackground {
        anchors.fill: parent
        strength: 0.65
        Rectangle {
            anchors.fill: parent
            color: Theme.mode === "light" ? "white" : "black"
            opacity: 0.4
        }
    }
    MouseArea {
        anchors.fill: parent
        onClicked: ShellState.closeShortcuts()
    }

    Item {
        id: panel
        anchors.centerIn: parent
        width: Math.min(1180 * win.uiScale, win.width - 80 * win.uiScale)
        height: Math.min(layout.implicitHeight + 48 * win.uiScale, win.height - 80 * win.uiScale)

        FloatingPanel {
            anchors.fill: parent
        }
        // Clicks on the panel don't close it.
        MouseArea {
            anchors.fill: parent
        }

        ColumnLayout {
            id: layout
            anchors.fill: parent
            anchors.margins: 24 * win.uiScale
            spacing: 18 * win.uiScale

            RowLayout {
                Layout.fillWidth: true
                spacing: 16 * win.uiScale

                Text {
                    Layout.fillWidth: true
                    text: "Shortcuts"
                    color: Theme.foreground
                    font.family: Theme.fontName
                    font.pixelSize: Theme.fontHeading * win.uiScale
                    font.bold: true
                }
                SearchBar {
                    id: search
                    Layout.preferredWidth: 260 * win.uiScale
                    placeholderText: "Filter…"
                    uiScale: win.uiScale
                    Component.onCompleted: input.forceActiveFocus()
                }
                TextButton {
                    compact: false
                    Layout.preferredWidth: 90 * win.uiScale
                    Layout.preferredHeight: 32 * win.uiScale
                    icon: "pencil"
                    label: "Edit"
                    tooltipText: "Change them in Settings"
                    uiScale: win.uiScale
                    onTapped: {
                        const screen = ShellState.activeScreenName;
                        ShellState.settingsTab = "shortcuts";
                        ShellState.closeShortcuts();
                        ShellState.openSettings(screen);
                    }
                }
                IconButton {
                    icon: "x"
                    size: 32 * win.uiScale
                    iconSize: 16 * win.uiScale
                    onTapped: ShellState.closeShortcuts()
                }
            }

            CustomScrollView {
                id: scroll
                Layout.fillWidth: true
                Layout.fillHeight: true
                Layout.preferredHeight: columnsRow.implicitHeight
                uiScale: win.uiScale

                RowLayout {
                    id: columnsRow
                    width: scroll.width
                    spacing: 28 * win.uiScale

                    Repeater {
                        model: win.columns

                        delegate: ColumnLayout {
                            id: column
                            required property var modelData
                            Layout.fillWidth: true
                            Layout.preferredWidth: 1
                            Layout.alignment: Qt.AlignTop
                            spacing: 20 * win.uiScale

                            Repeater {
                                model: column.modelData

                                delegate: ColumnLayout {
                                    id: group
                                    required property var modelData
                                    Layout.fillWidth: true
                                    spacing: 6 * win.uiScale

                                    Text {
                                        text: group.modelData.name
                                        color: Theme.selected
                                        font.family: Theme.fontName
                                        font.pixelSize: Theme.fontCaption * win.uiScale
                                        font.bold: true
                                        font.capitalization: Font.AllUppercase
                                        font.letterSpacing: 1
                                    }

                                    Repeater {
                                        model: group.modelData.rows

                                        delegate: RowLayout {
                                            id: row
                                            required property var modelData
                                            Layout.fillWidth: true
                                            spacing: 8 * win.uiScale

                                            Text {
                                                Layout.fillWidth: true
                                                text: row.modelData.text
                                                color: Theme.foreground
                                                opacity: row.modelData.combos.every(c => c.off) ? 0.5 : 1
                                                elide: Text.ElideRight
                                                font.family: Theme.fontName
                                                font.pixelSize: Theme.fontBody * win.uiScale
                                            }

                                            Repeater {
                                                model: row.modelData.combos

                                                delegate: RowLayout {
                                                    id: combo
                                                    required property var modelData
                                                    required property int index
                                                    spacing: 3 * win.uiScale

                                                    Text {
                                                        visible: combo.index > 0
                                                        text: "or"
                                                        color: Theme.foreground
                                                        opacity: 0.5
                                                        font.family: Theme.fontName
                                                        font.pixelSize: Theme.fontCaption * win.uiScale
                                                        rightPadding: 3 * win.uiScale
                                                    }
                                                    Repeater {
                                                        model: combo.modelData.chips
                                                        delegate: KeyChip {
                                                            required property string modelData
                                                            label: modelData
                                                            uiScale: win.uiScale
                                                            accent: combo.modelData.changed && !combo.modelData.off
                                                            opacity: combo.modelData.off ? 0.5 : 1
                                                        }
                                                    }
                                                }
                                            }
                                        }
                                    }
                                }
                            }
                        }
                    }
                }
            }

            Text {
                Layout.alignment: Qt.AlignHCenter
                visible: win.shown.length === 0 && Keybinds.groups.length > 0
                text: "No shortcut matches"
                color: Theme.foreground
                opacity: 0.6
                font.family: Theme.fontName
                font.pixelSize: Theme.fontBody * win.uiScale
            }
        }
    }
}
