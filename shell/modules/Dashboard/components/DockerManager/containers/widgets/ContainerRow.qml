import QtQuick
import QtQuick.Layouts
import qs.core
import qs.services
import "../../components"

Rectangle {
    id: root

    property real uiScale: 1.0
    // Was `property var cd: null` — every binding below reads cd.xxx
    // immediately, which risked a transient null read during binding
    // evaluation order. required means QML guarantees a real value is
    // supplied at creation time, same convention as GitManager's
    // repoPath and SearchResultRow's modelData elsewhere in this
    // shell.
    required property var cd
    // The list page that keeps the highlighted row; keys and the
    // pointer light the same one.
    property var listPage: null
    readonly property bool _lit: rowHover.hovered || (listPage !== null && listPage.currentId === cd.id)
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

    // EXPERIMENT — testing IconButton's `spinning` (RotationAnimator)
    // for real per-action loading feedback, per explicit request. This
    // shell has avoided spin/rotation elsewhere (GitManager's refresh,
    // SysMon) due to a past experience of it hanging Quickshell — if
    // that happens here too, revert to the same dim+disable pattern
    // used there instead of this block.
    //
    // Tracks WHICH action is in flight (not just a single bool) so
    // only the button you actually clicked spins, not all four at
    // once. Reset via the daemon's explicit action_result (see
    // DockerService.qml), matched to THIS container's id — not the
    // old dataRefreshed signal, which also fires from the Dashboard's
    // own independent 3s stats-poll timer and could clear this
    // prematurely while the real action was still running (see the
    // chat/DockerService.qml's actionResult comment for the full
    // reasoning).
    property string pendingAction: ""

    Connections {
        target: DockerService
        function onActionResult(actionType, action, target, success) {
            if (actionType === "container" && target === root.cd.id) {
                root.pendingAction = "";
            }
        }
        function onActionStarted(actionType, action, target) {
            if (actionType === "container" && target === root.cd.id)
                root.pendingAction = action;
        }
    }

    function statusColor(s) {
        if (s === "running")
            return Theme.color10;
        if (s === "restarting")
            return Theme.color3;
        if (s === "paused")
            return Theme.color11;
        if (s === "created")
            return Theme.color6;
        if (s === "dead")
            return Theme.color1;
        return Theme.foregroundAlt;
    }

    border.color: cd.status === "running" ? Qt.rgba(Theme.color10.r, Theme.color10.g, Theme.color10.b, 0.25) : Qt.rgba(Theme.borderColor.r, Theme.borderColor.g, Theme.borderColor.b, 0.40)
    border.width: Theme.widgetBorderWidth
    color: Theme.cardColor
    height: 42 * root.uiScale
    radius: Theme.radius
    width: parent.width

    Rectangle {
        anchors.fill: parent
        color: Theme.color4
        opacity: root._lit ? 0.07 : 0.0
        radius: parent.radius

        Behavior on opacity {
            NumberAnimation {
                duration: 80
            }
        }
    }

    RowLayout {
        anchors.fill: parent
        anchors.leftMargin: 10 * root.uiScale
        anchors.rightMargin: 10 * root.uiScale
        spacing: 8 * root.uiScale

        // Navigate-to-details is scoped to JUST this sub-Item (status
        // dot + name/status), NOT the whole row — was a TapHandler on
        // `root` covering the entire row including the action buttons
        // below, so clicking start/stop/restart/delete ALSO triggered
        // navigation to details. Same class of bug (and same spatial-
        // separation fix) as SearchResultRow's actions vs. row-
        // activation area earlier in this shell's cleanup — TapHandler
        // doesn't automatically stop an overlapping parent-level
        // handler from also firing, so the fix is giving each its own
        // non-overlapping hit area rather than relying on event
        // propagation semantics.
        Item {
            Layout.fillWidth: true
            implicitHeight: navigableRow.implicitHeight

            RowLayout {
                id: navigableRow
                anchors.fill: parent
                spacing: 8 * root.uiScale

                Rectangle {
                    color: root.statusColor(cd.status)
                    height: 8 * root.uiScale
                    radius: height / 2
                    width: 8 * root.uiScale

                    SequentialAnimation on opacity {
                        loops: Animation.Infinite
                        running: cd.status === "running"

                        NumberAnimation {
                            duration: 950
                            easing.type: Easing.InOutSine
                            to: 0.30
                        }
                        NumberAnimation {
                            duration: 950
                            easing.type: Easing.InOutSine
                            to: 1.00
                        }
                    }
                }
                Column {
                    Layout.fillWidth: true
                    spacing: 1 * root.uiScale

                    Text {
                        color: Theme.foreground
                        elide: Text.ElideRight
                        font.bold: true
                        font.family: Theme.fontName
                        font.pixelSize: Theme.fontBody * root.uiScale
                        text: (cd.service && cd.service !== "N/A") ? cd.service : cd.name
                        width: parent.width
                    }
                    Row {
                        spacing: 6 * root.uiScale

                        // "Up 2 hours", "Exited (137) 3 minutes ago": the
                        // uptime or the exit code; health has its own tag.
                        Text {
                            color: root.statusColor(cd.status)
                            font.family: Theme.fontName
                            font.pixelSize: Theme.fontCaption * root.uiScale
                            text: (cd.statusText || cd.status).replace(/\s*\((healthy|unhealthy|health: starting)\)/, "")
                        }
                        Text {
                            visible: (cd.health ?? "") !== ""
                            color: cd.health === "healthy" ? Theme.color10 : cd.health === "unhealthy" ? Theme.color1 : Theme.color3
                            font.bold: true
                            font.family: Theme.fontName
                            font.pixelSize: Theme.fontCaption * root.uiScale
                            text: "· " + cd.health
                        }
                    }
                }
            }

            HoverHandler {
                id: rowHover
                cursorShape: Qt.PointingHandCursor
                onHoveredChanged: {
                    if (!root.listPage)
                        return;
                    if (hovered)
                        root.listPage.currentId = root.cd.id;
                    else if (root.listPage.currentId === root.cd.id)
                        root.listPage.currentId = "";
                }
            }
            TapHandler {
                onTapped: DockerService.requestAndNavigate(root.cd.id)
            }
        }

        // Published ports, outside the area that opens the details so a
        // click opens the port only. A few, then how many more.
        Row {
            spacing: 4 * root.uiScale
            visible: (cd.ports ?? []).length > 0

            Repeater {
                model: (cd.ports ?? []).slice(0, 3)
                delegate: PortChip {
                    required property var modelData
                    uiScale: root.uiScale
                    port: modelData
                }
            }
            Text {
                visible: (cd.ports ?? []).length > 3
                anchors.verticalCenter: parent.verticalCenter
                color: Theme.foregroundAlt
                font.family: Theme.fontName
                font.pixelSize: Theme.fontCaption * root.uiScale
                text: "+" + ((cd.ports ?? []).length - 3)
            }
        }

        // Was 4 ActionButton instances (custom component, raw unicode
        // glyphs, animated "..." loading dots tied to the global
        // DockerService.dataRefreshed signal). Replaced with the core
        // IconButton — matches every other icon-button in this shell
        // (LucideIcon-based, not raw glyphs).
        Row {
            spacing: 4 * root.uiScale

            IconButton {
                icon: "play"
                size: 22 * root.uiScale
                variant: IconButton.Tonal
                accent: Theme.color10
                visible: cd.status !== "running"
                enabled: root.pendingAction === ""
                spinning: root.pendingAction === "start"
                tooltipText: "Start"
                onTapped: {
                    root.pendingAction = "start";
                    DockerService.containerAction("start", cd.id);
                }
            }
            IconButton {
                icon: "square"
                size: 22 * root.uiScale
                variant: IconButton.Tonal
                accent: Theme.color1
                visible: cd.status === "running"
                enabled: root.pendingAction === ""
                spinning: root.pendingAction === "stop"
                tooltipText: "Stop"
                onTapped: {
                    root.pendingAction = "stop";
                    DockerService.containerAction("stop", cd.id);
                }
            }
            IconButton {
                icon: "refresh-cw"
                size: 22 * root.uiScale
                variant: IconButton.Tonal
                accent: Theme.color3
                visible: cd.status === "running"
                enabled: root.pendingAction === ""
                spinning: root.pendingAction === "restart"
                tooltipText: "Restart"
                onTapped: {
                    root.pendingAction = "restart";
                    DockerService.containerAction("restart", cd.id);
                }
            }
            IconButton {
                icon: "square-terminal"
                size: 22 * root.uiScale
                variant: IconButton.Tonal
                accent: Theme.color4
                visible: cd.status === "running"
                tooltipText: "Open a shell"
                onTapped: DockerService.openShell(root.cd.id)
            }
            IconButton {
                icon: "x"
                size: 22 * root.uiScale
                variant: IconButton.Tonal
                accent: Theme.color1
                enabled: root.pendingAction === ""
                spinning: root.pendingAction === "delete"
                tooltipText: "Delete"
                onTapped: DockerService.askConfirm("Delete container?", root.cd.name + " is stopped if it runs, then removed with its anonymous volumes.", "Delete", "container", "delete", root.cd.id)
            }
        }
    }
}
