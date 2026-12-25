import logging

from services.git_service import GitService, summarize

logger = logging.getLogger(__name__)

git_svc = GitService()

# Asked for every few seconds while the panel is open, or only read: not
# worth an info line each time.
_QUIET = {"status", "diff", "branches", "log", "fetch"}


# ── Outgoing message helpers ──────────────────────────────────────────────────


async def _send_status(repo: str, action: str, sock, **extra) -> None:
    """`action` is what this status answers, so the shell knows what succeeded."""
    status = await git_svc.get_status(repo)
    if "error" in status:
        await _send_error(repo, action, status["error"], sock)
        return
    await sock.send(
        {
            "type": "git_status",
            "payload": {"repo": repo, "action": action, **status, **extra},
        }
    )


async def _send_error(repo: str, action: str, message: str, sock) -> None:
    """message is a short line to show; detail is all git said."""
    logger.warning("Git · %s · %s failed: %s", action, repo, message)
    detail = message.strip() or f"git {action} failed"
    await sock.send(
        {
            "type": "git_error",
            "payload": {
                "repo": repo,
                "action": action,
                "message": summarize(detail) or detail,
                "detail": detail,
            },
        }
    )


async def _send_result(repo: str, kind: str, result: dict, action: str, sock) -> None:
    """Answers to diff, branches and log: their own message type, or the
    error."""
    if "error" in result:
        await _send_error(repo, action, result["error"], sock)
        return
    await sock.send({"type": kind, "payload": {"repo": repo, **result}})


# ── Command handler ───────────────────────────────────────────────────────────


async def handle_command(action: str, payload: dict, sock) -> None:
    repo = payload.get("repo")
    (logger.debug if action in _QUIET else logger.info)("Git · %s → %s", action, repo)

    if not repo:
        logger.warning("Git command missing 'repo': %s", payload)
        await _send_error("", action, "Missing 'repo' in payload", sock)
        return

    try:
        match action:
            case "status":
                await _send_status(repo, action, sock)
                return

            case "diff":
                path = payload.get("file") or ""
                result = await git_svc.diff(
                    repo,
                    path,
                    bool(payload.get("staged")),
                    bool(payload.get("untracked")),
                )
                result.update(file=path, staged=bool(payload.get("staged")))
                await _send_result(repo, "git_diff", result, action, sock)
                return

            case "branches":
                await _send_result(
                    repo, "git_branches", await git_svc.branches(repo), action, sock
                )
                return

            case "log":
                await _send_result(repo, "git_log", await git_svc.log(repo), action, sock)
                return

            case "fetch":
                success, message = await git_svc.fetch(repo)
                # A fetch the panel runs by itself fails quietly (offline,
                # no credentials): the status says when the last one worked.
                if not success and payload.get("quiet"):
                    logger.debug("Git · quiet fetch failed → %s: %s", repo, message)
                    await _send_status(repo, "refresh", sock)
                    return

            case "stage" | "unstage":
                fn = git_svc.stage if action == "stage" else git_svc.unstage
                success, message = await fn(repo, payload.get("files") or [])

            case "discard":
                success, message = await git_svc.discard(
                    repo, payload.get("files") or [], payload.get("untracked") or []
                )

            case "commit":
                message_text = payload.get("message", "").strip()
                amend = bool(payload.get("amend"))
                if not message_text and not amend:
                    await _send_error(repo, action, "Commit message is empty", sock)
                    return
                success, message = await git_svc.commit(repo, message_text, amend)
                # Commit & push: the push follows only a commit that worked,
                # publishing the branch when it has no upstream yet.
                if success and payload.get("push"):
                    status = await git_svc.get_status(repo)
                    push = git_svc.push if status.get("upstream") else git_svc.publish
                    pushed, push_message = await push(repo)
                    if not pushed:
                        # The commit stands: say so first (clears the
                        # message), then why the push didn't happen.
                        await _send_status(repo, "commit", sock)
                        await _send_error(repo, "push", push_message, sock)
                        return

            case "push" | "pull" | "publish":
                fn = {"push": git_svc.push, "pull": git_svc.pull, "publish": git_svc.publish}[action]
                success, message = await fn(repo)

            case "switch":
                success, message = await git_svc.switch(
                    repo, (payload.get("branch") or "").strip(), bool(payload.get("create"))
                )

            case "stash":
                success, message = await git_svc.stash(repo)

            case "stash_pop":
                success, message = await git_svc.stash_pop(repo)

            case _:
                await _send_error(repo, action, f"Unknown git action: {action}", sock)
                return

        if success:
            logger.info("Git · %s succeeded → %s", action, repo)
            await _send_status(repo, action, sock)
            return

        # A failed action can still change files (a pull with conflicts), so
        # refresh first. The error goes last, a status clears the banner.
        status = await git_svc.get_status(repo)
        if "error" not in status:
            await sock.send(
                {
                    "type": "git_status",
                    "payload": {"repo": repo, "action": "refresh", **status},
                }
            )
        await _send_error(repo, action, message, sock)

    except Exception as e:
        logger.error("Git command error [%s → %s]: %s", action, repo, e)
        await _send_error(repo, action, str(e), sock)
