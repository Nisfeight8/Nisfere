import QtQuick
import QtQuick.Layouts
import qs.core
import qs.services

// What is playing. Small: cover, title and play/pause. Large: also where in
// the track it is, and the previous and next track.
GlassCard {
    id: root

    property bool large: false

    strength: DesktopWidgets.cardStrength

    readonly property real _pad: 14
    readonly property real _art: large ? 96 : 56

    implicitWidth: large ? 360 : 300
    implicitHeight: _art + _pad * 2

    RowLayout {
        anchors.fill: parent
        anchors.margins: root._pad
        spacing: 14

        Rectangle {
            Layout.preferredWidth: root._art
            Layout.preferredHeight: root._art
            radius: Math.min(Theme.radius, root._art / 4)
            color: Theme.backgroundAlt
            clip: true

            Image {
                anchors.fill: parent
                fillMode: Image.PreserveAspectCrop
                source: MediaService.albumArt
                visible: MediaService.albumArt !== ""
                asynchronous: true
                cache: false
                sourceSize.width: root._art * 2
                sourceSize.height: root._art * 2
            }
            LucideIcon {
                anchors.centerIn: parent
                visible: MediaService.albumArt === ""
                icon: "music"
                color: Theme.foreground
                opacity: 0.5
                size: root._art * 0.4
            }
        }

        ColumnLayout {
            Layout.fillWidth: true
            Layout.fillHeight: true
            spacing: 2

            Item {
                Layout.fillHeight: true
            }
            Text {
                Layout.fillWidth: true
                Layout.preferredWidth: 0
                text: MediaService.title
                color: Theme.foreground
                elide: Text.ElideRight
                font.family: Theme.fontName
                font.pixelSize: Theme.fontTitle
                font.bold: true
            }
            Text {
                Layout.fillWidth: true
                Layout.preferredWidth: 0
                text: MediaService.artist !== "" ? MediaService.artist : MediaService.getIdentity(MediaService.active)
                color: Theme.foreground
                opacity: 0.7
                elide: Text.ElideRight
                font.family: Theme.fontName
                font.pixelSize: Theme.fontBody
            }

            MediaSlider {
                visible: root.large
                Layout.fillWidth: true
                Layout.topMargin: 6
                trackColor: Theme.background
            }

            RowLayout {
                visible: root.large
                Layout.fillWidth: true
                spacing: 16

                IconButton {
                    icon: "skip-back"
                    size: 22
                    iconSize: 20
                    variant: IconButton.Flat
                    accent: Theme.foreground
                    idleOpacity: 0.7
                    onTapped: MediaService.previous()
                }
                IconButton {
                    icon: MediaService.isPlaying ? "pause" : "play"
                    size: 26
                    iconSize: 24
                    variant: IconButton.Flat
                    iconColor: MediaColors.accent
                    accent: MediaColors.accent
                    idleOpacity: 1
                    onTapped: MediaService.togglePlayPause()
                }
                IconButton {
                    icon: "skip-forward"
                    size: 22
                    iconSize: 20
                    variant: IconButton.Flat
                    accent: Theme.foreground
                    idleOpacity: 0.7
                    onTapped: MediaService.next()
                }
                Item {
                    Layout.fillWidth: true
                }
            }
            Item {
                Layout.fillHeight: true
            }
        }

        IconButton {
            visible: !root.large
            icon: MediaService.isPlaying ? "pause" : "play"
            size: 36
            iconSize: 20
            variant: IconButton.Tonal
            accent: MediaColors.accent
            onTapped: MediaService.togglePlayPause()
        }
    }
}
