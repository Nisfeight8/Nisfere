pragma Singleton
import QtQuick
import Quickshell.Services.Pipewire
import Quickshell

Singleton {
    id: root

    readonly property bool muted: !!sink?.audio?.muted
    readonly property PwNode sink: Pipewire.defaultAudioSink
    readonly property PwNode source: Pipewire.defaultAudioSource
    readonly property bool sourceMuted: !!source?.audio?.muted
    readonly property real sourceVolume: source?.audio?.volume ?? 0.0
    readonly property real volume: sink?.audio?.volume ?? 0.0

    function setSourceVolume(newVolume) {
        if (source && source.audio) {
            source.audio.muted = false;
            source.audio.volume = Math.max(0.0, Math.min(1.0, newVolume));
        }
    }
    function setVolume(newVolume) {
        if (sink && sink.audio) {
            sink.audio.muted = false;
            sink.audio.volume = Math.max(0.0, Math.min(1.0, newVolume));
        }
    }
    function toggleMute() {
        if (sink && sink.audio) {
            sink.audio.muted = !sink.audio.muted;
        }
    }
    function toggleSourceMute() {
        if (source && source.audio) {
            source.audio.muted = !source.audio.muted;
        }
    }

    // ── Devices and apps (the Sound page) ────────────────────────────
    readonly property var _nodes: Pipewire.nodes.values
    readonly property var outputs: _nodes.filter(n => n.type === PwNodeType.AudioSink)
    readonly property var inputs: _nodes.filter(n => n.type === PwNodeType.AudioSource)
    // Apps playing sound, each with its own volume.
    readonly property var streams: _nodes.filter(n => n.type === PwNodeType.AudioOutStream)

    function setOutput(node) {
        Pipewire.preferredDefaultAudioSink = node;
    }
    function setInput(node) {
        Pipewire.preferredDefaultAudioSource = node;
    }
    function deviceName(node) {
        return node?.description || node?.nickname || node?.name || "Unknown";
    }
    function appName(node) {
        const props = node?.properties ?? {};
        return props["application.name"] || node?.description || node?.name || "Unknown";
    }
    // What it plays, when it says: a song, a video's title.
    function appMedia(node) {
        return node?.properties?.["media.name"] ?? "";
    }
    function appIcon(node) {
        const props = node?.properties ?? {};
        const name = props["application.icon-name"] || DesktopEntryService.lookup(props["application.process.binary"] || props["application.name"] || "")?.icon || "";
        return name !== "" ? DesktopEntryService.resolveIconPath(name) : "";
    }
    function setNodeVolume(node, value) {
        if (node?.audio) {
            node.audio.muted = false;
            node.audio.volume = Math.max(0.0, Math.min(1.0, value));
        }
    }
    function toggleNodeMute(node) {
        if (node?.audio)
            node.audio.muted = !node.audio.muted;
    }

    // Volume and mute are only known for the nodes tracked here.
    PwObjectTracker {
        objects: [root.sink, root.source].concat(root.streams)
    }
}
