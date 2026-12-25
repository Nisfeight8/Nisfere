pragma ComponentBehavior: Bound
import QtQuick
import QtQuick.Layouts
import qs.core
import qs.services

// Changing the shortcuts: click the keys of one to record new ones, turn
// it off, or take it back to its default. The work is done by Keybinds.qml.
Item {
    id: root
    property real uiScale: 1.0

    Component.onCompleted: Keybinds.refresh()
    Component.onDestruction: Keybinds.stopCapture()

    readonly property var shown: Keybinds.filtered(search.text)

    function _record(combo) {
        if (Keybinds.isCapturing(combo)) {
            Keybinds.stopCapture();
            return;
        }
        Keybinds.startCapture(combo);
        catcher.forceActiveFocus();
    }

    // Keys go here while new ones are recorded, before Settings' own
    // (Esc would close it, Tab would change the tab).
    Item {
        id: catcher
        Keys.onPressed: event => {
            if (Keybinds.capturing === null)
                return;
            event.accepted = true;
            Keybinds.captured(event);
            if (Keybinds.capturing === null)
                root.forceActiveFocus();
        }
    }
    Connections {
        target: Keybinds
        function onCapturingChanged() {
            if (Keybinds.capturing === null && catcher.activeFocus)
                root.forceActiveFocus();
        }
    }

    // Reset all asks twice.
    property bool _confirmReset: false
    Timer {
        id: _confirmTimeout
        interval: 4000
        onTriggered: root._confirmReset = false
    }

    ColumnLayout {
        anchors.fill: parent
        spacing: 12 * root.uiScale

        // ── Header: stays while the list scrolls ─────────────────────
        ColumnLayout {
            Layout.fillWidth: true
            Layout.leftMargin: 20 * root.uiScale
            Layout.rightMargin: 20 * root.uiScale
            Layout.topMargin: 4 * root.uiScale
            spacing: 10 * root.uiScale

            RowLayout {
                Layout.fillWidth: true
                spacing: 10 * root.uiScale

                ColumnLayout {
                    Layout.fillWidth: true
                    spacing: 2 * root.uiScale
                    Text {
                        text: "Shortcuts"
                        color: Theme.foreground
                        font.family: Theme.fontName
                        font.pixelSize: Theme.fontBody * root.uiScale
                        font.bold: true
                    }
                    Text {
                        Layout.fillWidth: true
                        text: {
                            const parts = [];
                            if (Keybinds.changedCount > 0)
                                parts.push(Keybinds.changedCount + " changed");
                            if (Keybinds.offCount > 0)
                                parts.push(Keybinds.offCount + " turned off");
                            return parts.length > 0 ? parts.join(", ") : "All on their default keys. Super + / shows them all.";
                        }
                        color: Theme.foreground
                        wrapMode: Text.WordWrap
                        font.family: Theme.fontName
                        font.pixelSize: Theme.fontCaption * root.uiScale
                        opacity: 0.5
                    }
                }
                TextButton {
                    compact: false
                    tone: Theme.color1
                    variant: root._confirmReset ? TextButton.Primary : TextButton.Plain
                    visible: Keybinds.changedCount + Keybinds.offCount > 0
                    label: root._confirmReset ? "Click again to reset" : "Reset all"
                    uiScale: root.uiScale
                    onTapped: {
                        if (root._confirmReset) {
                            root._confirmReset = false;
                            Keybinds.resetAll();
                        } else {
                            root._confirmReset = true;
                            _confirmTimeout.restart();
                        }
                    }
                }
            }

            SearchBar {
                id: search
                Layout.fillWidth: true
                placeholderText: "Filter shortcuts…"
                uiScale: root.uiScale
            }

            // What happened, or what to do now.
            Text {
                Layout.fillWidth: true
                text: Keybinds.message !== "" ? Keybinds.message : "Click the keys of a shortcut to change them"
                color: Keybinds.messageIsError ? Theme.color1 : Keybinds.capturing !== null ? Theme.selected : Theme.foreground
                opacity: Keybinds.message !== "" ? 1 : 0.5
                elide: Text.ElideRight
                font.family: Theme.fontName
                font.pixelSize: Theme.fontCaption * root.uiScale
                font.bold: Keybinds.capturing !== null
            }
        }

        // ── The list ─────────────────────────────────────────────────
        CustomScrollView {
            id: scroll
            Layout.fillWidth: true
            Layout.fillHeight: true
            clip: true
            uiScale: root.uiScale

            ColumnLayout {
                width: scroll.width
                spacing: 18 * root.uiScale

                Repeater {
                    model: root.shown

                    delegate: ColumnLayout {
                        id: group
                        required property var modelData
                        Layout.fillWidth: true
                        Layout.leftMargin: 20 * root.uiScale
                        Layout.rightMargin: 20 * root.uiScale
                        spacing: 4 * root.uiScale

                        Text {
                            text: group.modelData.name
                            color: Theme.selected
                            font.family: Theme.fontName
                            font.pixelSize: Theme.fontCaption * root.uiScale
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
                                Layout.minimumHeight: 32 * root.uiScale
                                spacing: 6 * root.uiScale

                                HoverHandler {
                                    id: rowHover
                                }

                                Text {
                                    Layout.fillWidth: true
                                    text: row.modelData.text
                                    color: Theme.foreground
                                    opacity: row.modelData.combos.every(c => c.off) ? 0.5 : 1
                                    elide: Text.ElideRight
                                    font.family: Theme.fontName
                                    font.pixelSize: Theme.fontBody * root.uiScale
                                }

                                Repeater {
                                    model: row.modelData.combos

                                    delegate: RowLayout {
                                        id: combo
                                        required property var modelData
                                        required property int index
                                        readonly property bool recording: Keybinds.isCapturing(modelData)
                                        spacing: 3 * root.uiScale

                                        Text {
                                            visible: combo.index > 0
                                            text: "or"
                                            color: Theme.foreground
                                            opacity: 0.5
                                            font.family: Theme.fontName
                                            font.pixelSize: Theme.fontCaption * root.uiScale
                                            rightPadding: 3 * root.uiScale
                                        }

                                        // The keys, as a button that records new ones.
                                        Rectangle {
                                            implicitWidth: keysRow.implicitWidth + (combo.modelData.editable ? 8 : 0) * root.uiScale
                                            implicitHeight: keysRow.implicitHeight + (combo.modelData.editable ? 6 : 0) * root.uiScale
                                            radius: Math.min(Theme.radiusSmall, 8) * root.uiScale
                                            color: combo.recording ? Theme.tint(Theme.background, Theme.selected, 0.2) : keysHover.hovered ? Theme.tint(Theme.background, Theme.selected, 0.1) : "transparent"
                                            border.width: combo.modelData.editable ? 1 : 0
                                            border.color: combo.recording || keysHover.hovered ? Theme.selected : Theme.borderColor

                                            Row {
                                                id: keysRow
                                                anchors.centerIn: parent
                                                spacing: 3 * root.uiScale

                                                Text {
                                                    visible: combo.recording
                                                    anchors.verticalCenter: parent.verticalCenter
                                                    height: 22 * root.uiScale
                                                    verticalAlignment: Text.AlignVCenter
                                                    leftPadding: 4 * root.uiScale
                                                    rightPadding: 4 * root.uiScale
                                                    text: "Press keys…"
                                                    color: Theme.selected
                                                    font.family: Theme.fontName
                                                    font.pixelSize: Theme.fontCaption * root.uiScale
                                                    font.bold: true
                                                }
                                                Repeater {
                                                    model: combo.recording ? [] : combo.modelData.chips
                                                    delegate: KeyChip {
                                                        required property string modelData
                                                        label: modelData
                                                        uiScale: root.uiScale
                                                        accent: combo.modelData.changed && !combo.modelData.off
                                                        opacity: combo.modelData.off ? 0.5 : 1
                                                    }
                                                }
                                            }
                                            HoverHandler {
                                                id: keysHover
                                                enabled: combo.modelData.editable
                                                cursorShape: Qt.PointingHandCursor
                                            }
                                            TapHandler {
                                                enabled: combo.modelData.editable
                                                onTapped: root._record(combo.modelData)
                                            }
                                        }

                                        IconButton {
                                            visible: combo.modelData.changed
                                            icon: "rotate-ccw"
                                            size: 24 * root.uiScale
                                            iconSize: 13 * root.uiScale
                                            tooltipText: combo.modelData.off ? "Turn back on" : "Back to the default keys"
                                            onTapped: Keybinds.resetCombo(combo.modelData)
                                        }
                                        IconButton {
                                            visible: combo.modelData.editable && !combo.modelData.off
                                            // Only on the row under the pointer, keeping its room.
                                            opacity: rowHover.hovered ? 1 : 0
                                            enabled: rowHover.hovered
                                            icon: "ban"
                                            size: 24 * root.uiScale
                                            iconSize: 13 * root.uiScale
                                            tooltipText: "Turn off"
                                            onTapped: Keybinds.turnOff(combo.modelData)
                                        }
                                    }
                                }
                            }
                        }
                    }
                }

                Text {
                    Layout.alignment: Qt.AlignHCenter
                    visible: root.shown.length === 0 && Keybinds.groups.length > 0
                    text: "No shortcut matches"
                    color: Theme.foreground
                    opacity: 0.6
                    font.family: Theme.fontName
                    font.pixelSize: Theme.fontBody * root.uiScale
                }
                Item {
                    Layout.preferredHeight: 8 * root.uiScale
                }
            }
        }
    }
}
