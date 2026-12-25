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
    // specifically to "image prune" so it can't be cleared early by an
    // unrelated action (e.g. a single row's delete) or a periodic
    // stats poll landing at the wrong moment. Was previously cleared
    // via onDataRefreshed, which also fires for the Dashboard's own
    // independent 3s stats-poll timer — meaning an unrelated poll
    // response arriving WHILE this prune was still actually running in
    // the daemon would clear the spinner early, showing "done" before
    // it really was. See DockerService.qml / VolumesWidget.qml for the
    // full reasoning (same fix already applied there).
    property bool pruning: false

    Connections {
        target: DockerService
        function onActionResult(actionType, action, target, success) {
            if (actionType === "image" && action === "prune") {
                root.pruning = false;
            }
        }
        function onActionStarted(actionType, action, target) {
            if (actionType === "image" && action === "prune")
                root.pruning = true;
        }
    }

    color: "transparent"

    // Tags by repository, untagged last; the daemon's list is sorted.
    readonly property var _groups: {
        const byName = {};
        const order = [];
        for (const i of DockerService.dockerImages) {
            if (!byName[i.name]) {
                byName[i.name] = [];
                order.push(i.name);
            }
            byName[i.name].push(i);
        }
        order.sort((a, b) => (a === "<none>") - (b === "<none>"));
        return order.map(name => ({
                    name: name,
                    images: byName[name]
                }));
    }

    // Every image once (a tag is a row, several can share one image).
    readonly property string _total: {
        const seen = {};
        let bytes = 0;
        for (const i of DockerService.dockerImages)
            if (!seen[i.id]) {
                seen[i.id] = true;
                bytes += i.sizeBytes ?? 0;
            }
        return bytes >= 1e9 ? (bytes / 1e9).toFixed(1) + " GB" : Math.round(bytes / 1e6) + " MB";
    }

    ColumnLayout {
        anchors.fill: parent
        spacing: 6 * root.uiScale

        // 1. Header — same shape as ContainerListPage's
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
                    icon: "layers"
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
                        text: "Images"
                    }
                    Text {
                        color: Theme.foregroundAlt
                        font.family: Theme.fontName
                        font.pixelSize: Theme.fontCaption * root.uiScale
                        text: root._groups.length + " repositories · " + DockerService.dockerImages.length + " tags · " + root._total

                    }
                }
                Item {
                    Layout.fillWidth: true
                }

                TextButton {
                    compact: false
                    icon: "sparkles"
                    label: root.pruning ? "Cleaning up..." : "Clean Up"
                    loading: root.pruning
                    uiScale: root.uiScale
                    Layout.preferredWidth: 150 * root.uiScale
                    Layout.preferredHeight: 36 * root.uiScale
                    onTapped: DockerService.askConfirm("Clean up images?", "Removes dangling images: the untagged ones no container uses.", "Clean up", "image", "prune", "")
                }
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
            icon: DockerService.errorMessage !== "" ? "unplug" : "layers"
            title: DockerService.loading ? "Loading..." : (DockerService.errorMessage !== "" ? "Docker isn't available" : "No images")
            hint: DockerService.errorMessage !== "" ? "Check that the Docker service is running" : "Images you pull or build show up here"
            loading: DockerService.loading
        }

        CustomScrollView {
            id: list
            readonly property bool hasItems: DockerService.dockerImages.length > 0
            visible: hasItems
            Layout.fillHeight: true
            Layout.fillWidth: true
            clip: true
            uiScale: root.uiScale

            Column {
                spacing: 8 * root.uiScale
                width: parent.width

                Repeater {
                    model: root._groups

                    delegate: ImageGroup {
                        required property var modelData
                        uiScale: root.uiScale
                        group: modelData
                    }
                }
            }
        }
    }
}
