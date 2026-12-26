import QtQuick
import QtQuick.Layouts
import qs.core
import qs.services
import "../components"

Rectangle {
    id: root

    property real uiScale: 1.0

    // Local pending state for the bulk prune action — cleared via the
    // explicit actionResult signal (see DockerService.qml), matched
    // specifically to "volume prune" so it can't be cleared early by
    // an unrelated action (e.g. a single row's delete) or a periodic
    // stats poll landing at the wrong moment.
    property bool pruning: false

    Connections {
        target: DockerService
        function onActionResult(actionType, action, target, success) {
            if (actionType === "volume" && action === "prune") {
                root.pruning = false;
            }
        }
        function onActionStarted(actionType, action, target) {
            if (actionType === "volume" && action === "prune")
                root.pruning = true;
        }
    }

    color: "transparent"

    ColumnLayout {
        anchors.fill: parent
        spacing: 6 * root.uiScale

        // 1. Header
        TitleCard {
            Layout.fillWidth: true
            uiScale: root.uiScale
            icon: "database"
            title: "Volumes"
            subtitle: DockerService.dockerVolumes.length + " volumes · " + DockerService.dockerVolumes.filter(v => (v.usedBy ?? []).length === 0).length + " unused"

            TextButton {
                compact: false
                icon: "sparkles"
                label: root.pruning ? "Cleaning up..." : "Clean Up"
                loading: root.pruning
                uiScale: root.uiScale
                Layout.preferredWidth: 150 * root.uiScale
                Layout.preferredHeight: 34 * root.uiScale
                onTapped: DockerService.askConfirm("Clean up volumes?", "Removes every volume no container uses, with all the data in them.", "Clean up", "volume", "prune", "")
            }
        }

        ErrorBanner {
            uiScale: root.uiScale
        }

        EmptyState {
            Layout.fillHeight: true
            Layout.fillWidth: true
            visible: !list.hasItems
            uiScale: root.uiScale
            icon: DockerService.errorMessage !== "" ? "unplug" : "database"
            title: DockerService.loading ? "Loading..." : (DockerService.errorMessage !== "" ? "Docker isn't available" : "No volumes")
            hint: DockerService.errorMessage !== "" ? "Check that the Docker service is running" : "Volumes used by containers show up here"
            loading: DockerService.loading
        }

        CustomScrollView {
            id: list
            readonly property bool hasItems: DockerService.dockerVolumes.length > 0
            visible: hasItems
            Layout.fillHeight: true
            Layout.fillWidth: true
            clip: true
            uiScale: root.uiScale

            Column {
                spacing: 6 * root.uiScale
                width: parent.width

                // By name, so new data updates the rows (see KeyedModel).
                KeyedModel {
                    id: volumeRows
                    items: DockerService.dockerVolumes
                    keyField: "name"
                }
                Repeater {
                    model: volumeRows

                    delegate: VolumeRow {
                        required property string key
                        uiScale: root.uiScale
                        vol: volumeRows.byKey[key] ?? ({})
                    }
                }
            }
        }
    }
}
