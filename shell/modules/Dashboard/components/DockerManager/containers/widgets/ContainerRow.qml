import QtQuick
import QtQuick.Layouts
import qs.core
import qs.services
import "../../components"

// One container, flat inside its section's card: name and image, its state,
// health and ports. The main action (start or stop) always shows; the rest
// appear while the row is under the pointer or picked with the keys.
Rectangle {
    id: root

    property real uiScale: 1.0
    required property var cd
    // The list page that keeps the highlighted row; keys and the
    // pointer light the same one.
    property var listPage: null
    readonly property bool _lit: rowHover.hovered || (listPage !== null && listPage.currentId === cd.id)
    readonly property bool _running: cd.status === "running"

    property string _registeredId: ""
    function _register() {
        if (!listPage)
            return;
        if (_registeredId !== "" && listPage._rowsById[_registeredId] === root)
            delete listPage._rowsById[_registeredId];
        _registeredId = cd.id;
        listPage._rowsById[_registeredId] = root;
    }
    Component.onCompleted: _register()
    onCdChanged: _register()
    Component.onDestruction: {
        if (listPage && listPage._rowsById[_registeredId] === root)
            delete listPage._rowsById[_registeredId];
    }

    // Which action is in flight, so only that button spins. Set when the
    // action is sent (actionStarted) and cleared by its action_result.
    property string pendingAction: ""
    Connections {
        target: DockerService
        function onActionResult(actionType, action, target, success) {
            if (actionType === "container" && target === root.cd.id)
                root.pendingAction = "";
        }
        function onActionStarted(actionType, action, target) {
            if (actionType === "container" && target === root.cd.id)
                root.pendingAction = action;
        }
    }

    width: parent.width
    height: 46 * root.uiScale
    radius: Math.max(0, Theme.radius - 4)
    color: root._lit ? Qt.rgba(Theme.foreground.r, Theme.foreground.g, Theme.foreground.b, 0.06) : "transparent"

    Behavior on color {
        AnimColor {
            type: Anim.FastEffects
        }
    }

    // The whole row under the pointer: shows the actions.
    HoverHandler {
        id: rowHover
        onHoveredChanged: {
            if (!root.listPage)
                return;
            if (hovered)
                root.listPage.currentId = root.cd.id;
            else if (root.listPage.currentId === root.cd.id)
                root.listPage.currentId = "";
        }
    }

    RowLayout {
        anchors.fill: parent
        anchors.leftMargin: 10 * root.uiScale
        anchors.rightMargin: 6 * root.uiScale
        spacing: 8 * root.uiScale

        // Opens the details. Kept apart from the buttons: a TapHandler
        // here would also fire under them. Port chips take their own click.
        Item {
            Layout.fillWidth: true
            Layout.fillHeight: true

            TapHandler {
                onTapped: DockerService.requestAndNavigate(root.cd.id)
            }
            HoverHandler {
                cursorShape: Qt.PointingHandCursor
            }

            Column {
                anchors.verticalCenter: parent.verticalCenter
                width: parent.width
                spacing: 3 * root.uiScale

                Row {
                    width: parent.width
                    spacing: 8 * root.uiScale

                    Text {
                        id: nameText
                        anchors.verticalCenter: parent.verticalCenter
                        width: Math.min(implicitWidth, parent.width - statusPill.width - healthPill.width - 16 * root.uiScale)
                        color: Theme.foreground
                        elide: Text.ElideRight
                        font.bold: true
                        font.family: Theme.fontName
                        font.pixelSize: Theme.fontBody * root.uiScale
                        text: (cd.service && cd.service !== "N/A") ? cd.service : cd.name
                    }
                    StatusPill {
                        id: statusPill
                        anchors.verticalCenter: parent.verticalCenter
                        uiScale: root.uiScale
                        status: cd.status
                        statusText: cd.statusText ?? ""
                    }
                    TagPill {
                        id: healthPill
                        anchors.verticalCenter: parent.verticalCenter
                        visible: (cd.health ?? "") !== ""
                        width: visible ? implicitWidth : 0
                        uiScale: root.uiScale
                        tint: cd.health === "healthy" ? Theme.color10 : cd.health === "unhealthy" ? Theme.color1 : Theme.color3
                        text: cd.health ?? ""
                    }
                }
                Row {
                    width: parent.width
                    spacing: 6 * root.uiScale

                    Text {
                        anchors.verticalCenter: parent.verticalCenter
                        width: Math.min(implicitWidth, parent.width * 0.5)
                        color: Theme.foregroundAlt
                        elide: Text.ElideMiddle
                        font.family: Theme.fontName
                        font.pixelSize: Theme.fontCaption * 0.9 * root.uiScale
                        text: cd.image ?? ""
                    }
                    Repeater {
                        model: (cd.ports ?? []).slice(0, 3)
                        delegate: PortChip {
                            required property var modelData
                            anchors.verticalCenter: parent.verticalCenter
                            uiScale: root.uiScale
                            port: modelData
                            implicitHeight: 16 * root.uiScale
                        }
                    }
                    Text {
                        visible: (cd.ports ?? []).length > 3
                        anchors.verticalCenter: parent.verticalCenter
                        color: Theme.foregroundAlt
                        font.family: Theme.fontName
                        font.pixelSize: Theme.fontCaption * 0.9 * root.uiScale
                        text: "+" + ((cd.ports ?? []).length - 3)
                    }
                }
            }
        }

        // The rest, while the row is lit (or busy).
        Row {
            spacing: 2 * root.uiScale
            visible: root._lit || root.pendingAction !== ""

            RowAction {
                uiScale: root.uiScale
                icon: "refresh-cw"
                accent: Theme.color3
                visible: root._running
                enabled: root.pendingAction === ""
                spinning: root.pendingAction === "restart"
                tooltipText: "Restart"
                onTapped: DockerService.containerAction("restart", root.cd.id)
            }
            RowAction {
                uiScale: root.uiScale
                icon: "square-terminal"
                accent: Theme.color4
                visible: root._running
                tooltipText: "Open a shell"
                onTapped: DockerService.openShell(root.cd.id)
            }
            RowAction {
                id: more
                uiScale: root.uiScale
                icon: "ellipsis"
                accent: Theme.selected
                tooltipText: "More"
                onTapped: DockerService.openMenu([
                    {
                        icon: "scroll-text",
                        label: "Follow logs in a terminal",
                        op: "logs",
                        arg: root.cd.id
                    },
                    {
                        icon: "copy",
                        label: "Copy name",
                        op: "copy",
                        arg: root.cd.name
                    },
                    {
                        icon: "copy",
                        label: "Copy ID",
                        op: "copy",
                        arg: root.cd.id
                    }
                ], more)
            }
            RowAction {
                uiScale: root.uiScale
                icon: "trash-2"
                accent: Theme.color1
                enabled: root.pendingAction === ""
                spinning: root.pendingAction === "delete"
                tooltipText: "Delete"
                onTapped: DockerService.askConfirm("Delete container?", root.cd.name + " is stopped if it runs, then removed with its anonymous volumes.", "Delete", "container", "delete", root.cd.id)
            }
        }

        // Start or stop: always there.
        RowAction {
            uiScale: root.uiScale
            icon: root._running ? "square" : "play"
            accent: root._running ? Theme.color1 : Theme.color10
            iconColor: root._running ? Theme.foreground : Theme.color10
            enabled: root.pendingAction === ""
            spinning: root.pendingAction === "start" || root.pendingAction === "stop"
            tooltipText: root._running ? "Stop" : "Start"
            onTapped: DockerService.containerAction(root._running ? "stop" : "start", root.cd.id)
        }
    }
}
