import QtQuick
import QtQuick.Layouts
import Qt5Compat.GraphicalEffects
import qs.core
import qs.services

// What is playing, with its cover and the controls.
Rectangle {
    id: root

    required property real uiScale

    implicitWidth: 380 * uiScale
    implicitHeight: 84 * uiScale
    radius: Theme.radius
    color: Theme.tint(Theme.backgroundAlt, MediaColors.accent, 0.12)
    border.width: Theme.widgetBorderWidth
    border.color: Theme.borderColor

    RowLayout {
        anchors.fill: parent
        anchors.margins: 12 * root.uiScale
        spacing: 14 * root.uiScale

        // ── Cover ─────────────────────────────────────────────────
        Item {
            id: cover
            Layout.preferredWidth: 60 * root.uiScale
            Layout.preferredHeight: 60 * root.uiScale

            Rectangle {
                id: coverMask
                anchors.fill: parent
                radius: Theme.radius * 0.7
                color: Theme.accentText // a mask has to be solid
            }
            LucideIcon {
                anchors.centerIn: parent
                icon: "music"
                size: 24 * root.uiScale
                color: MediaColors.accent
                visible: art.status !== Image.Ready
            }
            Image {
                id: art
                anchors.fill: parent
                source: MediaService.albumArt
                fillMode: Image.PreserveAspectCrop
                asynchronous: true
                sourceSize.width: 120 * root.uiScale
                sourceSize.height: 120 * root.uiScale
                visible: false
            }
            OpacityMask {
                anchors.fill: parent
                source: art
                maskSource: coverMask
                visible: art.status === Image.Ready
            }
        }

        // ── Track ─────────────────────────────────────────────────
        ColumnLayout {
            Layout.fillWidth: true
            spacing: 2 * root.uiScale

            Text {
                Layout.fillWidth: true
                text: MediaService.title
                color: Theme.foreground
                elide: Text.ElideRight
                font.bold: true
                font.family: Theme.fontName
                font.pixelSize: Theme.fontTitle * root.uiScale
            }
            Text {
                Layout.fillWidth: true
                visible: text !== ""
                text: MediaService.artist
                color: Theme.foreground
                elide: Text.ElideRight
                font.family: Theme.fontName
                font.pixelSize: Theme.fontBody * root.uiScale
                opacity: 0.7
            }
            Rectangle {
                Layout.fillWidth: true
                Layout.topMargin: 6 * root.uiScale
                implicitHeight: 3 * root.uiScale
                radius: height / 2
                color: Theme.background

                Rectangle {
                    width: parent.width * Math.max(0, Math.min(1, MediaService.progress))
                    height: parent.height
                    radius: parent.radius
                    color: MediaColors.accent
                }
            }
        }

        // ── Controls ──────────────────────────────────────────────
        RowLayout {
            spacing: 2 * root.uiScale

            IconButton {
                icon: "skip-back"
                size: 30 * root.uiScale
                accent: MediaColors.accent
                onTapped: MediaService.previous()
            }
            IconButton {
                icon: MediaService.isPlaying ? "pause" : "play"
                size: 38 * root.uiScale
                radius: size / 2
                variant: IconButton.Tonal
                accent: MediaColors.accent
                idleOpacity: 1
                onTapped: MediaService.togglePlayPause()
            }
            IconButton {
                icon: "skip-forward"
                size: 30 * root.uiScale
                accent: MediaColors.accent
                onTapped: MediaService.next()
            }
        }
    }
}
