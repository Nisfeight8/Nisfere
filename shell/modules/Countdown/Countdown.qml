import QtQuick
import Quickshell
import Quickshell.Wayland
import Quickshell.Hyprland
import qs.core
import qs.services

// The seconds before a delayed screenshot or recording, large in the
// middle of the screen in use. Gone before the shot: the services wait
// a moment after it reaches 0.
Variants {
    model: Quickshell.screens

    PanelWindow {
        id: win
        required property var modelData
        screen: modelData

        readonly property int count: Math.max(ScreenshotService.countdown, ScreenRecordService.countdown)
        // At 0 the number goes at once but the window stays a while:
        // hiding the window would fade it out, and the shot that follows
        // would catch it fading.
        visible: (count > 0 || linger.running) && Hyprland.focusedMonitor?.name === modelData.name
        onCountChanged: {
            if (count > 0)
                beat.restart();
            else
                linger.restart();
        }
        Timer {
            id: linger
            interval: 2000
        }

        WlrLayershell.layer: WlrLayer.Overlay
        WlrLayershell.namespace: "nisfere-countdown"
        exclusionMode: ExclusionMode.Ignore
        color: "transparent"
        // Room around the disc for the style's light or shadow.
        readonly property real _room: Math.max(Theme.haloReach * 2, Theme.hardShadow)
        implicitWidth: 160 + _room * 2
        implicitHeight: 160 + _room * 2
        // Clicks go through: it's only a number.
        mask: Region {}

        Surface {
            id: disc
            color: Qt.alpha(Theme.background, 0.85)
            anchors.centerIn: parent
            width: 160
            height: 160
            visible: win.count > 0
            radius: width / 2

            Text {
                anchors.centerIn: parent
                text: win.count
                color: Theme.selected
                font.family: Theme.fontName
                font.pixelSize: 72
                font.bold: true
            }

            // A small beat on every second.
            SequentialAnimation {
                id: beat
                NumberAnimation {
                    target: disc
                    property: "scale"
                    from: 0.85
                    to: 1
                    duration: 250
                    easing.type: Easing.OutBack
                }
            }
        }

    }
}
