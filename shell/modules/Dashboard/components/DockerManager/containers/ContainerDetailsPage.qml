import QtQuick
import QtQuick.Layouts
import qs.core
import qs.services

Rectangle {
    id: root

    property real uiScale: 1.0
    property string currentStatus: details ? details.status : ""
    property var details: DockerService.activeContainerDetails

    // Same spinning experiment as ContainerRow.qml — see its comment
    // for the full reasoning/caveat.
    property string pendingAction: ""
    // "logs" or "info", the part shown under the status bar.
    property string view: "logs"

    Connections {
        target: DockerService
        // Matched via actionResult (see DockerService.qml/ChatKit
        // reasoning already applied to ContainerRow/ProjectSection) —
        // NOT the old dataRefreshed signal, which also fires from the
        // Dashboard's own independent 3s stats-poll timer and could
        // clear this prematurely while the real action was still
        // running. root.details can be null here (back button and
        // Component.onDestruction both clear it), hence the guard.
        function onActionResult(actionType, action, target, success) {
            if (actionType === "container" && root.details && target === root.details.id) {
                root.pendingAction = "";
            }
        }
    }

    color: "transparent"

    Component.onDestruction: {
        DockerService.isViewingDetails = false;
        DockerService.stopStream();
        DockerService.liveLogs = "";
    }
    onDetailsChanged: {
        if (!details)
            return;

        if (details.status === "running") {
            DockerService.startStream(details.id, details.logs);
        } else {
            // A stopped container's last lines, also after it stopped while
            // shown (the details are fetched again with logs then).
            DockerService.stopStream();
            DockerService.liveLogs = details.logs || "No logs available";
            DockerService.liveCpu = "0%";
            DockerService.liveRam = "0B";
        }
    }

    Text {
        anchors.centerIn: parent
        color: Theme.foregroundAlt
        font.family: Theme.fontName
        font.pixelSize: Theme.fontBody * root.uiScale
        text: "Loading..."
        visible: !root.details
    }
    ColumnLayout {
        anchors.fill: parent
        anchors.margins: 6 * root.uiScale
        spacing: 12 * root.uiScale
        visible: !!root.details

        RowLayout {
            Layout.fillWidth: true
            spacing: 10 * root.uiScale

            // Back button — was root.StackView.view.pop(StackView.
            // Immediate), which relied on being inside a StackView.
            // ContainersWidget now swaps list/details via AnimLoader
            // driven directly by DockerService.isViewingDetails, so
            // going back is just clearing that flag — no view/stack
            // reference needed at all. Also: raw Nerd Font glyph ->
            // LucideIcon, MouseArea -> TapHandler+HoverHandler.
            Rectangle {
                border.color: Theme.borderColor
                border.width: Theme.widgetBorderWidth
                color: backHover.hovered ? Theme.hoverFill(Theme.selected, Theme.backgroundAlt) : Theme.buttonFill(Theme.selected, "transparent")
                height: 32 * root.uiScale
                radius: Theme.radius
                width: 32 * root.uiScale

                LucideIcon {
                    anchors.centerIn: parent
                    icon: "arrow-left"
                    size: 16 * root.uiScale
                    color: Theme.foreground
                }
                HoverHandler {
                    id: backHover
                    cursorShape: Qt.PointingHandCursor
                }
                TapHandler {
                    onTapped: {
                        DockerService.isViewingDetails = false;
                        DockerService.activeContainerDetails = null;
                    }
                }
            }

            // Container info
            Column {
                Layout.fillWidth: true
                spacing: 2 * root.uiScale

                Text {
                    color: Theme.foreground
                    font.bold: true
                    font.family: Theme.fontName
                    font.pixelSize: Theme.fontHeading * root.uiScale
                    text: root.details ? root.details.name : ""
                }
                Text {
                    color: Theme.foregroundAlt
                    elide: Text.ElideRight
                    font.family: Theme.fontName
                    font.pixelSize: Theme.fontCaption * root.uiScale
                    text: "Image: " + (root.details ? root.details.image : "")
                    width: parent.width
                }
            }

            // Was 3 ActionButton instances — same IconButton
            // replacement as ContainerRow/ProjectSection.
            Row {
                spacing: 6 * root.uiScale

                IconButton {
                    icon: "square-terminal"
                    size: 32 * root.uiScale
                    variant: IconButton.Tonal
                    accent: Theme.color4
                    visible: root.details && root.details.status === "running"
                    tooltipText: "Open a shell"
                    onTapped: DockerService.openShell(root.details.id)
                }
                IconButton {
                    icon: "scroll-text"
                    size: 32 * root.uiScale
                    variant: IconButton.Tonal
                    accent: Theme.color4
                    tooltipText: "Follow the logs in a terminal"
                    onTapped: DockerService.followLogs(root.details.id)
                }
                IconButton {
                    id: copyButton
                    property bool copied: false
                    icon: copied ? "check" : "copy"
                    size: 32 * root.uiScale
                    variant: IconButton.Tonal
                    accent: Theme.color6
                    tooltipText: copied ? "Copied" : "Copy the name"
                    onTapped: {
                        DockerService.copyText(root.details.name);
                        copied = true;
                        copiedTimer.restart();
                    }
                    Timer {
                        id: copiedTimer
                        interval: 1500
                        onTriggered: copyButton.copied = false
                    }
                }
                IconButton {
                    icon: "play"
                    size: 32 * root.uiScale
                    variant: IconButton.Tonal
                    accent: Theme.color10
                    visible: root.details && root.details.status !== "running"
                    enabled: root.pendingAction === ""
                    spinning: root.pendingAction === "start"
                    tooltipText: "Start"
                    onTapped: {
                        root.pendingAction = "start";
                        DockerService.containerAction("start", root.details.id);
                    }
                }
                IconButton {
                    icon: "square"
                    size: 32 * root.uiScale
                    variant: IconButton.Tonal
                    accent: Theme.color1
                    visible: root.details && root.details.status === "running"
                    enabled: root.pendingAction === ""
                    spinning: root.pendingAction === "stop"
                    tooltipText: "Stop"
                    onTapped: {
                        root.pendingAction = "stop";
                        DockerService.containerAction("stop", root.details.id);
                    }
                }
                IconButton {
                    icon: "refresh-cw"
                    size: 32 * root.uiScale
                    variant: IconButton.Tonal
                    accent: Theme.color3
                    visible: root.details && root.details.status === "running"
                    enabled: root.pendingAction === ""
                    spinning: root.pendingAction === "restart"
                    tooltipText: "Restart"
                    onTapped: {
                        root.pendingAction = "restart";
                        DockerService.containerAction("restart", root.details.id);
                    }
                }
            }
        }

        // ── STATUS BAR ────────────────────────────────────────────
        Rectangle {
            Layout.fillWidth: true
            border.color: Theme.borderColor
            border.width: Theme.widgetBorderWidth
            color: Theme.cardColor
            height: 40 * root.uiScale
            radius: Theme.radiusSmall * root.uiScale

            RowLayout {
                anchors.fill: parent
                anchors.margins: 12 * root.uiScale
                spacing: 6 * root.uiScale

                Text {
                    color: Theme.color4
                    font.family: Theme.fontName
                    font.pixelSize: Theme.fontBody * root.uiScale
                    text: "Status: " + (root.details ? root.details.status : "")
                }
                Text {
                    visible: !!root.details?.health
                    color: root.details?.health === "healthy" ? Theme.color10 : root.details?.health === "unhealthy" ? Theme.color1 : Theme.color3
                    font.bold: true
                    font.family: Theme.fontName
                    font.pixelSize: Theme.fontBody * root.uiScale
                    text: "· " + (root.details?.health ?? "")
                }
                Item {
                    Layout.fillWidth: true
                }
                LucideIcon {
                    icon: "cpu"
                    size: 13 * root.uiScale
                    color: Theme.color10
                }
                Text {
                    color: Theme.color10
                    font.bold: true
                    font.family: Theme.fontName
                    font.pixelSize: Theme.fontBody * root.uiScale
                    text: "CPU: " + DockerService.liveCpu
                }
                LucideIcon {
                    icon: "memory-stick"
                    size: 13 * root.uiScale
                    color: Theme.color11
                }
                Text {
                    color: Theme.color11
                    font.bold: true
                    font.family: Theme.fontName
                    font.pixelSize: Theme.fontBody * root.uiScale
                    text: "RAM: " + DockerService.liveRam
                }
            }
        }
        // Logs or Info, as two titles; the one shown is the bright one.
        Row {
            spacing: 16 * root.uiScale

            Repeater {
                model: [["logs", "Logs"], ["info", "Info"]]
                delegate: Text {
                    required property var modelData
                    readonly property bool current: root.view === modelData[0]
                    color: current ? Theme.foreground : viewHover.hovered ? Theme.foreground : Theme.foregroundAlt
                    opacity: current || viewHover.hovered ? 1 : 0.7
                    font.bold: true
                    font.family: Theme.fontName
                    font.pixelSize: Theme.fontTitle * root.uiScale
                    font.underline: current
                    text: modelData[1]

                    HoverHandler {
                        id: viewHover
                        cursorShape: Qt.PointingHandCursor
                    }
                    TapHandler {
                        onTapped: root.view = modelData[0]
                    }
                }
            }
        }
        Rectangle {
            Layout.fillHeight: true
            Layout.fillWidth: true
            visible: root.view === "info"
            border.color: Theme.borderColor
            border.width: Theme.widgetBorderWidth
            color: Theme.cardColor
            radius: Theme.radius

            ContainerInfoView {
                anchors.fill: parent
                anchors.margins: 10 * root.uiScale
                uiScale: root.uiScale
                details: root.details
            }
        }
        Rectangle {
            Layout.fillHeight: true
            Layout.fillWidth: true
            visible: root.view === "logs"
            border.color: Theme.borderColor
            border.width: Theme.widgetBorderWidth
            color: Theme.cardColor
            radius: Theme.radius

            CustomScrollView {
                id: logScroll
                uiScale: root.uiScale

                // Follows new lines only while already at the end, so
                // reading further up isn't pulled back down.
                property bool following: true
                property bool _pinning: false
                function _pin() {
                    _pinning = true;
                    contentY = Math.max(0, contentHeight - height);
                    _pinning = false;
                }
                // Any scroll but our own (wheel, drag, scrollbar) decides.
                onContentYChanged: if (!_pinning)
                    following = contentY >= contentHeight - height - 4
                onContentHeightChanged: if (following)
                    _pin()
                onHeightChanged: if (following)
                    _pin()

                anchors.fill: parent
                anchors.margins: 10 * root.uiScale
                clip: true

                TextEdit {
                    id: logText

                    color: Theme.color2
                    font.family: "Monospace"
                    font.pixelSize: Theme.fontCaption * root.uiScale
                    readOnly: true
                    selectByMouse: true
                    text: DockerService.liveLogs
                    width: parent.width
                    wrapMode: Text.WrapAnywhere
                }
            }
        }
    }
}
