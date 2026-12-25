import QtQuick
import QtQuick.Layouts
import Quickshell.Bluetooth
import qs.core
import qs.services
import "../components"

Item {
    id: root
    property real uiScale: 1.0

    signal backRequested

    implicitHeight: mainColumn.implicitHeight

    ColumnLayout {
        id: mainColumn
        width: parent.width
        spacing: 20 * root.uiScale

        // ── Header ───────────────────────────────────────────────
        PageHeader {
            Layout.fillWidth: true
            title: "Bluetooth Settings"
            uiScale: root.uiScale
            onBackRequested: root.backRequested()

            ToggleSwitch {
                checked: BluetoothService.isEnabled
                uiScale: root.uiScale
                onToggled: BluetoothService.toggle()
            }
        }
        // Sub-header + Scan button
        RowLayout {
            Layout.fillWidth: true
            Layout.bottomMargin: 5 * root.uiScale

            SectionLabel {
                Layout.fillWidth: true
                text: "Available & Saved Devices"
                uiScale: root.uiScale
            }

            TextButton {
                visible: BluetoothService.isEnabled
                Layout.preferredWidth: 90 * root.uiScale
                Layout.preferredHeight: 28 * root.uiScale
                // loading gives the spin visual back — but
                // loadingBlocksInteraction: false keeps it clickable
                // while spinning (TextButton's default would otherwise
                // disable the tap the instant scanning starts, same
                // bug as before). Tooltip clarifies what clicking does
                // in each state.
                icon: "search"
                label: BluetoothService.isScanning ? "Scan..." : "Scan"
                loading: BluetoothService.isScanning
                loadingBlocksInteraction: false
                tooltipText: BluetoothService.isScanning ? "Stop scanning" : ""
                variant: (BluetoothService.isScanning) ? TextButton.Solid : TextButton.Plain
                tone: Theme.color1
                uiScale: root.uiScale
                onTapped: BluetoothService.toggleScan()
            }
        }
        EmptyState {
            Layout.fillWidth: true
            Layout.preferredHeight: 150 * root.uiScale
            uiScale: root.uiScale
            visible: BluetoothService.isEnabled && Bluetooth.devices.values.length < 1
            icon: "bluetooth"
            title: BluetoothService.isScanning ? "Looking for devices..." : "No devices yet"
            hint: "Scan to find available devices"
            loading: BluetoothService.isScanning
        }
        // ── Device List (BT ON) ───────────────────────────────────
        CustomScrollView {
            id: scrollView
            Layout.fillWidth: true
            Layout.preferredHeight: Math.min(devicesColumn.implicitHeight, 400 * root.uiScale)
            uiScale: root.uiScale
            visible: BluetoothService.isEnabled && Bluetooth.devices.values.length > 0

            ColumnLayout {
                id: devicesColumn
                spacing: 10 * root.uiScale
                width: scrollView.width

                Repeater {
                    model: Bluetooth.devices.values

                    delegate: GlassCard {
                        id: deviceCard
                        Layout.fillWidth: true
                        implicitHeight: 60 * root.uiScale

                        // model.pairing only reflects the literal
                        // Bluetooth pairing handshake (first-time
                        // connection needing a PIN/confirmation) — a
                        // plain reconnect to an ALREADY-paired device
                        // (the common case) never sets it at all, so
                        // spinning/enabled bound to it alone gave zero
                        // feedback for exactly that case, looking
                        // stuck. Tracked locally instead: set true the
                        // instant you tap, cleared once the device's
                        // own .connected actually changes — with a
                        // timeout safety net in case the BT stack
                        // fails silently and that change never comes.
                        property bool _pending: false

                        Connections {
                            target: modelData
                            function onConnectedChanged() {
                                deviceCard._pending = false;
                                pendingTimeout.stop();
                            }
                        }
                        Timer {
                            id: pendingTimeout
                            interval: 15000
                            onTriggered: deviceCard._pending = false
                        }

                        RowLayout {
                            anchors.fill: parent
                            anchors.margins: 15 * root.uiScale
                            spacing: 15 * root.uiScale

                            LucideIcon {
                                color: model.connected ? Theme.selected : Theme.foreground
                                size: 20 * root.uiScale
                                icon: model.batteryAvailable ? "headphones" : "bluetooth"

                                Behavior on color {
                                    AnimColor {
                                        type: Anim.FastEffects
                                    }
                                }
                            }

                            ColumnLayout {
                                Layout.fillWidth: true
                                spacing: 2 * root.uiScale

                                Text {
                                    Layout.fillWidth: true
                                    color: Theme.foreground
                                    elide: Text.ElideRight
                                    font.bold: true
                                    font.pixelSize: Theme.fontBody * root.uiScale
                                    text: model.name !== "" ? model.name : model.deviceName
                                }

                                RowLayout {
                                    spacing: 8 * root.uiScale

                                    Text {
                                        color: model.connected ? Theme.selected : Theme.foreground
                                        font.pixelSize: Theme.fontCaption * root.uiScale
                                        opacity: model.connected ? 1.0 : 0.6
                                        text: {
                                            if (deviceCard._pending)
                                                return model.connected ? "Disconnecting..." : "Connecting...";
                                            if (model.connected)
                                                return "Connected";
                                            if (model.pairing)
                                                return "Pairing...";
                                            if (model.paired)
                                                return "Saved";
                                            return "Available";
                                        }

                                        Behavior on color {
                                            AnimColor {
                                                type: Anim.FastEffects
                                            }
                                        }
                                    }

                                    Row {
                                        Layout.alignment: Qt.AlignVCenter
                                        visible: model.batteryAvailable && model.connected
                                        spacing: 4 * root.uiScale
                                        opacity: 0.8

                                        Text {
                                            anchors.verticalCenter: parent.verticalCenter
                                            color: Theme.foreground
                                            font.pixelSize: Theme.fontCaption * root.uiScale
                                            text: "•  " + Math.round(model.battery * 100) + "%"
                                        }

                                        LucideIcon {
                                            anchors.verticalCenter: parent.verticalCenter
                                            color: Theme.foreground
                                            size: 14 * root.uiScale
                                            icon: Icons.getBatteryIcon(model.battery * 100, false)
                                        }
                                    }
                                }
                            }

                            IconButton {
                                size: 32 * root.uiScale
                                tooltipText: {
                                    if (model.connected)
                                        return "Disconnect";
                                    if (model.paired)
                                        return "Trust";
                                    return "Connect";
                                }
                                icon: model.connected ? "x" : "check"
                                accent: model.connected ? Theme.color1 : Theme.selected
                                outlined: true
                                outlineColor: accent
                                iconColor: accent
                                solidHover: true
                                spinning: deviceCard._pending || model.pairing
                                enabled: !deviceCard._pending && !model.pairing

                                onTapped: {
                                    deviceCard._pending = true;
                                    pendingTimeout.restart();
                                    if (model.connected)
                                        modelData.connected = false;
                                    else if (model.paired) {
                                        modelData.trusted = true;
                                        modelData.connected = true;
                                    } else {
                                        modelData.connected = true;
                                    }
                                }
                            }
                        }
                    }
                }
            }
        }

        // ── BT Off State ───────────────────────────────────────────
        EmptyState {
            Layout.fillWidth: true
            Layout.preferredHeight: 150 * root.uiScale
            uiScale: root.uiScale
            visible: !BluetoothService.isEnabled
            icon: "bluetooth-off"
            title: "Bluetooth is turned off"
            hint: "Turn it on to connect your devices"
        }
    }
}
