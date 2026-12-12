import asyncio
import logging

from services.git_service import GitService

logger = logging.getLogger(__name__)

git_svc = GitService()

# Strong references, asyncio itself keeps only weak ones.
_running: set[asyncio.Task] = set()


# ── Outgoing message helpers ──────────────────────────────────────────────────


async def _send_status(repo: str, action: str, sock) -> None:
    """`action` is what this status answers, so the shell knows what succeeded."""
    status = await git_svc.get_status(repo)
    if "error" in status:
        await _send_error(repo, action, status["error"], sock)
        return
    await sock.send(
        {"type": "git_status", "payload": {"repo": repo, "action": action, **status}}
    )


async def _send_error(repo: str, action: str, message: str, sock) -> None:
    logger.warning("Git · %s · %s failed: %s", action, repo, message)
    await sock.send(
        {
            "type": "git_error",
            "payload": {
                "repo": repo,
                "action": action,
                "message": message.strip() or f"git {action} failed",
            },
        }
    )


# ── Command handler ───────────────────────────────────────────────────────────


async def handle_command(action: str, payload: dict, sock) -> None:
    repo = payload.get("repo")
    logger.info("Git · %s → %s", action, repo)

    if not repo:
        logger.warning("Git command missing 'repo': %s", payload)
        await _send_error("", action, "Missing 'repo' in payload", sock)
        return

    # The socket cancels a client's commands when it disconnects. Shielded,
    # so reloading the shell can't abandon a commit or a pull halfway.
    task = asyncio.create_task(_run(action, repo, payload, sock))
    _running.add(task)
    task.add_done_callback(_running.discard)
    await asyncio.shield(task)


async def _run(action: str, repo: str, payload: dict, sock) -> None:
    try:
        match action:
            case "status":
                await _send_status(repo, action, sock)
                return

            case "stage" | "unstage":
                fn = git_svc.stage if action == "stage" else git_svc.unstage
                success, message = await fn(repo, payload.get("files") or [])

            case "commit":
                message_text = payload.get("message", "").strip()
                if not message_text:
                    await _send_error(repo, action, "Commit message is empty", sock)
                    return
                success, message = await git_svc.commit(repo, message_text)

            case "push" | "pull":
                fn = git_svc.push if action == "push" else git_svc.pull
                success, message = await fn(repo)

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
