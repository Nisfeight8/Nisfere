import QtQuick
import QtQuick.Layouts
import qs.core
import "../../DockerManager/components"
import "GitFormat.js" as Fmt

// One changed file: what happened to it, its name and folder, and under
// the pointer (or while selected) what can be done with it. A click
// selects it and shows its diff.
Rectangle {
    id: root

    property real uiScale: 1.0
    // {key, section, path, orig, letter}; section is conflict, staged,
    // changes or untracked.
    property var entry: ({})
    property bool selected: false
    property bool busy: false
    signal picked
    signal op(string op)

    readonly property bool _hovered: hover.hovered
    readonly property bool _showActions: _hovered || selected

    implicitHeight: 30 * uiScale
    radius: Theme.radiusMedium
    color: selected ? Qt.rgba(Theme.selected.r, Theme.selected.g, Theme.selected.b, Theme.enableWidgetBorders ? 0.12 : 0.18) : _hovered ? Qt.rgba(Theme.foreground.r, Theme.foreground.g, Theme.foreground.b, 0.05) : "transparent"

    HoverHandler {
        id: hover
    }
    TapHandler {
        onTapped: root.picked()
        onDoubleTapped: root.op(root._primaryOp)
    }

    readonly property string _primaryOp: entry.section === "staged" ? "unstage" : entry.section === "conflict" ? "resolve" : "stage"

    RowLayout {
        anchors.fill: parent
        anchors.leftMargin: 8 * root.uiScale
        anchors.rightMargin: 4 * root.uiScale
        spacing: 8 * root.uiScale

        StatusLetter {
            uiScale: root.uiScale
            letter: root.entry.letter ?? "M"
        }
        Text {
            Layout.fillWidth: true
            Layout.minimumWidth: 40 * root.uiScale
            color: Theme.foreground
            elide: Text.ElideMiddle
            font.family: Theme.fontName
            font.pixelSize: Theme.fontCaption * root.uiScale
            textFormat: Text.StyledText
            text: {
                const name = Fmt.baseName(root.entry.path ?? "");
                const dir = Fmt.dirName(root.entry.path ?? "");
                const esc = s => s.replace(/&/g, "&amp;").replace(/</g, "&lt;");
                let t = esc(name);
                if (root.entry.orig)
                    t = "<font color='" + Theme.foregroundAlt + "'>" + esc(Fmt.baseName(root.entry.orig)) + " → </font>" + t;
                if (dir)
                    t += "  <font color='" + Theme.foregroundAlt + "'>" + esc(dir) + "</font>";
                return t;
            }
        }

        Row {
            visible: root._showActions
            spacing: 0

            RowAction {
                uiScale: root.uiScale
                size: 24 * root.uiScale
                visible: root.entry.section !== "staged" && root.entry.letter !== "D"
                icon: "external-link"
                accent: Theme.color4
                tooltipText: "Open the file"
                onTapped: root.op("open")
            }
            RowAction {
                uiScale: root.uiScale
                size: 24 * root.uiScale
                visible: root.entry.section === "changes" || root.entry.section === "untracked"
                enabled: !root.busy
                icon: root.entry.section === "untracked" ? "trash-2" : "undo-2"
                accent: Theme.color1
                tooltipText: root.entry.section === "untracked" ? "Delete the file" : "Discard the changes"
                onTapped: root.op("discard")
            }
            RowAction {
                uiScale: root.uiScale
                size: 24 * root.uiScale
                enabled: !root.busy
                icon: root._primaryOp === "unstage" ? "minus" : root._primaryOp === "resolve" ? "check" : "plus"
                accent: root._primaryOp === "unstage" ? Theme.color3 : Theme.color10
                tooltipText: root._primaryOp === "unstage" ? "Unstage" : root._primaryOp === "resolve" ? "Mark as resolved" : "Stage"
                onTapped: root.op(root._primaryOp)
            }
        }
    }
}
