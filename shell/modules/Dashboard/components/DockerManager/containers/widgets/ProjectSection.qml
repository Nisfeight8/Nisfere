import QtQuick
import QtQuick.Layouts
import qs.core
import qs.services

Column {
    id: root

    property real uiScale: 1.0
    // The list page, for the highlighted row (see ContainerListPage).
    property var listPage: null
    property bool isExpanded: true
    // Was `property var proj: null` — projRunning below reads
    // proj.containers immediately at binding-evaluation time, which
    // risked a transient null read. required guarantees a real value
    // at creation, same convention used throughout this shell.
    required property var proj

    readonly property int projRunning: (proj.containers ?? []).filter(c => c.status === "running").length

    signal toggleRequested

    // Same spinning experiment as ContainerRow.qml — see its comment
    // for the full reasoning/caveat.
    property string pendingAction: ""

    Connections {
        target: DockerService
        // Compose actions send the WHOLE project object as their
        // "target" (working_dir + config_files — see
        // DockerService.composeAction), not a plain id string like
        // container/image/volume actions do. The daemon echoes back
        // just {working_dir} in action_result for this reason (see
        // docker_manager.py) — working_dir is the stable correlation
        // key here, matched against THIS project's own working_dir so
        // a different project's compose action can never clear this
        // one's spinner.
        function onActionResult(actionType, action, target, success) {
            if (actionType === "compose" && target && target.working_dir === root.proj.working_dir) {
                root.pendingAction = "";
            }
        }
        function onActionStarted(actionType, action, target) {
            if (actionType === "compose" && target && target.working_dir === root.proj.working_dir)
                root.pendingAction = action;
        }
    }

    spacing: 2 * root.uiScale
    width: parent.width

    // Project header
    Rectangle {
        border.color: root.isExpanded ? Qt.rgba(Theme.color4.r, Theme.color4.g, Theme.color4.b, 0.50) : Theme.borderColor
        border.width: Theme.widgetBorderWidth
        color: Theme.cardColor
        height: 58 * root.uiScale
        radius: Theme.radius
        width: parent.width

        Behavior on border.color {
            AnimColor {
                type: Anim.FastEffects
            }
        }

        RowLayout {
            anchors.fill: parent
            anchors.leftMargin: 12 * root.uiScale
            anchors.rightMargin: 14 * root.uiScale
            spacing: 8 * root.uiScale

            // Toggle Icon — was raw "▼"/"▶" text glyphs, replaced
            // with LucideIcon like every other icon in this shell.
            // MouseArea -> HoverHandler+TapHandler.
            Rectangle {
                id: toggleBtn
                color: toggleHover.hovered ? Theme.hoverFill(Theme.color4, Qt.rgba(Theme.color4.r, Theme.color4.g, Theme.color4.b, 0.18)) : "transparent"
                height: 20 * root.uiScale
                radius: Theme.radiusSmall * root.uiScale
                width: 20 * root.uiScale

                LucideIcon {
                    anchors.centerIn: parent
                    icon: root.isExpanded ? "chevron-down" : "chevron-right"
                    size: 12 * root.uiScale
                    color: Theme.color4
                }
                HoverHandler {
                    id: toggleHover
                    cursorShape: Qt.PointingHandCursor
                }
                TapHandler {
                    onTapped: root.toggleRequested()
                }
            }
            Column {
                Layout.fillWidth: true
                spacing: 2 * root.uiScale

                Text {
                    color: Theme.color4
                    font.bold: true
                    font.family: Theme.fontName
                    font.pixelSize: Theme.fontBody * root.uiScale
                    text: root.proj.name
                }
                // The project's folder; a click opens it.
                Text {
                    color: dirHover.hovered ? Theme.color4 : Theme.foregroundAlt
                    elide: Text.ElideMiddle
                    font.family: Theme.fontName
                    font.pixelSize: Theme.fontCaption * root.uiScale
                    font.underline: dirHover.hovered
                    text: root.proj.working_dir || "—"
                    width: Math.min(implicitWidth, 260 * root.uiScale)

                    HoverHandler {
                        id: dirHover
                        enabled: !!root.proj.working_dir
                        cursorShape: Qt.PointingHandCursor
                    }
                    TapHandler {
                        enabled: !!root.proj.working_dir
                        onTapped: DockerService.openFolder(root.proj.working_dir)
                    }
                    StyledToolTip {
                        visible: dirHover.hovered
                        text: "Open the folder"
                    }
                }
            }
            Text {
                color: root.projRunning === root.proj.containers.length ? Theme.color10 : root.projRunning === 0 ? Theme.foregroundAlt : Theme.color3
                font.bold: true
                font.family: Theme.fontName
                font.pixelSize: Theme.fontCaption * root.uiScale
                text: root.projRunning + "/" + root.proj.containers.length
            }

            // Was 4 ActionButton instances — same IconButton
            // replacement as ContainerRow.qml, same reasoning (no raw
            // glyphs, no animated loading dots, no spin/rotation).
            // composeAction takes the FULL project object (not just
            // working_dir) — the daemon's docker_action_async reads
            // both working_dir AND config_files off it.
            Row {
                spacing: 4 * root.uiScale

                IconButton {
                    icon: "play"
                    size: 22 * root.uiScale
                    variant: IconButton.Tonal
                    accent: Theme.color10
                    visible: root.projRunning === 0
                    enabled: root.pendingAction === ""
                    spinning: root.pendingAction === "up"
                    tooltipText: "Start project"
                    onTapped: {
                        root.pendingAction = "up";
                        DockerService.composeAction("up", root.proj);
                    }
                }
                IconButton {
                    icon: "square"
                    size: 22 * root.uiScale
                    variant: IconButton.Tonal
                    accent: Theme.color1
                    visible: root.projRunning > 0
                    enabled: root.pendingAction === ""
                    spinning: root.pendingAction === "stop"
                    tooltipText: "Stop project"
                    onTapped: {
                        root.pendingAction = "stop";
                        DockerService.composeAction("stop", root.proj);
                    }
                }
                IconButton {
                    icon: "refresh-cw"
                    size: 22 * root.uiScale
                    variant: IconButton.Tonal
                    accent: Theme.color3
                    visible: root.projRunning > 0
                    enabled: root.pendingAction === ""
                    spinning: root.pendingAction === "restart"
                    tooltipText: "Restart project"
                    onTapped: {
                        root.pendingAction = "restart";
                        DockerService.composeAction("restart", root.proj);
                    }
                }
                IconButton {
                    icon: "scroll-text"
                    size: 22 * root.uiScale
                    variant: IconButton.Tonal
                    accent: Theme.color4
                    tooltipText: "Follow the logs in a terminal"
                    onTapped: DockerService.followComposeLogs(root.proj)
                }
                IconButton {
                    icon: "cloud-download"
                    size: 22 * root.uiScale
                    variant: IconButton.Tonal
                    accent: Theme.color6
                    enabled: root.pendingAction === ""
                    spinning: root.pendingAction === "pull_up"
                    tooltipText: "Pull newer images and recreate"
                    onTapped: {
                        root.pendingAction = "pull_up";
                        DockerService.composeAction("pull_up", root.proj);
                    }
                }
                IconButton {
                    icon: "x"
                    size: 22 * root.uiScale
                    variant: IconButton.Tonal
                    accent: Theme.color9
                    enabled: root.pendingAction === ""
                    spinning: root.pendingAction === "down"
                    tooltipText: "Tear down project"
                    onTapped: DockerService.askConfirm("Tear down " + root.proj.name + "?", "docker compose down stops and removes the project's containers and networks. Named volumes are kept.", "Tear down", "compose", "down", root.proj)
                }
            }
        }
    }

    // Containers List
    Column {
        bottomPadding: 4 * root.uiScale
        spacing: 2 * root.uiScale
        topPadding: 2 * root.uiScale
        visible: root.isExpanded
        width: parent.width

        Repeater {
            model: root.proj.containers

            delegate: ContainerRow {
                required property var modelData
                uiScale: root.uiScale
                listPage: root.listPage
                cd: modelData
                width: parent.width - 10 * root.uiScale
                x: 10 * root.uiScale
            }
        }
    }
}
