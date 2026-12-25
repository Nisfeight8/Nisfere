import QtQuick
import QtQuick.Layouts
import qs.core
import qs.services

// The "⋯" menu of a row or project. Opened by DockerService.openMenu(),
// under the button that asked, flipped above it when there is no room;
// a click outside or Esc closes it.
Item {
    id: root

    property real uiScale: 1.0
    property bool isOpen: false
    property var items: []
    property real _ax: 0
    property real _ay: 0

    function close() {
        isOpen = false;
    }
    function _run(item) {
        close();
        DockerService.runOp(item.op, item.arg);
    }

    Connections {
        target: DockerService
        function onMenuRequested(items, x, y) {
            const p = root.mapFromItem(null, x, y);
            root.items = items;
            root._ax = p.x;
            root._ay = p.y;
            root.isOpen = true;
        }
    }

    anchors.fill: parent
    visible: isOpen
    z: 90

    // Takes the pointer around the menu; a click there closes it.
    MouseArea {
        anchors.fill: parent
        acceptedButtons: Qt.AllButtons
        onClicked: root.close()
        onWheel: wheel => root.close()
    }

    Rectangle {
        id: box
        // The entries' corners follow the box's: the gap around them is
        // what the box's radius has over theirs.
        readonly property real _pad: Math.max(4 * root.uiScale, Theme.radius - Theme.radiusMedium)
        width: 230 * root.uiScale
        height: column.implicitHeight + _pad * 2
        x: Math.max(0, Math.min(root.width - width, root._ax - width))
        y: root._ay + 4 * root.uiScale + height <= root.height ? root._ay + 4 * root.uiScale : Math.max(0, root._ay - height - 34 * root.uiScale)
        radius: Theme.radius
        color: Theme.popupColor
        border.color: Theme.borderColor
        border.width: Theme.widgetBorderWidth

        MouseArea {
            anchors.fill: parent
            acceptedButtons: Qt.AllButtons
        }

        Column {
            id: column
            x: box._pad
            y: box._pad
            width: parent.width - box._pad * 2

            Repeater {
                model: root.items
                delegate: Rectangle {
                    id: entry
                    required property var modelData
                    readonly property color tone: modelData.danger ? Theme.color1 : Theme.foreground
                    width: column.width
                    height: 34 * root.uiScale
                    radius: Theme.radiusMedium
                    color: entryHover.hovered ? Theme.hoverFill(Theme.selected, Qt.rgba(entry.tone.r, entry.tone.g, entry.tone.b, 0.10)) : "transparent"

                    RowLayout {
                        anchors.fill: parent
                        anchors.leftMargin: 10 * root.uiScale
                        anchors.rightMargin: 10 * root.uiScale
                        spacing: 10 * root.uiScale

                        LucideIcon {
                            icon: entry.modelData.icon
                            size: 15 * root.uiScale
                            color: entry.tone
                        }
                        Text {
                            Layout.fillWidth: true
                            color: entry.tone
                            elide: Text.ElideRight
                            font.family: Theme.fontName
                            font.pixelSize: Theme.fontCaption * root.uiScale
                            text: entry.modelData.label
                        }
                    }
                    HoverHandler {
                        id: entryHover
                        cursorShape: Qt.PointingHandCursor
                    }
                    TapHandler {
                        onTapped: root._run(entry.modelData)
                    }
                }
            }
        }
    }
}
