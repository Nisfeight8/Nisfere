import QtQuick
import qs.core

// A one-line text field without a search icon (SearchBar has one): a
// FieldFrame, the text and a placeholder. Anything else inside (a counter)
// goes in as children, with rightPadding to leave it room.
FieldFrame {
    id: root

    property real uiScale: 1.0
    property alias text: input.text
    property alias input: input
    property string placeholderText: ""
    property real fontSize: Theme.fontCaption
    property real rightPadding: 0
    signal accepted
    signal escaped

    implicitHeight: 32 * uiScale
    focused: input.activeFocus

    TextInput {
        id: input
        anchors.fill: parent
        anchors.leftMargin: 10 * root.uiScale
        anchors.rightMargin: 10 * root.uiScale + root.rightPadding
        verticalAlignment: TextInput.AlignVCenter
        clip: true
        color: Theme.foreground
        selectionColor: Theme.selected
        selectedTextColor: Theme.accentText
        font.family: Theme.fontName
        font.pixelSize: root.fontSize * root.uiScale
        Keys.onReturnPressed: root.accepted()
        Keys.onEnterPressed: root.accepted()
        Keys.onEscapePressed: root.escaped()

        Text {
            anchors.verticalCenter: parent.verticalCenter
            width: parent.width
            visible: input.text === ""
            color: Theme.foregroundAlt
            elide: Text.ElideRight
            font: input.font
            text: root.placeholderText
        }
    }
}
