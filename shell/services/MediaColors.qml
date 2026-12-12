pragma Singleton
import QtQuick
import Quickshell
import Quickshell.Io
import qs.core
import qs.services

// Accent color taken from the album art of the current track, for the
// media widgets. Falls back to the theme's own accent when there is no
// art, or when the art has no color to speak of.
Singleton {
    id: root

    property color accent: _artAccent ?? Theme.selected
    readonly property bool fading: fadeAnim.running

    // The theme's own fade already animates Theme.selected/background.
    Behavior on accent {
        enabled: !Colors.themeFading
        AnimColor {
            id: fadeAnim
            // Its usual duration is 0 while `fading`, which is itself.
            duration: AnimTokens.durationLarge
        }
    }

    // ── Art file ─────────────────────────────────────────────────
    // ColorQuantizer only reads local files, so remote art is fetched
    // first. Only while something shows it: the dashboard or the lock.
    readonly property string _url: ShellState.dashboardOpened || ShellState.isLocked ? MediaService.albumArt : ""
    readonly property string _cacheDir: Quickshell.env("HOME") + "/.cache/nisfere/media-art"
    property string _fetchUrl: ""
    property bool _failed: false // the quantizer keeps its old colors then

    on_UrlChanged: _load()

    function _load() {
        // Closed, or between two tracks: keep the current color.
        if (_url === "")
            return;
        if (!/^https?:\/\//.test(_url)) {
            _fetchUrl = "";
            _failed = false;
            quantizer.source = _url;
            return;
        }
        // A running fetch picks up the newer url when it exits.
        if (fetch.running || _url === _fetchUrl)
            return;
        _fetchUrl = _url;
        const file = _cacheDir + "/" + Qt.md5(_url);
        fetch.file = file;
        // Keeps only the latest one.
        fetch.command = ["sh", "-c", 'mkdir -p "$1" && rm -f "$1"/* && exec curl -gsfL --proto "=http,https" --max-time 10 --max-filesize 10000000 -o "$2" -- "$3"', "sh", _cacheDir, file, _url];
        fetch.running = true;
    }

    property Process _fetch: Process {
        id: fetch
        property string file: ""
        onExited: code => {
            if (root._url !== "" && root._url !== root._fetchUrl) {
                root._load();
                return;
            }
            root._failed = code !== 0;
            if (root._failed)
                root._fetchUrl = ""; // try again next time
            else
                quantizer.source = "file://" + file;
        }
    }

    ColorQuantizer {
        id: quantizer
        depth: 4
        rescaleSize: 64
    }

    // ── Color choice ─────────────────────────────────────────────
    readonly property var _artAccent: {
        if (_failed || !MediaService.hasPlayer || MediaService.albumArt === "")
            return undefined;
        let best = null;
        let bestChroma = 0.12; // anything below is practically gray
        for (const c of quantizer.colors) {
            const chroma = Math.max(c.r, c.g, c.b) - Math.min(c.r, c.g, c.b);
            if (chroma > bestChroma) {
                best = c;
                bestChroma = chroma;
            }
        }
        return best ? _readable(best, Colors.background) : undefined;
    }

    function _luminance(c) {
        const f = v => v <= 0.03928 ? v / 12.92 : Math.pow((v + 0.055) / 1.055, 2.4);
        return 0.2126 * f(c.r) + 0.7152 * f(c.g) + 0.0722 * f(c.b);
    }

    // Same hue, with the lightness moved until it stands out from the
    // background: covers are often too dark or too pale for text.
    function _readable(c, background) {
        const bg = _luminance(background);
        const step = bg < 0.2 ? 0.03 : -0.03;
        const hue = Math.max(0, c.hslHue);
        const saturation = Math.max(0.4, Math.min(0.85, c.hslSaturation));
        let lightness = Math.max(0.38, Math.min(0.75, c.hslLightness));
        let result = Qt.hsla(hue, saturation, lightness, 1);
        while (lightness > 0.1 && lightness < 0.95) {
            const l = _luminance(result);
            if ((Math.max(l, bg) + 0.05) / (Math.min(l, bg) + 0.05) >= 4.5)
                break;
            lightness += step;
            result = Qt.hsla(hue, saturation, lightness, 1);
        }
        return result;
    }
}
