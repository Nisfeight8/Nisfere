import QtQuick
import QtQuick.Layouts
import QtQuick.Controls
import Qt5Compat.GraphicalEffects
import qs.core
import qs.services
import qs.modules.WallpaperOverlay.widgets

Item {
    id: root
    property real uiScale: 1.0

    anchors.fill: parent
    implicitWidth: content.implicitWidth
    implicitHeight: content.implicitHeight

    property real ringOuter: 290 * uiScale
    property real artSize: ringOuter * 0.6
    property real rowSpacing: 40 * uiScale
    property real strokeSize: Math.max(6, ringOuter * 0.05)
    property real trackRadius: (ringOuter - strokeSize) / 2
    readonly property bool dropdownOpen: playerMenu.isOpen

    function formatTime(position) {
        let seconds = (MediaService.length > 10000) ? Math.floor(position / 1000000) : Math.floor(position);
        let m = Math.floor(seconds / 60);
        let s = seconds % 60;
        return m + ":" + (s < 10 ? "0" : "") + s;
    }

    // Soft light in the color of the cover, gone before the edges.
    RadialGradient {
        anchors.fill: parent
        horizontalRadius: width / 2
        verticalRadius: height / 2
        opacity: MediaService.hasPlayer ? 0.2 : 0
        gradient: Gradient {
            GradientStop {
                position: 0
                color: MediaColors.accent
            }
            GradientStop {
                position: 1
                color: Qt.rgba(MediaColors.accent.r, MediaColors.accent.g, MediaColors.accent.b, 0)
            }
        }
        Behavior on opacity {
            Anim {
                type: Anim.SlowEffects
            }
        }
    }

    RowLayout {
        id: content
        anchors.fill: parent
        spacing: root.rowSpacing

        Item {
            id: artWrapper
            Layout.alignment: Qt.AlignVCenter
            Layout.preferredHeight: root.ringOuter
            Layout.preferredWidth: root.ringOuter

            // A still glow in the color of the cover, behind the ring: the
            // ring alone moves with the beat.
            Rectangle {
                id: glow
                anchors.centerIn: parent
                color: MediaColors.accent
                height: root.artSize + (20 * root.uiScale)
                opacity: 0.2
                radius: width / 2
                width: height
            }

            // The music effects of the style, around the cover.
            RingVisualizer {
                anchors.fill: parent
                innerRadius: root.artSize / 2 + 6 * root.uiScale
            }

            RoundImage {
                anchors.centerIn: parent
                size: root.artSize
                source: MediaService.albumArt
                icon: "music"
                iconSize: Math.max(24, root.artSize * 0.35)
                iconOpacity: 0.3
                placeholderColor: Theme.background
            }
        }

        ColumnLayout {
            id: rightCol
            Layout.preferredWidth: root.ringOuter * 1.6
            spacing: Math.max(6, root.ringOuter * 0.06)

            // ── Player switcher ────────────────────────────────────
            Item {
                id: switcher
                Layout.alignment: Qt.AlignCenter
                height: 30 * root.uiScale
                width: contentRow.implicitWidth

                readonly property bool switcherEnabled: MediaService.list.length > 1
                readonly property bool isHovered: playerHover.hovered

                RowLayout {
                    id: contentRow
                    anchors.centerIn: parent
                    opacity: parent.isHovered || root.dropdownOpen ? 1.0 : 0.7
                    spacing: 8 * root.uiScale
                    Behavior on opacity {
                        Anim {
                            type: Anim.FastEffects
                        }
                    }

                    Text {
                        color: MediaColors.accent
                        font.family: Theme.fontName
                        font.pixelSize: Theme.fontBody * root.uiScale
                        text: Icons.getPlayerIcon(MediaService.active)
                    }
                    Text {
                        color: Theme.foreground
                        elide: Text.ElideRight
                        font.bold: true
                        font.family: Theme.fontName
                        font.letterSpacing: 2.
                        font.pixelSize: Theme.fontCaption * root.uiScale
                        text: MediaService.hasPlayer ? MediaService.active.identity.toUpperCase() : "NO ACTIVE PLAYER"
                    }
                    LucideIcon {
                        color: MediaColors.accent
                        size: 22 * root.uiScale
                        opacity: 0.7
                        icon: root.dropdownOpen ? "chevron-up" : "chevron-down"
                        visible: MediaService.list.length > 1
                    }
                }

                HoverHandler {
                    id: playerHover
                    enabled: parent.switcherEnabled
                    cursorShape: parent.switcherEnabled ? Qt.PointingHandCursor : Qt.ArrowCursor
                }
                TapHandler {
                    enabled: parent.switcherEnabled
                    onTapped: playerMenu.isOpen ? playerMenu.close() : playerMenu.open(switcher)
                }
            }

            // ── Title + artist ──────────────────────────────────────
            ColumnLayout {
                Layout.alignment: Qt.AlignCenter
                Layout.fillWidth: true
                spacing: 2 * root.uiScale

                Text {
                    Layout.fillWidth: true
                    Layout.preferredWidth: 0
                    color: Theme.foreground
                    elide: Text.ElideRight
                    font.bold: true
                    font.family: Theme.fontName
                    font.pixelSize: Theme.fontDisplay * root.uiScale
                    horizontalAlignment: Text.AlignHCenter
                    maximumLineCount: 2
                    text: MediaService.title
                    wrapMode: Text.Wrap
                }
                Text {
                    Layout.fillWidth: true
                    Layout.preferredWidth: 0
                    color: Theme.foreground
                    elide: Text.ElideRight
                    font.family: Theme.fontName
                    font.pixelSize: Theme.fontHeading * root.uiScale
                    horizontalAlignment: Text.AlignHCenter
                    opacity: 0.7
                    text: MediaService.artist !== "" ? MediaService.artist : "Unknown Artist"
                }
            }

            // ── Time ─────────────────────────────────────────────────
            RowLayout {
                Layout.alignment: Qt.AlignCenter
                spacing: 8 * root.uiScale

                Text {
                    color: MediaColors.accent
                    font.bold: true
                    font.family: Theme.fontName
                    font.pixelSize: Theme.fontCaption * root.uiScale
                    text: formatTime(MediaService.position)
                }
                Text {
                    color: Theme.foreground
                    font.family: Theme.fontName
                    font.pixelSize: Theme.fontCaption * root.uiScale
                    opacity: 0.3
                    text: "/"
                }
                Text {
                    color: Theme.foreground
                    font.family: Theme.fontName
                    font.pixelSize: Theme.fontCaption * root.uiScale
                    opacity: 0.7
                    text: root.formatTime(MediaService.length)
                }
            }

            MediaSlider {
                id: bigMediaSlider
                Layout.fillWidth: true
            }

            // ── Transport controls ──────────────────────────────────
            RowLayout {
                Layout.alignment: Qt.AlignCenter
                Layout.topMargin: Math.max(4, root.ringOuter * 0.06)
                spacing: Math.max(14, root.ringOuter * 0.16)

                IconButton {
                    icon: "skip-back"
                    size: Math.max(20, root.ringOuter * 0.10)
                    iconSize: Math.max(20, root.ringOuter * 0.10)
                    variant: IconButton.Flat
                    accent: Theme.foreground
                    onTapped: MediaService.previous()
                }

                IconButton {
                    id: bigPlayBtn
                    readonly property real btnSize: Math.min(65 * root.uiScale, Math.max(45 * root.uiScale, root.ringOuter * 0.35))

                    icon: Icons.getPlayPauseIcon(MediaService.isPlaying)
                    size: btnSize
                    iconSize: btnSize * 0.45
                    isActive: true
                    accent: MediaColors.accent
                    onTapped: MediaService.togglePlayPause()
                }

                IconButton {
                    icon: "skip-forward"
                    size: Math.max(20, root.ringOuter * 0.10)
                    iconSize: Math.max(20, root.ringOuter * 0.10)
                    variant: IconButton.Flat
                    accent: Theme.foreground
                    onTapped: MediaService.next()
                }
            }
        }
    }

    // Which player the tab follows, when there are a few.
    PopupBox {
        id: playerMenu
        uiScale: root.uiScale
        boxWidth: 200 * root.uiScale

        Column {
            width: playerMenu.innerWidth

            Repeater {
                model: MediaService.list

                MenuEntry {
                    required property var modelData
                    required property int index
                    width: parent.width
                    uiScale: root.uiScale
                    icon: "music"
                    label: MediaService.getIdentity(modelData)
                    checked: modelData === MediaService.active
                    onTapped: {
                        playerMenu.close();
                        MediaService.selectPlayer(index);
                    }
                }
            }
        }
    }
}
