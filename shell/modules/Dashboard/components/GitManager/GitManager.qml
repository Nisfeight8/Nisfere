import QtQuick
import QtQuick.Controls
import QtQuick.Layouts
import Quickshell
import qs.core
import qs.services
import "components"
import "../DockerManager/components"
import "components/GitFormat.js" as Fmt

// A repo at a glance and at work: its branch and how it stands with the
// remote on top; Changes (the files, the selected one's diff, the commit)
// and History as tabs. It follows the repo by itself: the status every
// 3 seconds, a quiet fetch on opening and every 5 minutes.
Rectangle {
    id: root

    property real uiScale: 1.0
    required property string repoPath

    anchors.fill: parent
    implicitWidth: 920 * uiScale
    implicitHeight: 680 * uiScale
    color: "transparent"
    focus: true

    readonly property string repoName: {
        const parts = repoPath.split("/").filter(p => p !== "");
        return parts.length > 0 ? parts[parts.length - 1] : repoPath;
    }
    readonly property var status: GitService.statusFor(repoPath)
    readonly property bool _busy: GitService.isRepoBusy(repoPath)
    readonly property bool _noRemote: !!status && (status.remotes ?? []).length === 0
    // No upstream yet: Push becomes Publish, which sets one.
    readonly property bool _unpublished: !!status && !status.upstream && !status.unborn && !_noRemote
    readonly property bool _anyOpen: dialog.isOpen || menu.isOpen || branchPopup.isOpen || repoPopup.isOpen

    property int currentTab: 0
    // A summary card's filter: "", conflict, staged, changes or untracked.
    property string sectionFilter: ""

    // ── The files, in sections ──────────────────────────────────────────
    // Every change as {key, section, path, orig, letter}. A file with part
    // of it staged is in Staged and in Changes, each with its own letter.
    readonly property var _sections: {
        const out = {
            conflict: [],
            staged: [],
            changes: [],
            untracked: []
        };
        for (const c of status?.changes ?? []) {
            const add = (section, letter, orig) => out[section].push({
                    key: section + ":" + c.path,
                    section: section,
                    path: c.path,
                    orig: orig,
                    letter: letter
                });
            if (c.index === "?")
                add("untracked", "?", "");
            else if (c.index === "U")
                add("conflict", "U", "");
            else {
                if (c.index !== ".")
                    add("staged", c.index, c.orig);
                if (c.worktree !== ".")
                    add("changes", c.worktree, "");
            }
        }
        return out;
    }
    readonly property var _sectionInfo: [
        {
            id: "conflict",
            title: "Conflicts",
            icon: "git-merge-conflict",
            tone: Theme.color1
        },
        {
            id: "staged",
            title: "Staged",
            icon: "check",
            tone: Theme.color10
        },
        {
            id: "changes",
            title: "Changes",
            icon: "file-pen",
            tone: Theme.color3
        },
        {
            id: "untracked",
            title: "Untracked",
            icon: "file-plus",
            tone: Theme.color6
        }
    ]
    readonly property int _changeCount: (status?.changes ?? []).length - _sections.untracked.length + (status?.untrackedTotal ?? _sections.untracked.length)
    // What the list draws: a header per section that has files, then its
    // files. Only the filtered section while a card filters.
    readonly property var _rows: {
        const rows = [];
        for (const info of _sectionInfo) {
            const files = _sections[info.id];
            if (files.length === 0 || (sectionFilter !== "" && sectionFilter !== info.id))
                continue;
            rows.push({
                header: true,
                key: "header:" + info.id,
                section: info.id,
                title: info.title,
                count: files.length
            });
            for (const f of files)
                rows.push(f);
        }
        return rows;
    }
    readonly property var _files: _rows.filter(r => !r.header)

    // ── Selection: the file whose diff shows ────────────────────────────
    property string selectedKey: ""
    property int _selectedIndex: -1
    readonly property var selectedEntry: _files.find(f => f.key === selectedKey) ?? null

    function _select(index) {
        if (_files.length === 0) {
            selectedKey = "";
            _selectedIndex = -1;
            return;
        }
        _selectedIndex = Math.max(0, Math.min(_files.length - 1, index));
        selectedKey = _files[_selectedIndex].key;
        const row = _rows.findIndex(r => r.key === selectedKey);
        if (row >= 0)
            fileList.positionViewAtIndex(row, ListView.Contain);
    }
    // When the selected file moves (staged, discarded), the one now in its
    // place is selected, ready for the next key.
    on_FilesChanged: {
        const at = _files.findIndex(f => f.key === selectedKey);
        if (at >= 0)
            _selectedIndex = at;
        else
            _select(_selectedIndex < 0 ? 0 : _selectedIndex);
    }
    function _requestDiff() {
        // Found from the key, not read from selectedEntry: in this handler
        // that binding may not have caught up yet and still names the file
        // selected before, so the diff asked for was always one behind.
        const e = _files.find(f => f.key === selectedKey);
        if (!e)
            return;
        GitService.requestDiff(repoPath, e.path, e.section === "staged", e.section === "untracked");
    }
    onSelectedKeyChanged: _requestDiff()
    // A new status (only sent when something changed) may change the diff.
    onStatusChanged: {
        _requestDiff();
        if (currentTab === 1)
            GitService.requestLog(repoPath);
    }
    onCurrentTabChanged: {
        if (currentTab === 1)
            GitService.requestLog(repoPath);
    }

    // ── Opening, polling ────────────────────────────────────────────────
    function _open() {
        selectedKey = "";
        _selectedIndex = -1;
        sectionFilter = "";
        GitService.requestStatus(repoPath);
        // Behind counts are only as fresh as the last fetch.
        GitService.fetch(repoPath, true);
        const draft = GitService.draftFor(repoPath);
        commitBox.summary = draft.summary;
        commitBox.description = draft.description;
        commitBox.amend = false;
        if (currentTab === 1)
            GitService.requestLog(repoPath);
    }
    Component.onCompleted: _open()
    onRepoPathChanged: _open()

    // Files change outside the panel (the editor, a terminal).
    Timer {
        interval: 3000
        running: true
        repeat: true
        onTriggered: {
            if (!root._busy)
                GitService.requestStatus(root.repoPath);
        }
    }
    Timer {
        interval: 5 * 60 * 1000
        running: true
        repeat: true
        onTriggered: GitService.fetch(root.repoPath, true)
    }
    // "fetched 3 min ago" moves on by itself.
    property real _now: Date.now()
    Timer {
        interval: 30000
        running: true
        repeat: true
        onTriggered: root._now = Date.now()
    }

    Connections {
        target: GitService
        function onActionSucceeded(repo, action) {
            if (repo !== root.repoPath)
                return;
            if (action === "commit") {
                commitBox.summary = "";
                commitBox.description = "";
                commitBox.amend = false;
                GitService.setDraft(repo, "", "");
            }
            if (action === "switch")
                GitService.requestBranches(repo);
        }
    }

    // ── What the rows, cards and menus ask for ─────────────────────────
    // Plain data in, never a row's function: rows are rebuilt by the poll.
    function runOp(op, arg) {
        const repo = root.repoPath;
        switch (op) {
        case "stage":
        case "resolve":
            GitService.stage(repo, [arg.path]);
            break;
        case "unstage":
            GitService.unstage(repo, [arg.path]);
            break;
        case "discard":
            if (arg.section === "untracked")
                dialog.ask("Delete " + Fmt.baseName(arg.path) + "?", arg.path + " isn't in git: deleting it can't be undone.", "Delete", "discardNow", arg);
            else
                dialog.ask("Discard the changes?", "The changes to " + arg.path + " that aren't staged will be lost.", "Discard", "discardNow", arg);
            break;
        case "discardNow":
            if (arg.section === "untracked")
                GitService.discard(repo, [], [arg.path]);
            else
                GitService.discard(repo, [arg.path], []);
            break;
        case "open":
            Quickshell.execDetached(["xdg-open", repo + "/" + arg.path]);
            break;
        case "sectionAll":
            if (arg === "staged")
                GitService.unstage(repo, []);
            else
                GitService.stage(repo, root._sections[arg].map(f => f.path));
            break;
        case "fetch":
            GitService.fetch(repo, false);
            break;
        case "pull":
            GitService.pull(repo);
            break;
        case "push":
            if (root._unpublished)
                GitService.publish(repo);
            else
                GitService.push(repo);
            break;
        case "stash":
            GitService.stash(repo);
            break;
        case "stashPop":
            GitService.stashPop(repo);
            break;
        case "terminal":
            SearchProviders.runInTerminal("cd " + SearchProviders._shellQuote(repo));
            break;
        case "folder":
            Quickshell.execDetached(["xdg-open", repo]);
            break;
        case "copyPath":
            Quickshell.execDetached(["wl-copy", "--", repo]);
            break;
        case "copy":
            Quickshell.execDetached(["wl-copy", "--", arg]);
            break;
        case "switch":
            GitService.switchBranch(repo, arg, false);
            break;
        case "createBranch":
            GitService.switchBranch(repo, arg, true);
            break;
        case "repo":
            GitUsageService.recordOpen(arg);
            ShellState.gitManagerRepoPath = arg;
            break;
        }
    }
    function _commit(push) {
        const summary = commitBox.summary.trim();
        const description = commitBox.description.trim();
        const message = description !== "" ? summary + "\n\n" + description : summary;
        GitService.commit(repoPath, message, commitBox.amend, push);
    }

    // ── Keys ────────────────────────────────────────────────────────────
    // Up/Down/Home/End move over the files (or the history), Space or
    // Enter stages or unstages, Delete discards, Ctrl+Enter commits,
    // Ctrl+Shift+Enter commits and pushes, C writes the message,
    // Tab/Ctrl+Left/Right switch tabs, Esc steps back.
    Keys.onPressed: event => _handleKey(event)
    function _handleKey(event) {
        const ctrl = event.modifiers & Qt.ControlModifier;
        const enter = event.key === Qt.Key_Return || event.key === Qt.Key_Enter;
        if (dialog.isOpen) {
            if (enter)
                dialog.confirm();
            else if (event.key === Qt.Key_Escape)
                dialog.cancel();
            event.accepted = true;
            return;
        }
        if (root._anyOpen) {
            if (event.key === Qt.Key_Escape) {
                menu.close();
                branchPopup.close();
                repoPopup.close();
            }
            event.accepted = true;
            return;
        }
        if (enter && ctrl) {
            if (commitBox.canCommit)
                root._commit(!!(event.modifiers & Qt.ShiftModifier));
        } else if (event.key === Qt.Key_Escape) {
            if (root.sectionFilter !== "")
                root.sectionFilter = "";
            else
                ShellState.closeDashboard();
        } else if (event.key === Qt.Key_Tab || (ctrl && event.key === Qt.Key_Right) || event.key === Qt.Key_Backtab || (ctrl && event.key === Qt.Key_Left)) {
            root.currentTab = 1 - root.currentTab;
        } else if (root.currentTab === 1) {
            if (event.key === Qt.Key_Up)
                history.move(-1);
            else if (event.key === Qt.Key_Down)
                history.move(1);
            else if (event.key === Qt.Key_Home)
                history.move(-100000);
            else if (event.key === Qt.Key_End)
                history.move(100000);
            else
                return;
        } else if (event.key === Qt.Key_Up) {
            root._select(root._selectedIndex - 1);
        } else if (event.key === Qt.Key_Down) {
            root._select(root._selectedIndex + 1);
        } else if (event.key === Qt.Key_Home) {
            root._select(0);
        } else if (event.key === Qt.Key_End) {
            root._select(root._files.length - 1);
        } else if ((enter || event.key === Qt.Key_Space) && root.selectedEntry && !root._busy) {
            const e = root.selectedEntry;
            root.runOp(e.section === "staged" ? "unstage" : "stage", e);
        } else if (event.key === Qt.Key_Delete && root.selectedEntry && !root._busy) {
            const e = root.selectedEntry;
            if (e.section === "changes" || e.section === "untracked")
                root.runOp("discard", e);
        } else if (event.key === Qt.Key_C && !ctrl) {
            commitBox.focusSummary();
        } else
            return;
        event.accepted = true;
    }

    ColumnLayout {
        id: mainColumn
        anchors.fill: parent
        // Off while a dialog or menu is open: a TapHandler under it would
        // otherwise take the same click.
        enabled: !root._anyOpen
        spacing: 10 * root.uiScale

        // ── Tabs and close ──────────────────────────────────────────────
        RowLayout {
            Layout.fillWidth: true
            spacing: 8 * root.uiScale

            Rectangle {
                id: tabsCard
                readonly property real pad: 5 * root.uiScale
                Layout.fillWidth: true
                Layout.preferredHeight: gitTabs.implicitHeight + pad * 2
                border.color: Theme.borderColor
                border.width: Theme.widgetBorderWidth
                radius: Theme.radius
                color: Theme.cardColor

                NavTabs {
                    id: gitTabs
                    anchors.fill: parent
                    anchors.margins: tabsCard.pad
                    spacing: 6 * root.uiScale
                    uiScale: root.uiScale
                    currentIndex: root.currentTab
                    onTabClicked: tabIndex => root.currentTab = tabIndex
                    tabModel: [
                        {
                            title: root._changeCount > 0 ? "Changes · " + root._changeCount : "Changes",
                            icon: "file-diff"
                        },
                        {
                            title: "History",
                            icon: "history"
                        }
                    ]
                }
            }
            IconButton {
                icon: "x"
                size: tabsCard.height
                variant: IconButton.Filled
                accent: Theme.color1
                tooltipText: "Close"
                onTapped: ShellState.closeResumableComponent()
            }
        }

        // ── Repo, branch, remote ────────────────────────────────────────
        Rectangle {
            Layout.fillWidth: true
            Layout.preferredHeight: 48 * root.uiScale
            radius: Theme.radius
            color: Theme.cardColor
            border.width: Theme.widgetBorderWidth
            border.color: Theme.borderColor

            RowLayout {
                anchors.fill: parent
                anchors.leftMargin: 8 * root.uiScale
                anchors.rightMargin: 8 * root.uiScale
                spacing: 6 * root.uiScale

                // The repo; a click lists the others.
                TextButton {
                    id: repoButton
                    uiScale: root.uiScale
                    icon: "folder-git-2"
                    label: root.repoName + "  ▾"
                    tooltipText: root.repoPath
                    onTapped: {
                        if (GitReposService.repos.length === 0)
                            GitReposService.refresh();
                        repoFilter.text = "";
                        repoPopup.open(repoButton);
                        repoFilter.forceActiveFocus();
                    }
                }
                // The branch; a click lists the others and makes new ones.
                TextButton {
                    id: branchButton
                    uiScale: root.uiScale
                    icon: "git-branch"
                    label: (root.status ? (root.status.branch || "detached") : "…") + "  ▾"
                    loading: GitService.isPending(root.repoPath, "switch")
                    enabled: !root._busy
                    tooltipText: root.status?.upstream ? "Follows " + root.status.upstream : "Switch or create a branch"
                    onTapped: {
                        GitService.requestBranches(root.repoPath);
                        branchInput.text = "";
                        branchPopup.open(branchButton);
                    }
                }

                // How it stands with the remote.
                TagPill {
                    uiScale: root.uiScale
                    visible: !!root.status
                    implicitHeight: 20 * root.uiScale
                    tint: {
                        if (root._noRemote)
                            return Theme.foregroundAlt;
                        if (root._unpublished)
                            return Theme.color3;
                        if ((root.status?.behind ?? 0) > 0)
                            return Theme.color4;
                        if ((root.status?.ahead ?? 0) > 0)
                            return Theme.color3;
                        return Theme.color10;
                    }
                    text: {
                        if (root._noRemote)
                            return "no remote";
                        if (root.status?.unborn)
                            return "no commits yet";
                        if (root._unpublished)
                            return "not published";
                        const parts = [];
                        if (!root.status)
                            return "";
                        if (root.status.ahead > 0)
                            parts.push("↑ " + root.status.ahead);
                        if (root.status.behind > 0)
                            parts.push("↓ " + root.status.behind);
                        return parts.length > 0 ? parts.join("  ") : "up to date";
                    }
                }
                TagPill {
                    uiScale: root.uiScale
                    visible: (root.status?.stashes ?? 0) > 0
                    implicitHeight: 20 * root.uiScale
                    tint: Theme.color11
                    text: root.status ? root.status.stashes + (root.status.stashes === 1 ? " stash" : " stashes") : ""
                }
                Text {
                    Layout.fillWidth: true
                    Layout.leftMargin: 4 * root.uiScale
                    color: Theme.foregroundAlt
                    elide: Text.ElideRight
                    font.family: Theme.fontName
                    font.pixelSize: Theme.fontCaption * 0.9 * root.uiScale
                    visible: !root._noRemote
                    text: {
                        root._now;
                        const at = root.status?.fetchedAt ?? 0;
                        return at ? "fetched " + Fmt.ago(at) : "never fetched";
                    }
                }
                Item {
                    Layout.fillWidth: true
                    visible: root._noRemote
                }

                RowAction {
                    uiScale: root.uiScale
                    size: 30 * root.uiScale
                    icon: "refresh-cw"
                    accent: Theme.color4
                    enabled: !root._busy && !root._noRemote
                    spinning: GitService.isPending(root.repoPath, "fetch")
                    tooltipText: "Fetch from the remote"
                    onTapped: root.runOp("fetch")
                }
                TextButton {
                    uiScale: root.uiScale
                    icon: "arrow-down-to-line"
                    label: (root.status?.behind ?? 0) > 0 ? "Pull " + root.status.behind : "Pull"
                    tone: Theme.color4
                    primary: (root.status?.behind ?? 0) > 0
                    enabled: !root._busy && !!root.status?.upstream
                    loading: GitService.isPending(root.repoPath, "pull")
                    tooltipText: root.status?.upstream ? "Pull from " + root.status.upstream : "Nothing to pull from yet"
                    onTapped: root.runOp("pull")
                }
                TextButton {
                    uiScale: root.uiScale
                    icon: root._unpublished ? "cloud-upload" : "arrow-up-from-line"
                    label: root._unpublished ? "Publish" : (root.status?.ahead ?? 0) > 0 ? "Push " + root.status.ahead : "Push"
                    tone: Theme.color3
                    primary: root._unpublished || (root.status?.ahead ?? 0) > 0
                    enabled: !root._busy && !root._noRemote && !(root.status?.unborn ?? true)
                    loading: GitService.isPending(root.repoPath, "push") || GitService.isPending(root.repoPath, "publish")
                    tooltipText: root._unpublished ? "Push this branch and follow it on " + (root.status.remotes.includes("origin") ? "origin" : root.status.remotes[0]) : root._noRemote ? "This repository has no remote" : "Push to " + (root.status?.upstream ?? "")
                    onTapped: root.runOp("push")
                }
                RowAction {
                    id: moreButton
                    uiScale: root.uiScale
                    size: 30 * root.uiScale
                    icon: "ellipsis"
                    tooltipText: "More"
                    onTapped: menu.open(moreButton)
                }
            }
        }

        GitErrorBanner {
            uiScale: root.uiScale
            repo: root.repoPath
        }

        StackLayout {
            Layout.fillWidth: true
            Layout.fillHeight: true
            currentIndex: root.currentTab

            // ── Changes ─────────────────────────────────────────────────
            ColumnLayout {
                spacing: 10 * root.uiScale

                // The four counts; a click shows only that section.
                RowLayout {
                    Layout.fillWidth: true
                    spacing: 8 * root.uiScale

                    Repeater {
                        model: root._sectionInfo
                        delegate: SummaryCard {
                            required property var modelData
                            // Untracked: the daemon lists up to 1000, the total is apart.
                            readonly property int count: modelData.id === "untracked" ? (root.status?.untrackedTotal ?? root._sections.untracked.length) : root._sections[modelData.id].length
                            Layout.fillWidth: true
                            Layout.preferredWidth: 1
                            implicitHeight: 46 * root.uiScale
                            uiScale: root.uiScale
                            icon: modelData.icon
                            value: String(count)
                            label: modelData.title
                            tone: modelData.tone
                            active: root.sectionFilter === modelData.id
                            opacity: count > 0 || active ? 1 : 0.55
                            tooltipText: active ? "Show every section" : "Show only " + modelData.title.toLowerCase()
                            onTapped: root.sectionFilter = active ? "" : modelData.id
                        }
                    }
                }

                RowLayout {
                    Layout.fillWidth: true
                    Layout.fillHeight: true
                    spacing: 10 * root.uiScale

                    // The files.
                    Rectangle {
                        Layout.preferredWidth: 340 * root.uiScale
                        Layout.fillHeight: true
                        radius: Theme.radius
                        color: Theme.cardColor
                        border.width: Theme.widgetBorderWidth
                        border.color: Theme.borderColor
                        clip: true

                        ListView {
                            id: fileList
                            anchors.fill: parent
                            anchors.margins: 6 * root.uiScale
                            clip: true
                            boundsBehavior: Flickable.StopAtBounds
                            model: root._rows
                            spacing: 1

                            ScrollBar.vertical: CustomScrollBar {
                                uiScale: root.uiScale
                            }

                            delegate: Loader {
                                id: rowLoader
                                required property var modelData
                                width: fileList.width - 8 * root.uiScale
                                sourceComponent: modelData.header ? headerRow : fileRow

                                Component {
                                    id: fileRow
                                    GitFileRow {
                                        uiScale: root.uiScale
                                        entry: rowLoader.modelData
                                        selected: root.selectedKey === rowLoader.modelData.key
                                        busy: root._busy
                                        onPicked: {
                                            root.selectedKey = rowLoader.modelData.key;
                                            root._selectedIndex = root._files.findIndex(f => f.key === rowLoader.modelData.key);
                                            root.forceActiveFocus();
                                        }
                                        onOp: op => root.runOp(op, rowLoader.modelData)
                                    }
                                }
                                Component {
                                    id: headerRow
                                    Item {
                                        implicitHeight: 30 * root.uiScale

                                        RowLayout {
                                            anchors.fill: parent
                                            anchors.leftMargin: 8 * root.uiScale
                                            anchors.rightMargin: 4 * root.uiScale
                                            spacing: 6 * root.uiScale

                                            Text {
                                                color: Theme.foregroundAlt
                                                font.bold: true
                                                font.letterSpacing: 0.6
                                                font.family: Theme.fontName
                                                font.pixelSize: Theme.fontCaption * 0.85 * root.uiScale
                                                text: rowLoader.modelData.title.toUpperCase()
                                            }
                                            Text {
                                                Layout.fillWidth: true
                                                color: Theme.foregroundAlt
                                                opacity: 0.7
                                                font.family: Theme.fontName
                                                font.pixelSize: Theme.fontCaption * 0.85 * root.uiScale
                                                text: rowLoader.modelData.count
                                            }
                                            RowAction {
                                                uiScale: root.uiScale
                                                size: 24 * root.uiScale
                                                visible: rowLoader.modelData.section !== "conflict"
                                                enabled: !root._busy
                                                icon: rowLoader.modelData.section === "staged" ? "list-minus" : "list-checks"
                                                accent: rowLoader.modelData.section === "staged" ? Theme.color3 : Theme.color10
                                                tooltipText: rowLoader.modelData.section === "staged" ? "Unstage all" : "Stage all"
                                                onTapped: root.runOp("sectionAll", rowLoader.modelData.section)
                                            }
                                        }
                                    }
                                }
                            }
                        }

                        EmptyState {
                            anchors.centerIn: parent
                            width: parent.width
                            visible: !!root.status && root._rows.length === 0
                            uiScale: root.uiScale
                            icon: "circle-check"
                            title: root.sectionFilter !== "" ? "Nothing here" : "Working tree clean"
                            hint: root.sectionFilter !== "" ? "Esc shows every section" : "Nothing to commit"
                        }
                        EmptyState {
                            anchors.centerIn: parent
                            width: parent.width
                            visible: !root.status
                            uiScale: root.uiScale
                            loading: true
                            title: "Reading the repository…"
                        }
                    }

                    DiffView {
                        Layout.fillWidth: true
                        Layout.fillHeight: true
                        uiScale: root.uiScale
                        entry: root.selectedEntry
                        diff: GitService.diffByRepo[root.repoPath] ?? null
                    }
                }

                CommitBox {
                    id: commitBox
                    Layout.fillWidth: true
                    uiScale: root.uiScale
                    stagedCount: root._sections.staged.length
                    busy: root._busy
                    committing: GitService.isPending(root.repoPath, "commit")
                    canPush: !root._noRemote
                    pushLabel: root._unpublished ? "Commit & Publish" : "Commit & Push"
                    onCommitRequested: push => root._commit(push)
                    onDraftEdited: GitService.setDraft(root.repoPath, summary, description)
                    onKeyEscaped: event => root.forceActiveFocus()
                }
            }

            // ── History ─────────────────────────────────────────────────
            HistoryView {
                id: history
                uiScale: root.uiScale
                commits: GitService.logByRepo[root.repoPath] ?? null
                onCopyRequested: hash => root.runOp("copy", hash)
            }
        }
    }

    // ── Menus and the dialog ────────────────────────────────────────────
    GitPopup {
        id: menu
        uiScale: root.uiScale
        alignRight: true
        boxWidth: 230 * root.uiScale

        Column {
            width: menu.innerWidth

            MenuEntry {
                width: parent.width
                uiScale: root.uiScale
                icon: "archive"
                label: "Stash the changes"
                enabled: root._changeCount > 0 && !root._busy
                onTapped: {
                    menu.close();
                    root.runOp("stash");
                }
            }
            MenuEntry {
                width: parent.width
                uiScale: root.uiScale
                icon: "archive-restore"
                label: "Bring back the last stash"
                note: (root.status?.stashes ?? 0) > 0 ? String(root.status.stashes) : ""
                enabled: (root.status?.stashes ?? 0) > 0 && !root._busy
                onTapped: {
                    menu.close();
                    root.runOp("stashPop");
                }
            }
            MenuEntry {
                width: parent.width
                uiScale: root.uiScale
                icon: "terminal"
                label: "Open in a terminal"
                onTapped: {
                    menu.close();
                    root.runOp("terminal");
                }
            }
            MenuEntry {
                width: parent.width
                uiScale: root.uiScale
                icon: "folder-open"
                label: "Open the folder"
                onTapped: {
                    menu.close();
                    root.runOp("folder");
                }
            }
            MenuEntry {
                width: parent.width
                uiScale: root.uiScale
                icon: "copy"
                label: "Copy the path"
                onTapped: {
                    menu.close();
                    root.runOp("copyPath");
                }
            }
        }
    }

    // Branches: the local ones, newest first; typing a name makes a new one.
    GitPopup {
        id: branchPopup
        uiScale: root.uiScale
        boxWidth: 300 * root.uiScale
        onClosed: root.forceActiveFocus()
        readonly property var branches: GitService.branchesByRepo[root.repoPath] ?? []

        Column {
            width: branchPopup.innerWidth
            spacing: 4 * root.uiScale

            GitField {
                width: parent.width
                height: 32 * root.uiScale
                focused: branchInput.activeFocus

                TextInput {
                    id: branchInput
                    anchors.fill: parent
                    anchors.leftMargin: 10 * root.uiScale
                    anchors.rightMargin: 10 * root.uiScale
                    verticalAlignment: TextInput.AlignVCenter
                    clip: true
                    color: Theme.foreground
                    selectionColor: Theme.selected
                    selectedTextColor: Theme.accentText
                    font.family: Theme.fontName
                    font.pixelSize: Theme.fontCaption * root.uiScale
                    Keys.onReturnPressed: newBranch.create()
                    Keys.onEnterPressed: newBranch.create()
                    Keys.onEscapePressed: branchPopup.close()

                    Text {
                        anchors.verticalCenter: parent.verticalCenter
                        visible: branchInput.text === ""
                        color: Theme.foregroundAlt
                        font: branchInput.font
                        text: "New branch from here…"
                    }
                }
            }
            MenuEntry {
                id: newBranch
                visible: branchInput.text.trim() !== ""
                width: parent.width
                uiScale: root.uiScale
                icon: "git-branch-plus"
                label: "Create " + branchInput.text.trim()
                function create() {
                    const name = branchInput.text.trim();
                    if (name === "")
                        return;
                    branchPopup.close();
                    root.runOp("createBranch", name);
                }
                onTapped: create()
            }

            ListView {
                id: branchList
                width: parent.width
                height: Math.min(contentHeight, 280 * root.uiScale)
                clip: true
                boundsBehavior: Flickable.StopAtBounds
                model: branchPopup.branches.filter(b => branchInput.text.trim() === "" || b.name.toLowerCase().includes(branchInput.text.trim().toLowerCase()))
                ScrollBar.vertical: CustomScrollBar {
                    uiScale: root.uiScale
                }
                delegate: MenuEntry {
                    required property var modelData
                    width: branchList.width - 8 * root.uiScale
                    uiScale: root.uiScale
                    icon: modelData.current ? "check" : "git-branch"
                    label: modelData.name
                    checked: modelData.current
                    note: modelData.gone ? "gone from remote" : Fmt.ago(modelData.date)
                    onTapped: {
                        branchPopup.close();
                        if (!modelData.current)
                            root.runOp("switch", modelData.name);
                    }
                }
            }
        }
    }

    // Repositories: the recently opened first, then the rest by name.
    GitPopup {
        id: repoPopup
        uiScale: root.uiScale
        boxWidth: 340 * root.uiScale
        onClosed: root.forceActiveFocus()
        readonly property var repos: {
            const recent = GitUsageService.recentPaths;
            const rank = p => {
                const i = recent.indexOf(p);
                return i < 0 ? recent.length : i;
            };
            const query = repoFilter.text.trim().toLowerCase();
            return GitReposService.repos.filter(r => query === "" || r.path.toLowerCase().includes(query)).sort((a, b) => rank(a.path) - rank(b.path) || a.name.localeCompare(b.name));
        }

        Column {
            width: repoPopup.innerWidth
            spacing: 4 * root.uiScale

            GitField {
                width: parent.width
                height: 32 * root.uiScale
                focused: repoFilter.activeFocus

                TextInput {
                    id: repoFilter
                    anchors.fill: parent
                    anchors.leftMargin: 10 * root.uiScale
                    anchors.rightMargin: 10 * root.uiScale
                    verticalAlignment: TextInput.AlignVCenter
                    clip: true
                    color: Theme.foreground
                    selectionColor: Theme.selected
                    selectedTextColor: Theme.accentText
                    font.family: Theme.fontName
                    font.pixelSize: Theme.fontCaption * root.uiScale
                    Keys.onEscapePressed: repoPopup.close()
                    Keys.onReturnPressed: {
                        if (repoPopup.repos.length > 0) {
                            repoPopup.close();
                            root.runOp("repo", repoPopup.repos[0].path);
                        }
                    }

                    Text {
                        anchors.verticalCenter: parent.verticalCenter
                        visible: repoFilter.text === ""
                        color: Theme.foregroundAlt
                        font: repoFilter.font
                        text: "Find a repository…"
                    }
                }
            }

            ListView {
                id: repoList
                width: parent.width
                height: Math.min(contentHeight, 320 * root.uiScale)
                clip: true
                boundsBehavior: Flickable.StopAtBounds
                model: repoPopup.repos
                ScrollBar.vertical: CustomScrollBar {
                    uiScale: root.uiScale
                }
                delegate: MenuEntry {
                    required property var modelData
                    width: repoList.width - 8 * root.uiScale
                    uiScale: root.uiScale
                    icon: "folder-git-2"
                    label: modelData.name
                    note: modelData.path.replace(/^\/home\/[^/]+/, "~").replace(/\/[^/]+$/, "")
                    checked: modelData.path === root.repoPath
                    onTapped: {
                        repoPopup.close();
                        if (modelData.path !== root.repoPath)
                            root.runOp("repo", modelData.path);
                    }
                }
            }
        }
    }

    GitDialog {
        id: dialog
        uiScale: root.uiScale
        onConfirmed: (op, arg) => root.runOp(op, arg)
    }
}
