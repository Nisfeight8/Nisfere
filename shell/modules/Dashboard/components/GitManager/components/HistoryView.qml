import QtQuick
import QtQuick.Controls
import QtQuick.Layouts
import qs.core
import "GitFormat.js" as Fmt

// The last 50 commits: hash, summary, author and when, and which of them
// aren't on the remote yet. A click on a hash copies it.
Card {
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

    clip: true

    ListView {
        id: list
        anchors.fill: parent
        anchors.margins: 6 * root.uiScale
        visible: !!root.commits && root.commits.length > 0
        clip: true
        spacing: 2 * root.uiScale
        boundsBehavior: Flickable.StopAtBounds
        // By hash, so a new log only adds the new commits (see KeyedModel).
        model: KeyedModel {
            id: commitRows
            items: root.commits ?? []
            keyField: "hash"
        }

        ScrollBar.vertical: CustomScrollBar {
            uiScale: root.uiScale
        }

        delegate: Card {
            id: row
            required property string key
            required property int index
            readonly property var modelData: commitRows.byKey[key] ?? ({})
            readonly property bool current: root.currentIndex === index
            width: list.width - 10 * root.uiScale
            height: 44 * root.uiScale
            radius: Theme.radiusMedium
            flat: true
            hoverable: true
            active: current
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
                        border.width: Theme.strongBorderWidth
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

                Tag {
                    visible: row.modelData.unpushed
                    uiScale: root.uiScale
                    tint: Theme.color3
                    text: "not pushed"
                }

                // The hash; a click copies it.
                Tag {
                    id: hashChip
                    property bool copied: false
                    implicitHeight: 20 * root.uiScale
                    uiScale: root.uiScale
                    mono: true
                    fontSize: Theme.fontCaption * 0.9
                    tint: hashHover.hovered || copied ? Theme.color4 : Theme.foreground
                    highlighted: hashHover.hovered
                    text: copied ? "copied" : row.modelData.hash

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
