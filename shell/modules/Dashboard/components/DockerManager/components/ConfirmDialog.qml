import QtQuick
import QtQuick.Layouts
import qs.core
import qs.services

// Asks before something that can't be undone. Opened by
// DockerService.askConfirm() from any row; Enter confirms, Esc cancels
// (DockerManager routes the keys here while it is open).
Rectangle {
    id: root

    property real uiScale: 1.0
    property bool isOpen: false
    property string title: ""
    property string text: ""
    property string confirmLabel: "Delete"
    // What Confirm runs: [actionType, action, target].
    property var _action: null

    function cancel() {
        root.isOpen = false;
        root._action = null;
    }
    function confirm() {
        const a = root._action;
        root.cancel();
        if (a)
            DockerService.runAction(a[0], a[1], a[2]);
    }

    Connections {
        target: DockerService
        function onConfirmRequested(title, text, confirmLabel, actionType, action, target) {
            root.title = title;
            root.text = text;
            root.confirmLabel = confirmLabel || "Delete";
            root._action = [actionType, action, target];
            root.isOpen = true;
        }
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
        anchors.centerIn: parent
        border.color: Theme.borderColor
        border.width: Theme.widgetBorderWidth
        color: Theme.background
        implicitHeight: box.implicitHeight + 32 * root.uiScale
        radius: Theme.radius
        width: 380 * root.uiScale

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

                Rectangle {
                    Layout.fillWidth: true
                    border.color: Theme.borderColor
                    border.width: Theme.widgetBorderWidth
                    color: cancelHover.hovered ? Theme.hoverFill(Theme.selected, Theme.backgroundAlt) : Theme.buttonFill(Theme.selected, Theme.buttonColor)
                    height: 36 * root.uiScale
                    radius: Theme.radiusButton

                    Behavior on color {
                        AnimColor {
                            type: Anim.FastEffects
                        }
                    }

                    Text {
                        anchors.centerIn: parent
                        color: Theme.foreground
                        font.bold: true
                        font.family: Theme.fontName
                        font.pixelSize: Theme.fontCaption * root.uiScale
                        text: "Cancel"
                    }
                    HoverHandler {
                        id: cancelHover
                        cursorShape: Qt.PointingHandCursor
                    }
                    TapHandler {
                        onTapped: root.cancel()
                    }
                }
                Rectangle {
                    Layout.fillWidth: true
                    border.color: Theme.color1
                    border.width: Theme.hoverBorderWidth
                    color: confirmHover.hovered ? Theme.hoverFill(Theme.color1, Qt.rgba(Theme.color1.r, Theme.color1.g, Theme.color1.b, 0.28)) : Theme.buttonFill(Theme.color1, Qt.rgba(Theme.color1.r, Theme.color1.g, Theme.color1.b, 0.15))
                    height: 36 * root.uiScale
                    radius: Theme.radiusButton

                    Behavior on color {
                        AnimColor {
                            type: Anim.FastEffects
                        }
                    }

                    Text {
                        anchors.centerIn: parent
                        color: Theme.color1
                        font.bold: true
                        font.family: Theme.fontName
                        font.pixelSize: Theme.fontCaption * root.uiScale
                        text: root.confirmLabel
                    }
                    HoverHandler {
                        id: confirmHover
                        cursorShape: Qt.PointingHandCursor
                    }
                    TapHandler {
                        onTapped: root.confirm()
                    }
                }
            }
        }
    }
}
