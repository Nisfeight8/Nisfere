import asyncio
import logging
import os
import signal

logger = logging.getLogger(__name__)

# Long output (hooks, big conflicts) goes to an error banner, keep the end.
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

    def _lock_for(self, repo: str) -> asyncio.Lock:
        return self._locks.setdefault(os.path.realpath(repo), asyncio.Lock())

    async def _run_git(
        self,
        repo: str,
        args: list[str],
        timeout: float | None = None,
        stdin: bytes | None = None,
        timeout_hint: str = "",
    ) -> tuple[int, str, str]:
        """Runs `git <args>` in `repo`. Returns (returncode, stdout, stderr).
        -1 as returncode signals our own timeout kill, not git's exit code."""
        if timeout is None:
            timeout = self.DEFAULT_TIMEOUT_SECONDS

        env = os.environ.copy()
        env["GIT_TERMINAL_PROMPT"] = "0"
        # File names are exact, not patterns: "a*.txt" is one file.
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
            ["--no-optional-locks", "status", "--porcelain=v2", "-b", "-z"],
        )
        if code != 0:
            message = err.strip() or "git status failed"
            logger.warning("git status failed for %s: %s", repo, message)
            return {"error": message}, {}

        branch = ""
        ahead = 0
        behind = 0
        staged: list[str] = []
        unstaged: list[str] = []
        untracked: list[str] = []
        conflicted: list[str] = []
        renames: dict[str, str] = {}

        # The path is the last field of each entry and may contain spaces,
        # so split only the fixed number of fields before it.
        entries = iter(out.split("\0"))
        for entry in entries:
            if entry.startswith("# branch.head "):
                branch = entry.split(" ", 2)[2]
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
                if entry[0] == "1":
                    path = entry.split(" ", 8)[8]
                else:
                    path = entry.split(" ", 9)[9]
                    old_path = next(entries, "")
                    if xy[0] == "R":
                        renames[path] = old_path
                if xy[0] != ".":
                    staged.append(path)
                if xy[1] != ".":
                    unstaged.append(path)
            elif entry.startswith("u "):
                # "u <XY> <sub> <m1> <m2> <m3> <mW> <h1> <h2> <h3> <path>"
                conflicted.append(entry.split(" ", 10)[10])
            elif entry.startswith("? "):
                untracked.append(entry[2:])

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

        return {
            "branch": branch,
            "ahead": ahead,
            "behind": behind,
            "staged": staged,
            "unstaged": unstaged,
            "untracked": untracked,
            "conflicted": conflicted,
        }, renames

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

    async def commit(self, repo: str, message: str) -> tuple[bool, str]:
        async with self._lock_for(repo):
            return await self._run_action(
                repo,
                ["commit", "-m", message],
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
