import asyncio
import logging
import os
import signal

logger = logging.getLogger(__name__)

# Long output (hooks, big conflicts) goes to an error banner, keep the end.
_MAX_UNTRACKED_LISTED = 1000
_MAX_MESSAGE_CHARS = 1500


class GitService:
    # Local operations (status/add/reset) should be near-instant, this is
    # just a generous safety net. The shell's own timeouts must stay longer
    # than these (see GitService.qml).
    DEFAULT_TIMEOUT_SECONDS = 10.0

    # Commits can run hooks (formatters, tests) or wait for a GPG prompt.
    COMMIT_TIMEOUT_SECONDS = 60.0

    # Push/pull wait for the network and maybe for a graphical credential
    # prompt. Terminal prompts can't hang them, see _run_git.
    NETWORK_TIMEOUT_SECONDS = 60.0

    def __init__(self):
        # Git fails with an index.lock error if two commands change the same
        # repo at once, so those wait for each other.
        self._locks: dict[str, asyncio.Lock] = {}
        self._git_dirs: dict[str, str] = {}

    def _lock_for(self, repo: str) -> asyncio.Lock:
        return self._locks.setdefault(os.path.realpath(repo), asyncio.Lock())

    async def _run_git(
        self,
        repo: str,
        args: list[str],
        timeout: float | None = None,
        stdin: bytes | None = None,
        timeout_hint: str = "",
        literal: bool = True,
    ) -> tuple[int, str, str]:
        """Runs `git <args>` in `repo`. Returns (returncode, stdout, stderr).
        -1 as returncode signals our own timeout kill, not git's exit code."""
        if timeout is None:
            timeout = self.DEFAULT_TIMEOUT_SECONDS

        env = os.environ.copy()
        env["GIT_TERMINAL_PROMPT"] = "0"
        # File names are exact, not patterns: "a*.txt" is one file.
        # Not for stash: its own internal clean breaks under it, which leaves
        # untracked files behind and makes the pop fail.
        if literal:
            env["GIT_LITERAL_PATHSPECS"] = "1"

        logger.debug("git -C %s %s", repo, " ".join(args))

        proc = await asyncio.create_subprocess_exec(
            "git",
            "-C",
            repo,
            *args,
            stdin=(
                asyncio.subprocess.DEVNULL if stdin is None else asyncio.subprocess.PIPE
            ),
            stdout=asyncio.subprocess.PIPE,
            stderr=asyncio.subprocess.PIPE,
            env=env,
            # Own session: no terminal for ssh to ask for a passphrase on,
            # and a process group so a timeout also stops hooks and ssh.
            start_new_session=True,
        )
        try:
            stdout, stderr = await asyncio.wait_for(
                proc.communicate(stdin), timeout=timeout
            )
        except asyncio.TimeoutError:
            logger.warning(
                "git -C %s %s timed out after %.0fs", repo, " ".join(args), timeout
            )
            await self._stop_group(proc)
            return (-1, "", f"Timed out after {timeout:.0f}s {timeout_hint}".strip())

        if proc.returncode != 0:
            logger.debug(
                "git -C %s %s exited %s: %s",
                repo,
                " ".join(args),
                proc.returncode,
                stderr.decode(errors="replace").strip(),
            )

        return (
            proc.returncode,
            stdout.decode(errors="replace"),
            stderr.decode(errors="replace"),
        )

    @staticmethod
    async def _stop_group(proc: asyncio.subprocess.Process) -> None:
        """Stops git and everything it started. SIGTERM first, so that git
        can remove its index.lock."""
        try:
            os.killpg(proc.pid, signal.SIGTERM)
            try:
                await asyncio.wait_for(proc.wait(), timeout=2)
            except asyncio.TimeoutError:
                pass
            # A child may have ignored SIGTERM even if git itself is gone.
            os.killpg(proc.pid, signal.SIGKILL)
        except ProcessLookupError:
            pass
        await proc.wait()

    @staticmethod
    def _message(out: str, err: str) -> str:
        # Both: a pull reports its conflicts on stdout, not on stderr.
        message = "\n".join(part for part in (err.strip(), out.strip()) if part)
        if len(message) > _MAX_MESSAGE_CHARS:
            message = "…" + message[-_MAX_MESSAGE_CHARS:]
        return message

    # ── Status ───────────────────────────────────────────────────────────────

    async def get_status(self, repo: str) -> dict:
        """Parses `git status` into a structured dict.
        --porcelain=v2 is a stable, script-oriented format — unlike
        plain `git status`, which is meant for human eyes and can
        change wording between git versions, breaking any parsing
        built on top of it. Returns {"error": "..."} on failure."""
        status, _ = await self._read_status(repo)
        return status

    async def _read_status(self, repo: str) -> tuple[dict, dict[str, str]]:
        """Returns (status, staged renames as {new path: old path})."""
        code, out, err = await self._run_git(
            # No optional locks: a refresh must not get in the way of a git
            # command the user runs in a terminal. -z: names come as they
            # are, instead of quoted when they have non-ASCII characters.
            repo,
            # Every untracked file, not only its folder: a new folder of 13
            # files is 13 files to stage, see and commit one by one.
            [
                "--no-optional-locks",
                "status",
                "--porcelain=v2",
                "-b",
                "-z",
                "--untracked-files=all",
            ],
        )
        if code != 0:
            message = err.strip() or "git status failed"
            logger.warning("git status failed for %s: %s", repo, message)
            return {"error": message}, {}

        branch = ""
        upstream = ""
        unborn = False
        ahead = 0
        behind = 0
        # Per path, what happened to it: {"path", "index", "worktree",
        # "orig"}; index/worktree are git's letters (M, A, D, R, C, T, U, ?)
        # or "." for unchanged there.
        changes: list[dict] = []
        staged: list[str] = []
        unstaged: list[str] = []
        untracked: list[str] = []
        untracked_total = 0
        conflicted: list[str] = []
        renames: dict[str, str] = {}

        # The path is the last field of each entry and may contain spaces,
        # so split only the fixed number of fields before it.
        entries = iter(out.split("\0"))
        for entry in entries:
            if entry.startswith("# branch.head "):
                branch = entry.split(" ", 2)[2]
            elif entry.startswith("# branch.oid "):
                unborn = entry.endswith("(initial)")
            elif entry.startswith("# branch.upstream "):
                upstream = entry.split(" ", 2)[2]
            elif entry.startswith("# branch.ab "):
                # "# branch.ab +2 -1"  ->  2 ahead, 1 behind
                parts = entry.split(" ")
                ahead = int(parts[2].lstrip("+"))
                behind = int(parts[3].lstrip("-"))
            elif entry.startswith(("1 ", "2 ")):
                # "1 <XY> <sub> <mH> <mI> <mW> <hH> <hI> <path>", or for a
                # rename/copy "2 ... <hI> <X><score> <path>" followed by the
                # old path as an entry of its own.
                # XY are the two status letters — index (staged) and
                # worktree (unstaged) respectively; "." means unchanged
                # in that slot.
                xy = entry[2:4]
                old_path = ""
                if entry[0] == "1":
                    path = entry.split(" ", 8)[8]
                else:
                    path = entry.split(" ", 9)[9]
                    old_path = next(entries, "")
                    if xy[0] == "R":
                        renames[path] = old_path
                changes.append(
                    {"path": path, "index": xy[0], "worktree": xy[1], "orig": old_path}
                )
                if xy[0] != ".":
                    staged.append(path)
                if xy[1] != ".":
                    unstaged.append(path)
            elif entry.startswith("u "):
                # "u <XY> <sub> <m1> <m2> <m3> <mW> <h1> <h2> <h3> <path>"
                path = entry.split(" ", 10)[10]
                conflicted.append(path)
                changes.append(
                    {"path": path, "index": "U", "worktree": "U", "orig": ""}
                )
            elif entry.startswith("? "):
                # A folder that should have been ignored (a build, a venv)
                # can hold thousands: the total stays right, the list short.
                untracked_total += 1
                if untracked_total > _MAX_UNTRACKED_LISTED:
                    continue
                untracked.append(entry[2:])
                changes.append(
                    {"path": entry[2:], "index": "?", "worktree": "?", "orig": ""}
                )

        logger.debug(
            "git status %s: branch=%s ahead=%d behind=%d staged=%d unstaged=%d "
            "untracked=%d conflicted=%d",
            repo,
            branch,
            ahead,
            behind,
            len(staged),
            len(unstaged),
            len(untracked),
            len(conflicted),
        )

        extras = await self._status_extras(repo)
        return {
            "branch": branch,
            # "" when the branch isn't published (no upstream): ahead and
            # behind mean nothing then.
            "upstream": upstream,
            "unborn": unborn,
            "ahead": ahead,
            "behind": behind,
            "staged": staged,
            "unstaged": unstaged,
            "untracked": untracked,
            "untrackedTotal": untracked_total,
            "conflicted": conflicted,
            "changes": changes,
            **extras,
        }, renames

    async def _status_extras(self, repo: str) -> dict:
        """Remotes, stash count and when the remote was last fetched."""
        _, remotes, _ = await self._run_git(repo, ["remote"])
        _, stashes, _ = await self._run_git(
            repo, ["--no-optional-locks", "stash", "list", "--format=%gd"]
        )
        fetched_at = 0
        git_dir = await self._git_dir(repo)
        if git_dir:
            try:
                fetched_at = int(os.path.getmtime(os.path.join(git_dir, "FETCH_HEAD")))
            except OSError:
                pass
        return {
            "remotes": [r for r in remotes.split() if r],
            "stashes": len([l for l in stashes.splitlines() if l.strip()]),
            "fetchedAt": fetched_at,
        }

    async def _git_dir(self, repo: str) -> str:
        cached = self._git_dirs.get(repo)
        if cached and os.path.isdir(cached):
            return cached
        code, out, _ = await self._run_git(repo, ["rev-parse", "--absolute-git-dir"])
        if code != 0:
            return ""
        self._git_dirs[repo] = out.strip()
        return self._git_dirs[repo]

    # ── Actions ──────────────────────────────────────────────────────────────

    async def _run_action(self, repo: str, args: list[str], **kwargs) -> tuple[bool, str]:
        code, out, err = await self._run_git(repo, args, **kwargs)
        return code == 0, self._message(out, err)

    async def _run_on_files(
        self, repo: str, args: list[str], files: list[str]
    ) -> tuple[bool, str]:
        # Through stdin, because a long list doesn't fit in the arguments.
        return await self._run_action(
            repo,
            [*args, "--pathspec-from-file=-", "--pathspec-file-nul"],
            stdin="\0".join(files).encode(),
        )

    async def stage(self, repo: str, files: list[str]) -> tuple[bool, str]:
        async with self._lock_for(repo):
            if not files:
                return await self._run_action(repo, ["add", "-A"])
            return await self._run_on_files(repo, ["add"], files)

    async def unstage(self, repo: str, files: list[str]) -> tuple[bool, str]:
        async with self._lock_for(repo):
            if not files:
                return await self._run_action(repo, ["reset", "-q"])
            # A rename is two changes, so the old path has to go back too.
            _, renames = await self._read_status(repo)
            old_paths = [renames[f] for f in files if f in renames]
            return await self._run_on_files(repo, ["reset", "-q"], files + old_paths)

    async def commit(
        self, repo: str, message: str, amend: bool = False
    ) -> tuple[bool, str]:
        """amend rewrites the last commit with what is staged, and with the
        message when one is given (else keeps its own)."""
        args = ["commit"]
        if amend:
            args.append("--amend")
            args += ["-m", message] if message else ["--no-edit"]
        else:
            args += ["-m", message]
        async with self._lock_for(repo):
            return await self._run_action(
                repo,
                args,
                timeout=self.COMMIT_TIMEOUT_SECONDS,
                timeout_hint="(slow hook, or waiting for a signing key?)",
            )

    async def push(self, repo: str) -> tuple[bool, str]:
        return await self._run_network(repo, "push")

    async def pull(self, repo: str) -> tuple[bool, str]:
        return await self._run_network(repo, "pull")

    async def _run_network(self, repo: str, action: str) -> tuple[bool, str]:
        async with self._lock_for(repo):
            return await self._run_action(
                repo,
                [action],
                timeout=self.NETWORK_TIMEOUT_SECONDS,
                timeout_hint="(slow network, or waiting for credentials?)",
            )

    async def fetch(self, repo: str) -> tuple[bool, str]:
        async with self._lock_for(repo):
            return await self._run_action(
                repo,
                ["fetch", "--all", "--prune", "--quiet"],
                timeout=self.NETWORK_TIMEOUT_SECONDS,
                timeout_hint="(slow network, or waiting for credentials?)",
            )

    async def publish(self, repo: str) -> tuple[bool, str]:
        """Pushes the current branch to a remote and tracks it there: origin,
        or the only remote there is."""
        _, out, _ = await self._run_git(repo, ["remote"])
        remotes = out.split()
        if not remotes:
            return False, "This repository has no remote to publish to"
        remote = "origin" if "origin" in remotes else remotes[0]
        async with self._lock_for(repo):
            return await self._run_action(
                repo,
                ["push", "--set-upstream", remote, "HEAD"],
                timeout=self.NETWORK_TIMEOUT_SECONDS,
                timeout_hint="(slow network, or waiting for credentials?)",
            )

    # What a diff may hold: more is cut, a panel can't show it anyway.
    MAX_DIFF_CHARS = 200_000

    async def diff(self, repo: str, path: str, staged: bool, untracked: bool) -> dict:
        """The file's changes as a unified diff: staged ones (index against
        HEAD), unstaged ones, or a new file in full."""
        if untracked:
            args = ["diff", "--no-color", "--no-ext-diff", "--no-index", "--", "/dev/null", path]
        else:
            args = ["diff", "--no-color", "--no-ext-diff"]
            if staged:
                args.append("--cached")
            args += ["--", path]
        code, out, err = await self._run_git(repo, args)
        # --no-index exits 1 when the files differ, which is the point.
        if code not in (0, 1):
            return {"error": self._message("", err) or "git diff failed"}
        truncated = len(out) > self.MAX_DIFF_CHARS
        return {
            "text": out[: self.MAX_DIFF_CHARS],
            "truncated": truncated,
            "binary": "Binary files" in out[:2000] and "@@" not in out[:2000],
        }

    async def discard(self, repo: str, files: list[str], untracked: list[str]) -> tuple[bool, str]:
        """Throws away unstaged changes: tracked files go back to what is
        staged (or committed), untracked ones are deleted."""
        async with self._lock_for(repo):
            if files:
                ok, message = await self._run_on_files(repo, ["restore", "--worktree"], files)
                if not ok:
                    return ok, message
            # clean has no --pathspec-from-file, so in batches as arguments.
            for start in range(0, len(untracked), 200):
                ok, message = await self._run_action(
                    repo, ["clean", "-f", "-d", "--", *untracked[start:start + 200]]
                )
                if not ok:
                    return ok, message
            return True, ""

    async def branches(self, repo: str) -> dict:
        code, out, err = await self._run_git(
            repo,
            [
                "for-each-ref",
                "--sort=-committerdate",
                "--format=%(refname:short)%1f%(upstream:short)%1f%(upstream:track)%1f%(committerdate:unix)%1f%(HEAD)",
                "refs/heads",
            ],
        )
        if code != 0:
            return {"error": self._message("", err) or "git for-each-ref failed"}
        out_list = []
        for line in out.splitlines():
            parts = line.split("\x1f")
            if len(parts) != 5:
                continue
            name, upstream, track, date, head = parts
            out_list.append(
                {
                    "name": name,
                    "upstream": upstream,
                    "gone": "[gone]" in track,
                    "date": int(date or 0),
                    "current": head == "*",
                }
            )
        return {"branches": out_list}

    async def switch(self, repo: str, branch: str, create: bool) -> tuple[bool, str]:
        code, _, _ = await self._run_git(repo, ["check-ref-format", "--branch", branch])
        if code != 0 or branch.startswith("-"):
            return False, f"'{branch}' is not a valid branch name"
        async with self._lock_for(repo):
            return await self._run_action(
                repo, ["switch", "-c", branch] if create else ["switch", branch]
            )

    async def log(self, repo: str, count: int = 50) -> dict:
        code, out, err = await self._run_git(
            repo,
            [
                "--no-optional-locks",
                "log",
                f"-n{count}",
                "--format=%H%x1f%h%x1f%s%x1f%an%x1f%at%x1e",
            ],
        )
        if code != 0:
            # A repository without commits has no log, which is no error.
            if "does not have any commits" in err:
                return {"commits": []}
            return {"error": self._message("", err) or "git log failed"}
        # Commits not on the upstream yet.
        _, unpushed, _ = await self._run_git(
            repo, ["--no-optional-locks", "rev-list", "@{upstream}..HEAD"]
        )
        unpushed_set = set(unpushed.split())
        commits = []
        for record in out.split("\x1e"):
            parts = record.strip("\n").split("\x1f")
            if len(parts) != 5:
                continue
            full, short, subject, author, date = parts
            commits.append(
                {
                    "hash": short,
                    "subject": subject,
                    "author": author,
                    "date": int(date or 0),
                    "unpushed": full in unpushed_set,
                }
            )
        return {"commits": commits}

    async def stash(self, repo: str) -> tuple[bool, str]:
        async with self._lock_for(repo):
            ok, message = await self._run_action(
                repo,
                ["stash", "push", "--include-untracked", "-m", "Stashed from Nisfere"],
                literal=False,
            )
            # Git exits 0 when there was nothing to stash.
            if ok and "No local changes to save" in message:
                return False, message
            return ok, message

    async def stash_pop(self, repo: str) -> tuple[bool, str]:
        async with self._lock_for(repo):
            return await self._run_action(repo, ["stash", "pop"], literal=False)


# What git says, as a short line to show, and in full for whoever wants it.
# Known cases get plain words; otherwise the first "fatal:"/"error:" line.
_KNOWN = [
    ("has no upstream branch", "This branch isn't published yet: use Publish"),
    ("no tracking information", "This branch isn't published yet: use Publish"),
    ("divergent branches", "Your branch and the remote both have new commits: pull in a terminal with --rebase or --no-rebase"),
    ("Not possible to fast-forward", "Your branch and the remote both have new commits: pull in a terminal with --rebase or --no-rebase"),
    ("[rejected]", "The remote has commits you don't have: pull first"),
    ("would be overwritten by", "Your changes to some files would be overwritten: commit or stash them first"),
    ("Please tell me who you are", "Git doesn't know your name and email yet: set user.name and user.email"),
    ("Permission denied (publickey", "The remote refused your SSH key"),
    ("Authentication failed", "The remote refused your credentials"),
    ("could not read Username", "The remote wants credentials, and there is no way to ask for them here"),
    ("Could not resolve host", "Can't reach the remote: no network?"),
    ("no such ref was fetched", "The branch this one follows is gone from the remote"),
    ("nothing to commit", "Nothing to commit"),
    ("No local changes to save", "Nothing to stash"),
    ("CONFLICT", "Some files have conflicts: resolve them, then mark them resolved"),
]


def summarize(message: str) -> str:
    for needle, words in _KNOWN:
        if needle in message:
            return words
    lines = [l.strip() for l in message.splitlines() if l.strip()]
    for line in lines:
        for prefix in ("fatal: ", "error: "):
            if line.startswith(prefix):
                return line[len(prefix):]
    # Otherwise the last line, which is where git puts its conclusion,
    # skipping hints and fetch progress such as "From <url>".
    lines = [l for l in lines if not l.startswith(("hint:", "From ", "* ", "+ ", "-> "))]
    return lines[-1] if lines else ""
