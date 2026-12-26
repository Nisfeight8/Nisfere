import QtQuick
import QtQuick.Layouts
import qs.core
import qs.services
import "containers"
import "images"
import "volumes"
import "components"

Rectangle {
    id: root
    property real uiScale: 1.0
    focus: true
    // Fixed size — standalone top-level Dashboard component, no
    // floor/ceiling system protecting it. Scaled by uiScale so this
    // panel gets proportionally more room on higher-res screens.
    anchors.fill: parent
    implicitWidth: 820 * uiScale
    implicitHeight: 600 * uiScale

    property int currentTab: 0

    property bool imagesLoaded: false
    property bool volumesLoaded: false
    // Keys: Tab/Shift+Tab or Ctrl+Left/Right switch tabs and wrap
    // around. On Containers, Up/Down/Home/End move over the list and
    // Enter opens the container, Ctrl+F filters; Esc clears the filter,
    // steps back from a container, or closes.
    function _switchTab(delta) {
        currentTab = (currentTab + delta + 3) % 3;
    }
    Keys.onPressed: event => {
        const ctrl = event.modifiers & Qt.ControlModifier;
        if (actionMenu.isOpen) {
            if (event.key === Qt.Key_Escape)
                actionMenu.close();
            event.accepted = true;
            return;
        }
        if (confirmDialog.isOpen) {
            // The dialog owns the keys while it asks.
            if (event.key === Qt.Key_Return || event.key === Qt.Key_Enter)
                confirmDialog.confirm();
            else if (event.key === Qt.Key_Escape)
                confirmDialog.cancel();
            event.accepted = true;
            return;
        }
        if (ctrl && event.key === Qt.Key_F && currentTab === 0) {
            containersLoader.item?.focusSearch();
        } else if (event.key === Qt.Key_Escape) {
            // Steps back one thing at a time: the search, the details, the
            // dashboard.
            const cleared = currentTab === 0 && containersLoader.item?.clearFilter();
            if (!cleared && currentTab === 0 && DockerService.isViewingDetails) {
                DockerService.isViewingDetails = false;
                DockerService.activeContainerDetails = null;
            } else if (!cleared)
                ShellState.closeDashboard();
        } else if (event.key === Qt.Key_Tab || (ctrl && event.key === Qt.Key_Right))
            _switchTab(1);
        else if (event.key === Qt.Key_Backtab || (ctrl && event.key === Qt.Key_Left))
            _switchTab(-1);
        else if (currentTab !== 0 || !containersLoader.item?.handleKey(event))
            return;
        event.accepted = true;
    }

    onCurrentTabChanged: {
        if (currentTab === 1)
            imagesLoaded = true;
        if (currentTab === 2)
            volumesLoaded = true;
        _refresh();
    }

    // Containers on every poll; images or volumes only while their tab is
    // open, since fetching them costs far more than the container list.
    function _refresh() {
        DockerService.requestDockerStats(currentTab === 1 ? ["images"] : currentTab === 2 ? ["volumes"] : []);
    }

    color: "transparent"

    // Once on opening, images and volumes too: the summary shows them.
    Component.onCompleted: DockerService.requestDockerStats(["images", "volumes"])

    Connections {
        target: DockerService
        function onTabRequested(index) {
            root.currentTab = index;
        }
    }

    Timer {
        id: dockerRefreshTimer
        interval: 3000
        running: true
        repeat: true
        onTriggered: root._refresh()
    }
    Component.onDestruction: dockerRefreshTimer.stop()

    ColumnLayout {
        id: mainColumn
        anchors.fill: parent
        // Off while the dialog asks: a TapHandler under it would otherwise
        // take the same click (a row opening its details, say).
        enabled: !confirmDialog.isOpen && !actionMenu.isOpen
        spacing: 10 * root.uiScale

        // Tabs and close, one row.
        RowLayout {
            Layout.fillWidth: true
            spacing: 8 * root.uiScale

            Card {
                id: tabsCard
                // As tall as the tabs plus the same gap all around.
                readonly property real pad: 5 * root.uiScale
                Layout.fillWidth: true
                Layout.preferredHeight: dockerTabs.implicitHeight + pad * 2

                NavTabs {
                    id: dockerTabs
                    anchors.fill: parent
                    anchors.margins: tabsCard.pad
                    spacing: 6 * root.uiScale
                    uiScale: root.uiScale
                    currentIndex: root.currentTab
                    onTabClicked: function (tabIndex) {
                        root.currentTab = tabIndex;
                    }
                    tabModel: [
                        {
                            title: "Containers",
                            icon: "box"
                        },
                        {
                            title: "Images",
                            icon: "layers"
                        },
                        {
                            title: "Volumes",
                            icon: "database"
                        }
                    ]
                }
            }
            IconButton {
                icon: "x"
                size: tabsCard.height
                variant: IconButton.Filled
                accent: Theme.color1
                tooltipText: "Close"
                onTapped: ShellState.closeResumableComponent()
            }
        }

        StackLayout {
            id: mainContent
            Layout.fillHeight: true
            Layout.fillWidth: true
            currentIndex: root.currentTab

            Loader {
                id: containersLoader
                Layout.fillHeight: true
                Layout.fillWidth: true
                active: true
                sourceComponent: Component {
                    ContainersComponent {
                        uiScale: root.uiScale
                    }
                }
            }

            Loader {
                Layout.fillHeight: true
                Layout.fillWidth: true
                active: imagesLoaded
                // Made over a few frames, so the first visit doesn't freeze.
                asynchronous: true
                sourceComponent: Component {
                    ImagesWidget {
                        uiScale: root.uiScale
                    }
                }
            }

            Loader {
                Layout.fillHeight: true
                Layout.fillWidth: true
                active: volumesLoaded
                // Made over a few frames, so the first visit doesn't freeze.
                asynchronous: true
                sourceComponent: Component {
                    VolumesWidget {
                        uiScale: root.uiScale
                    }
                }
            }
        }
    }

    // The ⋯ menus of rows and projects: DockerService.openMenu() hands the
    // entries ({icon, label, op, arg, danger}) and where the button is.
    PopupBox {
        id: actionMenu
        property var items: []
        uiScale: root.uiScale
        alignRight: true
        boxWidth: 230 * root.uiScale

        Column {
            width: actionMenu.innerWidth

            Repeater {
                model: actionMenu.items
                delegate: MenuEntry {
                    required property var modelData
                    width: parent.width
                    uiScale: root.uiScale
                    icon: modelData.icon
                    label: modelData.label
                    danger: !!modelData.danger
                    onTapped: {
                        actionMenu.close();
                        DockerService.runOp(modelData.op, modelData.arg);
                    }
                }
            }
        }
    }
    // Asks before what can't be undone; DockerService.askConfirm() from any
    // row, and runs it when confirmed.
    ConfirmDialog {
        id: confirmDialog
        uiScale: root.uiScale
        onConfirmed: (op, arg) => DockerService.runAction(arg[0], arg[1], arg[2])
    }
    Connections {
        target: DockerService
        function onMenuRequested(items, x, y, height) {
            actionMenu.items = items;
            actionMenu.openAt(x, y, height);
        }
        function onConfirmRequested(title, text, confirmLabel, actionType, action, target) {
            confirmDialog.ask(title, text, confirmLabel || "Delete", "docker", [actionType, action, target]);
        }
    }
}
