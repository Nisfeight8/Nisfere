pragma Singleton
import QtQuick
import Quickshell

Singleton {
    id: root

    // ==========================================
    // SIGNALS
    // ==========================================
    signal dataRefreshed
    signal navigateToDetails

    // Fired ONLY from the daemon's explicit "action_result" message —
    // one specific container/image/volume/compose action just settled
    // (succeeded or failed). This is the ONLY reliable way to know a
    // particular action has finished: the daemon also broadcasts plain
    // docker_stats on its own periodic poll cycle (see Dashboard.qml's
    // 3s timer), completely independent of whether some action is still
    // running — so an unrelated docker_stats can arrive WHILE your
    // action is still in flight and would be indistinguishable from a
    // real completion if you tried to infer "done" from it. This signal
    // carries actionType/action/target so listeners can match it to the
    // specific action THEY triggered and ignore everything else.
    //
    // `target` is deliberately `var`, NOT `string`: container/image/
    // volume actions send a plain id string, but compose actions send
    // (and this echoes back) an OBJECT ({working_dir: ...}) — a `string`
    // parameter here would silently coerce that object to something
    // like "[object Object]" when the signal fires, permanently
    // breaking every listener's `target.working_dir` check for compose
    // actions specifically (they'd never match, so their spinners would
    // never clear) while container/image/volume actions kept working
    // fine — exactly the asymmetric bug this caused.
    signal actionResult(string actionType, string action, var target, bool success)

    // Asks DockerManager's dialog to confirm an action that can't be
    // undone, then runs it. Plain data rather than a callback: the rows
    // that ask are rebuilt on every poll and may be gone by the answer.
    signal confirmRequested(string title, string text, string confirmLabel, string actionType, string action, var target)
    function askConfirm(title, text, confirmLabel, actionType, action, target) {
        root.confirmRequested(title, text, confirmLabel, actionType, action, target);
    }

    // An action was just sent; rows light their own button from it.
    signal actionStarted(string actionType, string action, var target)

    // Asks DockerManager to show another tab (the summary's Images and
    // Volumes cards).
    signal tabRequested(int index)

    // Asks DockerManager to open its "⋯" menu at a point of the window.
    // items: [{icon, label, danger, op, arg}], each run by runOp(op, arg),
    // so nothing in the menu leans on the row that opened it.
    // x, y: the bottom right corner of the button that asked, in the
    // window; height: the button's, to open the menu above it if needed.
    signal menuRequested(var items, real x, real y, real height)
    function openMenu(items, anchor) {
        const p = anchor.mapToItem(null, anchor.width, anchor.height);
        root.menuRequested(items, p.x, p.y, anchor.height);
    }
    function runOp(op, arg) {
        switch (op) {
        case "composeLogs":
            return root.followComposeLogs(arg);
        case "openFolder":
            return root.openFolder(arg);
        case "pullUp":
            return root.composeAction("pull_up", arg);
        case "down":
            return root.askConfirm("Tear down " + arg.name + "?", "docker compose down stops and removes the project's containers and networks. Named volumes are kept.", "Tear down", "compose", "down", arg);
        case "shell":
            return root.openShell(arg);
        case "logs":
            return root.followLogs(arg);
        case "copy":
            return root.copyText(arg);
        case "restart":
            return root.containerAction("restart", arg);
        }
    }

    // ==========================================
    // GLOBAL STATE PROPERTIES
    // ==========================================
    property var composeProjects: ({})
    property var standaloneContainers: []
    property int runningContainers: 0
    property int totalContainers: 0

    property var dockerImages: []
    property var dockerVolumes: []

    // Structural/connection-level issue reported ALONGSIDE a
    // docker_stats payload (e.g. "Docker is not installed") — separate
    // from lastActionError below, which is about one specific action
    // failing, not the whole stats fetch.
    property string errorMessage: ""

    // True from requestDockerStats() until the next docker_stats
    // message arrives (or the timeout below gives up waiting). Lets
    // any UI reading this (e.g. the @containers search provider) show
    // a real loading state on first fetch instead of a misleading
    // "nothing found". Deliberately scoped to JUST the stats-fetch
    // lifecycle, not actions — see actionPending below for that.
    property bool loading: false

    // True while ANY container/image/volume/compose action (anything
    // routed through _dockerAction) is in flight, cleared ONLY by the
    // matching actionResult signal above — never by a plain docker_stats
    // or generic error, since either of those can legitimately arrive
    // from an unrelated periodic poll while a real action is still
    // running (see actionResult's comment). If you need to track a
    // SPECIFIC action (e.g. only show a spinner on the row/tab that
    // triggered it), listen to actionResult directly instead of this —
    // this flag just answers "is *something* pending right now".
    property bool actionPending: false

    // The last Docker action that failed, with the daemon's reason, for the
    // error banner. Only Docker's own answers set it (action_result and
    // docker_error); it clears when the next action starts, on dismiss, or
    // after _errorShownMs.
    property string lastActionError: ""
    property string lastActionErrorAction: ""
    readonly property int _errorShownMs: 12000
    property Timer _errorTimer: Timer {
        interval: root._errorShownMs
        onTriggered: root.clearActionError()
    }
    function clearActionError() {
        root._errorTimer.stop();
        root.lastActionError = "";
        root.lastActionErrorAction = "";
    }
    function _showActionError(action, error) {
        root.lastActionErrorAction = action;
        root.lastActionError = error || "failed";
        root._errorTimer.restart();
    }

    // Client-side safety net — mirrors GitService's own timeout. The
    // daemon already always responds to get_stats (even the failure
    // path returns a docker_stats payload with its own error field —
    // see docker_service.py's get_docker_status), so this only
    // matters if the socket itself drops mid-request; without it,
    // `loading` would stay true forever with nothing telling you
    // anything went wrong.
    readonly property int _requestTimeoutMs: 10000
    property Timer _requestTimeoutTimer: Timer {
        interval: root._requestTimeoutMs
        onTriggered: {
            root.loading = false;
            root.errorMessage = "No response from daemon (timed out) — check the daemon is running.";
        }
    }

    // Same safety-net idea, but for actionPending — the daemon always
    // sends an action_result, so this only matters if the socket drops.
    // Generous, because real actions are slow: stopping a container that
    // ignores SIGTERM takes Docker's 10 s grace period, and a compose up
    // may pull or build for minutes.
    readonly property int _actionTimeoutMs: 60000
    readonly property int _composeTimeoutMs: 600000
    property Timer _actionTimeoutTimer: Timer {
        onTriggered: {
            root.actionPending = false;
        }
    }

    // ==========================================
    // CONTAINER DETAILS STATE
    // ==========================================
    property var activeContainerDetails: null
    property bool isViewingDetails: false

    // Which container's details we're actually waiting on right now —
    // guards against a slow/delayed response for a PREVIOUS
    // inspectContainer() call landing after you've already navigated
    // to a different container, which would otherwise silently
    // overwrite activeContainerDetails with stale data for the wrong
    // container.
    property string _expectedDetailsContainerId: ""
    // The status the shown details were fetched with: a refresh brings the
    // last log lines again only when it changed (the live stream carries
    // them otherwise).
    property string _detailsStatus: ""

    // ==========================================
    // LIVE STREAMING STATE
    // ==========================================
    property string streamingContainerId: ""
    property string liveCpu: "0%"
    property string liveRam: "0B"
    property string liveLogs: ""
    // The streamed container's last minute or so, 0–1 per sample, for the
    // details' graphs.
    property var cpuHistory: []
    property var memHistory: []
    readonly property int _historyLength: 40
    function _pushHistory(list, value) {
        const next = list.concat([Math.max(0, Math.min(1, value))]);
        return next.length > _historyLength ? next.slice(next.length - _historyLength) : next;
    }
    // The stream starts by repeating the last lines, so its first message
    // replaces whatever was shown until then.
    property bool _logsStarting: false

    // Keeps only the newest part of a followed log, cut at a line start.
    readonly property int _maxLogChars: 100000
    function _trimLogs(text) {
        if (text.length <= _maxLogChars)
            return text;
        const tail = text.slice(-_maxLogChars);
        return tail.slice(tail.indexOf("\n") + 1);
    }

    // ==========================================
    // SOCKET MESSAGE ROUTER
    // ==========================================
    property Connections _conn: Connections {
        target: SocketService

        function onMessageReceived(type, payload) {
            if (type === "docker_stats") {
                root._requestTimeoutTimer.stop();
                root.loading = false;

                // 1. Update general container data
                root.runningContainers = payload.runningCount ?? 0;
                root.totalContainers = payload.totalCount ?? 0;
                root.composeProjects = payload.composeProjects ?? {};
                root.standaloneContainers = payload.standaloneContainers ?? [];

                // 2. Images and volumes come only when asked for (or after an
                // action); a payload without them keeps the last ones.
                if (payload.images !== undefined)
                    root.dockerImages = payload.images;
                if (payload.volumes !== undefined)
                    root.dockerVolumes = payload.volumes;

                root.errorMessage = payload.error ?? "";

                // 3. Auto-refresh details if the user is actively viewing a container
                if (root.activeContainerDetails && root.isViewingDetails) {
                    const id = root.activeContainerDetails.id;
                    const listed = root._listedStatus(id);
                    root.inspectContainer(id, listed !== root._detailsStatus);
                }

                root.dataRefreshed();
            } else if (type === "action_result") {
                // The one authoritative "this action just finished"
                // signal — see actionResult's own comment above for why
                // this can't be inferred from docker_stats/error alone.
                root._actionTimeoutTimer.stop();
                root.actionPending = false;
                if (!(payload.success ?? false))
                    root._showActionError(payload.action ?? "", payload.error ?? "");
                root.actionResult(payload.action_type ?? "", payload.action ?? "", payload.target ?? "", payload.success ?? false);
            } else if (type === "container_details") {
                if (payload.id !== root._expectedDetailsContainerId)
                    return; // stale — superseded by a newer inspectContainer() call
                // A refresh without logs keeps the ones fetched before.
                if (payload.logs === undefined && root.activeContainerDetails?.id === payload.id)
                    payload.logs = root.activeContainerDetails.logs;
                root._detailsStatus = payload.status;
                root.activeContainerDetails = payload;
                root.dataRefreshed();
            } else if (type === "stream_log") {
                root.liveLogs = root._trimLogs(root._logsStarting ? payload : root.liveLogs + payload);
                root._logsStarting = false;
            } else if (type === "stream_stat") {
                root.liveCpu = payload.CPUPerc;
                root.liveRam = payload.MemUsage;
                // CPU can pass 100% on several cores: the graph tops out there.
                root.cpuHistory = root._pushHistory(root.cpuHistory, parseFloat(payload.CPUPerc) / 100 || 0);
                root.memHistory = root._pushHistory(root.memHistory, parseFloat(payload.MemPerc) / 100 || 0);
            } else if (type === "docker_error") {
                // Docker's own failures outside an action (details of a
                // container that is gone, say). Other modules' "error"
                // messages are not ours and are left alone.
                if (payload.action === "inspect") {
                    if (payload.target !== root._expectedDetailsContainerId)
                        return;
                    root.isViewingDetails = false;
                    root.activeContainerDetails = null;
                }
                root._showActionError(payload.action ?? "", payload.error ?? "");
            }
        }

        // A restarted daemon has no streams, and a reloaded shell may have
        // left one running.
        function onConnected() {
            root._sendStreamCommand();
        }
    }

    // ==========================================
    // DOCKER ACTIONS
    // ==========================================
    // Was 4 near-duplicate functions each hand-building the same
    // {action_type, target} payload shape — consolidated into one
    // private helper, same "_openFlag"-style DRY pattern already used
    // in ShellState for its own near-identical open/close/toggle
    // functions.
    function _dockerAction(actionType, action, target) {
        // The daemon now ALWAYS sends back an action_result for this
        // specific (actionType, action, target) — see docker_manager.py
        // — so it's safe to flip actionPending on here and know it'll
        // be cleared by that exact response (or the timeout, if the
        // socket itself drops), never by an unrelated periodic
        // docker_stats.
        root.actionPending = true;
        root.clearActionError();
        root._actionTimeoutTimer.interval = actionType === "compose" ? root._composeTimeoutMs : root._actionTimeoutMs;
        root._actionTimeoutTimer.restart();
        SocketService.sendCommand("docker", action, {
            "action_type": actionType,
            "target": target
        });
        root.actionStarted(actionType, action, target);
    }

    function runAction(actionType, action, target) {
        if (actionType === "container")
            root.containerAction(action, target);
        else
            root._dockerAction(actionType, action, target);
    }

    function composeAction(action, workingDir) {
        root._dockerAction("compose", action, workingDir);
    }

    function containerAction(action, containerId) {
        // Drop the "streaming shield" visually if we restart or stop
        if (action === "restart" || action === "stop") {
            root.streamingContainerId = "";
            root.liveLogs = "Waiting for container...\n";
            root.liveCpu = "0%";
            root.liveRam = "0B";
        }
        root._dockerAction("container", action, containerId);
    }

    // imageRef is the row's ref: name:tag, or the id of an untagged image.
    function imageAction(action, imageRef) {
        root._dockerAction("image", action, imageRef);
    }

    // Removes dangling (<none>:<none>) images — daemon-side scope
    // matches plain `docker image prune`, not the more aggressive
    // `-a` variant. See docker_service.py's docker_action for the
    // reasoning.
    function pruneImages() {
        root._dockerAction("image", "prune", "");
    }

    function volumeAction(action, volumeName) {
        root._dockerAction("volume", action, volumeName);
    }

    // Same reasoning as pruneImages() — removes unused volumes,
    // matches plain `docker volume prune` scope.
    function pruneVolumes() {
        root._dockerAction("volume", "prune", "");
    }

    // ==========================================
    // NAVIGATION & DETAILS
    // ==========================================

    function inspectContainer(containerId, withLogs) {
        root._expectedDetailsContainerId = containerId;
        SocketService.sendCommand("docker", "inspect_container", {
            "action_type": "container",
            "target": containerId,
            "with_logs": withLogs !== false
        });
    }

    // A container's status in the last list, or "" when it isn't there.
    function _listedStatus(id) {
        for (const name in root.composeProjects)
            for (const c of root.composeProjects[name].containers ?? [])
                if (c.id === id)
                    return c.status;
        for (const c of root.standaloneContainers)
            if (c.id === id)
                return c.status;
        return "";
    }

    // Docker's "Up 2 hours (healthy)" for a container, from the last list.
    function _listedStatusText(id) {
        for (const name in root.composeProjects)
            for (const c of root.composeProjects[name].containers ?? [])
                if (c.id === id)
                    return c.statusText ?? "";
        for (const c of root.standaloneContainers)
            if (c.id === id)
                return c.statusText ?? "";
        return "";
    }

    function requestAndNavigate(containerId) {
        root.isViewingDetails = true;
        root._detailsStatus = "";
        root.inspectContainer(containerId, true);
        root.navigateToDetails();
    }

    // ==========================================
    // STREAM MANAGEMENT
    // ==========================================
    // Deliberately NOT wired into actionPending/either timeout: unlike
    // the request/response actions above, start_stream/stop_stream don't
    // get an action_result reply (the daemon just starts pushing
    // stream_stat/stream_log messages, or silently stops doing so) —
    // there's no single "done" event to clear a pending flag on.

    function startStream(containerId, initialLogs) {
        // Shield: Do nothing if the stream is already running for this ID
        if (root.streamingContainerId === containerId)
            return;

        root.streamingContainerId = containerId;
        root.liveLogs = initialLogs || "";
        root.liveCpu = "0%";
        root.liveRam = "0B";
        root.cpuHistory = [];
        root.memHistory = [];
        root._sendStreamCommand();
    }

    // Tells the daemon to stream what we want now, or to stop.
    function _sendStreamCommand() {
        const id = root.streamingContainerId;
        root._logsStarting = id !== "";
        SocketService.sendCommand("docker", id !== "" ? "start_stream" : "stop_stream", {
            "action_type": "container",
            "target": id
        });
    }

    function stopStream() {
        // Shield: Do nothing if there's no stream running
        if (root.streamingContainerId === "")
            return;

        root.streamingContainerId = "";
        root._sendStreamCommand();
    }

    // Containers always; include names what else to bring ("images",
    // "volumes"), for the tab that shows them.
    // ==========================================
    // DEVELOPER SHORTCUTS
    // ==========================================
    // Commands go to the shell's terminal drawer (SearchProviders'
    // runInTerminal), typed into a fresh tab; the dashboard closes first so
    // the drawer gets the keyboard. Ids are hex and paths are quoted.

    function _inTerminal(cmd) {
        ShellState.closeDashboard();
        SearchProviders.runInTerminal(cmd);
    }

    // bash when the image has it, else sh.
    function openShell(containerId) {
        root._inTerminal("docker exec -it " + containerId + " sh -c 'command -v bash >/dev/null && exec bash || exec sh'");
    }

    function followLogs(containerId) {
        root._inTerminal("docker logs -f --tail 200 " + containerId);
    }

    // By the project's name: every stack of it, whatever its files.
    function followComposeLogs(proj) {
        root._inTerminal("docker compose -p " + SearchProviders._shellQuote(proj.name) + " logs -f --tail 200");
    }

    // One stack of a project (one set of compose files): up or stop on its
    // own. The daemon starts a stack whose files are gone as it is.
    function stackAction(action, proj, stack) {
        root._dockerAction("compose", action, {
            "name": proj.name,
            "working_dir": proj.working_dir,
            "files": stack.files,
            "container_ids": stack.containers
        });
    }

    function openFolder(path) {
        if (path)
            Qt.openUrlExternally("file://" + path);
    }

    // A published port in the browser: on the address it is bound to, or
    // localhost when that is every address.
    function portUrl(port) {
        const ip = port.ip ?? "";
        const host = ip === "" || ip === "0.0.0.0" || ip === "::" ? "localhost" : ip.includes(":") ? "[" + ip + "]" : ip;
        return "http://" + host + ":" + port.public;
    }
    function openPort(port) {
        Qt.openUrlExternally(root.portUrl(port));
    }

    function copyText(text) {
        Quickshell.execDetached(["wl-copy", "--", text]);
    }

    function requestDockerStats(include) {
        root.loading = true;
        root._requestTimeoutTimer.restart();
        SocketService.sendCommand("docker", "get_stats", {
            "include": include ?? []
        });
    }
}
