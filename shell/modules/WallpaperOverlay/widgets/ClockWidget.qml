import QtQuick
import Qt5Compat.GraphicalEffects
import Quickshell
import qs.core
import qs.services

// Large centered wallpaper clock/date, meant to sit in WallpaperOverlay's
// reserved center slot.
//
// Sourced from the shared TimeService singleton (SystemClock at
// Minutes precision) rather than keeping its own Timer — this widget
// lives inside ScreenBorder's per-screen Variants, so a self-managed
// Timer here would spin up one independent clock PER MONITOR, exactly
// the wasted-duplication problem TimeService's own comment already
// describes. One shared SystemClock, every screen's ClockWidget just
// reads from it.
//
// Readability: no theme color is sure to stand out on any photo, so the
// clock looks at the wallpaper behind it. A small copy of the image, cut
// to the screen the way awww cuts it, is read back from a Canvas, and the
// clock takes the theme's light or dark color, whichever stands out more
// there. A soft halo in the other tone covers busy pictures.
Item {
    id: root

    // The theme's two ends, whichever of them is light.
    readonly property color _lightInk: Colors.mode === "light" ? Colors.background : Colors.foreground
    readonly property color _darkInk: Colors.mode === "light" ? Colors.foreground : Colors.background
    // How light the wallpaper is behind the clock, -1 until it has been
    // looked at: then the theme's own text color is used.
    property real _behind: -1
    // Dark text only when it stands out clearly more: on mid tones light text
    // reads better than the contrast numbers say.
    readonly property bool lightBehind: _behind < 0 ? Colors.mode === "light" : _contrast(_behind, _luminance(_darkInk.r, _darkInk.g, _darkInk.b)) > 1.5 * _contrast(_behind, _luminance(_lightInk.r, _lightInk.g, _lightInk.b))
    readonly property color _ink: lightBehind ? _darkInk : _lightInk

    property color timeColor: _ink
    property color dateColor: _ink
    property color dividerColor: Theme.selected
    property int timeFontSize: 96
    property int dateFontSize: 22
    property real dateOpacity: 0.75
    property int spacing: 10
    property int dividerWidth: 36

    // Qt.formatTime/formatDate respect the system locale automatically
    // (same as the bar's own clock), so this matches whatever format
    // the rest of the shell already shows without hardcoding anything
    // locale-specific here.
    readonly property string timeText: Qt.formatTime(TimeService.date, "HH:mm")
    readonly property string dateText: Qt.formatDate(TimeService.date, "dddd, d MMMM")

    implicitWidth: column.implicitWidth
    implicitHeight: column.implicitHeight

    Column {
        id: column
        anchors.centerIn: parent
        spacing: root.spacing

        // Single shadow layer for the whole group — cheaper than
        // shadowing each Text separately, and keeps the two lines
        // reading as one cohesive unit rather than two independently
        // "floating" pieces.
        layer.enabled: true
        layer.effect: DropShadow {
            horizontalOffset: 0
            verticalOffset: root.lightBehind ? 0 : 3
            radius: 18
            samples: 37
            spread: 0.15
            color: root.lightBehind ? Qt.rgba(1, 1, 1, 0.55) : Qt.rgba(0, 0, 0, 0.6)
        }

        Text {
            anchors.horizontalCenter: parent.horizontalCenter
            text: root.timeText
            color: root.timeColor
            font.family: Theme.fontName
            font.pixelSize: root.timeFontSize
            font.bold: true
            font.letterSpacing: 2

            Behavior on color {
                AnimColor {}
            }
        }

        Rectangle {
            anchors.horizontalCenter: parent.horizontalCenter
            width: root.dividerWidth
            height: 3
            radius: 1.5
            color: root.dividerColor
        }

        Text {
            anchors.horizontalCenter: parent.horizontalCenter
            text: root.dateText
            color: root.dateColor
            opacity: root.dateOpacity
            font.family: Theme.fontName
            font.pixelSize: root.dateFontSize

            Behavior on color {
                AnimColor {}
            }
        }
    }

    // ── What is behind the clock ─────────────────────────────────────
    readonly property string _wallpaperUrl: ThemeState.wallpaper ? "file://" + ThemeState.wallpaper : ""
    property string _loadedUrl: ""
    // Drawing shows up in the Canvas a frame later: until then it reads
    // back empty, and that is tried again.
    property int _tries: 0

    on_WallpaperUrlChanged: _load()
    Component.onCompleted: _load()

    function _load() {
        if (_loadedUrl)
            sampler.unloadImage(_loadedUrl);
        _loadedUrl = _wallpaperUrl;
        if (_loadedUrl)
            sampler.loadImage(_loadedUrl);
    }

    // Only for the shape of the image: the Canvas doesn't give its size.
    Image {
        id: shape
        visible: false
        asynchronous: true
        sourceSize.width: 64
        source: root._wallpaperUrl
        onStatusChanged: root._measureLater()
    }

    Canvas {
        id: sampler
        // Painted only for reading back, never seen.
        opacity: 0
        width: 96
        height: 54
        renderTarget: Canvas.Image
        renderStrategy: Canvas.Immediate
        onAvailableChanged: root._measureLater()
        onImageLoaded: root._measureLater()
    }

    Timer {
        id: retry
        interval: 100
        onTriggered: root._measure()
    }

    onXChanged: _measureLater()
    onYChanged: _measureLater()
    onWidthChanged: _measureLater()

    function _measureLater() {
        _tries = 0;
        Qt.callLater(_measure);
    }

    function _luminance(r, g, b) {
        const lin = c => c <= 0.04045 ? c / 12.92 : Math.pow((c + 0.055) / 1.055, 2.4);
        return 0.2126 * lin(r) + 0.7152 * lin(g) + 0.0722 * lin(b);
    }

    function _contrast(a, b) {
        return (Math.max(a, b) + 0.05) / (Math.min(a, b) + 0.05);
    }

    function _measure() {
        const screen = QsWindow.window?.screen;
        if (!_loadedUrl || !sampler.isImageLoaded(_loadedUrl) || !sampler.available || shape.status !== Image.Ready || !screen || width <= 0)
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

        // Where the clock is, in the small copy. Drawing counts in the
        // Canvas' own units, reading back in real pixels: on a scaled
        // screen there are more of them.
        const dpr = QsWindow.window?.devicePixelRatio ?? 1;
        const p = root.mapToItem(null, 0, 0);
        const x = Math.max(0, Math.floor(p.x / sw * cw * dpr));
        const y = Math.max(0, Math.floor(p.y / sh * ch * dpr));
        const w = Math.max(1, Math.min(Math.floor(cw * dpr) - x, Math.ceil(width / sw * cw * dpr)));
        const h = Math.max(1, Math.min(Math.floor(ch * dpr) - y, Math.ceil(height / sh * ch * dpr)));
        const data = ctx.getImageData(x, y, w, h).data;
        if (data[3] === 0) {
            if (++_tries < 10)
                retry.restart();
            return;
        }

        let sum = 0;
        for (let i = 0; i < data.length; i += 4)
            sum += _luminance(data[i] / 255, data[i + 1] / 255, data[i + 2] / 255);
        _behind = sum / (data.length / 4);
    }
}
