import QtQuick
import QtQuick.Layouts
import qs.core
import qs.services

Tile {
    id: card

    required property var notif
    property real cardHeight: 85
    property real iconSize: 40
    property real uiScale: 1.0

    // Of a group this card stands for, 1 if it's on its own.
    property int groupCount: 1
    property bool expanded: false
    property bool hidesCritical: false

    signal closeRequested
    signal toggleRequested

    readonly property bool isHovered: cardHover.hovered
    readonly property color accentColor: notif.isCritical ? Theme.color1 : Theme.selected

    height: cardHeight

    Rectangle {
        anchors.fill: parent
        radius: Theme.radius
        color: Qt.rgba(Theme.foreground.r, Theme.foreground.g, Theme.foreground.b, card.isHovered ? 0.04 : 0)
        Behavior on color {
            AnimColor {
                type: Anim.FastEffects
            }
        }
    }

    Rectangle {
        anchors.left: parent.left
        anchors.top: parent.top
        anchors.bottom: parent.bottom
        anchors.margins: 8 * card.uiScale
        width: 3 * card.uiScale
        radius: width / 2
        color: card.accentColor
        opacity: 0.8
    }

    HoverHandler {
        id: cardHover
        cursorShape: card.groupCount > 1 ? Qt.PointingHandCursor : Qt.ArrowCursor
    }
    TapHandler {
        enabled: card.groupCount > 1
        onTapped: eventPoint => {
            // The close button is part of the card too.
            if (!closeButton.contains(closeButton.mapFromItem(card, eventPoint.position)))
                card.toggleRequested();
        }
    }

    RowLayout {
        anchors.fill: parent
        anchors.margins: 12 * card.uiScale
        anchors.leftMargin: 20 * card.uiScale   // extra room for the accent bar
        spacing: 14 * card.uiScale

        // App icon / notification icon
        NotificationIcon {
            uiScale: card.uiScale
            notif: card.notif
            critical: card.notif.isCritical
            size: card.iconSize
        }

        // Text content
        ColumnLayout {
            Layout.fillWidth: true
            spacing: 2 * card.uiScale

            RowLayout {
                Layout.fillWidth: true
                Text {
                    text: (notif.nAppName || "SYSTEM").toUpperCase()
                    color: card.accentColor
                    font.bold: true
                    font.family: Theme.fontName
                    font.pixelSize: Theme.fontCaption * card.uiScale
                    opacity: 0.8
                }
                Item {
                    Layout.fillWidth: true
                }
                Text {
                    text: notif.timeReceived || ""
                    color: Theme.foreground
                    font.family: Theme.fontName
                    font.pixelSize: Theme.fontCaption * card.uiScale
                    opacity: 0.4
                }

                // Number in the group, with an arrow to open/close it
                Tag {
                    visible: card.groupCount > 1
                    uiScale: card.uiScale
                    tint: card.hidesCritical && !card.expanded ? Theme.color1 : Theme.selected
                    bold: true
                    text: card.groupCount
                    icon: card.expanded ? "chevron-up" : "chevron-down"
                }
            }
            Text {
                Layout.fillWidth: true
                Layout.preferredWidth: 0
                text: notif.nSummary || ""
                color: Theme.foreground
                elide: Text.ElideRight
                font.bold: true
                font.family: Theme.fontName
                font.pixelSize: Theme.fontTitle * card.uiScale
            }
            Text {
                Layout.fillWidth: true
                Layout.preferredWidth: 0
                text: notif.nBody || ""
                color: Theme.foreground
                elide: Text.ElideRight
                font.family: Theme.fontName
                font.pixelSize: Theme.fontBody * card.uiScale
                maximumLineCount: 1
                opacity: 0.6
            }
        }

        // Close button
        IconButton {
            id: closeButton
            icon: "x"
            tooltipText: card.groupCount > 1 && !card.expanded ? "Clear all " + card.groupCount : ""
            size: 28 * card.uiScale
            variant: IconButton.Filled
            accent: Theme.color1
            onTapped: card.closeRequested()
        }
    }
}
