pragma Singleton

import QtQuick
import QtQml
import Quickshell
import Quickshell.Io
import Quickshell.Services.Mpris

Singleton {
    id: root

    // Which player is shown: the one that last started playing, or the
    // one picked in the dashboard. When the one shown stops while another
    // plays, the other one. With none of these, the one playing, or else
    // the first.
    property MprisPlayer _chosen: null

    function _isPlaying(player) {
        return player && player.playbackState === MprisPlaybackState.Playing;
    }
    function _stateChanged(player) {
        if (_isPlaying(player))
            _chosen = player;
        else if (player === active) {
            const other = list.find(p => p !== player && _isPlaying(p));
            if (other)
                _chosen = other;
        }
    }

    property Instantiator _playerWatcher: Instantiator {
        model: Mpris.players
        delegate: Connections {
            required property MprisPlayer modelData
            target: modelData
            function onPlaybackStateChanged() {
                root._stateChanged(modelData);
            }
        }
    }
    property Timer _posTimer: Timer {
        interval: 1000
        repeat: true
        running: root.hasPlayer

        onTriggered: {
            if (root.active)
                root.active.positionChanged();
        }
    }

    readonly property real position: active?.position ?? 0
    readonly property real progress: (active && length > 0) ? (position / length) : 0
    property string title: active && active.trackTitle ? active.trackTitle : "No media playing"
    readonly property MprisPlayer active: list.includes(_chosen) ? _chosen : (list.find(p => _isPlaying(p)) ?? list[0] ?? null)
    // The cover of the song, as a file on disk once it is there. Players
    // like Spotify give a web address: every picture showing it (the
    // dashboard, the desktop, the lock screen, MediaColors) would fetch it
    // again each time it is made, so it is fetched once, here, into
    // ~/.cache/nisfere/art, and they all read that. Until it arrives there
    // is no cover; should the fetch fail, the web address itself.
    readonly property string _artUrl: getArtUrl(active)
    property string albumArt: ""
    on_ArtUrlChanged: _resolveArt()
    Component.onCompleted: _resolveArt()

    readonly property string _artDir: Quickshell.env("HOME") + "/.cache/nisfere/art"
    property string _artWanted: ""

    function _resolveArt() {
        const url = _artUrl;
        if (!/^https?:\/\//.test(url)) {
            _artWanted = "";
            albumArt = url;
            return;
        }
        albumArt = "";
        _artWanted = url;
        if (!_artFetch.running)
            _artFetch.fetch(url);
    }

    property Process _artFetch: Process {
        property string url: ""
        property string file: ""

        function fetch(address) {
            url = address;
            file = root._artDir + "/" + Qt.md5(address);
            // Fetched once and touched on each use; covers not seen for a
            // month go.
            command = ["sh", "-c", 'mkdir -p "$1" && if [ -s "$2" ]; then touch "$2"; else curl -sfL --max-time 15 -o "$2.part" "$3" && mv -f "$2.part" "$2"; fi; find "$1" -type f -mtime +30 -delete 2>/dev/null; [ -s "$2" ]', "sh", root._artDir, file, address];
            running = true;
        }

        onExited: code => {
            if (root._artWanted === url)
                root.albumArt = code === 0 ? "file://" + file : url;
            // A newer song came while this one was on its way.
            else if (root._artWanted !== "")
                fetch(root._artWanted);
        }
    }
    property string artist: active && active.trackArtist ? active.trackArtist : ""
    property bool hasPlayer: active !== null
    property IpcHandler ipcHandler: IpcHandler {
        function list(): string {
            return root.list.map(p => root.getIdentity(p)).join("\n");
        }
        function next(): void {
            root.next();
        }
        function pause(): void {
            if (root.active?.canPause)
                root.active.pause();
        }
        function play(): void {
            if (root.active?.canPlay)
                root.active.play();
        }
        function playPause(): void {
            root.togglePlayPause();
        }
        function previous(): void {
            root.previous();
        }
        function stop(): void {
            root.stop();
        }

        target: "mpris"
    }

    property bool isPlaying: active && active.playbackState === MprisPlaybackState.Playing
    readonly property real length: (active && active.length > 0) ? active.length : 1
    readonly property list<MprisPlayer> list: Mpris.players.values

    function getArtUrl(player) {
        if (!player)
            return "";
        if (player.trackArtUrl)
            return player.trackArtUrl;

        const url = player.metadata["xesam:url"] ?? "";
        if (url.startsWith("https://www.youtube.com/watch")) {
            const id = url.match(/[?&]v=([\w-]{11})/)?.[1];
            return id ? `https://img.youtube.com/vi/${id}/hqdefault.jpg` : "";
        }
        return "";
    }
    function getIdentity(player) {
        return player ? player.identity : "";
    }
    function next() {
        if (active && active.canGoNext)
            active.next();
    }
    function previous() {
        if (active && active.canGoPrevious)
            active.previous();
    }
    function seek(targetPosition) {
        if (active && active.canSeek && length > 0)
            active.position = targetPosition;
    }
    function selectPlayer(index) {
        if (index >= 0 && index < root.list.length) {
            root._chosen = root.list[index];
        }
    }
    function stop() {
        if (active)
            active.stop();
    }
    function togglePlayPause() {
        if (active && active.canTogglePlaying)
            active.togglePlaying();
    }
}
