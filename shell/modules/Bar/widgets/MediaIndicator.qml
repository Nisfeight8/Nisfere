import QtQuick
import QtQuick.Layouts
import Quickshell
import Quickshell.Widgets
import qs.core
import qs.services

// The music next to the clock: an icon while a player is there (faint when
// paused), the song beside it in a horizontal bar if that's turned on, and
// a small player on hover. Click: the dashboard's Media tab. Middle click:
// play or pause. Wheel: next or previous.
Item {
    id: root

    required property PanelWindow hostWindow
    property real iconSize: 16
    property real fontSize: 12
    property bool vertical: false

    visible: MediaService.hasPlayer
    implicitWidth: row.implicitWidth
    implicitHeight: Math.max(iconSize + 4, row.implicitHeight)

    readonly property real _s: Theme.scaleFor(hostWindow?.screen)

    // ── The song in the bar ──────────────────────────────────────────
    // Only across a horizontal bar, and only while playing or just paused.
    readonly property bool _songWanted: !vertical && (ThemeState.shell.barShowSong ?? false)
    property bool _recentlyPlaying: false
    readonly property bool _songShown: _songWanted && (MediaService.isPlaying || _recentlyPlaying)
    Connections {
        target: MediaService
        function onIsPlayingChanged() {
            if (MediaService.isPlaying) {
                root._recentlyPlaying = true;
                _pausedFor.stop();
            } else {
                _pausedFor.restart();
            }
        }
    }
    Timer {
        id: _pausedFor
        interval: 5000
        onTriggered: root._recentlyPlaying = false
    }
    readonly property string _song: MediaService.artist !== "" ? MediaService.title + " · " + MediaService.artist : MediaService.title
    readonly property real _songMax: 200 * _s

    RowLayout {
        id: row
        anchors.fill: parent
        spacing: 6

        Item {
            Layout.alignment: Qt.AlignVCenter
            implicitWidth: root.iconSize + 4
            implicitHeight: root.iconSize + 4

            LucideIcon {
                anchors.centerIn: parent
                color: Theme.selected
                size: root.iconSize
                icon: "music"
                opacity: MediaService.isPlaying ? 1 : 0.5
                Behavior on opacity {
                    Anim {
                        type: Anim.FastEffects
                    }
                }
            }
        }

        // Slides open from the icon; scrolls when the song is longer.
        Item {
            id: songBox
            Layout.alignment: Qt.AlignVCenter
            readonly property real _full: Math.min(songText.implicitWidth, root._songMax)
            implicitWidth: root._songShown ? _full : 0
            implicitHeight: songText.implicitHeight
            visible: implicitWidth > 0.5
            clip: true
            Behavior on implicitWidth {
                Anim {
                    type: Anim.DefaultSpatial
                }
            }

            readonly property bool _scrolls: songText.implicitWidth > root._songMax
            Text {
                id: songText
                text: root._song
                color: Theme.foreground
                font.family: Theme.fontName
                font.pixelSize: root.fontSize
                x: 0
                // Back and forth, with a rest at each end.
                SequentialAnimation on x {
                    running: songBox._scrolls && root._songShown
                    loops: Animation.Infinite
                    onRunningChanged: if (!running) songText.x = 0
                    PauseAnimation {
                        duration: 2000
                    }
                    NumberAnimation {
                        to: root._songMax - songText.implicitWidth
                        duration: Math.max(1500, (songText.implicitWidth - root._songMax) * 30)
                        easing.type: Easing.InOutSine
                    }
                    PauseAnimation {
                        duration: 2000
                    }
                    NumberAnimation {
                        to: 0
                        duration: Math.max(1500, (songText.implicitWidth - root._songMax) * 30)
                        easing.type: Easing.InOutSine
                    }
                }
            }
        }
    }

    // ── Pointer ──────────────────────────────────────────────────────
    HoverHandler {
        id: iconHover
        cursorShape: Qt.PointingHandCursor
    }
    TapHandler {
        acceptedButtons: Qt.LeftButton
        onTapped: {
            root.popupOpened = false;
            ShellState.toggleDashboardTab(root.hostWindow?.screen?.name ?? "", 1); // Media tab
        }
    }
    TapHandler {
        acceptedButtons: Qt.MiddleButton
        onTapped: MediaService.togglePlayPause()
    }
    // A plain MouseArea for the wheel, as in AudioWidget; one track per
    // notch, however fast the wheel turns.
    MouseArea {
        anchors.fill: parent
        acceptedButtons: Qt.NoButton
        cursorShape: Qt.PointingHandCursor
        onWheel: wheel => {
            if (_wheelRest.running)
                return;
            _wheelRest.start();
            if (wheel.angleDelta.y < 0)
                MediaService.next();
            else
                MediaService.previous();
        }
        Timer {
            id: _wheelRest
            interval: 400
        }
    }

    // ── The player, on hover ─────────────────────────────────────────
    // Opens after a short rest on the icon, and stays while the pointer
    // is on the icon or the player.
    property bool popupOpened: false
    property bool _popupHovered: false
    readonly property bool _hovered: iconHover.hovered || _popupHovered
    on_HoveredChanged: {
        if (_hovered) {
            _closeLater.stop();
            if (!popupOpened)
                _openLater.restart();
        } else {
            _openLater.stop();
            _closeLater.restart();
        }
    }
    Timer {
        id: _openLater
        interval: 350
        onTriggered: root.popupOpened = true
    }
    Timer {
        id: _closeLater
        interval: 300
        onTriggered: root.popupOpened = false
    }
    onVisibleChanged: if (!visible) popupOpened = false

    function _time(seconds) {
        const s = Math.max(0, Math.floor(seconds));
        return Math.floor(s / 60) + ":" + String(s % 60).padStart(2, "0");
    }

    BarPopup {
        id: popup
        showPopup: root.popupOpened && MediaService.hasPlayer
        targetItem: root
        hostWindow: root.hostWindow

        // A fixed width: a layout's own implicit width would grow with a
        // long title instead of eliding it.
        Item {
            id: player
            // A horizontal bar has room for a card: the art on the left,
            // everything else beside it. A vertical bar keeps it narrow.
            readonly property bool wide: !Theme.barVertical
            readonly property real s: popup.uiScale
            implicitWidth: (wide ? 430 : 300) * s
            implicitHeight: playerLayout.implicitHeight

            ColumnLayout {
                id: playerLayout
                anchors.left: parent.left
                anchors.right: parent.right
                spacing: 10 * player.s

                HoverHandler {
                    onHoveredChanged: root._popupHovered = hovered
                }

                RowLayout {
                    Layout.fillWidth: true
                    spacing: (player.wide ? 16 : 12) * player.s

                    // `clip` on a plain Rectangle ignores its corners.
                    ClippingRectangle {
                        Layout.alignment: Qt.AlignTop
                        // Wide: as tall as everything beside it.
                        Layout.preferredWidth: player.wide ? info.implicitHeight : 64 * player.s
                        Layout.preferredHeight: Layout.preferredWidth
                        radius: Math.max(0, Theme.radius - 4)
                        color: Theme.backgroundAlt

                        Image {
                            anchors.fill: parent
                            source: MediaService.albumArt
                            visible: MediaService.albumArt !== ""
                            fillMode: Image.PreserveAspectCrop
                            asynchronous: true
                            sourceSize.width: 256
                            sourceSize.height: 256
                        }
                        LucideIcon {
                            anchors.centerIn: parent
                            visible: MediaService.albumArt === ""
                            icon: "music"
                            size: (player.wide ? 44 : 26) * player.s
                            color: Theme.selected
                        }
                    }
                    ColumnLayout {
                        id: info
                        Layout.fillWidth: true
                        Layout.alignment: Qt.AlignVCenter
                        spacing: 2 * player.s

                        Text {
                            Layout.fillWidth: true
                            text: MediaService.title
                            elide: Text.ElideRight
                            color: Theme.foreground
                            font.family: Theme.fontName
                            font.pixelSize: (player.wide ? Theme.fontTitle : Theme.fontBody) * player.s
                            font.bold: true
                        }
                        Text {
                            Layout.fillWidth: true
                            text: MediaService.artist !== "" ? MediaService.artist : "Unknown Artist"
                            elide: Text.ElideRight
                            color: Theme.foreground
                            opacity: 0.7
                            font.family: Theme.fontName
                            font.pixelSize: (player.wide ? Theme.fontBody : Theme.fontCaption) * player.s
                        }
                        Text {
                            Layout.fillWidth: true
                            text: MediaService.getIdentity(MediaService.active)
                            elide: Text.ElideRight
                            color: Theme.selected
                            opacity: 0.8
                            font.family: Theme.fontName
                            font.pixelSize: Theme.fontCaption * player.s
                        }
                        Loader {
                            active: player.wide
                            visible: active
                            Layout.fillWidth: true
                            Layout.topMargin: 6 * player.s
                            sourceComponent: seekBlock
                        }
                        Loader {
                            active: player.wide
                            visible: active
                            Layout.alignment: Qt.AlignHCenter
                            sourceComponent: controlsBlock
                        }
                    }
                }

                Loader {
                    active: !player.wide
                    visible: active
                    Layout.fillWidth: true
                    sourceComponent: seekBlock
                }
                Loader {
                    active: !player.wide
                    visible: active
                    Layout.alignment: Qt.AlignHCenter
                    sourceComponent: controlsBlock
                }

                Component {
                    id: seekBlock
                    ColumnLayout {
                        spacing: 2 * player.s

                        MediaSlider {
                            Layout.fillWidth: true
                        }
                        RowLayout {
                            Layout.fillWidth: true
                            Text {
                                text: root._time(MediaService.position)
                                color: Theme.foreground
                                opacity: 0.6
                                font.family: Theme.fontName
                                font.pixelSize: Theme.fontCaption * player.s
                            }
                            Item {
                                Layout.fillWidth: true
                            }
                            Text {
                                text: MediaService.length > 1 ? root._time(MediaService.length) : ""
                                color: Theme.foreground
                                opacity: 0.6
                                font.family: Theme.fontName
                                font.pixelSize: Theme.fontCaption * player.s
                            }
                        }
                    }
                }

                Component {
                    id: controlsBlock
                    RowLayout {
                        spacing: 16 * player.s

                        IconButton {
                            icon: "skip-back"
                            size: 34 * player.s
                            onTapped: MediaService.previous()
                        }
                        IconButton {
                            icon: MediaService.isPlaying ? "pause" : "play"
                            variant: IconButton.Filled
                            size: 42 * player.s
                            onTapped: MediaService.togglePlayPause()
                        }
                        IconButton {
                            icon: "skip-forward"
                            size: 34 * player.s
                            onTapped: MediaService.next()
                        }
                    }
                }
            }
        }
    }
}
