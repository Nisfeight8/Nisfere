import QtQuick
import QtQuick.Layouts
import qs.core
import qs.services

// A program's processes as one row (name, ×N, CPU, memory with a bar, PID),
// opened to show each process with its command. Under the pointer, or while
// the keys are on it: End, and ⋯ for Force kill and copying. Processes of
// another user or of the session itself show a lock instead.
Rectangle {
    id: root

    property real uiScale: 1.0
    // {name, cpuPercent, memMb, isSystem, pid, count, children: [process]}
    property var group: ({})
    property real maxMemMb: 1
    property bool expanded: false
    property bool current: false
    property bool ending: false
    signal toggled
    signal pointed(bool inside)
    // op: end, kill, menu; arg: what it applies to, anchor: the button.
    signal op(string op, var arg, var anchor)

    readonly property var _children: group.children ?? []
    readonly property bool _multiple: (group.count ?? 1) > 1
    readonly property var _killable: _children.filter(p => !p.isSystem && !p.protected)
    readonly property bool _locked: _killable.length === 0
    readonly property bool _showActions: hover.hovered || current

    function _target(list) {
        return {
            name: root.group.name,
            targets: list.map(p => ({
                        pid: p.pid,
                        start: p.start
                    })),
            count: list.length,
            // One process: what ⋯ can copy.
            pid: root._multiple ? 0 : root.group.pid,
            cmd: root._multiple ? "" : (root._children[0]?.cmd ?? "")
        };
    }
    function memText(mb) {
        return mb >= 1024 ? (mb / 1024).toFixed(1) + " GB" : mb.toFixed(mb < 10 ? 1 : 0) + " MB";
    }

    implicitHeight: column.implicitHeight
    radius: Theme.radiusMedium
    color: current || hover.hovered ? Qt.rgba(Theme.foreground.r, Theme.foreground.g, Theme.foreground.b, Theme.enableWidgetBorders ? 0.05 : 0.07) : "transparent"
    clip: true

    HoverHandler {
        id: hover
        onHoveredChanged: root.pointed(hovered)
    }

    ColumnLayout {
        id: column
        anchors.left: parent.left
        anchors.right: parent.right
        spacing: 0

        RowLayout {
            Layout.fillWidth: true
            Layout.preferredHeight: 40 * root.uiScale
            Layout.leftMargin: 8 * root.uiScale
            Layout.rightMargin: 4 * root.uiScale
            spacing: 8 * root.uiScale

            // A click on the row opens it; not on its buttons, which have
            // their own.
            TapHandler {
                enabled: root._multiple && !actionsHover.hovered
                onTapped: root.toggled()
            }

            // The app's icon, else a generic one.
            Item {
                Layout.preferredWidth: 20 * root.uiScale
                Layout.preferredHeight: 20 * root.uiScale
                readonly property string iconName: DesktopEntryService.lookup(root.group.name ?? "")?.icon ?? ""
                Image {
                    id: appIcon
                    anchors.fill: parent
                    source: parent.iconName !== "" ? DesktopEntryService.resolveIconPath(parent.iconName) : ""
                    sourceSize.width: width
                    sourceSize.height: height
                    fillMode: Image.PreserveAspectFit
                    asynchronous: true
                    visible: status === Image.Ready
                }
                LucideIcon {
                    anchors.centerIn: parent
                    visible: appIcon.status !== Image.Ready
                    icon: root.group.isSystem ? "cog" : "app-window"
                    size: 14 * root.uiScale
                    color: Theme.foregroundAlt
                }
            }

            // Name, how many, whose.
            RowLayout {
                Layout.fillWidth: true
                Layout.preferredWidth: 0
                spacing: 6 * root.uiScale

                Text {
                    Layout.fillWidth: true
                    // Rounded up: the layout gives whole pixels, and a fraction short
                    // is enough to elide it.
                    Layout.maximumWidth: Math.ceil(implicitWidth)
                    color: Theme.foreground
                    elide: Text.ElideRight
                    font.family: Theme.fontName
                    font.pixelSize: Theme.fontBody * root.uiScale
                    text: root.group.name ?? ""
                }
                Tag {
                    visible: root._multiple
                    uiScale: root.uiScale
                    tint: Theme.foreground
                    text: "×" + root.group.count
                }
                Tag {
                    visible: root.group.isSystem ?? false
                    uiScale: root.uiScale
                    tint: Theme.foregroundAlt
                    text: "system"
                }
                Item {
                    Layout.fillWidth: true
                }
            }

            Text {
                Layout.preferredWidth: 64 * root.uiScale
                horizontalAlignment: Text.AlignRight
                color: (root.group.cpuPercent ?? 0) > 50 ? Theme.color1 : (root.group.cpuPercent ?? 0) > 15 ? Theme.color3 : Theme.foreground
                font.family: Theme.fontName
                font.pixelSize: Theme.fontCaption * 1.05 * root.uiScale
                text: (root.group.cpuPercent ?? 0).toFixed(1) + "%"
            }

            // Memory, with a bar against the heaviest in the list.
            RowLayout {
                Layout.preferredWidth: 140 * root.uiScale
                // Its text fills it, which would make it fill the row too
                // and leave the name no room.
                Layout.fillWidth: false
                spacing: 8 * root.uiScale

                Rectangle {
                    Layout.preferredWidth: 56 * root.uiScale
                    Layout.preferredHeight: 4 * root.uiScale
                    radius: height / 2
                    color: Theme.trackColor
                    Rectangle {
                        height: parent.height
                        radius: parent.radius
                        width: Math.max(parent.height, parent.width * Math.min(1, (root.group.memMb ?? 0) / Math.max(1, root.maxMemMb)))
                        color: Theme.color4
                    }
                }
                Text {
                    Layout.fillWidth: true
                    horizontalAlignment: Text.AlignRight
                    color: Theme.foreground
                    font.bold: true
                    font.family: Theme.fontName
                    font.pixelSize: Theme.fontCaption * 1.05 * root.uiScale
                    text: root.memText(root.group.memMb ?? 0)
                }
            }

            Text {
                Layout.preferredWidth: 56 * root.uiScale
                horizontalAlignment: Text.AlignRight
                color: Theme.foregroundAlt
                font.family: "monospace"
                font.pixelSize: Theme.fontCaption * root.uiScale
                text: root._multiple ? "" : String(root.group.pid ?? "")
            }

            // Actions: always the same width, so the columns stay put.
            Row {
                Layout.preferredWidth: 84 * root.uiScale
                layoutDirection: Qt.RightToLeft
                spacing: 0

                HoverHandler {
                    id: actionsHover
                }

                RowAction {
                    uiScale: root.uiScale
                    visible: root._multiple
                    icon: root.expanded ? "chevron-up" : "chevron-down"
                    tooltipText: root.expanded ? "Hide the processes" : "Show the processes"
                    onTapped: root.toggled()
                }
                Item {
                    visible: !root._multiple
                    width: 26 * root.uiScale
                    height: 26 * root.uiScale
                }
                RowAction {
                    id: moreButton
                    uiScale: root.uiScale
                    opacity: root._showActions ? 1 : 0
                    enabled: root._showActions
                    icon: "ellipsis"
                    tooltipText: "More"
                    onTapped: root.op("menu", root._target(root._killable), moreButton)
                }
                RowAction {
                    uiScale: root.uiScale
                    visible: !root._locked
                    opacity: root._showActions || root.ending ? 1 : 0
                    enabled: root._showActions && !root.ending
                    spinning: root.ending
                    icon: "power"
                    accent: Theme.color1
                    tooltipText: root._multiple ? "End all " + root._killable.length : "End"
                    onTapped: root.op("end", root._target(root._killable), null)
                }
                // Not the user's to end.
                Item {
                    visible: root._locked
                    width: 26 * root.uiScale
                    height: 26 * root.uiScale
                    LucideIcon {
                        anchors.centerIn: parent
                        icon: "lock"
                        size: 13 * root.uiScale
                        color: Theme.foregroundAlt
                        opacity: 0.7
                    }
                    HoverHandler {
                        id: lockHover
                    }
                    StyledToolTip {
                        visible: lockHover.hovered
                        text: root._children.some(p => p.protected && !p.isSystem) ? "Part of the session: not ended from here" : "Owned by another user"
                    }
                }
            }
        }

        // Each process of the group, with its command.
        Repeater {
            model: root.expanded && root._multiple ? root._children : []
            delegate: RowLayout {
                id: child
                required property var modelData
                readonly property bool killable: !modelData.isSystem && !modelData.protected
                Layout.fillWidth: true
                Layout.preferredHeight: 28 * root.uiScale
                Layout.leftMargin: 36 * root.uiScale
                Layout.rightMargin: 4 * root.uiScale
                spacing: 8 * root.uiScale

                HoverHandler {
                    id: childHover
                }
                Text {
                    Layout.preferredWidth: 64 * root.uiScale
                    color: Theme.foregroundAlt
                    font.family: "monospace"
                    font.pixelSize: Theme.fontCaption * 0.95 * root.uiScale
                    text: child.modelData.pid
                }
                Text {
                    Layout.fillWidth: true
                    Layout.preferredWidth: 0
                    color: Theme.foregroundAlt
                    elide: Text.ElideMiddle
                    font.family: "monospace"
                    font.pixelSize: Theme.fontCaption * 0.95 * root.uiScale
                    textFormat: Text.PlainText
                    text: child.modelData.cmd || child.modelData.name
                }
                Text {
                    Layout.preferredWidth: 64 * root.uiScale
                    horizontalAlignment: Text.AlignRight
                    color: Theme.foregroundAlt
                    font.family: Theme.fontName
                    font.pixelSize: Theme.fontCaption * root.uiScale
                    text: child.modelData.cpuPercent.toFixed(1) + "%"
                }
                Text {
                    Layout.preferredWidth: 140 * root.uiScale
                    horizontalAlignment: Text.AlignRight
                    color: Theme.foregroundAlt
                    font.family: Theme.fontName
                    font.pixelSize: Theme.fontCaption * root.uiScale
                    text: root.memText(child.modelData.memMb)
                }
                Item {
                    Layout.preferredWidth: 56 * root.uiScale
                }
                Row {
                    Layout.preferredWidth: 84 * root.uiScale
                    layoutDirection: Qt.RightToLeft
                    Item {
                        width: 26 * root.uiScale
                        height: 1
                    }
                    RowAction {
                        id: childMore
                        uiScale: root.uiScale
                        size: 24 * root.uiScale
                        opacity: childHover.hovered ? 1 : 0
                        enabled: childHover.hovered
                        icon: "ellipsis"
                        tooltipText: "More"
                        onTapped: root.op("menu", {
                            name: root.group.name,
                            targets: child.killable ? [{
                                    pid: child.modelData.pid,
                                    start: child.modelData.start
                                }] : [],
                            count: child.killable ? 1 : 0,
                            pid: child.modelData.pid,
                            cmd: child.modelData.cmd
                        }, childMore)
                    }
                    RowAction {
                        uiScale: root.uiScale
                        size: 24 * root.uiScale
                        visible: child.killable
                        opacity: childHover.hovered ? 1 : 0
                        enabled: childHover.hovered && !root.ending
                        icon: "power"
                        accent: Theme.color1
                        tooltipText: "End this process"
                        onTapped: root.op("end", {
                            name: root.group.name + " (" + child.modelData.pid + ")",
                            targets: [{
                                    pid: child.modelData.pid,
                                    start: child.modelData.start
                                }],
                            count: 1
                        }, null)
                    }
                }
            }
        }
        Item {
            Layout.preferredHeight: root.expanded && root._multiple ? 6 * root.uiScale : 0
        }
    }
}
