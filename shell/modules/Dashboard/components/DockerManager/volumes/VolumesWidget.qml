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
    }

    color: Theme.background

    ColumnLayout {
        anchors.fill: parent
        spacing: 6 * root.uiScale

        // 1. Header — same shape as Containers/Images
        Rectangle {
            Layout.fillWidth: true
            border.color: Theme.borderColor
            border.width: Theme.widgetBorderWidth
            color: Theme.cardColor
            height: 54 * root.uiScale
            radius: Math.max(0, Theme.radius - 2)

            RowLayout {
                anchors.fill: parent
                anchors.leftMargin: 14 * root.uiScale
                anchors.rightMargin: 12 * root.uiScale
                spacing: 10 * root.uiScale

                LucideIcon {
                    icon: "database"
                    size: 22 * root.uiScale
                    color: Theme.selected
                }
                Column {
                    spacing: 1 * root.uiScale

                    Text {
                        color: Theme.foreground
                        font.bold: true
                        font.family: Theme.fontName
                        font.pixelSize: Theme.fontTitle * root.uiScale
                        text: "Volumes"
                    }
                    Text {
                        color: Theme.foregroundAlt
                        font.family: Theme.fontName
                        font.pixelSize: Theme.fontCaption * root.uiScale
                        text: DockerService.dockerVolumes.length + " volumes"
                    }
                }
                Item {
                    Layout.fillWidth: true
                }

                NavTile {
                    icon: "sparkles"
                    label: root.pruning ? "Cleaning up..." : "Clean Up"
                    loading: root.pruning
                    uiScale: root.uiScale
                    Layout.preferredWidth: 150 * root.uiScale
                    Layout.preferredHeight: 36 * root.uiScale
                    onTapped: {
                        root.pruning = true;
                        DockerService.pruneVolumes();
                    }
                }
            }
        }

        // 2. Error banner — same pattern as Containers/Images
        Rectangle {
            Layout.fillWidth: true
            border.color: Qt.rgba(Theme.color1.r, Theme.color1.g, Theme.color1.b, 0.40)
            border.width: 1
            color: Qt.rgba(Theme.color1.r, Theme.color1.g, Theme.color1.b, 0.12)
            height: 30 * root.uiScale
            radius: Theme.radiusMedium * root.uiScale
            visible: DockerService.errorMessage !== "" || DockerService.lastActionError !== ""

            RowLayout {
                anchors.fill: parent
                anchors.leftMargin: 12 * root.uiScale
                anchors.rightMargin: 12 * root.uiScale
                spacing: 6 * root.uiScale

                LucideIcon {
                    icon: "triangle-alert"
                    size: 13 * root.uiScale
                    color: Theme.color1
                }
                Text {
                    Layout.fillWidth: true
                    color: Theme.color1
                    elide: Text.ElideRight
                    font.family: Theme.fontName
                    font.pixelSize: Theme.fontCaption * root.uiScale
                    text: DockerService.errorMessage !== "" ? DockerService.errorMessage : (DockerService.lastActionErrorAction + ": " + DockerService.lastActionError)
                    verticalAlignment: Text.AlignVCenter
                }
            }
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
                spacing: 4 * root.uiScale
                width: parent.width

                Repeater {
                    model: DockerService.dockerVolumes

                    delegate: VolumeRow {
                        required property var modelData
                        uiScale: root.uiScale
                        vol: modelData
                    }
                }
            }
        }
    }
}
