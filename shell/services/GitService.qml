pragma Singleton
import QtQuick
import Quickshell
import qs.services

// Wraps SocketService's generic module/action/payload protocol for the
// daemon's "git" module. Everything is keyed by repo path: an answer for a
// repo other than the one on screen must never overwrite what is shown.
Singleton {
    id: root

    // repoPath -> status as git_service.py reads it: branch, upstream,
    // unborn, ahead, behind, staged/unstaged/untracked/conflicted, changes,
    // remotes, stashes, fetchedAt.
    property var statusByRepo: ({})
    // repoPath -> {action, message, detail}: message is the short line to
    // show, detail what git said in full.
    property var errorByRepo: ({})
    // repoPath -> {file, staged, text, truncated, binary}
    property var diffByRepo: ({})
    // repoPath -> [{name, upstream, gone, date, current}]
    property var branchesByRepo: ({})
    // repoPath -> [{hash, subject, author, date, unpushed}]
    property var logByRepo: ({})
    // repoPath -> {summary, description}: what was typed and not committed
    // yet, kept while the panel is closed or shows another repo.
    property var draftByRepo: ({})

    // repoPath -> the action that is running for it. Only actions the user
    // started: polls, diffs, branch and history reads don't count.
    property var pendingActionByRepo: ({})
    readonly property bool loading: Object.keys(pendingActionByRepo).length > 0

    function isPending(repo, action) {
        return root.pendingActionByRepo[repo] === action;
    }
    function isRepoBusy(repo) {
        return root.pendingActionByRepo.hasOwnProperty(repo);
    }

    signal statusUpdated(string repo)
    // `action` is the one the daemon answered successfully.
    signal actionSucceeded(string repo, string action)
    signal errorOccurred(string repo, string action, string message)
    signal diffUpdated(string repo)
    signal branchesUpdated(string repo)
    signal logUpdated(string repo)

    function _with(map, key, value) {
        const copy = Object.assign({}, map);
        if (value === undefined)
            delete copy[key];
        else
            copy[key] = value;
        return copy;
    }

    function _setPending(repo, action) {
        root.pendingActionByRepo = root._with(root.pendingActionByRepo, repo, action);
        // Replaced, not mutated in place: the sweep timer below is bound to
        // this property and only sees reassignments.
        root.pendingStartTimeByRepo = root._with(root.pendingStartTimeByRepo, repo, Date.now());
    }
    function _clearPending(repo) {
        if (!root.pendingActionByRepo.hasOwnProperty(repo))
            return;
        root.pendingActionByRepo = root._with(root.pendingActionByRepo, repo, undefined);
        root.pendingStartTimeByRepo = root._with(root.pendingStartTimeByRepo, repo, undefined);
    }

    Connections {
        target: SocketService
        function onMessageReceived(type, payload) {
            const repo = payload.repo;
            if (type === "git_status") {
                // The poll answers every few seconds, mostly with nothing
                // new: keeping the same object keeps the file lists (and
                // the row under the pointer) as they are.
                const before = root.statusByRepo[repo];
                const same = before && JSON.stringify(Object.assign({}, before, {
                    action: ""
                })) === JSON.stringify(Object.assign({}, payload, {
                    action: ""
                }));
                if (!same)
                    root.statusByRepo = root._with(root.statusByRepo, repo, payload);
                // What this status answers. "refresh" comes before the error
                // of a failed action, so it doesn't end anything by itself;
                // a poll ("status") doesn't hide an error either.
                const action = payload.action ?? "";
                const answered = action !== "status" && root.isPending(repo, action);
                if (answered)
                    root._clearPending(repo);
                root.statusUpdated(repo);
                if (answered)
                    root.actionSucceeded(repo, action);
            } else if (type === "git_error") {
                root._fail(repo, payload.action, payload.message, payload.detail ?? "");
            } else if (type === "git_diff") {
                root.diffByRepo = root._with(root.diffByRepo, repo, payload);
                root.diffUpdated(repo);
            } else if (type === "git_branches") {
                root.branchesByRepo = root._with(root.branchesByRepo, repo, payload.branches ?? []);
                root.branchesUpdated(repo);
            } else if (type === "git_log") {
                root.logByRepo = root._with(root.logByRepo, repo, payload.commits ?? []);
                root.logUpdated(repo);
            }
        }
    }

    // Client-side safety net for a request that never gets an answer (the
    // socket dropped, the daemon isn't running). The daemon bounds git
    // itself to 10 s, network commands to 60 s and commit & push to two
    // minutes, so these only fire when nothing is coming.
    property var pendingStartTimeByRepo: ({})
    function _timeoutFor(action) {
        if (action === "commit")
            return 135000;
        if (["push", "pull", "publish", "fetch"].includes(action))
            return 75000;
        return 20000;
    }
    property Timer _timeoutSweepTimer: Timer {
        interval: 1000
        repeat: true
        running: Object.keys(root.pendingStartTimeByRepo).length > 0
        onTriggered: {
            const now = Date.now();
            for (const repo in root.pendingStartTimeByRepo) {
                const action = root.pendingActionByRepo[repo];
                if (now - root.pendingStartTimeByRepo[repo] > root._timeoutFor(action))
                    root._fail(repo, action, "No answer from the daemon: is it running?", "");
            }
        }
    }

    function _fail(repo, action, message, detail) {
        root.errorByRepo = root._with(root.errorByRepo, repo, {
            action: action,
            message: message,
            detail: detail && detail !== message ? detail : ""
        });
        if (root.isPending(repo, action))
            root._clearPending(repo);
        // Commit & push: the commit's status already ended it, but be sure.
        if (action === "push" && root.isPending(repo, "commit"))
            root._clearPending(repo);
        root.errorOccurred(repo, action, message);
    }

    function dismissError(repo) {
        if (root.errorByRepo[repo])
            root.errorByRepo = root._with(root.errorByRepo, repo, undefined);
    }

    // An action the user started: shown as running, and it replaces
    // whatever error was on screen.
    function _run(action, repo, extraPayload) {
        root.dismissError(repo);
        root._setPending(repo, action);
        root._query(action, repo, extraPayload);
    }
    // A read that runs by itself: no pending state, nothing cleared.
    function _query(action, repo, extraPayload) {
        SocketService.sendCommand("git", action, Object.assign({
            repo: repo
        }, extraPayload ?? {}));
    }

    // ── Reads ────────────────────────────────────────────────────────────
    function requestStatus(repo) {
        root._query("status", repo);
    }
    // quiet: fetched on its own (on open, every few minutes); a failure only
    // shows as an older "fetched" time.
    function fetch(repo, quiet) {
        if (quiet)
            root._query("fetch", repo, {
                quiet: true
            });
        else
            root._run("fetch", repo);
    }
    function requestDiff(repo, file, staged, untracked) {
        root._query("diff", repo, {
            file: file,
            staged: !!staged,
            untracked: !!untracked
        });
    }
    function clearDiff(repo) {
        root.diffByRepo = root._with(root.diffByRepo, repo, undefined);
    }
    function requestBranches(repo) {
        root._query("branches", repo);
    }
    function requestLog(repo) {
        root._query("log", repo);
    }

    // ── Actions ──────────────────────────────────────────────────────────
    function stage(repo, files) {
        root._run("stage", repo, {
            files: files ?? []
        });
    }
    function unstage(repo, files) {
        root._run("unstage", repo, {
            files: files ?? []
        });
    }
    // files: tracked paths back to what is staged; untracked: paths deleted.
    function discard(repo, files, untracked) {
        root._run("discard", repo, {
            files: files ?? [],
            untracked: untracked ?? []
        });
    }
    function commit(repo, message, amend, push) {
        root._run("commit", repo, {
            message: message,
            amend: !!amend,
            push: !!push
        });
    }
    function push(repo) {
        root._run("push", repo);
    }
    function pull(repo) {
        root._run("pull", repo);
    }
    // Pushes a branch with no upstream yet and makes the remote its upstream.
    function publish(repo) {
        root._run("publish", repo);
    }
    function switchBranch(repo, branch, create) {
        root._run("switch", repo, {
            branch: branch,
            create: !!create
        });
    }
    function stash(repo) {
        root._run("stash", repo);
    }
    function stashPop(repo) {
        root._run("stash_pop", repo);
    }

    // ── Drafts ───────────────────────────────────────────────────────────
    function draftFor(repo) {
        return root.draftByRepo[repo] ?? {
            summary: "",
            description: ""
        };
    }
    function setDraft(repo, summary, description) {
        const empty = !summary && !description;
        root.draftByRepo = root._with(root.draftByRepo, repo, empty ? undefined : {
            summary: summary,
            description: description
        });
    }

    function statusFor(repo) {
        return root.statusByRepo[repo] ?? null;
    }
    function errorFor(repo) {
        return root.errorByRepo[repo] ?? null;
    }
}
