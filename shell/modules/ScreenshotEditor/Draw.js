.pragma library

// Draws the editor's marks on a Canvas context, in the image's own
// pixels. A mark: { type, color, width, ... }:
//   pen, marker: points [[x, y], ...]
//   arrow:       x1, y1, x2, y2
//   rect, ellipse, blur: x, y, w, h (w and h may be negative while drawn)
//   text:        x, y (top left), text, size, font
//   counter:     x, y (center), n
// Blur isn't drawn here: it's a blurred piece of the image itself (see
// ScreenshotEditor.qml); here it only shows its outline while drawn.

// `current`: the mark being drawn, if any (a blur shows only then, as an
// outline).
function paint(ctx, marks, current) {
    ctx.reset();
    for (const mark of marks)
        draw(ctx, mark, false);
    if (current)
        draw(ctx, current, true);
}

// Canvas takes only a family it knows (else it falls back to 10px): the
// editor passes "sans-serif" for one that isn't really installed.
function _family(font) {
    return font === "sans-serif" ? font : `"${font}"`;
}

function _norm(m) {
    return {
        x: Math.min(m.x, m.x + m.w),
        y: Math.min(m.y, m.y + m.h),
        w: Math.abs(m.w),
        h: Math.abs(m.h)
    };
}

// Black or white, whichever reads on `color`.
function textOn(color) {
    const c = Qt.color(color);
    const luma = 0.2126 * c.r + 0.7152 * c.g + 0.0722 * c.b;
    return luma > 0.6 ? "#000000" : "#ffffff";
}

function counterRadius(width) {
    return Math.max(14, width * 3.2);
}

function draw(ctx, m, drawing) {
    ctx.save();
    ctx.strokeStyle = m.color;
    ctx.fillStyle = m.color;
    ctx.lineWidth = m.width;
    ctx.lineCap = "round";
    ctx.lineJoin = "round";

    switch (m.type) {
    case "marker":
        ctx.globalAlpha = 0.35;
        ctx.lineWidth = m.width * 4;
        ctx.lineCap = "butt";
        // falls through: drawn like the pen
    case "pen":
        if (m.points.length === 1) {
            ctx.beginPath();
            ctx.arc(m.points[0][0], m.points[0][1], ctx.lineWidth / 2, 0, Math.PI * 2);
            ctx.fill();
            break;
        }
        ctx.beginPath();
        ctx.moveTo(m.points[0][0], m.points[0][1]);
        for (let i = 1; i < m.points.length; i++)
            ctx.lineTo(m.points[i][0], m.points[i][1]);
        ctx.stroke();
        break;
    case "arrow": {
        const angle = Math.atan2(m.y2 - m.y1, m.x2 - m.x1);
        const head = Math.max(12, m.width * 4);
        // The line stops where the head starts, so its end doesn't poke
        // through the point.
        const length = Math.hypot(m.x2 - m.x1, m.y2 - m.y1);
        const stop = Math.max(0, length - head * 0.8);
        ctx.beginPath();
        ctx.moveTo(m.x1, m.y1);
        ctx.lineTo(m.x1 + Math.cos(angle) * stop, m.y1 + Math.sin(angle) * stop);
        ctx.stroke();
        ctx.beginPath();
        ctx.moveTo(m.x2, m.y2);
        ctx.lineTo(m.x2 - head * Math.cos(angle - Math.PI / 7), m.y2 - head * Math.sin(angle - Math.PI / 7));
        ctx.lineTo(m.x2 - head * Math.cos(angle + Math.PI / 7), m.y2 - head * Math.sin(angle + Math.PI / 7));
        ctx.closePath();
        ctx.fill();
        break;
    }
    case "rect": {
        const r = _norm(m);
        ctx.strokeRect(r.x, r.y, r.w, r.h);
        break;
    }
    case "ellipse": {
        const r = _norm(m);
        ctx.beginPath();
        ctx.ellipse(r.x, r.y, r.w, r.h);
        ctx.stroke();
        break;
    }
    case "blur": {
        if (!drawing)
            break;
        const r = _norm(m);
        if (ctx.setLineDash)
            ctx.setLineDash([4, 4]);
        ctx.lineWidth = Math.max(1, m.width / 2);
        ctx.strokeStyle = "#ffffff";
        ctx.strokeRect(r.x, r.y, r.w, r.h);
        break;
    }
    case "text": {
        ctx.font = `bold ${Math.round(m.size)}px ${_family(m.font)}`;
        ctx.textBaseline = "top";
        // A soft shadow, so it reads on any background.
        ctx.shadowColor = "rgba(0, 0, 0, 0.35)";
        ctx.shadowBlur = Math.max(1, m.size / 14);
        ctx.shadowOffsetY = Math.max(1, m.size / 24);
        const lines = m.text.split("\n");
        for (let i = 0; i < lines.length; i++)
            ctx.fillText(lines[i], m.x, m.y + i * m.size * 1.25);
        break;
    }
    case "counter": {
        const r = counterRadius(m.width);
        ctx.beginPath();
        ctx.arc(m.x, m.y, r, 0, Math.PI * 2);
        ctx.fill();
        ctx.fillStyle = textOn(m.color);
        ctx.font = `bold ${Math.round(r * 1.1)}px ${_family(m.font)}`;
        ctx.textAlign = "center";
        ctx.textBaseline = "middle";
        ctx.fillText(String(m.n), m.x, m.y + 1);
        break;
    }
    }
    ctx.restore();
}
