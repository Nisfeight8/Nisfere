import QtQuick
import QtQuick.Layouts
import Quickshell
import Quickshell.Networking
import qs.core
import qs.services
import "../components"

Item {
    id: root

    property real uiScale: 1.0
    implicitHeight: mainColumn.implicitHeight

    property string activeSsidPrompt: ""
    property var wifiDevice: NetworkService.wifi.device

    // While a password prompt is open the rows keep the order they had
    // when it opened, so signal changes don't move the field around.
    property var _promptOrder: []
    readonly property var displayedNetworks: {
        const nets = wifiDevice ? NetworkService.wifi.sortedNetworks : [];
        if (!nets.some(n => n.name === activeSsidPrompt))
            return nets;
        const rank = n => {
            const i = _promptOrder.indexOf(n.name);
            return i === -1 ? _promptOrder.length : i;
        };
        return nets.slice().sort((a, b) => rank(a) - rank(b));
    }

    signal backRequested

    ColumnLayout {
        id: mainColumn
        width: parent.width
        spacing: 16 * root.uiScale

        // ── Header ───────────────────────────────────────────────
        PageHeader {
            Layout.fillWidth: true
            title: "Wi-Fi"
            uiScale: root.uiScale
            onBackRequested: root.backRequested()

            ToggleSwitch {
                checked: NetworkService.wifiEnabled
                uiScale: root.uiScale
                onToggled: NetworkService.wifi.toggle()
            }
        }
        // Sub-header + Scan button
        RowLayout {
            Layout.fillWidth: true
            Layout.bottomMargin: 2 * root.uiScale

            SectionLabel {
                Layout.fillWidth: true
                text: "Available Networks"
                uiScale: root.uiScale
            }

            TextButton {
                visible: NetworkService.wifiEnabled && root.wifiDevice !== null
                uiScale: root.uiScale
                icon: "refresh-cw"
                label: NetworkService.wifi.scanning ? "Scanning..." : "Scan"
                loading: NetworkService.wifi.scanning
                tooltipText: "Look for networks again"
                onTapped: NetworkService.wifi.rescan()
            }
        }

        // ── Network List (WiFi ON) ────────────────────────────────
        CustomScrollView {
            id: scrollView
            Layout.fillWidth: true
            Layout.preferredHeight: Math.min(networksColumn.implicitHeight, 400 * root.uiScale)
            uiScale: root.uiScale
            visible: NetworkService.wifiEnabled && root.displayedNetworks.length > 0

            ColumnLayout {
                id: networksColumn
                width: scrollView.width
                spacing: 6 * root.uiScale

                Repeater {
                    // ScriptModel diffs the list and keeps existing rows.
                    // A plain array rebuilds every row on each reorder,
                    // which wiped the password and its focus.
                    model: ScriptModel {
                        values: root.displayedNetworks
                    }

                    delegate: WifiNetworkRow {
                        required property var modelData
                        Layout.fillWidth: true
                        network: modelData
                        uiScale: root.uiScale
                        expanded: root.activeSsidPrompt === modelData.name
                        onPromptRequested: {
                            root._promptOrder = root.displayedNetworks.map(n => n.name);
                            root.activeSsidPrompt = modelData.name;
                        }
                        onPromptClosed: root.activeSsidPrompt = ""
                    }
                }
            }
        }

        // ── No networks / WiFi off ─────────────────────────────────
        EmptyState {
            Layout.fillWidth: true
            Layout.preferredHeight: 150 * root.uiScale
            uiScale: root.uiScale
            visible: NetworkService.wifiEnabled && root.wifiDevice !== null && root.displayedNetworks.length === 0
            icon: "wifi"
            title: NetworkService.wifi.scanning ? "Looking for networks..." : "No networks found"
            hint: "Scan to look again"
            loading: NetworkService.wifi.scanning
        }

        EmptyState {
            Layout.fillWidth: true
            Layout.preferredHeight: 150 * root.uiScale
            uiScale: root.uiScale
            visible: !NetworkService.wifiEnabled
            icon: "wifi-off"
            title: "Wi-Fi is turned off"
            hint: "Turn it on to see nearby networks"
        }
    }
}
