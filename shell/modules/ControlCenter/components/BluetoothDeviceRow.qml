import QtQuick
import QtQuick.Layouts
import qs.core
import qs.services

// One device on the Bluetooth page, a card of its own like a Wi-Fi
// network: its kind, name, state and battery, Forget for a paired one under
// the pointer, and connect or disconnect. The accent is kept for the
// connected device and the buttons; hover only strengthens the outline, or
// lightens the card where the style has none.
Card {
    id: root

    required property var device
    property real uiScale: 1.0

    readonly property string displayName: device.name !== "" ? device.name : device.deviceName
    readonly property bool _hovered: hover.hovered
    readonly property bool _busy: _pending || device.pairing

    // device.pairing is only the first pairing's handshake: a reconnect to
    // a paired device, the common case, never sets it. So the tap itself
    // marks the device busy until its connected state changes, or for 15 s
    // in case the stack fails without a word.
    property bool _pending: false

    implicitHeight: 52 * uiScale
    active: device.connected
    color: {
        if (active)
            return Qt.rgba(tone.r, tone.g, tone.b, Theme.enableWidgetBorders ? 0.16 : 0.28);
        if (_hovered && !Theme.enableWidgetBorders)
            return Qt.tint(Theme.cardColor, Qt.rgba(Theme.foreground.r, Theme.foreground.g, Theme.foreground.b, 0.05));
        return Theme.cardColor;
    }
    border.color: active ? tone : _hovered ? Qt.rgba(Theme.foreground.r, Theme.foreground.g, Theme.foreground.b, 0.4) : Theme.borderColor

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

    HoverHandler {
        id: hover
    }

    Connections {
        target: root.device
        function onConnectedChanged() {
            root._pending = false;
            pendingTimeout.stop();
        }
    }
    Timer {
        id: pendingTimeout
        interval: 15000
        onTriggered: root._pending = false
    }

    RowLayout {
        anchors {
            fill: parent
            leftMargin: 14 * root.uiScale
            rightMargin: 10 * root.uiScale
        }
        spacing: 10 * root.uiScale

        LucideIcon {
            color: root.device.connected ? Theme.selected : Theme.foreground
            size: 16 * root.uiScale
            opacity: root.device.connected ? 1.0 : 0.75
            icon: Icons.getBluetoothDeviceIcon(root.device.icon)
        }

        ColumnLayout {
            Layout.fillWidth: true
            spacing: 1 * root.uiScale

            Text {
                Layout.fillWidth: true
                color: Theme.foreground
                font.family: Theme.fontName
                font.pixelSize: Theme.fontBody * root.uiScale
                font.bold: root.device.connected
                text: root.displayName
                elide: Text.ElideRight
            }

            RowLayout {
                Layout.fillWidth: true
                visible: status.text !== ""
                spacing: 6 * root.uiScale

                Text {
                    id: status
                    Layout.fillWidth: true
                    color: root.device.connected ? Theme.selected : Theme.foreground
                    opacity: root.device.connected ? 1.0 : 0.5
                    font.family: Theme.fontName
                    font.pixelSize: Theme.fontCaption * root.uiScale
                    elide: Text.ElideRight
                    text: {
                        if (root._pending)
                            return root.device.connected ? "Disconnecting..." : "Connecting...";
                        if (root.device.pairing)
                            return "Pairing...";
                        if (root.device.connected)
                            return root.device.batteryAvailable ? "Connected · " + Math.round(root.device.battery * 100) + " %" : "Connected";
                        return root.device.paired ? "Saved" : "";
                    }
                }

                LucideIcon {
                    visible: root.device.connected && root.device.batteryAvailable && !root._busy
                    color: Theme.selected
                    size: 13 * root.uiScale
                    icon: Icons.getBatteryIcon(root.device.battery * 100, false)
                }
            }
        }

        // Forgetting unpairs the device. It shows under the pointer only,
        // but keeps its place so the name doesn't shift.
        RowAction {
            visible: root.device.paired
            opacity: root._hovered ? 1 : 0
            enabled: opacity > 0 && !root._busy
            uiScale: root.uiScale
            size: 30 * root.uiScale
            iconSize: Math.round(16 * root.uiScale)
            icon: "trash-2"
            accent: Theme.color1
            tooltipText: "Forget"
            onTapped: root.device.forget()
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
            icon: root.device.connected ? "unplug" : "check"
            accent: root.device.connected ? Theme.color1 : Theme.selected
            tooltipText: root.device.connected ? "Disconnect" : root.device.paired ? "Trust and connect" : "Connect"
            spinning: root._busy
            enabled: !root._busy
            onTapped: {
                root._pending = true;
                pendingTimeout.restart();
                if (root.device.connected) {
                    root.device.connected = false;
                } else {
                    if (root.device.paired)
                        root.device.trusted = true;
                    root.device.connected = true;
                }
            }
        }
    }
}
