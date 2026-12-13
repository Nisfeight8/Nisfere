import QtQuick
import QtQuick.Layouts
import qs.core
import qs.services
import "../components"

Item {
    id: root
    property real uiScale: 1.0

    signal backRequested

    implicitHeight: mainColumn.implicitHeight

    ColumnLayout {
        id: mainColumn
        width: parent.width
        spacing: 20 * root.uiScale

        PageHeader {
            Layout.fillWidth: true
            title: "Window Layout"
            uiScale: root.uiScale
            onBackRequested: root.backRequested()
        }

        GridLayout {
            Layout.fillWidth: true
            columns: 2
            columnSpacing: 10 * root.uiScale
            rowSpacing: 10 * root.uiScale
            uniformCellWidths: true

            Repeater {
                model: WindowLayouts.names

                LayoutPreview {
                    required property string modelData
                    Layout.fillWidth: true
                    Layout.preferredHeight: 130 * root.uiScale
                    name: modelData
                    showHint: false
                    uiScale: root.uiScale
                }
            }
        }

        Text {
            Layout.fillWidth: true
            text: WindowLayouts.preset.hint
            color: Theme.foreground
            font.family: Theme.fontName
            font.pixelSize: Theme.fontCaption * root.uiScale
            horizontalAlignment: Text.AlignHCenter
            opacity: 0.5
            wrapMode: Text.Wrap
        }
    }
}
