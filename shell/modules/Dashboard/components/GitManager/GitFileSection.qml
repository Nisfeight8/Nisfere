import QtQuick
import QtQuick.Layouts
import qs.core

// Reusable file-list section for GitManager.qml (Staged/Changes/
// Untracked) — was an inline `component` declaration inside
// GitManager.qml itself, but that syntax isn't supported/recognized
// here, so it's its own file instead, same convention as every other
// reusable sub-component in this shell.
ColumnLayout {
    id: section

    property real uiScale: 1.0
    property string title: ""
    property var files: []
    property string actionIcon: ""
    property string actionTooltip: ""
    property string sectionActionTooltip: ""
    signal fileAction(string file)
    signal sectionAction

    // The highlighted file here ("" none), set by GitManager for keys;
    // the pointer reports its own through pointerFile.
    property string keyFile: ""
    signal pointerFile(string file)
    function rowFor(file) {
        for (let i = 0; i < fileRows.count; i++) {
            const row = fileRows.itemAt(i);
            if (row && row.modelData === file)
                return row;
        }
        return null;
    }

    Layout.fillWidth: true
    spacing: 4 * uiScale
    visible: files.length > 0

    RowLayout {
        Layout.fillWidth: true
        Text {
            Layout.fillWidth: true
            text: section.title + " (" + section.files.length + ")"
            color: Theme.foreground
            font.family: Theme.fontName
            font.pixelSize: Theme.fontBody * section.uiScale
            font.bold: true
            opacity: 0.6
        }
        IconButton {
            visible: section.sectionActionTooltip !== ""
            icon: "chevrons-" + (section.actionIcon === "plus" ? "up" : "down")
            size: 22 * section.uiScale
            tooltipText: section.sectionActionTooltip
            onTapped: section.sectionAction()
        }
    }

    Repeater {
        id: fileRows
        model: section.files
        delegate: Item {
            id: fileRow
            required property string modelData
            readonly property bool _lit: rowHover.hovered || section.keyFile === modelData
            Layout.fillWidth: true
            implicitHeight: rowContent.implicitHeight

            Rectangle {
                anchors.fill: parent
                anchors.leftMargin: -4 * section.uiScale
                anchors.rightMargin: -4 * section.uiScale
                radius: Theme.radiusSmall * section.uiScale
                color: Theme.backgroundAlt
                visible: fileRow._lit
            }
            HoverHandler {
                id: rowHover
                onHoveredChanged: {
                    if (hovered)
                        section.pointerFile(fileRow.modelData);
                    else if (section.keyFile === fileRow.modelData)
                        section.pointerFile("");
                }
            }

            RowLayout {
                id: rowContent
                anchors.fill: parent
                spacing: 6 * section.uiScale

                Text {
                    Layout.fillWidth: true
                    text: fileRow.modelData
                    color: Theme.foreground
                    font.family: Theme.fontName
                    font.pixelSize: Theme.fontBody * section.uiScale
                    elide: Text.ElideMiddle
                }
                IconButton {
                    icon: section.actionIcon
                    size: 22 * section.uiScale
                    tooltipText: section.actionTooltip
                    onTapped: section.fileAction(fileRow.modelData)
                }
            }
        }
    }
}
