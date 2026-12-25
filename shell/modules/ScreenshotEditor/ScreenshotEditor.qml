import QtQuick
import QtQuick.Effects
import Quickshell
import Quickshell.Wayland
import qs.core
import qs.services
import "Draw.js" as Draw

// The screenshot editor, over the whole screen: pick an area of a frozen
// screen (or of a saved image), mark it up, then copy or save it.
//
// The image is shown in its own pixels, scaled to fit (`base`), and every
// mark is kept in those pixels: what comes out has the image's full
// resolution, however small it showed. The pointer's position is mapped
// into them (toImage).
Variants {
    model: Quickshell.screens

    PanelWindow {
        id: win
        required property var modelData
        screen: modelData

        readonly property bool mine: ScreenshotEditorService.active && ScreenshotEditorService.screenName === modelData.name
        // Shown once the image is there, not as an empty layer first.
        visible: mine && (editorLoader.item?.ready ?? false)

        WlrLayershell.layer: WlrLayer.Overlay
        WlrLayershell.namespace: "nisfere-screenshot-editor"
        WlrLayershell.keyboardFocus: visible ? WlrKeyboardFocus.Exclusive : WlrKeyboardFocus.None
        exclusionMode: ExclusionMode.Ignore
        color: "transparent"
        anchors {
            top: true
            bottom: true
            left: true
            right: true
        }

        // A fresh editor each time: nothing carries over.
        Loader {
            id: editorLoader
            anchors.fill: parent
            active: win.mine
            sourceComponent: Editor {}
        }
    }

    component Editor: FocusScope {
        id: ed

        readonly property bool ready: img.status === Image.Ready && img.implicitWidth > 0
        readonly property bool frozen: ScreenshotEditorService.frozen

        // ── Image and where it shows ──────────────────────────────
        readonly property real srcW: img.implicitWidth
        readonly property real srcH: img.implicitHeight
        // Image pixels per screen pixel. A frozen screen fills the screen;
        // a saved image fits in it, never larger than itself.
        readonly property real k: !ready ? 1 : frozen ? srcW / width : Math.max(1, srcW / (width * 0.9), srcH / (height * 0.8))
        readonly property rect view: Qt.rect(frozen ? 0 : (width - srcW / k) / 2, frozen ? 0 : (height - srcH / k) / 2, srcW / k, srcH / k)

        function toImage(px, py) {
            return [(px - view.x) * k, (py - view.y) * k];
        }
        function toScreen(ix, iy) {
            return [view.x + ix / k, view.y + iy / k];
        }

        // ── The area, in image pixels ─────────────────────────────
        property bool hasSel: false
        property rect sel: Qt.rect(0, 0, 0, 0)
        readonly property rect selOnScreen: Qt.rect(view.x + sel.x / k, view.y + sel.y / k, sel.width / k, sel.height / k)

        function _clampSel(r) {
            const x = Math.max(0, Math.min(r.x, srcW - 1));
            const y = Math.max(0, Math.min(r.y, srcH - 1));
            return Qt.rect(Math.round(x), Math.round(y), Math.round(Math.max(1, Math.min(r.width, srcW - x))), Math.round(Math.max(1, Math.min(r.height, srcH - y))));
        }
        function selectAll() {
            sel = Qt.rect(0, 0, srcW, srcH);
            hasSel = true;
        }

        onReadyChanged: {
            if (!ready)
                return;
            // A saved image is already the area.
            if (!frozen)
                selectAll();
            forceActiveFocus();
        }

        // ── Marks ─────────────────────────────────────────────────
        property string tool: "select"
        readonly property var colors: [Theme.color1.toString(), Theme.color3.toString(), Theme.color2.toString(), Theme.color4.toString(), Theme.color5.toString(), "#ffffff", "#000000"] // style-check: ok pen colors to draw with
        property string color: Theme.color1.toString()
        property int sizeIndex: 1
        // Line widths on screen; marks scale them to image pixels.
        readonly property var sizes: [3, 5, 9]
        readonly property real lineWidth: sizes[sizeIndex] * k
        readonly property real textSize: [18, 26, 40][sizeIndex] * k

        // The theme's font, when it's a family of its own (see Draw.js).
        readonly property string inkFont: ThemeActions.hasFont(Theme.fontName) ? Theme.fontName : "sans-serif"

        property var marks: []
        property var undone: []
        // The one being drawn.
        property var current: null
        readonly property int nextCount: marks.filter(m => m.type === "counter").length + 1

        function add(mark) {
            marks = marks.concat([mark]);
            undone = [];
        }
        function undo() {
            if (marks.length === 0)
                return;
            undone = undone.concat([marks[marks.length - 1]]);
            marks = marks.slice(0, -1);
        }
        function redo() {
            if (undone.length === 0)
                return;
            marks = marks.concat([undone[undone.length - 1]]);
            undone = undone.slice(0, -1);
        }

        onMarksChanged: ink.requestPaint()
        onCurrentChanged: ink.requestPaint()

        // ── Text being typed ──────────────────────────────────────
        property bool typing: false
        function startText(ix, iy) {
            commitText();
            typing = true;
            textInput.x = ix;
            textInput.y = iy;
            textInput.text = "";
            textInput.forceActiveFocus();
        }
        function commitText() {
            if (!typing)
                return;
            typing = false;
            if (textInput.text.trim() !== "")
                add({
                    type: "text",
                    color: color,
                    width: lineWidth,
                    x: textInput.x,
                    y: textInput.y,
                    text: textInput.text,
                    size: textInput.font.pixelSize,
                    font: inkFont
                });
            textInput.text = "";
            ed.forceActiveFocus();
        }
        function cancelText() {
            typing = false;
            textInput.text = "";
            ed.forceActiveFocus();
        }

        function pickTool(name) {
            commitText();
            tool = name;
        }

        // ── Out ───────────────────────────────────────────────────
        property bool busy: false
        // keep: save in Screenshots (and copy); otherwise only copy.
        function finish(keep) {
            if (!hasSel || busy)
                return;
            commitText();
            busy = true;
            _keep = keep;
            grabDelay.restart();
        }
        property bool _keep: false
        // A few frames for the last mark to be painted and the area to be
        // rendered at full size (grabber goes live with `busy`).
        Timer {
            id: grabDelay
            interval: 80
            onTriggered: grabber.grabToImage(result => {
                const ok = result.saveToFile(ScreenshotEditorService.exportPath);
                const keep = ed._keep;
                ScreenshotEditorService.close();
                if (ok)
                    ScreenshotEditorService.deliver(keep);
                else
                    ScreenshotService.failed("Couldn't write the edited screenshot");
            }, Qt.size(ed.sel.width, ed.sel.height))
        }
        function cancel() {
            ScreenshotEditorService.close();
        }

        // ── Keys ──────────────────────────────────────────────────
        focus: true
        Keys.onPressed: event => {
            const ctrl = event.modifiers & Qt.ControlModifier;
            const shift = event.modifiers & Qt.ShiftModifier;
            if (event.key === Qt.Key_Escape) {
                if (typing)
                    cancelText();
                else
                    cancel();
            } else if (event.key === Qt.Key_Return || event.key === Qt.Key_Enter) {
                if (!hasSel)
                    selectAll();
                else
                    finish(false);
            } else if (ctrl && event.key === Qt.Key_S) {
                finish(true);
            } else if (ctrl && event.key === Qt.Key_C) {
                finish(false);
            } else if (ctrl && (event.key === Qt.Key_Y || (shift && event.key === Qt.Key_Z))) {
                redo();
            } else if (ctrl && event.key === Qt.Key_Z) {
                undo();
            } else if (ctrl && event.key === Qt.Key_A) {
                selectAll();
            } else if (!ctrl && hasSel) {
                const byKey = {
                    [Qt.Key_V]: "select",
                    [Qt.Key_P]: "pen",
                    [Qt.Key_A]: "arrow",
                    [Qt.Key_R]: "rect",
                    [Qt.Key_E]: "ellipse",
                    [Qt.Key_M]: "marker",
                    [Qt.Key_T]: "text",
                    [Qt.Key_N]: "counter",
                    [Qt.Key_B]: "blur"
                };
                if (byKey[event.key] === undefined)
                    return;
                pickTool(byKey[event.key]);
            } else {
                return;
            }
            event.accepted = true;
        }

        // ── What shows ────────────────────────────────────────────
        // Behind a saved image, which doesn't fill the screen.
        Rectangle {
            anchors.fill: parent
            visible: !ed.frozen
            color: Qt.rgba(0, 0, 0, 0.7) // style-check: ok dark around a picture
        }

        // The image and the marks, in image pixels, scaled to fit.
        Item {
            id: base
            x: ed.view.x
            y: ed.view.y
            width: ed.srcW
            height: ed.srcH
            scale: 1 / ed.k
            transformOrigin: Item.TopLeft

            Image {
                id: img
                source: ScreenshotEditorService.source
                cache: false
                asynchronous: false
                smooth: true
                // A saved image may show smaller than itself. Fixed for the
                // whole edit: changing it reloads the image.
                mipmap: !ScreenshotEditorService.frozen
            }

            // Blurred pieces of the image, under the other marks.
            Repeater {
                model: ed.marks.filter(m => m.type === "blur")

                Item {
                    id: blurPiece
                    required property var modelData
                    x: Math.min(modelData.x, modelData.x + modelData.w)
                    y: Math.min(modelData.y, modelData.y + modelData.h)
                    width: Math.abs(modelData.w)
                    height: Math.abs(modelData.h)
                    clip: true

                    ShaderEffectSource {
                        id: piece
                        anchors.fill: parent
                        sourceItem: img
                        sourceRect: Qt.rect(blurPiece.x, blurPiece.y, blurPiece.width, blurPiece.height)
                        visible: false
                    }
                    MultiEffect {
                        anchors.fill: parent
                        source: piece
                        autoPaddingEnabled: false
                        blurEnabled: true
                        blur: 1
                        blurMax: 64
                        blurMultiplier: 1
                    }
                }
            }

            Canvas {
                id: ink
                anchors.fill: parent
                onPaint: Draw.paint(getContext("2d"), ed.marks, ed.current)
            }

            TextInput {
                id: textInput
                visible: ed.typing
                color: ed.color
                font.family: ed.inkFont
                font.bold: true
                font.pixelSize: ed.textSize
                selectByMouse: true
                cursorVisible: true
                Keys.onPressed: event => {
                    if (event.key === Qt.Key_Escape) {
                        ed.cancelText();
                        event.accepted = true;
                    } else if ((event.key === Qt.Key_Return || event.key === Qt.Key_Enter) && !(event.modifiers & Qt.ShiftModifier)) {
                        ed.commitText();
                        event.accepted = true;
                    } else if (event.key === Qt.Key_Return || event.key === Qt.Key_Enter) {
                        insert(cursorPosition, "\n");
                        event.accepted = true;
                    }
                }
            }
        }

        // The area as it comes out, at the image's own resolution. Inside
        // a zero-size clip: it's only there to be grabbed.
        Item {
            width: 0
            height: 0
            clip: true
            ShaderEffectSource {
                id: grabber
                sourceItem: base
                sourceRect: ed.sel
                width: ed.sel.width
                height: ed.sel.height
                textureSize: Qt.size(ed.sel.width, ed.sel.height)
                live: ed.busy
            }
        }

        // Dim outside the area.
        readonly property color _dim: Qt.rgba(0, 0, 0, 0.45) // style-check: ok dark over the picture
        Rectangle {
            visible: !ed.hasSel
            anchors.fill: parent
            color: Qt.rgba(0, 0, 0, 0.3) // style-check: ok dark over the picture
        }
        Rectangle {
            visible: ed.hasSel
            x: 0
            y: 0
            width: parent.width
            height: ed.selOnScreen.y
            color: ed._dim
        }
        Rectangle {
            visible: ed.hasSel
            x: 0
            y: ed.selOnScreen.y + ed.selOnScreen.height
            width: parent.width
            height: parent.height - y
            color: ed._dim
        }
        Rectangle {
            visible: ed.hasSel
            x: 0
            y: ed.selOnScreen.y
            width: ed.selOnScreen.x
            height: ed.selOnScreen.height
            color: ed._dim
        }
        Rectangle {
            visible: ed.hasSel
            x: ed.selOnScreen.x + ed.selOnScreen.width
            y: ed.selOnScreen.y
            width: parent.width - x
            height: ed.selOnScreen.height
            color: ed._dim
        }

        // The area's outline, and its handles while it can be changed.
        Rectangle {
            visible: ed.hasSel
            x: ed.selOnScreen.x - 1
            y: ed.selOnScreen.y - 1
            width: ed.selOnScreen.width + 2
            height: ed.selOnScreen.height + 2
            color: "transparent"
            border.width: Theme.strongBorderWidth
            border.color: Theme.selected
        }
        Repeater {
            model: ed.hasSel && ed.tool === "select" && !pointer.dragging ? [[0, 0], [0.5, 0], [1, 0], [0, 0.5], [1, 0.5], [0, 1], [0.5, 1], [1, 1]] : []
            Rectangle {
                required property var modelData
                width: 10
                height: 10
                radius: Theme.style.pillButtons ? width / 2 : Theme.radiusSmall / 2
                x: ed.selOnScreen.x + ed.selOnScreen.width * modelData[0] - 5
                y: ed.selOnScreen.y + ed.selOnScreen.height * modelData[1] - 5
                color: Theme.background
                border.width: Theme.strongBorderWidth
                border.color: Theme.selected
            }
        }

        // Its size, in the image's pixels.
        Rectangle {
            visible: ed.hasSel
            x: Math.max(4, ed.selOnScreen.x)
            y: ed.selOnScreen.y > 34 ? ed.selOnScreen.y - 30 : ed.selOnScreen.y + 6
            width: sizeText.implicitWidth + 16
            height: 24
            radius: Theme.style.pillButtons ? 12 : Theme.radiusSmall
            color: Theme.background
            Text {
                id: sizeText
                anchors.centerIn: parent
                text: Math.round(ed.sel.width) + " × " + Math.round(ed.sel.height)
                color: Theme.foreground
                font.family: Theme.fontName
                font.pixelSize: Theme.fontCaption
            }
        }

        // ── Pointer ───────────────────────────────────────────────
        MouseArea {
            id: pointer
            anchors.fill: parent
            hoverEnabled: true
            acceptedButtons: Qt.LeftButton | Qt.RightButton

            // "new" (a new area), "move", "resize", "draw" or "".
            property string action: ""
            readonly property bool dragging: pressed && (action === "new" || action === "move" || action === "resize")
            property var edges: ({})
            property var start: [0, 0]
            property rect startSel

            readonly property real grip: 10

            function edgesAt(x, y) {
                const r = ed.selOnScreen;
                const inY = y > r.y - grip && y < r.y + r.height + grip;
                const inX = x > r.x - grip && x < r.x + r.width + grip;
                return {
                    l: inY && Math.abs(x - r.x) < grip,
                    r: inY && Math.abs(x - r.x - r.width) < grip,
                    t: inX && Math.abs(y - r.y) < grip,
                    b: inX && Math.abs(y - r.y - r.height) < grip
                };
            }
            function insideSel(x, y) {
                const r = ed.selOnScreen;
                return x >= r.x && x <= r.x + r.width && y >= r.y && y <= r.y + r.height;
            }

            cursorShape: {
                if (!ed.hasSel || action === "new")
                    return Qt.CrossCursor;
                if (ed.tool !== "select")
                    return ed.tool === "text" ? Qt.IBeamCursor : Qt.CrossCursor;
                const e = action === "resize" ? edges : edgesAt(mouseX, mouseY);
                if ((e.l && e.t) || (e.r && e.b))
                    return Qt.SizeFDiagCursor;
                if ((e.r && e.t) || (e.l && e.b))
                    return Qt.SizeBDiagCursor;
                if (e.l || e.r)
                    return Qt.SizeHorCursor;
                if (e.t || e.b)
                    return Qt.SizeVerCursor;
                return insideSel(mouseX, mouseY) ? Qt.SizeAllCursor : Qt.CrossCursor;
            }

            onPressed: mouse => {
                // Right click: back to moving the area, or out.
                if (mouse.button === Qt.RightButton) {
                    if (ed.typing)
                        ed.commitText();
                    else if (ed.tool !== "select")
                        ed.pickTool("select");
                    else
                        ed.cancel();
                    action = "";
                    return;
                }
                const p = ed.toImage(mouse.x, mouse.y);
                start = p;
                startSel = ed.sel;
                if (!ed.hasSel) {
                    action = "new";
                    return;
                }
                if (ed.tool === "select") {
                    const e = edgesAt(mouse.x, mouse.y);
                    if (e.l || e.r || e.t || e.b) {
                        edges = e;
                        action = "resize";
                    } else if (insideSel(mouse.x, mouse.y)) {
                        action = "move";
                    } else if (ed.frozen) {
                        // A new area, from here.
                        action = "new";
                    } else {
                        action = "";
                    }
                    return;
                }
                if (!insideSel(mouse.x, mouse.y)) {
                    action = "";
                    ed.commitText();
                    return;
                }
                action = "draw";
                const base = {
                    color: ed.color,
                    width: ed.lineWidth
                };
                switch (ed.tool) {
                case "pen":
                case "marker":
                    ed.current = Object.assign(base, {
                        type: ed.tool,
                        points: [p]
                    });
                    break;
                case "arrow":
                    ed.current = Object.assign(base, {
                        type: "arrow",
                        x1: p[0],
                        y1: p[1],
                        x2: p[0],
                        y2: p[1]
                    });
                    break;
                case "rect":
                case "ellipse":
                case "blur":
                    ed.current = Object.assign(base, {
                        type: ed.tool,
                        x: p[0],
                        y: p[1],
                        w: 0,
                        h: 0
                    });
                    break;
                case "text":
                    action = "";
                    ed.startText(p[0], p[1] - ed.textSize / 2);
                    break;
                case "counter":
                    action = "";
                    ed.add(Object.assign(base, {
                        type: "counter",
                        x: p[0],
                        y: p[1],
                        n: ed.nextCount,
                        font: ed.inkFont
                    }));
                    break;
                }
            }

            onPositionChanged: mouse => {
                if (!pressed || action === "")
                    return;
                const p = ed.toImage(mouse.x, mouse.y);
                const dx = p[0] - start[0];
                const dy = p[1] - start[1];
                switch (action) {
                case "new":
                    {
                        const x = Math.max(0, Math.min(start[0], p[0]));
                        const y = Math.max(0, Math.min(start[1], p[1]));
                        const x2 = Math.min(ed.srcW, Math.max(start[0], p[0]));
                        const y2 = Math.min(ed.srcH, Math.max(start[1], p[1]));
                        ed.sel = Qt.rect(Math.round(x), Math.round(y), Math.round(x2 - x), Math.round(y2 - y));
                        ed.hasSel = ed.sel.width >= 2 && ed.sel.height >= 2;
                        break;
                    }
                case "move":
                    {
                        const x = Math.max(0, Math.min(startSel.x + dx, ed.srcW - startSel.width));
                        const y = Math.max(0, Math.min(startSel.y + dy, ed.srcH - startSel.height));
                        ed.sel = Qt.rect(Math.round(x), Math.round(y), startSel.width, startSel.height);
                        break;
                    }
                case "resize":
                    {
                        let l = startSel.x, t = startSel.y;
                        let r = startSel.x + startSel.width, b = startSel.y + startSel.height;
                        if (edges.l)
                            l = Math.max(0, Math.min(l + dx, ed.srcW));
                        if (edges.r)
                            r = Math.max(0, Math.min(r + dx, ed.srcW));
                        if (edges.t)
                            t = Math.max(0, Math.min(t + dy, ed.srcH));
                        if (edges.b)
                            b = Math.max(0, Math.min(b + dy, ed.srcH));
                        ed.sel = Qt.rect(Math.round(Math.min(l, r)), Math.round(Math.min(t, b)), Math.max(2, Math.round(Math.abs(r - l))), Math.max(2, Math.round(Math.abs(b - t))));
                        break;
                    }
                case "draw":
                    {
                        const m = ed.current;
                        if (!m)
                            break;
                        if (m.type === "pen" || m.type === "marker")
                            ed.current = Object.assign({}, m, {
                                points: m.points.concat([p])
                            });
                        else if (m.type === "arrow")
                            ed.current = Object.assign({}, m, {
                                x2: p[0],
                                y2: p[1]
                            });
                        else
                            ed.current = Object.assign({}, m, {
                                w: dx,
                                h: dy
                            });
                        break;
                    }
                }
            }

            onReleased: mouse => {
                if (action === "new" && !ed.hasSel)
                    ed.sel = Qt.rect(0, 0, 0, 0);
                if (action === "new" || action === "move" || action === "resize")
                    ed.sel = ed.hasSel ? ed._clampSel(ed.sel) : ed.sel;
                if (action === "draw" && ed.current) {
                    const m = ed.current;
                    ed.current = null;
                    // A click with nothing drawn adds nothing (but a dot).
                    const empty = (m.type === "arrow" && Math.hypot(m.x2 - m.x1, m.y2 - m.y1) < 3) || ((m.type === "rect" || m.type === "ellipse" || m.type === "blur") && (Math.abs(m.w) < 3 || Math.abs(m.h) < 3));
                    if (!empty)
                        ed.add(m);
                }
                action = "";
            }

            onDoubleClicked: mouse => {
                // Copy, as Enter does.
                if (ed.hasSel && ed.tool === "select" && insideSel(mouse.x, mouse.y))
                    ed.finish(false);
            }
        }

        // ── Hint, before there's an area ──────────────────────────
        Rectangle {
            visible: !ed.hasSel
            anchors.centerIn: parent
            width: hint.implicitWidth + 36
            height: hint.implicitHeight + 22
            radius: Theme.style.pillButtons ? height / 2 : Theme.radius
            color: Theme.background
            border.width: Theme.widgetBorderWidth
            border.color: Theme.borderColor
            Text {
                id: hint
                anchors.centerIn: parent
                text: "Drag to pick an area  ·  Enter for the whole screen  ·  Esc to cancel"
                color: Theme.foreground
                font.family: Theme.fontName
                font.pixelSize: Theme.fontBody
            }
        }

        // ── Toolbar ───────────────────────────────────────────────
        Rectangle {
            id: toolbar
            visible: ed.hasSel && !pointer.dragging
            readonly property real gap: 10
            readonly property bool fitsBelow: ed.selOnScreen.y + ed.selOnScreen.height + gap + height < ed.height - 8
            readonly property bool fitsAbove: ed.selOnScreen.y - gap - height > 8
            x: Math.max(8, Math.min(ed.width - width - 8, ed.selOnScreen.x + (ed.selOnScreen.width - width) / 2))
            y: fitsBelow ? ed.selOnScreen.y + ed.selOnScreen.height + gap : fitsAbove ? ed.selOnScreen.y - gap - height : ed.selOnScreen.y + ed.selOnScreen.height - height - gap
            width: bar.implicitWidth + 16
            height: bar.implicitHeight + 12
            radius: Theme.style.pillButtons ? height / 2 : Theme.radius
            color: Theme.background
            border.width: Theme.widgetBorderWidth
            border.color: Theme.borderColor

            // Its own clicks, not the area's.
            MouseArea {
                anchors.fill: parent
                acceptedButtons: Qt.AllButtons
            }

            Row {
                id: bar
                anchors.centerIn: parent
                spacing: 2

                Repeater {
                    model: [
                        {
                            tool: "select",
                            icon: "move",
                            tip: "Move or resize the area (V)"
                        },
                        {
                            tool: "pen",
                            icon: "pencil",
                            tip: "Pen (P)"
                        },
                        {
                            tool: "arrow",
                            icon: "arrow-up-right",
                            tip: "Arrow (A)"
                        },
                        {
                            tool: "rect",
                            icon: "square",
                            tip: "Rectangle (R)"
                        },
                        {
                            tool: "ellipse",
                            icon: "circle",
                            tip: "Ellipse (E)"
                        },
                        {
                            tool: "marker",
                            icon: "highlighter",
                            tip: "Highlighter (M)"
                        },
                        {
                            tool: "text",
                            icon: "type",
                            tip: "Text (T)"
                        },
                        {
                            tool: "counter",
                            icon: "hash",
                            tip: "Numbers (N)"
                        },
                        {
                            tool: "blur",
                            icon: "droplets",
                            tip: "Blur (B)"
                        }
                    ]
                    IconButton {
                        required property var modelData
                        anchors.verticalCenter: parent.verticalCenter
                        icon: modelData.icon
                        tooltipText: modelData.tip
                        size: 34
                        isActive: ed.tool === modelData.tool
                        onTapped: ed.pickTool(modelData.tool)
                    }
                }

                Separator {}

                // Colors.
                Repeater {
                    model: ed.colors
                    Item {
                        required property var modelData
                        anchors.verticalCenter: parent.verticalCenter
                        width: 26
                        height: 34
                        Rectangle {
                            anchors.centerIn: parent
                            readonly property bool on: ed.color === parent.modelData
                            width: on ? 22 : 18
                            height: width
                            radius: width / 2
                            color: parent.modelData
                            border.width: on ? Theme.strongBorderWidth : Theme.widgetBorderWidth
                            border.color: on ? Theme.foreground : Theme.borderColor
                            Behavior on width {
                                NumberAnimation {
                                    duration: 120
                                }
                            }
                        }
                        MouseArea {
                            anchors.fill: parent
                            cursorShape: Qt.PointingHandCursor
                            onClicked: {
                                ed.color = parent.modelData;
                                if (ed.typing)
                                    textInput.forceActiveFocus();
                            }
                        }
                    }
                }

                // Thickness: a dot as thick as the line.
                Item {
                    anchors.verticalCenter: parent.verticalCenter
                    width: 34
                    height: 34
                    Rectangle {
                        anchors.fill: parent
                        radius: Theme.style.pillButtons ? width / 2 : Theme.radiusSmall
                        color: sizeArea.containsMouse ? Qt.alpha(Theme.selected, 0.15) : "transparent"
                    }
                    Rectangle {
                        anchors.centerIn: parent
                        width: ed.sizes[ed.sizeIndex] + 3
                        height: width
                        radius: width / 2
                        color: Theme.foreground
                    }
                    MouseArea {
                        id: sizeArea
                        anchors.fill: parent
                        hoverEnabled: true
                        cursorShape: Qt.PointingHandCursor
                        onClicked: ed.sizeIndex = (ed.sizeIndex + 1) % ed.sizes.length
                    }
                }

                Separator {}

                IconButton {
                    anchors.verticalCenter: parent.verticalCenter
                    icon: "undo-2"
                    tooltipText: "Undo (Ctrl+Z)"
                    size: 34
                    enabled: ed.marks.length > 0
                    onTapped: ed.undo()
                }
                IconButton {
                    anchors.verticalCenter: parent.verticalCenter
                    icon: "redo-2"
                    tooltipText: "Redo (Ctrl+Shift+Z)"
                    size: 34
                    enabled: ed.undone.length > 0
                    onTapped: ed.redo()
                }

                Separator {}

                IconButton {
                    anchors.verticalCenter: parent.verticalCenter
                    icon: "x"
                    tooltipText: "Cancel (Esc)"
                    size: 34
                    onTapped: ed.cancel()
                }
                IconButton {
                    anchors.verticalCenter: parent.verticalCenter
                    icon: "save"
                    tooltipText: "Save and copy (Ctrl+S)"
                    size: 34
                    onTapped: ed.finish(true)
                }
                IconButton {
                    anchors.verticalCenter: parent.verticalCenter
                    icon: "copy"
                    tooltipText: "Copy (Enter)"
                    variant: IconButton.Filled
                    size: 34
                    onTapped: ed.finish(false)
                }
            }
        }
    }

    // A thin line between groups, with room on each side.
    component Separator: Item {
        anchors.verticalCenter: parent.verticalCenter
        width: 11
        height: 22
        Rectangle {
            anchors.centerIn: parent
            width: Math.max(1, Theme.style.lineWidth)
            height: parent.height
            color: Theme.borderColor
        }
    }
}
