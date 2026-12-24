pragma ComponentBehavior: Bound

import QtQuick
import QtQuick.Layouts
import qs.core
import qs.services
import "widgets"

GlassCard {
    id: root
    property real uiScale: 1.0
    Layout.fillWidth: true

    implicitHeight: slidersColumn.implicitHeight + (30 * root.uiScale)

    Component {
        id: brightnessComp
        Brightness {
            uiScale: root.uiScale

            // Lines the slider up with the ones above, which have a chevron.
            Item {
                implicitWidth: 28 * root.uiScale
            }
        }
    }

    ColumnLayout {
        id: slidersColumn
        anchors.fill: parent
        anchors.margins: 15 * root.uiScale
        spacing: 15 * root.uiScale

        Volume {
            Layout.fillWidth: true
            uiScale: root.uiScale

            // The Sound page: devices and each app's volume.
            IconButton {
                icon: "chevron-right"
                size: 28 * root.uiScale
                iconSize: 16 * root.uiScale
                tooltipText: "Sound settings"
                onTapped: ShellState.controlCenterPageIndex = 5
            }
        }

        Mic {
            id: mic
            Layout.fillWidth: true
            uiScale: root.uiScale

            // The Sound page: devices and each app's volume.
            IconButton {
                icon: "chevron-right"
                size: 28 * root.uiScale
                iconSize: 16 * root.uiScale
                tooltipText: "Sound settings"
                onTapped: ShellState.controlCenterPageIndex = 5
            }
        }

        Loader {
            id: brightnessLoader
            active: BrightnessService.isAvailable
            visible: BrightnessService.isAvailable
            sourceComponent: brightnessComp
            Layout.fillWidth: true
            Layout.preferredHeight: BrightnessService.isAvailable ? brightnessLoader.implicitHeight : 0
        }
    }
}
