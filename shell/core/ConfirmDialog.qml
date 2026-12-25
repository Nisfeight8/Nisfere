import QtQuick
import QtQuick.Layouts
import qs.core

// Asks before something that can't be undone (discard, delete, end). The
// panel calls ask() and runs what confirmed() hands back; Enter confirms, Esc
// cancels (the panel routes the keys here while it is open). It holds
// plain data, never a row's function: the rows are rebuilt by the poll.
Rectangle {
    id: root

    property real uiScale: 1.0
    property bool isOpen: false
    property string title: ""
    property string text: ""
    property string confirmLabel: "Discard"
    property string _op: ""
    property var _arg: null
    // What a small panel must keep free around the box while it's open.
    readonly property real neededHeight: dialogBox.implicitHeight + 24 * uiScale
    signal confirmed(string op, var arg)

    function ask(title, text, confirmLabel, op, arg) {
        root.title = title;
        root.text = text;
        root.confirmLabel = confirmLabel;
        root._op = op;
        root._arg = arg;
        root.isOpen = true;
    }
    function cancel() {
        root.isOpen = false;
        root._op = "";
        root._arg = null;
    }
    function confirm() {
        const op = root._op, arg = root._arg;
        root.cancel();
        if (op !== "")
            root.confirmed(op, arg);
    }

    anchors.fill: parent
    color: Qt.rgba(0, 0, 0, 0.35)
    radius: Theme.radius
    visible: isOpen
    z: 100

    // Takes the pointer, so the list under the dialog can't be used; a
    // click beside the box cancels.
    MouseArea {
        anchors.fill: parent
        hoverEnabled: true
        acceptedButtons: Qt.AllButtons
        onClicked: root.cancel()
        onWheel: wheel => wheel.accepted = true
    }

    Rectangle {
        id: dialogBox
        anchors.centerIn: parent
        border.color: Theme.borderColor
        border.width: Theme.widgetBorderWidth
        color: Theme.background
        implicitHeight: box.implicitHeight + 32 * root.uiScale
        radius: Theme.radius
        width: Math.min(380 * root.uiScale, root.width - 24 * root.uiScale)

        // Clicks inside the box don't reach the backdrop's cancel.
        MouseArea {
            anchors.fill: parent
            hoverEnabled: true
            acceptedButtons: Qt.AllButtons
        }

        ColumnLayout {
            id: box
            anchors.fill: parent
            anchors.margins: 16 * root.uiScale
            spacing: 12 * root.uiScale

            Text {
                Layout.fillWidth: true
                color: Theme.color1
                elide: Text.ElideRight
                font.bold: true
                font.family: Theme.fontName
                font.pixelSize: Theme.fontTitle * root.uiScale
                text: root.title
            }
            Text {
                Layout.fillWidth: true
                color: Theme.foreground
                font.family: Theme.fontName
                font.pixelSize: Theme.fontCaption * root.uiScale
                text: root.text
                textFormat: Text.PlainText
                wrapMode: Text.Wrap
            }

            RowLayout {
                Layout.fillWidth: true
                Layout.topMargin: 4 * root.uiScale
                spacing: 8 * root.uiScale

                TextButton {
                    Layout.fillWidth: true
                    uiScale: root.uiScale
                    compact: false
                    label: "Cancel"
                    onTapped: root.cancel()
                }
                TextButton {
                    Layout.fillWidth: true
                    uiScale: root.uiScale
                    compact: false
                    variant: TextButton.Primary
                    tone: Theme.color1
                    label: root.confirmLabel
                    onTapped: root.confirm()
                }
            }
        }
    }
}
