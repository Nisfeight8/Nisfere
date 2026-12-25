import QtQuick
import Quickshell
import qs.core
import qs.services

// style-check: draws reads the wallpaper's colors for text on it

// How light the wallpaper is behind an item, so that text on it can take
// the color that stands out there: no theme color is sure to stand out on
// any photo. A small copy of the image, cut to the screen the way awww
// cuts it, is read back from a Canvas.
//
// What it finds is kept in WallpaperTones, so an item made again over the
// same spot (the whole overlay is, each time the wallpaper shows again)
// has its color at once. The image is only loaded when something has to
// be measured.
//
// The item moving with its parent doesn't tell this one: whoever moves it
// calls measureLater().
Item {
    id: root

    // What to look behind.
    property Item target: parent

    // How light it is behind, 0..1, and -1 until it has been looked at.
    property real behind: -1
    readonly property bool measured: behind >= 0
    // Light and dark side by side (a drawing in ink, say): no one color
    // stands out on all of it, so the halo does more of the work.
    property bool busy: false

    // The theme's two ends, whichever of them is light.
    readonly property color lightInk: Colors.mode === "light" ? Colors.background : Colors.foreground
    readonly property color darkInk: Colors.mode === "light" ? Colors.foreground : Colors.background
    // Dark text only when it stands out clearly more: on mid tones light
    // text reads better than the contrast numbers say. Until measured, the
    // theme's own text color.
    readonly property bool lightBehind: !measured ? Colors.mode === "light" : contrast(behind, luminanceOf(darkInk)) > 1.5 * contrast(behind, luminanceOf(lightInk))
    readonly property color ink: lightBehind ? darkInk : lightInk
    // A soft glow in the other tone, stronger on busy pictures.
    readonly property color haloColor: lightBehind ? Qt.rgba(1, 1, 1, busy ? 0.85 : 0.55) : Qt.rgba(0, 0, 0, busy ? 0.85 : 0.6)
    readonly property real haloSpread: busy ? 0.4 : 0.15

    // Painted only for reading back, never seen. Not hidden: a hidden
    // Canvas never becomes available.
    opacity: 0

    function luminance(r, g, b) {
        const lin = c => c <= 0.04045 ? c / 12.92 : Math.pow((c + 0.055) / 1.055, 2.4);
        return 0.2126 * lin(r) + 0.7152 * lin(g) + 0.0722 * lin(b);
    }

    function luminanceOf(c) {
        return luminance(c.r, c.g, c.b);
    }

    function contrast(a, b) {
        return (Math.max(a, b) + 0.05) / (Math.min(a, b) + 0.05);
    }

    // `color`, moved toward the ink a step at a time until it stands out
    // `enough` from what is behind; as it is when it already does.
    function readable(color, enough) {
        if (!measured)
            return color;
        let c = color;
        for (let t = 0.15; contrast(behind, luminanceOf(c)) < enough && t <= 1; t += 0.15)
            c = Qt.tint(color, Qt.rgba(ink.r, ink.g, ink.b, t));
        return c;
    }

    // ── Looking ───────────────────────────────────────────────────
    readonly property string _wallpaperUrl: ThemeState.wallpaper ? "file://" + ThemeState.wallpaper : ""
    property string _loadedUrl: ""
    // Drawing shows up in the Canvas a frame later: until then it reads
    // back empty, and that is tried again.
    property int _tries: 0

    on_WallpaperUrlChanged: {
        if (_loadedUrl)
            sampler.unloadImage(_loadedUrl);
        _loadedUrl = "";
        measureLater();
    }
    Component.onCompleted: measureLater()

    // Only for the shape of the image: the Canvas doesn't give its size.
    Image {
        id: shape
        asynchronous: true
        sourceSize.width: 64
        source: root._loadedUrl
        onStatusChanged: root.measureLater()
    }

    Canvas {
        id: sampler
        width: 96
        height: 54
        renderTarget: Canvas.Image
        renderStrategy: Canvas.Immediate
        onAvailableChanged: root.measureLater()
        onImageLoaded: root.measureLater()
    }

    Timer {
        id: retry
        interval: 100
        onTriggered: root._measure()
    }

    function measureLater() {
        _tries = 0;
        Qt.callLater(_measure);
    }

    function _measure() {
        const screen = QsWindow.window?.screen;
        if (!_wallpaperUrl || !screen || !target || target.width <= 0 || target.height <= 0)
            return;
        const p = target.mapToItem(null, 0, 0);
        const key = WallpaperTones.key(_wallpaperUrl, screen.name, Qt.rect(p.x, p.y, target.width, target.height));
        const seen = WallpaperTones.get(key);
        if (seen) {
            busy = seen.busy;
            behind = seen.behind;
            return;
        }

        if (_loadedUrl !== _wallpaperUrl) {
            _loadedUrl = _wallpaperUrl;
            sampler.loadImage(_loadedUrl);
            return;
        }
        if (!sampler.isImageLoaded(_loadedUrl) || !sampler.available || shape.status !== Image.Ready)
            return;
        const ctx = sampler.getContext("2d");
        if (!ctx)
            return;

        // The image as it sits on the screen: scaled to cover, centered.
        // Screen and Canvas have their own shapes: x and y are scaled apart.
        const cw = sampler.width, ch = sampler.height;
        const sw = screen.width, sh = screen.height;
        const ratio = shape.implicitWidth / shape.implicitHeight;
        const scale = Math.max(sw / ratio, sh);
        const dw = ratio * scale * cw / sw, dh = scale * ch / sh;
        ctx.clearRect(0, 0, cw, ch);
        ctx.drawImage(_loadedUrl, (cw - dw) / 2, (ch - dh) / 2, dw, dh);

        // Where the item is, in the small copy. Drawing counts in the
        // Canvas' own units, reading back in real pixels: on a scaled
        // screen there are more of them.
        const dpr = QsWindow.window?.devicePixelRatio ?? 1;
        const x = Math.max(0, Math.floor(p.x / sw * cw * dpr));
        const y = Math.max(0, Math.floor(p.y / sh * ch * dpr));
        const w = Math.max(1, Math.min(Math.floor(cw * dpr) - x, Math.ceil(target.width / sw * cw * dpr)));
        const h = Math.max(1, Math.min(Math.floor(ch * dpr) - y, Math.ceil(target.height / sh * ch * dpr)));
        const data = ctx.getImageData(x, y, w, h).data;
        if (data[3] === 0) {
            if (++_tries < 10)
                retry.restart();
            return;
        }

        let sum = 0, squares = 0;
        for (let i = 0; i < data.length; i += 4) {
            const l = luminance(data[i] / 255, data[i + 1] / 255, data[i + 2] / 255);
            sum += l;
            squares += l * l;
        }
        const n = data.length / 4;
        const mean = sum / n;
        busy = Math.sqrt(Math.max(0, squares / n - mean * mean)) > 0.2;
        behind = mean;
        WallpaperTones.put(key, {
            behind: behind,
            busy: busy
        });
    }
}
