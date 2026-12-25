import QtQuick
import QtQuick.Layouts
import Quickshell
import Quickshell.Bluetooth
import qs.core
import qs.services
import "../components"

Item {
    id: root
    property real uiScale: 1.0

    signal backRequested

    implicitHeight: mainColumn.implicitHeight

    readonly property var _devices: Bluetooth.devices?.values ?? []
    function _label(d) {
        return d.name !== "" ? d.name : d.deviceName;
    }
    // A device BlueZ knows by its address alone, nothing to call it by.
    function _unnamed(d) {
        return /^([0-9A-F]{2}[:-]){5}[0-9A-F]{2}$/i.test(_label(d));
    }
    // Paired or connected ones, connected first; then what a scan found,
    // named ones before the rest. Each by name.
    readonly property var myDevices: _devices.filter(d => d.paired || d.connected).sort((a, b) => {
        if (a.connected !== b.connected)
            return a.connected ? -1 : 1;
        return _label(a).localeCompare(_label(b));
    })
    readonly property var nearbyDevices: _devices.filter(d => !d.paired && !d.connected).sort((a, b) => {
        if (_unnamed(a) !== _unnamed(b))
            return _unnamed(a) ? 1 : -1;
        return _label(a).localeCompare(_label(b));
    })

    ColumnLayout {
        id: mainColumn
        width: parent.width
        spacing: 16 * root.uiScale

        // ── Header ───────────────────────────────────────────────
        PageHeader {
            Layout.fillWidth: true
            title: "Bluetooth"
            uiScale: root.uiScale
            onBackRequested: root.backRequested()

            ToggleSwitch {
                checked: BluetoothService.isEnabled
                uiScale: root.uiScale
                onToggled: BluetoothService.toggle()
            }
        }

        // Sub-header + Scan button. The label names the first group.
        RowLayout {
            Layout.fillWidth: true
            Layout.bottomMargin: 2 * root.uiScale

            SectionLabel {
                Layout.fillWidth: true
                text: root.myDevices.length > 0 ? "My Devices" : "Nearby"
                uiScale: root.uiScale
            }

            // Scanning goes on until it is stopped, so the button stays
            // clickable while it spins.
            TextButton {
                visible: BluetoothService.isEnabled
                uiScale: root.uiScale
                icon: "search"
                label: BluetoothService.isScanning ? "Scanning..." : "Scan"
                loading: BluetoothService.isScanning
                loadingBlocksInteraction: false
                tooltipText: BluetoothService.isScanning ? "Stop scanning" : "Look for devices"
                onTapped: BluetoothService.toggleScan()
            }
        }

        EmptyState {
            Layout.fillWidth: true
            Layout.preferredHeight: 150 * root.uiScale
            uiScale: root.uiScale
            visible: BluetoothService.isEnabled && root._devices.length < 1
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
            visible: BluetoothService.isEnabled && root._devices.length > 0

            ColumnLayout {
                id: devicesColumn
                width: scrollView.width
                spacing: 6 * root.uiScale

                // ScriptModel keeps existing rows when the order changes,
                // so a device's pending spinner survives a re-sort.
                Repeater {
                    model: ScriptModel {
                        values: root.myDevices
                    }
                    delegate: BluetoothDeviceRow {
                        required property var modelData
                        Layout.fillWidth: true
                        device: modelData
                        uiScale: root.uiScale
                    }
                }

                SectionLabel {
                    Layout.topMargin: 10 * root.uiScale
                    Layout.bottomMargin: 2 * root.uiScale
                    visible: root.myDevices.length > 0 && root.nearbyDevices.length > 0
                    text: "Nearby"
                    uiScale: root.uiScale
                }

                Repeater {
                    model: ScriptModel {
                        values: root.nearbyDevices
                    }
                    delegate: BluetoothDeviceRow {
                        required property var modelData
                        Layout.fillWidth: true
                        device: modelData
                        uiScale: root.uiScale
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
