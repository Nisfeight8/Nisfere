pragma ComponentBehavior: Bound
import QtQuick
import QtQuick.Controls
import QtQuick.Layouts
import Quickshell
import Quickshell.Io
import Quickshell.Services.Polkit
import Quickshell.Wayland
import qs.core
import qs.services

// The polkit agent: asks for the password when an app needs to do something
// as root (pkexec, a system update, mounting a disk...).
Scope {
    id: root

    // Only one agent per session: while another one runs, registering
    // fails, so it is tried again: soon at first, then once a minute.
    // Quickshell keeps a single listener for the whole shell (handed on to
    // the new shell on a reload), which only the agent that made it can
    // use: the old agent has to be gone before the new one is made.
    property int _attempt: 0
    property bool _agentOn: true
    property PolkitAgent agent: null
    readonly property bool registered: !!agent?.isRegistered

    Instantiator {
        model: root._agentOn ? [root._attempt] : []
        delegate: PolkitAgent {}
        onObjectAdded: (index, object) => root.agent = object
        onObjectRemoved: root.agent = null
    }
    Timer {
        interval: root._attempt < 6 ? 5000 : 60000
        repeat: true
        running: !root.registered && root._agentOn
        onTriggered: {
            root._attempt++;
            root._agentOn = false;
            _recreate.restart();
        }
    }
    Timer {
        id: _recreate
        interval: 1000
        onTriggered: root._agentOn = true
    }

    // qs ipc call polkit status: whether this shell is the agent.
    IpcHandler {
        target: "polkit"
        function status(): string {
            return root.registered ? "registered" : "not registered (attempt " + (root._attempt + 1) + ")";
        }
    }

    // The request being answered, while there is one.
    property var flow: agent?.isActive ? agent.flow : null

    PanelWindow {
        id: win

        visible: root.flow !== null
        screen: Quickshell.screens.find(s => s.name === ShellState.focusedScreenName) ?? Quickshell.screens[0]
        color: "transparent"
        exclusionMode: ExclusionMode.Ignore

        readonly property real uiScale: Theme.scaleFor(screen)
        readonly property var flow: root.flow
        readonly property var identities: flow?.identities ?? []
        // Wrong password: shown until something is typed again.
        property bool wrong: false
        // Between Enter and the answer.
        readonly property bool checking: !!flow && !flow.isResponseRequired && !flow.isCompleted

        function submit() {
            if (!flow || !flow.isResponseRequired)
                return;
            wrong = false;
            flow.submit(field.text);
            field.text = "";
        }
        function cancel() {
            flow?.cancelAuthenticationRequest();
            field.text = "";
        }

        onVisibleChanged: {
            wrong = false;
            field.text = "";
            if (visible)
                field.forceActiveFocus();
        }
        Connections {
            target: win.flow
            ignoreUnknownSignals: true
            function onAuthenticationFailed() {
                win.wrong = true;
                shake.restart();
                field.forceActiveFocus();
            }
            function onIsResponseRequiredChanged() {
                if (win.flow?.isResponseRequired)
                    field.forceActiveFocus();
            }
        }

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
            onActivated: win.cancel()
        }

        GlassBackground {
            anchors.fill: parent
            strength: 0.65
            // Same dimming as the power menu, so the card stands out on any wallpaper.
            Rectangle {
                anchors.fill: parent
                color: Theme.mode === "light" ? "white" : "black"
                opacity: 0.4
            }
        }
        // Clicks outside don't cancel: a missed click shouldn't throw away the request.
        MouseArea {
            anchors.fill: parent
        }

        // A panel of its own, not a card: cards are see-through, meant to sit
        // on a panel, and here there is only the blurred desktop behind.
        Item {
            id: card
            anchors.centerIn: parent
            width: 420 * win.uiScale
            height: content.implicitHeight + 48 * win.uiScale

            FloatingPanel {
                anchors.fill: parent
            }

            transform: Translate {
                id: shakeOffset
            }
            // Side to side a few times, each one smaller, like the lock screen.
            SequentialAnimation {
                id: shake
                NumberAnimation {
                    target: shakeOffset
                    property: "x"
                    to: -12 * win.uiScale
                    duration: 50
                    easing.type: Easing.InOutQuad
                }
                NumberAnimation {
                    target: shakeOffset
                    property: "x"
                    to: 10 * win.uiScale
                    duration: 70
                    easing.type: Easing.InOutQuad
                }
                NumberAnimation {
                    target: shakeOffset
                    property: "x"
                    to: -6 * win.uiScale
                    duration: 70
                    easing.type: Easing.InOutQuad
                }
                NumberAnimation {
                    target: shakeOffset
                    property: "x"
                    to: 0
                    duration: 70
                    easing.type: Easing.InOutQuad
                }
            }

            ColumnLayout {
                id: content
                anchors.fill: parent
                anchors.margins: 24 * win.uiScale
                spacing: 14 * win.uiScale

                // ── Header ───────────────────────────────────────────
                RowLayout {
                    Layout.fillWidth: true
                    spacing: 14 * win.uiScale

                    Rectangle {
                        Layout.alignment: Qt.AlignTop
                        implicitWidth: 44 * win.uiScale
                        implicitHeight: implicitWidth
                        radius: Theme.roundEnds(width)
                        color: Theme.tint(Theme.background, Theme.selected, 0.18)

                        readonly property string _appIcon: win.flow?.iconName ? DesktopEntryService.resolveIconPath(win.flow.iconName) : ""
                        Image {
                            id: appIcon
                            anchors.centerIn: parent
                            width: 26 * win.uiScale
                            height: width
                            sourceSize.width: width * 2
                            sourceSize.height: height * 2
                            source: parent._appIcon
                            visible: parent._appIcon !== "" && status === Image.Ready
                        }
                        LucideIcon {
                            anchors.centerIn: parent
                            visible: !appIcon.visible
                            icon: "shield"
                            size: 22 * win.uiScale
                            color: Theme.selected
                        }
                    }

                    ColumnLayout {
                        Layout.fillWidth: true
                        spacing: 4 * win.uiScale

                        Text {
                            Layout.fillWidth: true
                            text: "Authentication required"
                            color: Theme.foreground
                            font.family: Theme.fontName
                            font.pixelSize: Theme.fontTitle * win.uiScale
                            font.bold: true
                        }
                        Text {
                            Layout.fillWidth: true
                            text: win.flow?.message ?? ""
                            visible: text !== ""
                            color: Theme.foreground
                            opacity: 0.75
                            wrapMode: Text.Wrap
                            font.family: Theme.fontName
                            font.pixelSize: Theme.fontBody * win.uiScale
                        }
                    }
                }

                // ── Who authenticates ────────────────────────────────
                RowLayout {
                    Layout.fillWidth: true
                    Layout.topMargin: 4 * win.uiScale
                    spacing: 10 * win.uiScale

                    LucideIcon {
                        icon: win.flow?.selectedIdentity?.isGroup ? "users" : "user"
                        size: 16 * win.uiScale
                        color: Theme.foreground
                        opacity: 0.7
                    }
                    Text {
                        Layout.fillWidth: true
                        text: {
                            const who = win.flow?.selectedIdentity;
                            if (!who)
                                return "";
                            return who.displayName && who.displayName !== who.string ? who.displayName + "  (" + who.string + ")" : who.string;
                        }
                        elide: Text.ElideRight
                        color: Theme.foreground
                        font.family: Theme.fontName
                        font.pixelSize: Theme.fontBody * win.uiScale
                        font.bold: true
                    }
                    // More than one account can allow it (say, every admin):
                    // go through them.
                    IconButton {
                        visible: (win.identities?.length ?? 0) > 1
                        icon: "chevrons-up-down"
                        size: 26 * win.uiScale
                        iconSize: 14 * win.uiScale
                        tooltipText: "Another account"
                        enabled: !win.checking
                        onTapped: {
                            const list = win.identities;
                            const at = list.indexOf(win.flow.selectedIdentity);
                            win.flow.selectedIdentity = list[(at + 1) % list.length];
                        }
                    }
                }

                // ── Password ─────────────────────────────────────────
                TextField {
                    id: field
                    Layout.fillWidth: true
                    Layout.preferredHeight: 42 * win.uiScale
                    enabled: !!win.flow?.isResponseRequired
                    echoMode: win.flow?.responseVisible ? TextInput.Normal : TextInput.Password
                    color: Theme.foreground
                    selectionColor: Theme.selected
                    selectedTextColor: Theme.background
                    font.family: Theme.fontName
                    font.pixelSize: Theme.fontBody * win.uiScale
                    leftPadding: 12 * win.uiScale
                    rightPadding: 12 * win.uiScale
                    // PAM's prompt, without its colon: "Password: " → "Password".
                    placeholderText: {
                        const prompt = (win.flow?.inputPrompt ?? "").trim().replace(/:$/, "");
                        return win.checking ? "Checking…" : prompt !== "" ? prompt : "Password";
                    }
                    placeholderTextColor: Qt.rgba(Theme.foreground.r, Theme.foreground.g, Theme.foreground.b, 0.45)
                    onTextChanged: {
                        if (text !== "")
                            win.wrong = false;
                    }
                    onAccepted: win.submit()

                    background: Rectangle {
                        color: Theme.backgroundAlt
                        radius: Theme.radius
                        border.width: 2
                        border.color: win.wrong ? Theme.color1 : field.activeFocus ? Theme.selected : Theme.borderColor

                        Behavior on border.color {
                            AnimColor {
                                type: Anim.FastEffects
                            }
                        }
                    }
                }

                // What PAM has to say (a fingerprint reader asking for a
                // finger, a locked account), or a wrong password.
                Text {
                    Layout.fillWidth: true
                    readonly property string _extra: win.flow?.supplementaryMessage ?? ""
                    text: win.wrong ? (_extra !== "" && win.flow?.supplementaryIsError ? _extra : "Wrong password, try again") : _extra
                    visible: text !== ""
                    color: win.wrong || win.flow?.supplementaryIsError ? Theme.color1 : Theme.foreground
                    opacity: win.wrong || win.flow?.supplementaryIsError ? 1 : 0.7
                    wrapMode: Text.Wrap
                    font.family: Theme.fontName
                    font.pixelSize: Theme.fontCaption * win.uiScale
                }

                // ── Buttons ──────────────────────────────────────────
                RowLayout {
                    Layout.fillWidth: true
                    Layout.topMargin: 6 * win.uiScale
                    spacing: 10 * win.uiScale

                    // Which action asks, for the curious.
                    Text {
                        Layout.fillWidth: true
                        text: win.flow?.actionId ?? ""
                        elide: Text.ElideMiddle
                        color: Theme.foreground
                        opacity: 0.35
                        font.family: Theme.fontName
                        font.pixelSize: Theme.fontCaption * win.uiScale
                    }
                    TextButton {
                        compact: false
                        label: "Cancel"
                        uiScale: win.uiScale
                        onTapped: win.cancel()
                    }
                    TextButton {
                        compact: false
                        variant: TextButton.Solid
                        label: win.checking ? "Checking…" : "Authenticate"
                        uiScale: win.uiScale
                        enabled: !!win.flow?.isResponseRequired
                        onTapped: win.submit()
                    }
                }
            }
        }
    }
}
