import QtQuick
import QtQuick.Layouts
import qs.core
import qs.services

FocusScope {
    id: root
    // Sized bottom-up from `row` (the modes and the delay).
    // Deliberately no anchors.fill on root itself — this is a small, compact popup-
    // style standalone Dashboard component (see
    // ShellState.dashboardActiveComponent), not a big persistent tool
    // like Settings/Docker, so it's meant to size itself to its own
    // small content rather than filling the whole panel.
    property real uiScale: 1.0

    implicitWidth: row.implicitWidth
    implicitHeight: row.implicitHeight

    // Same keyboard navigation as RecordPanel.qml — Left/Right
    // move, Enter/Return/Space activates. FocusScope + forceActiveFocus
    // so Keys.onXxx here actually receives events once this page loads.
    // Now that this is a standalone top-level Dashboard component
    // (not nested inside a QuickActions container that used to handle
    // Escape itself), Escape is handled directly here too.
    property int currentIndex: 0
    property bool keyboardNavActive: false

    focus: true
    Component.onCompleted: {
        keyboardNavActive = true;
        currentIndex = 0
        forceActiveFocus();
    }

    Keys.onEscapePressed: ShellState.closeDashboard()
    Keys.onLeftPressed: {
        keyboardNavActive = true;
        currentIndex = (currentIndex - 1 + _options.length) % _options.length;
    }
    Keys.onRightPressed: {
        keyboardNavActive = true;
        currentIndex = (currentIndex + 1) % _options.length;
    }
    Keys.onUpPressed: {
        keyboardNavActive = true;
        currentIndex = (currentIndex - 1 + _options.length) % _options.length;
    }
    Keys.onDownPressed: {
        keyboardNavActive = true;
        currentIndex = (currentIndex + 1) % _options.length;
    }
    Keys.onReturnPressed: _triggerOption(currentIndex)
    Keys.onEnterPressed: _triggerOption(currentIndex)
    Keys.onSpacePressed: _triggerOption(currentIndex)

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
    // After the modes, the delay: each press moves to the next.
    readonly property var _delaySteps: [
        {
            value: 0,
            icon: "timer-off",
            label: "No delay"
        },
        {
            value: 2,
            icon: "timer",
            label: "2 s delay"
        },
        {
            value: 5,
            icon: "timer",
            label: "5 s delay"
        },
    ]
    readonly property var _delayStep: _delaySteps.find(s => s.value === ScreenshotService.delay) ?? _delaySteps[0]
    readonly property var _options: _modes.concat([Object.assign({
            next: () => {
                const i = _delaySteps.indexOf(_delayStep);
                ScreenshotService.setDelay(_delaySteps[(i + 1) % _delaySteps.length].value);
            }
        }, _delayStep)])

    // Shared by both mouse taps and keyboard activation. Was
    // ShellState.quickAction = ""; ShellState.quickActionsOpened =
    // false — both gone now, closeDashboard() is the one universal
    // way out of any Dashboard component.
    function _triggerOption(index) {
        if (index >= _modes.length) {
            _options[index].next();
            return;
        }
        const modelData = _options[index];
        ShellState.closeDashboard();
        ScreenshotService.capture(modelData.mode);
    }

    RowLayout {
        id: row
        anchors.centerIn: parent
        spacing: 14

        Repeater {
            model: root._options

            RowLayout {
                spacing: 14
                required property var modelData
                required property int index

                // Between the modes and the delay.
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
                    tooltipText: ""
                    // Keyboard-selected option reuses the same hover
                    // visuals — see CircularActionButton.forceHover.
                    forceHover: root.keyboardNavActive && root.currentIndex === index

                    onTapped: {
                        root.keyboardNavActive = false;
                        root.currentIndex = index;
                        root._triggerOption(index);
                    }
                }
            }
        }
    }
}
