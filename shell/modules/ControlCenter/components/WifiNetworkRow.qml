import QtQuick
import QtQuick.Layouts
import Quickshell.Networking
import qs.core
import qs.services

// One network on the Wi-Fi page, a card of its own: its signal, name and
// state on one line, and while expanded a password field under them. A
// failed connection shows its reason in place of the state for a while.
// The accent is kept for the connected network and the buttons; hover and
// an open prompt only strengthen the outline, or lighten the card where
// the style has none.
Card {
    id: root

    required property var network
    property real uiScale: 1.0
    property bool expanded: false
    signal promptRequested
    signal promptClosed

    property string error: ""
    property bool _showPassword: false
    readonly property bool hasError: error !== ""
    readonly property bool _busy: network.stateChanging
    readonly property bool _hovered: hover.hovered
    readonly property bool _lit: _hovered || expanded

    implicitHeight: (expanded ? 94 : 52) * uiScale
    clip: true
    active: network.connected
    color: {
        if (active)
            return Qt.rgba(tone.r, tone.g, tone.b, Theme.enableWidgetBorders ? 0.16 : 0.28);
        if (_lit && !Theme.enableWidgetBorders)
            return Qt.tint(Theme.cardColor, Qt.rgba(Theme.foreground.r, Theme.foreground.g, Theme.foreground.b, 0.05));
        return Theme.cardColor;
    }
    border.color: active ? tone : _lit ? Qt.rgba(Theme.foreground.r, Theme.foreground.g, Theme.foreground.b, 0.4) : Theme.borderColor

    Behavior on implicitHeight {
        Anim {
            type: Anim.FastToggle
        }
    }
    Behavior on color {
        AnimColor {
            type: Anim.FastEffects
        }
    }
    Behavior on border.color {
        AnimColor {
            type: Anim.FastEffects
        }
    }

    function _connect() {
        root.error = "";
        NetworkService.wifi.connectTo(root.network.name, password.text);
    }

    onExpandedChanged: {
        if (expanded)
            Qt.callLater(() => password.input.forceActiveFocus());
        else {
            password.text = "";
            _showPassword = false;
        }
    }

    HoverHandler {
        id: hover
    }

    Connections {
        target: NetworkService.wifi
        function onErrorOccurred(ssid, errorMessage) {
            if (root.network.name === ssid) {
                root.error = errorMessage;
                errorTimer.restart();
            }
        }
    }

    Timer {
        id: errorTimer
        interval: 10000
        onTriggered: root.error = ""
    }

    // The prompt closes itself once the network connects.
    Connections {
        target: root.network
        function onConnectedChanged() {
            if (root.network.connected) {
                root.error = "";
                if (root.expanded)
                    root.promptClosed();
            }
        }
    }

    // ── The network ─────────────────────────────────────────────
    RowLayout {
        id: infoRow
        anchors {
            top: parent.top
            left: parent.left
            right: parent.right
            leftMargin: 14 * root.uiScale
            rightMargin: 10 * root.uiScale
        }
        height: 52 * root.uiScale
        spacing: 10 * root.uiScale

        LucideIcon {
            color: root.network.connected ? Theme.selected : Theme.foreground
            size: 16 * root.uiScale
            opacity: root.network.connected ? 1.0 : 0.75
            icon: Icons.getWifiItemIcon(root.network.signalStrength)
        }

        ColumnLayout {
            Layout.fillWidth: true
            spacing: 1 * root.uiScale

            Text {
                Layout.fillWidth: true
                color: Theme.foreground
                font.family: Theme.fontName
                font.pixelSize: Theme.fontBody * root.uiScale
                font.bold: root.network.connected
                text: root.network.name
                elide: Text.ElideRight
            }

            Text {
                Layout.fillWidth: true
                visible: text !== ""
                color: root.hasError ? Theme.color1 : root.network.connected ? Theme.selected : Theme.foreground
                opacity: root.hasError || root.network.connected ? 1.0 : 0.5
                font.family: Theme.fontName
                font.pixelSize: Theme.fontCaption * root.uiScale
                elide: Text.ElideRight
                text: {
                    if (root.hasError)
                        return root.error;
                    if (root._busy)
                        return root.network.connected ? "Disconnecting..." : "Connecting...";
                    if (root.network.connected)
                        return "Connected";
                    return root.network.known ? "Saved" : "";
                }
            }
        }

        LucideIcon {
            color: Theme.foreground
            size: 14 * root.uiScale
            opacity: 0.3
            icon: "lock"
            visible: root.network.security !== WifiSecurityType.Open && !root.network.connected && !root.network.known
        }

        // Forgetting also drops the saved password. It shows under the
        // pointer only, but keeps its place so the name doesn't shift.
        RowAction {
            visible: root.network.known && !root.expanded
            opacity: root._hovered ? 1 : 0
            enabled: opacity > 0 && !root._busy
            uiScale: root.uiScale
            size: 30 * root.uiScale
            iconSize: Math.round(16 * root.uiScale)
            icon: "trash-2"
            accent: Theme.color1
            tooltipText: "Forget"
            onTapped: NetworkService.wifi.forgetNetwork(root.network.name)
            Behavior on opacity {
                Anim {
                    type: Anim.FastEffects
                }
            }
        }

        RowAction {
            uiScale: root.uiScale
            size: 30 * root.uiScale
            iconSize: Math.round(16 * root.uiScale)
            icon: root.expanded ? "x" : root.network.connected ? "unplug" : "check"
            accent: root.network.connected || root.expanded ? Theme.color1 : Theme.selected
            tooltipText: root.network.connected ? "Disconnect" : root.expanded ? "Cancel" : "Connect"
            spinning: root._busy
            enabled: !root._busy
            onTapped: {
                if (root.expanded) {
                    root.error = "";
                    root.promptClosed();
                } else if (root.network.connected) {
                    NetworkService.wifi.disconnect();
                } else if (root.network.known || root.network.security === WifiSecurityType.Open) {
                    root.error = "";
                    NetworkService.wifi.connectTo(root.network.name);
                } else {
                    root.promptRequested();
                }
            }
        }
    }

    // ── Password ────────────────────────────────────────────────
    RowLayout {
        anchors {
            top: infoRow.bottom
            left: parent.left
            right: parent.right
            leftMargin: 14 * root.uiScale
            rightMargin: 10 * root.uiScale
        }
        spacing: 8 * root.uiScale
        visible: root.expanded
        opacity: root.expanded ? 1 : 0
        Behavior on opacity {
            Anim {
                type: Anim.FastEffects
            }
        }

        InputField {
            id: password
            Layout.fillWidth: true
            uiScale: root.uiScale
            placeholderText: "Password"
            fontSize: Theme.fontBody
            rightPadding: 26 * root.uiScale
            enabled: !root._busy
            input.echoMode: root._showPassword ? TextInput.Normal : TextInput.Password
            onAccepted: root._connect()
            onEscaped: root.promptClosed()

            RowAction {
                anchors.right: parent.right
                anchors.rightMargin: 4 * root.uiScale
                anchors.verticalCenter: parent.verticalCenter
                uiScale: root.uiScale
                size: 24 * root.uiScale
                iconSize: Math.round(14 * root.uiScale)
                icon: root._showPassword ? "eye-off" : "eye"
                tooltipText: root._showPassword ? "Hide password" : "Show password"
                onTapped: root._showPassword = !root._showPassword
            }
        }

        TextButton {
            uiScale: root.uiScale
            variant: TextButton.Primary
            label: "Connect"
            loading: root._busy
            enabled: password.text !== ""
            onTapped: root._connect()
        }
    }
}
