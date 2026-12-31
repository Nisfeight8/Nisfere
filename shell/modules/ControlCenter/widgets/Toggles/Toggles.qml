
import QtQuick
import QtQuick.Layouts

import qs.core
import qs.services
import "widgets"

GridLayout {
    id: grid
    property real uiScale: 1.0
    Layout.fillWidth: true
    columnSpacing: 10 * uiScale
    columns: 2
    rowSpacing: 10 * uiScale

    property var activeWidgets: []

    // Keyboard: arrows move over the grid and stop at its edges, Enter
    // or Space flips the toggle, Shift+Enter opens its page. -1 lights
    // nothing; the pointer moves the same highlight.
    property int current: -1
    function _button(i) {
        const loader = toggleRepeater.itemAt(i);
        return loader ? loader.item : null;
    }
    function navigate(dx, dy) {
        if (current < 0)
            current = 0;
        else
            current = GridNav.move(current, activeWidgets.length, columns, dx, dy);
    }
    function activate(openPage) {
        const button = _button(current);
        if (!button)
            return;
        if (openPage && button.hasMore)
            button.moreClicked();
        else if (!openPage)
            button.clicked();
    }

    Component {
        id: ethernetComp
        Ethernet {
            uiScale: grid.uiScale
        }
    }
    Component {
        id: wifiComp
        Wifi {
            uiScale: grid.uiScale
        }
    }
    Component {
        id: bluetoothComp
        Bluetooth {
            uiScale: grid.uiScale
        }
    }
    Component {
        id: themeToggleComp
        ThemeToggle {
            uiScale: grid.uiScale
        }
    }
    Component {
        id: keyboardToggleComp
        KeyboardToggle {
            uiScale: grid.uiScale
        }
    }
    Component {
        id: dndComp
        Dnd {
            uiScale: grid.uiScale
        }
    }
    Component {
        id: nightLightComp
        NightLight {
            uiScale: grid.uiScale
        }
    }
    Component {
        id: keepAwakeComp
        KeepAwake {
            uiScale: grid.uiScale
        }
    }
    Component {
        id: powerProfileComp
        PowerProfile {
            uiScale: grid.uiScale
        }
    }

    Component {
        id: windowLayoutComp
        WindowLayout {
            uiScale: grid.uiScale
        }
    }

    function updateWidgets() {
        var items = [
            {
                comp: ethernetComp,
                active: NetworkService.hasEthernet
            },
            {
                comp: wifiComp,
                active: NetworkService.hasWifi
            },
            {
                comp: bluetoothComp,
                active: BluetoothService.hasBluetooth
            },
            {
                comp: themeToggleComp,
                active: true
            },
            {
                comp: keyboardToggleComp,
                active: KeyboardService.availableLayouts.length > 1
            },
            {
                comp: dndComp,
                active: true
            },
            {
                comp: nightLightComp,
                active: true
            },
            {
                comp: keepAwakeComp,
                active: true
            },
            {
                comp: powerProfileComp,
                active: true
            },
            {
                comp: windowLayoutComp,
                // Nisfere's own window manager has one layout.
                active: Compositor.onHyprland
            }
        ];

        var filtered = items.filter(function (item) {
            return item.active;
        });

        if (activeWidgets.length !== filtered.length) {
            activeWidgets = filtered;
        }
    }

    Connections {
        target: NetworkService
        function onHasEthernetChanged() {
            updateWidgets();
        }
        function onHasWifiChanged() {
            updateWidgets();
        }
    }
    Connections {
        target: BluetoothService
        function onHasBluetoothChanged() {
            updateWidgets();
        }
    }
    Connections {
        target: KeyboardService
        function onAvailableLayoutsChanged() {
            updateWidgets();
        }
    }
    Component.onCompleted: updateWidgets()

    Repeater {
        id: toggleRepeater
        model: grid.activeWidgets

        Loader {
            id: toggleLoader
            required property int index
            required property var modelData
            active: true
            asynchronous: false
            sourceComponent: modelData.comp
            Layout.fillWidth: true
            Layout.preferredHeight: 80 * grid.uiScale

            Binding {
                target: toggleLoader.item
                property: "keyFocused"
                value: grid.current === toggleLoader.index
                when: toggleLoader.item !== null
            }
            Connections {
                target: toggleLoader.item
                function onPointerOverChanged() {
                    if (toggleLoader.item.pointerOver)
                        grid.current = toggleLoader.index;
                    else if (grid.current === toggleLoader.index)
                        grid.current = -1;
                }
            }
        }
    }
}
