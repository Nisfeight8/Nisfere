pragma ComponentBehavior: Bound
import QtQuick
import QtQuick.Layouts
import Quickshell
import qs.core
import qs.services
import "pages"
import "components"
import "widgets/SlidersCard"
import "widgets/Toggles"

Item {
    id: pageStack

    readonly property int currentIndex: ShellState.controlCenterPageIndex
    readonly property real uiScale: Theme.scaleFor(QsWindow.window?.screen)
    readonly property bool contentReady: animLoader.settled

    implicitHeight: animLoader.implicitHeight

    // Keys, when a shortcut opened the control center: arrows, Enter,
    // Space and Shift+Enter go to the toggles (see Toggles.qml), and Esc
    // goes back from a page, or closes from the main one.
    function _takeKeys() {
        if (ShellState.controlCenterWantsKeys)
            forceActiveFocus();
    }
    Component.onCompleted: _takeKeys()
    onCurrentIndexChanged: Qt.callLater(_takeKeys)
    Connections {
        target: ShellState
        function onControlCenterWantsKeysChanged() {
            pageStack._takeKeys();
        }
    }
    Keys.onPressed: event => {
        if (event.key === Qt.Key_Escape) {
            if (currentIndex !== 0)
                ShellState.controlCenterPageIndex = 0;
            else
                ShellState.closeControlCenter();
            event.accepted = true;
            return;
        }
        const toggles = currentIndex === 0 ? animLoader.item?.toggles : null;
        if (!toggles)
            return;
        switch (event.key) {
        case Qt.Key_Left:
            toggles.navigate(-1, 0);
            break;
        case Qt.Key_Right:
            toggles.navigate(1, 0);
            break;
        case Qt.Key_Up:
            toggles.navigate(0, -1);
            break;
        case Qt.Key_Down:
            toggles.navigate(0, 1);
            break;
        case Qt.Key_Return:
        case Qt.Key_Enter:
            toggles.activate(event.modifiers & Qt.ShiftModifier);
            break;
        case Qt.Key_Space:
            toggles.activate(false);
            break;
        default:
            return;
        }
        event.accepted = true;
    }

    // ── Page Components ───────────────────────────────────
    Component {
        id: mainPageComp

        ColumnLayout {
            readonly property alias toggles: togglesGrid
            spacing: 10 * pageStack.uiScale

            PageTitle {
                Layout.fillWidth: true
                text: "Control Center"
                uiScale: pageStack.uiScale
            }

            Toggles {
                id: togglesGrid
                Layout.fillWidth: true
                uiScale: pageStack.uiScale
            }

            SlidersCard {
                Layout.fillWidth: true
                uiScale: pageStack.uiScale
            }
        }
    }

    Component {
        id: wifiPageComp
        WifiPage {
            uiScale: pageStack.uiScale
            onBackRequested: ShellState.controlCenterPageIndex = 0
        }
    }

    Component {
        id: btPageComp
        BluetoothPage {
            uiScale: pageStack.uiScale
            onBackRequested: ShellState.controlCenterPageIndex = 0
        }
    }

    Component {
        id: ethPageComp
        EthernetPage {
            uiScale: pageStack.uiScale
            onBackRequested: ShellState.controlCenterPageIndex = 0
        }
    }

    Component {
        id: windowLayoutPageComp
        WindowLayoutPage {
            uiScale: pageStack.uiScale
            onBackRequested: ShellState.controlCenterPageIndex = 0
        }
    }

    Component {
        id: soundPageComp
        SoundPage {
            uiScale: pageStack.uiScale
            onBackRequested: ShellState.controlCenterPageIndex = 0
        }
    }

    // ── Animated Loader ────────────────────────────────────
    AnimLoader {
        id: animLoader
        width: parent.width

        sourceComp: {
            switch (pageStack.currentIndex) {
            case 0:
                return mainPageComp;
            case 1:
                return wifiPageComp;
            case 2:
                return btPageComp;
            case 3:
                return ethPageComp;
            case 4:
                return windowLayoutPageComp;
            case 5:
                return soundPageComp;
            default:
                return mainPageComp;
            }
        }
    }
}
