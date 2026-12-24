import QtQuick
import QtQuick.Layouts
import qs.core
import qs.services

FocusScope {
    id: root
    // Deliberately no anchors.fill on root — same reasoning as
    // ScreenshotPanel.qml: small, compact popup-style standalone
    // Dashboard component, sized to its own content, not stretched to
    // fill the whole panel.
    property real uiScale: 1.0
    implicitWidth: content.implicitWidth
    implicitHeight: content.implicitHeight

    readonly property var _modes: [
        {
            icon: "monitor",
            label: "Full screen",
            mode: "full"
        },
        {
            icon: "app-window",
            label: "Window",
            mode: "window"
        },
        {
            icon: "crop",
            label: "Area",
            mode: "area"
        },
    ]
    // After the modes, the settings: each press moves to the next value.
    readonly property var _audioSteps: [
        {
            value: "output",
            icon: "volume-2",
            label: "Computer"
        },
        {
            value: "input",
            icon: "mic",
            label: "Mic"
        },
        {
            value: "both",
            icon: "audio-lines",
            label: "Both"
        },
        {
            value: "none",
            icon: "volume-off",
            label: "No sound"
        },
    ]
    readonly property var _delaySteps: [
        {
            value: 0,
            icon: "timer-off",
            label: "No delay"
        },
        {
            value: 3,
            icon: "timer",
            label: "3 s delay"
        },
    ]
    readonly property var _settings: [
        Object.assign({
            next: () => ScreenRecordService.setAudio(root._after(root._audioSteps, ScreenRecordService.audio))
        }, root._stepOf(root._audioSteps, ScreenRecordService.audio)),
        Object.assign({
            next: () => ScreenRecordService.setDelay(root._after(root._delaySteps, ScreenRecordService.delay))
        }, root._stepOf(root._delaySteps, ScreenRecordService.delay)),
    ]
    readonly property var _options: _modes.concat(_settings)

    function _stepOf(steps, value) {
        return steps.find(s => s.value === value) ?? steps[0];
    }
    function _after(steps, value) {
        const i = steps.findIndex(s => s.value === value);
        return steps[(i + 1) % steps.length].value;
    }

    // Same keyboard navigation as ScreenshotPanel.qml — Left/Right
    // cycle the mode options (only meaningful while not recording —
    // while recording there's just the one Stop action), Enter/
    // Return/Space activates. Escape now handled directly here too
    property int currentIndex: 0
    property bool keyboardNavActive: false

    focus: true
    Component.onCompleted: {
        keyboardNavActive = true;
        currentIndex = 0;
        forceActiveFocus();
    }

    Keys.onEscapePressed: ShellState.closeDashboard()
    Keys.onLeftPressed: {
        keyboardNavActive = true;
        if (!ScreenRecordService.isRecording)
            currentIndex = (currentIndex - 1 + _options.length) % _options.length;
    }
    Keys.onRightPressed: {
        keyboardNavActive = true;
        if (!ScreenRecordService.isRecording)
            currentIndex = (currentIndex + 1) % _options.length;
    }

    // While recording, Enter stops it: no arrow moves away from that.
    Keys.onUpPressed: {
        keyboardNavActive = true;
        if (!ScreenRecordService.isRecording)
            currentIndex = (currentIndex - 1 + _options.length) % _options.length;
    }
    Keys.onDownPressed: {
        keyboardNavActive = true;
        if (!ScreenRecordService.isRecording)
            currentIndex = (currentIndex + 1) % _options.length;
    }
    Keys.onReturnPressed: _triggerCurrent()
    Keys.onEnterPressed: _triggerCurrent()
    Keys.onSpacePressed: _triggerCurrent()

    function _triggerCurrent() {
        if (ScreenRecordService.isRecording) {
            // Previously stopped WITHOUT closing the dashboard, to
            // navigate back to QuickActionsBar (the row of 6 icons)
            // within the same still-open drawer — that "bar" no
            // longer exists (this panel is a standalone top-level
            // component now, no nested pages to return to), so
            // stopping now just closes the dashboard like every other
            // action here.
            ScreenRecordService.stop();
            ShellState.closeDashboard();
            return;
        }
        if (currentIndex >= _modes.length) {
            _options[currentIndex].next();
            return;
        }
        const modelData = _options[currentIndex];
        ShellState.closeDashboard();
        ScreenRecordService.start(modelData.mode);
    }

    Item {
        id: content
        anchors.fill: parent
        implicitWidth: ScreenRecordService.isRecording ? recordingRow.implicitWidth : optionsRow.implicitWidth
        implicitHeight: ScreenRecordService.isRecording ? recordingRow.implicitHeight : optionsRow.implicitHeight

        // ── Options (shown when not recording) ────────────────────
        RowLayout {
            id: optionsRow
            anchors.centerIn: parent
            spacing: 14
            visible: !ScreenRecordService.isRecording

            Repeater {
                model: root._options

                RowLayout {
                    spacing: 14
                    required property var modelData
                    required property int index

                    // Between the modes and the settings.
                    Rectangle {
                        visible: index === root._modes.length
                        Layout.preferredWidth: Math.max(1, Theme.style.lineWidth)
                        Layout.preferredHeight: 44 * root.uiScale
                        Layout.alignment: Qt.AlignTop
                        Layout.topMargin: 4 * root.uiScale
                        color: Theme.borderColor
                    }
                    CircularActionButton {
                        icon: modelData.icon
                        label: modelData.label
                        uiScale: root.uiScale
                        hoverColor: Theme.selected
                        activeColor: Theme.color1
                        tooltipText: ""
                        // Keyboard-selected option reuses the same hover
                        // visuals — see CircularActionButton.forceHover.
                        forceHover: root.keyboardNavActive && root.currentIndex === index

                        onTapped: {
                            root.keyboardNavActive = false;
                            root.currentIndex = index;
                            root._triggerCurrent();
                        }
                    }
                }
            }
        }

        // ── Recording indicator (shown while recording) ───────────
        RowLayout {
            id: recordingRow
            anchors.centerIn: parent
            spacing: 18
            visible: ScreenRecordService.isRecording

            Rectangle {
                width: 14
                height: 14
                radius: Theme.radiusSmall
                color: Theme.color1
                SequentialAnimation on opacity {
                    running: ScreenRecordService.isRecording
                    loops: Animation.Infinite
                    NumberAnimation {
                        to: 0.25
                        duration: 650
                    }
                    NumberAnimation {
                        to: 1.0
                        duration: 650
                    }
                }
            }

            ColumnLayout {
                spacing: 2
                Text {
                    text: "Recording..."
                    color: Theme.foreground
                    font.family: Theme.fontName
                    font.pixelSize: Theme.fontTitle * root.uiScale
                    font.bold: true
                }
                Text {
                    text: ScreenRecordService.formatDuration()
                    color: Theme.foreground
                    font.family: Theme.fontName
                    font.pixelSize: Theme.fontBody * root.uiScale
                    opacity: 0.6
                }
            }

            CircularActionButton {
                uiScale: root.uiScale
                icon: "square"
                label: "Stop"
                diameter: 52
                iconSize: 18
                tooltipText: ""
                isActive: true
                activeColor: Theme.color1
                hoverColor: Theme.selected
                showPulse: true
                pulseColor: Theme.selected
                // Only one action while recording — no left/right
                // needed, just highlight it once the user starts
                // navigating by keyboard at all.
                forceHover: root.keyboardNavActive

                onTapped: {
                    root.keyboardNavActive = false;
                    root._triggerCurrent();
                }
            }
        }
    }
}
