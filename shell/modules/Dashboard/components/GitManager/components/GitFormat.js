.pragma library

// "3 min ago", "2 h ago", "5 d ago", then the date, from unix seconds.
function ago(seconds) {
    if (!seconds)
        return "";
    const minutes = Math.floor((Date.now() / 1000 - seconds) / 60);
    if (minutes < 1)
        return "just now";
    if (minutes < 60)
        return minutes + " min ago";
    const hours = Math.floor(minutes / 60);
    if (hours < 24)
        return hours + " h ago";
    const days = Math.floor(hours / 24);
    if (days < 30)
        return days + " d ago";
    return new Date(seconds * 1000).toLocaleDateString(Qt.locale(), "d MMM yyyy");
}

function baseName(path) {
    const i = path.lastIndexOf("/");
    return i < 0 ? path : path.slice(i + 1);
}
function dirName(path) {
    const i = path.lastIndexOf("/");
    return i < 0 ? "" : path.slice(0, i);
}

// A diff as lines to draw: {text, kind, old, new}. kind is add, del, hunk,
// ctx or note; old/new are line numbers ("" where there is none). The file
// headers before the first hunk are left out: the pane already names the
// file.
function parseDiff(text) {
    const out = [];
    let oldNo = 0, newNo = 0, inHunk = false;
    for (const line of text.split("\n")) {
        if (line.startsWith("@@")) {
            const m = /^@@ -(\d+)(?:,\d+)? \+(\d+)/.exec(line);
            if (m) {
                oldNo = parseInt(m[1]);
                newNo = parseInt(m[2]);
            }
            inHunk = true;
            out.push({ text: line, kind: "hunk", old: "", new: "" });
        } else if (!inHunk) {
            continue;
        } else if (line.startsWith("diff --git")) {
            inHunk = false;
        } else if (line.startsWith("+")) {
            out.push({ text: line.slice(1), kind: "add", old: "", new: String(newNo++) });
        } else if (line.startsWith("-")) {
            out.push({ text: line.slice(1), kind: "del", old: String(oldNo++), new: "" });
        } else if (line.startsWith("\\")) {
            out.push({ text: line.slice(2), kind: "note", old: "", new: "" });
        } else if (line !== "" || out.length > 0) {
            out.push({ text: line.slice(1), kind: "ctx", old: String(oldNo++), new: String(newNo++) });
        }
    }
    // The text ends with a newline, which isn't a line.
    while (out.length > 0 && out[out.length - 1].kind === "ctx" && out[out.length - 1].text === "")
        out.pop();
    return out;
}
