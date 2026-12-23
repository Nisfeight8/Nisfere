import QtQuick
import QtQuick.Layouts
import QtQuick.Controls
import qs.core
import qs.services

// Today. Large: the whole month around it. Nothing to click: it follows the
// date, so it is never left on another month.
GlassCard {
    id: root

    property bool large: false

    strength: DesktopWidgets.cardStrength

    readonly property real _pad: 16
    readonly property date _today: TimeService.date

    implicitWidth: large ? 300 : 150
    implicitHeight: large ? 290 : 150

    // ── Small: the day ────────────────────────────────────────────
    ColumnLayout {
        visible: !root.large
        anchors.centerIn: parent
        spacing: 0

        Text {
            Layout.alignment: Qt.AlignHCenter
            text: Qt.formatDate(root._today, "dddd").toUpperCase()
            color: Theme.selected
            font.family: Theme.fontName
            font.pixelSize: Theme.fontCaption
            font.bold: true
            font.letterSpacing: 1
        }
        Text {
            Layout.alignment: Qt.AlignHCenter
            text: Qt.formatDate(root._today, "d")
            color: Theme.foreground
            font.family: Theme.fontName
            font.pixelSize: 56
            font.bold: true
        }
        Text {
            Layout.alignment: Qt.AlignHCenter
            text: Qt.formatDate(root._today, "MMMM yyyy")
            color: Theme.foreground
            opacity: 0.7
            font.family: Theme.fontName
            font.pixelSize: Theme.fontBody
        }
    }

    // ── Large: the month ──────────────────────────────────────────
    ColumnLayout {
        visible: root.large
        anchors.fill: parent
        anchors.margins: root._pad
        spacing: 6

        Text {
            Layout.fillWidth: true
            text: grid.title
            color: Theme.foreground
            font.family: Theme.fontName
            font.pixelSize: Theme.fontTitle
            font.bold: true
        }

        DayOfWeekRow {
            Layout.fillWidth: true
            locale: grid.locale

            delegate: Text {
                required property string shortName
                text: shortName
                color: Theme.foreground
                opacity: 0.4
                horizontalAlignment: Text.AlignHCenter
                font.family: Theme.fontName
                font.pixelSize: Theme.fontCaption
                font.bold: true
            }
        }

        MonthGrid {
            id: grid
            Layout.fillWidth: true
            Layout.fillHeight: true
            month: root._today.getMonth()
            year: root._today.getFullYear()

            // The same for every cell, worked out once.
            readonly property real cellSize: Math.min(width / 7, height / 6) * 0.82

            delegate: Item {
                required property var model

                Rectangle {
                    anchors.centerIn: parent
                    width: grid.cellSize
                    height: grid.cellSize
                    radius: Theme.roundEnds(grid.cellSize)
                    color: Theme.selected
                    visible: model.today
                }
                Text {
                    anchors.centerIn: parent
                    text: model.day
                    color: model.today ? Theme.accentText : Theme.foreground
                    opacity: model.month === grid.month ? 1 : 0.25
                    font.family: Theme.fontName
                    font.pixelSize: Math.max(10, grid.cellSize * 0.5)
                    font.bold: model.today
                }
            }
        }
    }
}
