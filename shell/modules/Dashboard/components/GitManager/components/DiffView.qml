import QtQuick
import QtQuick.Controls
import QtQuick.Layouts
import qs.core
import "GitFormat.js" as Fmt

// The selected file's diff: added lines green, removed ones red, each with
// its old and new line number.
Rectangle {
    id: root

    property real uiScale: 1.0
    // The file it should show: {path, section, letter} or null.
    property var entry: null
    // GitService's answer: {file, staged, text, truncated, binary} or null.
    property var diff: null

    // The answer is for this file only when it names it and its side.
    readonly property bool _current: !!entry && !!diff && diff.file === entry.path && !!diff.staged === (entry.section === "staged")
    readonly property var _lines: _current && !diff.binary ? Fmt.parseDiff(diff.text ?? "") : []
    readonly property int _numberWidth: {
        let widest = 1;
        for (let i = Math.max(0, _lines.length - 400); i < _lines.length; i++)
            widest = Math.max(widest, _lines[i].old.length, _lines[i].new.length);
        return widest;
    }
    readonly property real _charWidth: metrics.advanceWidth

    radius: Theme.radius
    color: Theme.cardColor
    border.width: Theme.widgetBorderWidth
    border.color: Theme.borderColor
    clip: true

    TextMetrics {
        id: metrics
        font.family: "monospace"
        font.pixelSize: Theme.fontCaption * root.uiScale
        text: "0"
    }

    ColumnLayout {
        anchors.fill: parent
        anchors.margins: 1
        spacing: 0

        // The file's name and what kind of diff this is.
        RowLayout {
            Layout.fillWidth: true
            Layout.preferredHeight: 34 * root.uiScale
            Layout.leftMargin: 12 * root.uiScale
            Layout.rightMargin: 12 * root.uiScale
            visible: !!root.entry
            spacing: 8 * root.uiScale

            StatusLetter {
                uiScale: root.uiScale
                letter: root.entry?.letter ?? "M"
            }
            Text {
                Layout.fillWidth: true
                color: Theme.foreground
                elide: Text.ElideLeft
                font.bold: true
                font.family: Theme.fontName
                font.pixelSize: Theme.fontCaption * root.uiScale
                text: root.entry?.path ?? ""
            }
            Text {
                color: Theme.foregroundAlt
                font.family: Theme.fontName
                font.pixelSize: Theme.fontCaption * 0.9 * root.uiScale
                text: {
                    const s = root.entry?.section;
                    return s === "staged" ? "staged" : s === "untracked" ? "new file" : s === "conflict" ? "conflict" : "not staged";
                }
            }
        }
        Rectangle {
            Layout.fillWidth: true
            Layout.preferredHeight: 1
            visible: !!root.entry
            color: Theme.borderColor
            opacity: 0.6
        }

        ListView {
            id: lines
            Layout.fillWidth: true
            Layout.fillHeight: true
            visible: root._lines.length > 0
            clip: true
            boundsBehavior: Flickable.StopAtBounds
            model: root._lines
            // Long lines scroll sideways instead of wrapping.
            flickableDirection: Flickable.HorizontalAndVerticalFlick
            contentWidth: Math.max(width, widestLine.width)

            Text {
                id: widestLine
                visible: false
                font.family: "monospace"
                font.pixelSize: Theme.fontCaption * root.uiScale
                text: {
                    let longest = "";
                    for (const l of root._lines)
                        if (l.text.length > longest.length)
                            longest = l.text;
                    return longest;
                }
                // Plus the two number columns and the margins.
                width: implicitWidth + (root._numberWidth * 2 + 6) * root._charWidth
            }

            delegate: Rectangle {
                id: line
                required property var modelData
                readonly property color tone: modelData.kind === "add" ? Theme.color10 : modelData.kind === "del" ? Theme.color1 : modelData.kind === "hunk" ? Theme.color4 : Theme.foreground
                width: lines.contentWidth
                height: Math.ceil(lineText.implicitHeight) + 2 * root.uiScale
                color: modelData.kind === "add" || modelData.kind === "del" ? Qt.rgba(tone.r, tone.g, tone.b, 0.12) : modelData.kind === "hunk" ? Qt.rgba(tone.r, tone.g, tone.b, 0.07) : "transparent"

                Row {
                    anchors.verticalCenter: parent.verticalCenter
                    x: 6 * root.uiScale
                    spacing: 0

                    Text {
                        width: (root._numberWidth + 1) * root._charWidth
                        horizontalAlignment: Text.AlignRight
                        visible: line.modelData.kind !== "hunk"
                        color: Theme.foregroundAlt
                        opacity: 0.7
                        font.family: "monospace"
                        font.pixelSize: Theme.fontCaption * root.uiScale
                        text: line.modelData.old
                    }
                    Text {
                        width: (root._numberWidth + 1) * root._charWidth
                        horizontalAlignment: Text.AlignRight
                        visible: line.modelData.kind !== "hunk"
                        color: Theme.foregroundAlt
                        opacity: 0.7
                        font.family: "monospace"
                        font.pixelSize: Theme.fontCaption * root.uiScale
                        text: line.modelData.new
                    }
                    Text {
                        width: 2 * root._charWidth
                        horizontalAlignment: Text.AlignHCenter
                        visible: line.modelData.kind !== "hunk"
                        color: line.tone
                        font.family: "monospace"
                        font.pixelSize: Theme.fontCaption * root.uiScale
                        text: line.modelData.kind === "add" ? "+" : line.modelData.kind === "del" ? "−" : ""
                    }
                    Text {
                        id: lineText
                        color: line.modelData.kind === "ctx" ? Theme.foreground : line.tone
                        opacity: line.modelData.kind === "ctx" ? 0.85 : 1
                        font.italic: line.modelData.kind === "note"
                        font.family: "monospace"
                        font.pixelSize: Theme.fontCaption * root.uiScale
                        textFormat: Text.PlainText
                        // Tabs as four spaces, as most editors show them.
                        text: line.modelData.text.replace(/\t/g, "    ")
                    }
                }
            }

            footer: Text {
                visible: root._current && !!root.diff.truncated
                width: lines.width
                height: visible ? implicitHeight + 16 * root.uiScale : 0
                topPadding: 8 * root.uiScale
                horizontalAlignment: Text.AlignHCenter
                color: Theme.foregroundAlt
                font.family: Theme.fontName
                font.pixelSize: Theme.fontCaption * root.uiScale
                text: "The diff is too long: the rest is cut off"
            }

            ScrollBar.vertical: CustomScrollBar {
                uiScale: root.uiScale
            }
            ScrollBar.horizontal: CustomScrollBar {
                uiScale: root.uiScale
            }
        }

        // Nothing selected, still loading, or nothing to draw.
        EmptyState {
            Layout.fillWidth: true
            Layout.fillHeight: true
            visible: root._lines.length === 0
            uiScale: root.uiScale
            icon: !root.entry ? "file-diff" : root._current && root.diff.binary ? "file-box" : "file-diff"
            title: !root.entry ? "No file selected" : !root._current ? "Loading the diff…" : root.diff.binary ? "Binary file" : "No changes in the text"
            hint: !root.entry ? "Pick a file to see what changed" : root._current && root.diff.binary ? "There are no lines to show" : root._current ? "Only its mode or its name changed" : ""
        }
    }
}
