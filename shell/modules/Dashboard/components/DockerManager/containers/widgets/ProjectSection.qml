import QtQuick
import QtQuick.Layouts
import qs.core
import qs.services
import "../../components"

// A compose project as one card: a stripe in its state's color (all
// running, some, none), its name, count and folder, start or stop and
// restart, and a "⋯" menu for the rest; its containers inside.
Rectangle {
    id: root

    property real uiScale: 1.0
    // The list page, for the highlighted row (see ContainerListPage).
    property var listPage: null
    property bool isExpanded: true
    required property var proj

    readonly property int projRunning: (proj.containers ?? []).filter(c => c.status === "running").length
    readonly property int projTotal: (proj.containers ?? []).length
    readonly property color tone: projRunning === 0 ? Theme.foregroundAlt : projRunning === projTotal ? Theme.color10 : Theme.color3

    signal toggleRequested

    // Which compose action is in flight, so only that button spins. Compose
    // targets come back as {working_dir}, the project's stable key.
    property string pendingAction: ""
    Connections {
        target: DockerService
        function onActionResult(actionType, action, target, success) {
            if (actionType === "compose" && target && target.working_dir === root.proj.working_dir)
                root.pendingAction = "";
        }
        function onActionStarted(actionType, action, target) {
            if (actionType === "compose" && target && target.working_dir === root.proj.working_dir)
                root.pendingAction = action;
        }
    }

    width: parent.width
    implicitHeight: body.implicitHeight
    radius: Theme.radius
    color: Theme.cardColor
    border.color: Theme.borderColor
    border.width: Theme.widgetBorderWidth
    clip: true

    // The state stripe, inside the card's left edge.
    Rectangle {
        x: Theme.widgetBorderWidth
        y: Theme.radius / 2
        width: 3 * root.uiScale
        height: parent.height - Theme.radius
        radius: width / 2
        color: root.tone
    }

    Column {
        id: body
        width: parent.width
        bottomPadding: root.isExpanded ? 6 * root.uiScale : 0

        // Header
        Item {
            width: parent.width
            height: 52 * root.uiScale

            RowLayout {
                anchors.fill: parent
                anchors.leftMargin: 12 * root.uiScale
                anchors.rightMargin: 10 * root.uiScale
                spacing: 8 * root.uiScale

                // Name, count and folder; a click opens or folds the project.
                Item {
                    Layout.fillWidth: true
                    Layout.fillHeight: true

                    TapHandler {
                        onTapped: root.toggleRequested()
                    }
                    HoverHandler {
                        cursorShape: Qt.PointingHandCursor
                    }

                    RowLayout {
                        anchors.fill: parent
                        spacing: 8 * root.uiScale

                        LucideIcon {
                            icon: root.isExpanded ? "chevron-down" : "chevron-right"
                            size: 14 * root.uiScale
                            color: Theme.foregroundAlt
                        }
                        Column {
                            Layout.fillWidth: true
                            spacing: 2 * root.uiScale

                            Row {
                                spacing: 8 * root.uiScale

                                Text {
                                    anchors.verticalCenter: parent.verticalCenter
                                    color: Theme.foreground
                                    font.bold: true
                                    font.family: Theme.fontName
                                    font.pixelSize: Theme.fontBody * 1.05 * root.uiScale
                                    text: root.proj.name
                                }
                                TagPill {
                                    anchors.verticalCenter: parent.verticalCenter
                                    uiScale: root.uiScale
                                    tint: root.tone
                                    text: root.projRunning + "/" + root.projTotal + " running"
                                }
                            }
                            // The folder; a click opens it (and keeps the click).
                            Text {
                                width: Math.min(implicitWidth, parent.width)
                                color: dirArea.containsMouse ? Theme.selected : Theme.foregroundAlt
                                elide: Text.ElideMiddle
                                font.family: Theme.fontName
                                font.pixelSize: Theme.fontCaption * 0.9 * root.uiScale
                                font.underline: dirArea.containsMouse
                                text: root.proj.working_dir || "—"

                                MouseArea {
                                    id: dirArea
                                    anchors.fill: parent
                                    enabled: !!root.proj.working_dir
                                    hoverEnabled: true
                                    cursorShape: Qt.PointingHandCursor
                                    onClicked: DockerService.openFolder(root.proj.working_dir)
                                }
                                StyledToolTip {
                                    visible: dirArea.containsMouse
                                    text: "Open the folder"
                                }
                            }
                        }
                    }
                }

                RowAction {
                    uiScale: root.uiScale
                    icon: "refresh-cw"
                    accent: Theme.color3
                    visible: root.projRunning > 0
                    enabled: root.pendingAction === ""
                    spinning: root.pendingAction === "restart"
                    tooltipText: "Restart project"
                    onTapped: DockerService.composeAction("restart", root.proj)
                }
                RowAction {
                    id: more
                    uiScale: root.uiScale
                    icon: "ellipsis"
                    accent: Theme.selected
                    spinning: root.pendingAction === "pull_up" || root.pendingAction === "down"
                    enabled: root.pendingAction === ""
                    tooltipText: "More"
                    onTapped: DockerService.openMenu([
                        {
                            icon: "scroll-text",
                            label: "Follow logs in a terminal",
                            op: "composeLogs",
                            arg: root.proj
                        },
                        {
                            icon: "cloud-download",
                            label: "Pull newer images & recreate",
                            op: "pullUp",
                            arg: root.proj
                        },
                        {
                            icon: "folder-open",
                            label: "Open the folder",
                            op: "openFolder",
                            arg: root.proj.working_dir
                        },
                        {
                            icon: "trash-2",
                            label: "Tear down (compose down)",
                            danger: true,
                            op: "down",
                            arg: root.proj
                        }
                    ], more)
                }
                // Up or stop: always there.
                RowAction {
                    uiScale: root.uiScale
                    icon: root.projRunning > 0 ? "square" : "play"
                    accent: root.projRunning > 0 ? Theme.color1 : Theme.color10
                    iconColor: root.projRunning > 0 ? Theme.foreground : Theme.color10
                    enabled: root.pendingAction === ""
                    spinning: root.pendingAction === "up" || root.pendingAction === "stop"
                    tooltipText: root.projRunning > 0 ? "Stop project" : "Start project"
                    onTapped: DockerService.composeAction(root.projRunning > 0 ? "stop" : "up", root.proj)
                }
            }
        }

        // Containers
        Rectangle {
            visible: root.isExpanded
            x: 12 * root.uiScale
            width: parent.width - 24 * root.uiScale
            height: 1
            color: Theme.borderColor
            opacity: 0.5
        }
        Column {
            visible: root.isExpanded
            x: 6 * root.uiScale
            width: parent.width - 12 * root.uiScale
            topPadding: 4 * root.uiScale
            spacing: 1

            Repeater {
                model: root.proj.containers
                delegate: ContainerRow {
                    required property var modelData
                    uiScale: root.uiScale
                    listPage: root.listPage
                    cd: modelData
                }
            }
        }
    }
}
