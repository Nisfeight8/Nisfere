import QtQuick
import QtQuick.Controls
import QtQuick.Layouts
import qs.core
import "../../DockerManager/components"
import "GitFormat.js" as Fmt

// The last 50 commits: hash, summary, author and when, and which of them
// aren't on the remote yet. A click on a hash copies it.
Rectangle {
    id: root

    property real uiScale: 1.0
    // [{hash, subject, author, date, unpushed}], or null before it came.
    property var commits: null
    property int currentIndex: -1
    signal copyRequested(string hash)

    function move(delta) {
        if (!commits || commits.length === 0)
            return;
        currentIndex = Math.max(0, Math.min(commits.length - 1, currentIndex + delta));
        list.positionViewAtIndex(currentIndex, ListView.Contain);
    }

    radius: Theme.radius
    color: Theme.cardColor
    border.width: Theme.widgetBorderWidth
    border.color: Theme.borderColor
    clip: true

    ListView {
        id: list
        anchors.fill: parent
        anchors.margins: 6 * root.uiScale
        visible: !!root.commits && root.commits.length > 0
        clip: true
        spacing: 2 * root.uiScale
        boundsBehavior: Flickable.StopAtBounds
        model: root.commits ?? []

        ScrollBar.vertical: CustomScrollBar {
            uiScale: root.uiScale
        }

        delegate: Rectangle {
            id: row
            required property var modelData
            required property int index
            readonly property bool current: root.currentIndex === index
            width: list.width - 10 * root.uiScale
            height: 44 * root.uiScale
            radius: Theme.radiusMedium
            color: current ? Qt.rgba(Theme.selected.r, Theme.selected.g, Theme.selected.b, Theme.enableWidgetBorders ? 0.12 : 0.18) : rowHover.hovered ? Qt.rgba(Theme.foreground.r, Theme.foreground.g, Theme.foreground.b, 0.05) : "transparent"

            HoverHandler {
                id: rowHover
            }
            TapHandler {
                onTapped: root.currentIndex = row.index
            }

            RowLayout {
                anchors.fill: parent
                anchors.leftMargin: 8 * root.uiScale
                anchors.rightMargin: 8 * root.uiScale
                spacing: 10 * root.uiScale

                // The line of history: a dot per commit, hollow while it
                // is only here.
                Item {
                    Layout.preferredWidth: 12 * root.uiScale
                    Layout.fillHeight: true
                    Rectangle {
                        anchors.horizontalCenter: parent.horizontalCenter
                        width: 2 * root.uiScale
                        y: row.index === 0 ? parent.height / 2 : -list.spacing
                        height: row.index === 0 ? parent.height / 2 : parent.height + list.spacing
                        color: Theme.foregroundAlt
                        opacity: 0.35
                        visible: (root.commits?.length ?? 0) > 1
                    }
                    Rectangle {
                        anchors.centerIn: parent
                        width: 10 * root.uiScale
                        height: width
                        radius: width / 2
                        color: row.modelData.unpushed ? Theme.background : Theme.selected
                        border.width: 2 * root.uiScale
                        border.color: row.modelData.unpushed ? Theme.color3 : Theme.selected
                    }
                }

                ColumnLayout {
                    Layout.fillWidth: true
                    spacing: 2 * root.uiScale

                    Text {
                        Layout.fillWidth: true
                        color: Theme.foreground
                        elide: Text.ElideRight
                        font.family: Theme.fontName
                        font.pixelSize: Theme.fontCaption * 1.05 * root.uiScale
                        textFormat: Text.PlainText
                        text: row.modelData.subject
                    }
                    Text {
                        Layout.fillWidth: true
                        color: Theme.foregroundAlt
                        elide: Text.ElideRight
                        font.family: Theme.fontName
                        font.pixelSize: Theme.fontCaption * 0.9 * root.uiScale
                        textFormat: Text.PlainText
                        text: row.modelData.author + " · " + Fmt.ago(row.modelData.date)
                    }
                }

                TagPill {
                    visible: row.modelData.unpushed
                    uiScale: root.uiScale
                    tint: Theme.color3
                    text: "not pushed"
                }

                // The hash; a click copies it.
                Rectangle {
                    id: hashChip
                    property bool copied: false
                    Layout.preferredHeight: 20 * root.uiScale
                    Layout.preferredWidth: hashText.implicitWidth + 14 * root.uiScale
                    radius: Theme.roundEnds(height)
                    color: hashHover.hovered ? Theme.hoverFill(Theme.color4, Qt.rgba(Theme.color4.r, Theme.color4.g, Theme.color4.b, 0.16)) : Qt.rgba(Theme.foreground.r, Theme.foreground.g, Theme.foreground.b, Theme.enableWidgetBorders ? 0.05 : 0.08)
                    border.width: Theme.widgetBorderWidth > 0 ? 1 : 0
                    border.color: hashHover.hovered ? Theme.color4 : Theme.borderColor

                    Text {
                        id: hashText
                        anchors.centerIn: parent
                        color: hashHover.hovered || hashChip.copied ? Theme.color4 : Theme.foreground
                        font.family: "monospace"
                        font.pixelSize: Theme.fontCaption * 0.9 * root.uiScale
                        text: hashChip.copied ? "copied" : row.modelData.hash
                    }
                    HoverHandler {
                        id: hashHover
                        cursorShape: Qt.PointingHandCursor
                    }
                    TapHandler {
                        onTapped: {
                            root.copyRequested(row.modelData.hash);
                            hashChip.copied = true;
                            copiedTimer.restart();
                        }
                    }
                    Timer {
                        id: copiedTimer
                        interval: 1200
                        onTriggered: hashChip.copied = false
                    }
                    StyledToolTip {
                        visible: hashHover.hovered && !hashChip.copied
                        text: "Copy the hash"
                    }
                }
            }
        }
    }

    EmptyState {
        anchors.centerIn: parent
        width: parent.width
        visible: !root.commits || root.commits.length === 0
        uiScale: root.uiScale
        loading: !root.commits
        icon: "git-commit-horizontal"
        title: !root.commits ? "Reading the history…" : "No commits yet"
        hint: !root.commits ? "" : "The first commit starts it"
    }
}
