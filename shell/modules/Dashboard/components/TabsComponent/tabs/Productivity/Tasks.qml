import QtQuick
import QtQuick.Layouts
import qs.core
import qs.services

Item {
    id: root
    property real uiScale: 1.0

    anchors.fill: parent
    implicitWidth: mainColumn.implicitWidth
    implicitHeight: mainColumn.implicitHeight

    // Deliberate, fixed — NOT the ListView's natural contentHeight.
    // Scaled by uiScale so the reserved space stays resolution-
    // appropriate; still fixed regardless of task count (list scrolls
    // internally via clip: true).
    property real listTargetHeight: 300 * uiScale

    property string filter: "active"
    property var filteredTasks: []

    function _updateFilteredTasks() {
        filteredTasks = root.filter === "active" ? TasksService.tasks.filter(t => !t.done) : TasksService.tasks.filter(t => t.done);
    }

    function _add() {
        TasksService.addTask(input.text);
        input.text = "";
    }

    onFilterChanged: _updateFilteredTasks()
    Component.onCompleted: _updateFilteredTasks()

    Connections {
        target: TasksService
        function onTasksChanged() {
            root._updateFilteredTasks();
        }
    }

    ColumnLayout {
        id: mainColumn
        anchors.fill: parent
        spacing: 10 * root.uiScale

        // ── Add task input ────────────────────────────────────────
        InputField {
            id: input
            Layout.fillWidth: true
            implicitHeight: 40 * root.uiScale
            uiScale: root.uiScale
            fontSize: Theme.fontBody
            placeholderText: "Add a task..."
            rightPadding: addButton.width
            onAccepted: root._add()

            IconButton {
                id: addButton
                anchors.right: parent.right
                anchors.rightMargin: 8 * root.uiScale
                anchors.verticalCenter: parent.verticalCenter
                icon: "arrow-right"
                size: 26 * root.uiScale
                enabled: input.text.trim() !== ""
                onTapped: root._add()
            }
        }

        // ── Active / Completed toggle ──────────────────────────────
        ChoiceButtons {
            Layout.fillWidth: true
            uiScale: root.uiScale
            fill: true
            spacing: 8 * root.uiScale
            current: root.filter
            model: [
                {
                    key: "active",
                    icon: "circle-dashed",
                    label: "Active (" + TasksService.remainingCount + ")"
                },
                {
                    key: "completed",
                    icon: "check-check",
                    label: "Completed (" + TasksService.completedCount + ")"
                }
            ]
            onChosen: key => root.filter = key
        }

        // ── Task list ─────────────────────────────────────────────
        ListView {
            Layout.fillWidth: true
            Layout.fillHeight: true
            Layout.preferredHeight: root.listTargetHeight
            visible: root.filteredTasks.length > 0
            model: root.filteredTasks
            spacing: 4 * root.uiScale
            clip: true

            delegate: Card {
                id: row

                width: ListView.view.width
                height: 40 * root.uiScale
                hoverable: true

                RowLayout {
                    anchors {
                        fill: parent
                        leftMargin: 10 * root.uiScale
                        rightMargin: 6 * root.uiScale
                    }
                    spacing: 10 * root.uiScale

                    Rectangle {
                        id: checkbox
                        width: 20 * root.uiScale
                        height: 20 * root.uiScale
                        radius: Theme.radiusSmall
                        color: modelData.done ? Qt.rgba(Theme.selected.r, Theme.selected.g, Theme.selected.b, 0.9) : "transparent"
                        border.width: Theme.strongBorderWidth
                        border.color: modelData.done ? Theme.selected : Theme.borderColor
                        Behavior on color {
                            AnimColor {
                                type: Anim.FastEffects
                            }
                        }
                        Behavior on border.color {
                            AnimColor {
                                type: Anim.FastEffects
                            }
                        }

                        LucideIcon {
                            anchors.centerIn: parent
                            icon: "check"
                            size: 12 * root.uiScale
                            color: Theme.accentText
                            visible: modelData.done
                        }

                        HoverHandler {
                            cursorShape: Qt.PointingHandCursor
                        }
                        TapHandler {
                            onTapped: TasksService.toggleTask(modelData.id)
                        }
                    }

                    Text {
                        Layout.fillWidth: true
                        text: modelData.text
                        color: Theme.foreground
                        font.family: Theme.fontName
                        font.pixelSize: Theme.fontBody * root.uiScale
                        font.strikeout: modelData.done
                        opacity: modelData.done ? 0.4 : 1.0
                        elide: Text.ElideRight
                        Behavior on opacity {
                            Anim {
                                type: Anim.FastEffects
                            }
                        }
                    }

                    IconButton {
                        icon: "x"
                        size: 24 * root.uiScale
                        accent: Theme.color1
                        idleOpacity: 0.35
                        onTapped: TasksService.removeTask(modelData.id)
                    }
                }
            }
        }

        // ── Empty state ───────────────────────────────────────────
        EmptyState {
            Layout.fillWidth: true
            Layout.fillHeight: true
            Layout.preferredHeight: root.listTargetHeight
            visible: root.filteredTasks.length === 0
            uiScale: root.uiScale
            icon: root.filter === "active" ? "list-checks" : "check-check"
            title: root.filter === "active" ? "No active tasks" : "No completed tasks"
            hint: root.filter === "active" ? "Add one above" : "Finished tasks show up here"
        }

        // ── Footer — clear completed, only relevant on that tab ────
        RowLayout {
            Layout.fillWidth: true
            visible: root.filter === "completed" && TasksService.completedCount > 0
            spacing: 8 * root.uiScale

            Item {
                Layout.fillWidth: true
            }

            IconButton {
                icon: "trash-2"
                size: 26 * root.uiScale
                variant: IconButton.Filled
                accent: Theme.color1
                tooltipText: "Clear completed"
                onTapped: TasksService.clearCompleted()
            }
        }
    }
}
