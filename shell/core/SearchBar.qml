import QtQuick
import QtQuick.Layouts
import qs.core

Rectangle {
    id: root

    property alias text: input.text
    property alias input: input
    property string placeholderText: "Search..."
    property string icon: "search"
    property bool showClearButton: true
    property real uiScale: 1.0

    signal accepted
    signal keyPressed(var event)

    height: 40 * uiScale
    radius: Theme.radius
    color: Theme.backgroundAlt
    border.width: input.activeFocus ? Theme.style.lineWidth : Theme.widgetBorderWidth
    border.color: input.activeFocus ? Theme.selected : Theme.borderColor
    Behavior on border.color {
        AnimColor {
            type: Anim.FastEffects
        }
    }

    RowLayout {
        anchors {
            fill: parent
            leftMargin: 12 * root.uiScale
            rightMargin: 8 * root.uiScale
        }
        spacing: 8 * root.uiScale

        // A prompt, where search fields look like a command line.
        LucideIcon {
            icon: Theme.style.consoleInput ? "chevron-right" : root.icon
            size: 15 * root.uiScale
            color: Theme.style.consoleInput ? Theme.selected : Theme.foreground
            opacity: Theme.style.consoleInput ? 1 : 0.5
        }

        Item {
            Layout.fillWidth: true
            Layout.fillHeight: true

            // I-beam (text) cursor, not the pointing-hand used for
            // clickable actions elsewhere — this is the standard OS
            // convention for a text-editable area. Scoped to just this
            // wrapper (the actual input + placeholder), so the search
            // icon and clear button on either side keep their own
            // appropriate cursors instead of also showing I-beam.
            HoverHandler {
                cursorShape: Qt.IBeamCursor
            }

            TextInput {
                id: input
                anchors.fill: parent
                color: Theme.foreground
                font.family: Theme.fontName
                font.pixelSize: Theme.fontTitle * root.uiScale
                clip: true
                selectByMouse: true
                verticalAlignment: TextInput.AlignVCenter
                cursorDelegate: Rectangle {
                    readonly property bool _block: Theme.style.consoleInput
                    width: _block ? Math.round(input.font.pixelSize * 0.55) : Math.max(1, Math.round(root.uiScale))
                    color: _block ? Theme.selected : Theme.foreground
                    opacity: _block ? 0.85 : 1
                    visible: input.cursorVisible
                }

                Keys.onReturnPressed: root.accepted()
                Keys.onEnterPressed: root.accepted()
                Keys.onPressed: event => {
                    if (event.key === Qt.Key_Return || event.key === Qt.Key_Enter)
                        return;
                    root.keyPressed(event);
                }
            }

            Text {
                anchors.verticalCenter: parent.verticalCenter
                text: root.placeholderText
                color: Theme.foreground
                font.family: Theme.fontName
                font.pixelSize: Theme.fontTitle * root.uiScale
                opacity: 0.35
                visible: input.text === ""
                elide: Text.ElideRight
                width: parent.width
            }
        }

        IconButton {
            visible: root.showClearButton && input.text !== ""
            icon: "x"
            size: 22 * root.uiScale
            onTapped: input.text = ""
        }
    }
}
