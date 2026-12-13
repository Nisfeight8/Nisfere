import QtQuick
import qs.core
import qs.services

Item {
    id: root

    property string iconName: ""
    property string infoText: ""
    property string tooltipText: ""
    property int iconSize: 16
    property real fontSize: 14

    implicitWidth: contentRow.implicitWidth
    implicitHeight: contentRow.implicitHeight

    Grid {
        id: contentRow
        rows: Theme.barVertical ? -1 : 1
        columns: Theme.barVertical ? 1 : -1
        spacing: Theme.barVertical ? 2 : 6
        horizontalItemAlignment: Grid.AlignHCenter
        verticalItemAlignment: Grid.AlignVCenter
        anchors.centerIn: parent

        LucideIcon {
            icon: root.iconName
            size: root.iconSize
            color: Theme.foreground
        }

        Text {
            visible: root.infoText !== ""
            text: root.infoText
            font.family: Theme.fontName
            font.pixelSize: root.fontSize
            color: Theme.foreground
        }
    }

    HoverHandler {
        id: hoverHandler
    }

    BarTooltip {
        showPopup: hoverHandler.hovered && !ShellState.controlCenterOpened && root.tooltipText !== ""
        targetItem: root
        text: root.tooltipText
    }
}
