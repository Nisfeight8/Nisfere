import QtQuick
import QtQuick.Layouts
import qs.core
import qs.services
import "../../components"

// A compose project as one card: a stripe in its state's color (all
// running, some, none), its name, count and folder, start or stop and
// restart, and a "⋯" menu for the rest; its containers inside.
Card {
    id: root

    property real uiScale: 1.0
    // The list page, for the highlighted row (see ContainerListPage).
    property var listPage: null
    property bool isExpanded: true
    required property var proj

    readonly property int projRunning: (proj.containers ?? []).filter(c => c.status === "running").length
    readonly property int projTotal: (proj.containers ?? []).length
    readonly property color tone: projRunning === 0 ? Theme.foregroundAlt : projRunning === projTotal ? Theme.color10 : Theme.color3

    // Its compose files when there are several sets, each a stack shown
    // apart; one stack is shown as a plain list.
    readonly property var stacks: (proj.stacks ?? []).length > 1 ? proj.stacks : []
    function _stackContainers(stack) {
        return (proj.containers ?? []).filter(c => c.configFiles === stack.key);
    }

    signal toggleRequested

    // Which compose action is in flight, so only that button spins. Compose
    // targets come back as {working_dir}, the project's stable key.
    // A stack's action comes back with its files: _stackPending keeps it
    // by those, apart from the project's own.
    property string pendingAction: ""
    property var _stackPending: ({})
    function _setStackPending(files, action) {
        const next = Object.assign({}, _stackPending);
        if (action)
            next[files.join(",")] = action;
        else
            delete next[files.join(",")];
        _stackPending = next;
    }
    Connections {
        target: DockerService
        function onActionResult(actionType, action, target, success) {
            if (actionType !== "compose" || !target || target.working_dir !== root.proj.working_dir)
                return;
            if (target.files)
                root._setStackPending(target.files, "");
            else
                root.pendingAction = "";
        }
        function onActionStarted(actionType, action, target) {
            if (actionType !== "compose" || !target || target.working_dir !== root.proj.working_dir)
                return;
            if (target.files)
                root._setStackPending(target.files, action);
            else
                root.pendingAction = action;
        }
    }

    width: parent.width
    implicitHeight: body.implicitHeight
    clip: true

    // The state stripe, inside the card's left edge.
    Rectangle {
        x: Theme.innerBorderWidth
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
                                Tag {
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

            // One set of compose files: the containers as they come. By id,
            // so a poll updates the rows (see KeyedModel).
            KeyedModel {
                id: rows
                items: root.stacks.length > 0 ? [] : (root.proj.containers ?? [])
            }
            Repeater {
                model: rows
                delegate: ContainerRow {
                    required property string key
                    uiScale: root.uiScale
                    listPage: root.listPage
                    cd: rows.byKey[key] ?? ({})
                }
            }

            // Several: each stack under its file's name, in the order they
            // were brought up, with its own up or stop.
            KeyedModel {
                id: stackModel
                items: root.stacks
                keyField: "key"
            }
            Repeater {
                model: stackModel
                delegate: Column {
                    id: stackItem
                    required property string key
                    readonly property var modelData: stackModel.byKey[key] ?? ({
                            files: [],
                            missing: []
                        })
                    readonly property var shown: root._stackContainers(modelData)
                    readonly property int running: shown.filter(c => c.status === "running").length
                    readonly property bool gone: (modelData.missing ?? []).length > 0
                    readonly property string pending: root._stackPending[modelData.files.join(",")] ?? ""
                    readonly property color tone: gone ? Theme.color3 : Theme.selected
                    width: parent.width
                    visible: shown.length > 0
                    topPadding: 6 * root.uiScale
                    spacing: 2 * root.uiScale

                    // The stack's header: a band in the accent color, so it
                    // reads as a group and not as one more container.
                    Rectangle {
                        width: parent.width
                        height: 38 * root.uiScale
                        radius: Theme.radiusMedium
                        color: Theme.wash(stackItem.tone, 0.09)
                        border.width: Theme.innerBorderWidth > 0 ? 1 : 0
                        border.color: Qt.rgba(stackItem.tone.r, stackItem.tone.g, stackItem.tone.b, 0.22)

                        RowLayout {
                            anchors.fill: parent
                            anchors.leftMargin: 8 * root.uiScale
                            anchors.rightMargin: 6 * root.uiScale
                            spacing: 8 * root.uiScale

                            IconDisc {
                                uiScale: root.uiScale
                                size: 24 * root.uiScale
                                icon: "file-text"
                                tone: stackItem.tone
                            }
                            Text {
                                Layout.maximumWidth: Math.ceil(implicitWidth)
                                Layout.fillWidth: true
                                color: Theme.foreground
                                elide: Text.ElideMiddle
                                font.bold: true
                                font.family: Theme.fontName
                                font.pixelSize: Theme.fontBody * root.uiScale
                                text: stackItem.modelData.files.map(f => f.split("/").pop()).join(" + ") || "no compose file"
                            }
                            Tag {
                                visible: stackItem.gone
                                uiScale: root.uiScale
                                tint: Theme.color3
                                text: "file missing"
                            }
                            Tag {
                                uiScale: root.uiScale
                                tint: stackItem.running === 0 ? Theme.foregroundAlt : stackItem.running === stackItem.shown.length ? Theme.color10 : Theme.color3
                                text: stackItem.running + "/" + stackItem.shown.length
                            }
                            Item {
                                Layout.fillWidth: true
                            }
                            RowAction {
                                uiScale: root.uiScale
                                size: 24 * root.uiScale
                                icon: stackItem.running > 0 ? "square" : "play"
                                accent: stackItem.running > 0 ? Theme.color1 : Theme.color10
                                iconColor: stackItem.running > 0 ? Theme.foreground : Theme.color10
                                enabled: stackItem.pending === "" && root.pendingAction === ""
                                spinning: stackItem.pending !== ""
                                tooltipText: stackItem.running > 0 ? "Stop these" : stackItem.gone ? "Start these (their file is gone, so as they are)" : "Bring these up"
                                onTapped: DockerService.stackAction(stackItem.running > 0 ? "stop" : "up", root.proj, stackItem.modelData)
                            }
                        }
                    }
                    // Its containers, set in under it with a guide line.
                    Item {
                        width: parent.width
                        height: stackRows.implicitHeight

                        Rectangle {
                            x: 19 * root.uiScale
                            width: 2 * root.uiScale
                            height: parent.height - 6 * root.uiScale
                            radius: width / 2
                            color: Qt.rgba(stackItem.tone.r, stackItem.tone.g, stackItem.tone.b, 0.3)
                        }
                        Column {
                            id: stackRows
                            x: 26 * root.uiScale
                            width: parent.width - x
                            spacing: 1

                            KeyedModel {
                                id: stackContainers
                                items: stackItem.shown
                            }
                            Repeater {
                                model: stackContainers
                                delegate: ContainerRow {
                                    required property string key
                                    uiScale: root.uiScale
                                    listPage: root.listPage
                                    cd: stackContainers.byKey[key] ?? ({})
                                }
                            }
                        }
                    }
                }
            }
        }
    }
}
