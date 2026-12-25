import asyncio
import logging

logger = logging.getLogger(__name__)

try:
    import docker
    from docker import DockerClient

    _DOCKER_AVAILABLE = True
except ImportError:
    docker = None
    DockerClient = None
    _DOCKER_AVAILABLE = False
    logger.warning(
        "python-docker not installed — Docker features disabled (Docker tab "
        "will report unavailable instead of working, nothing else is affected)"
    )


class DockerService:

    def _client(self):
        """Creates a fresh client per call — handles daemon restarts gracefully."""
        if not _DOCKER_AVAILABLE:
            raise RuntimeError(
                "Docker is not installed (python-docker package missing)"
            )
        return docker.from_env()

    # ── Streaming ────────────────────────────────────────────────

    async def get_stats_process(self, container_id: str):
        return await asyncio.create_subprocess_exec(
            "docker",
            "stats",
            "--format",
            "{{json .}}",
            container_id,
            stdout=asyncio.subprocess.PIPE,
        )

    async def get_logs_process(self, container_id: str):
        return await asyncio.create_subprocess_exec(
            "docker",
            "logs",
            "-f",
            "--tail",
            "50",
            container_id,
            stdout=asyncio.subprocess.PIPE,
            stderr=asyncio.subprocess.STDOUT,
        )

    # ── Data fetchers ─────────────────────────────────────────────

    def _fetch_containers(self, client) -> tuple:
        compose_projects: dict = {}
        standalone_containers: list = []
        running_count = 0
        # The plain list endpoint, which already carries everything shown.
        # containers.list() would inspect every container on top of it, one
        # API call each, on every poll.
        containers = client.api.containers(all=True)

        for c in containers:
            state = c.get("State", "")
            if state == "running":
                running_count += 1

            labels = c.get("Labels") or {}
            project_name = labels.get("com.docker.compose.project")
            names = c.get("Names") or []

            container_info = {
                "id": c["Id"][:12],
                "name": names[0].lstrip("/") if names else c["Id"][:12],
                "status": state,
                "statusText": c.get("Status", ""),
                "service": labels.get("com.docker.compose.service", "N/A"),
            }

            if project_name:
                if project_name not in compose_projects:
                    compose_projects[project_name] = {
                        "working_dir": labels.get(
                            "com.docker.compose.project.working_dir", ""
                        ),
                        "config_files": [],
                        "containers": [],
                    }

                config_files_str = labels.get(
                    "com.docker.compose.project.config_files", ""
                )
                known = compose_projects[project_name]["config_files"]
                for f in config_files_str.split(","):
                    f = f.strip()
                    if f and f not in known:
                        known.append(f)

                compose_projects[project_name]["containers"].append(container_info)
            else:
                standalone_containers.append(container_info)

        # The API gives no stable order: sort so rows don't jump between polls.
        for project in compose_projects.values():
            project["containers"].sort(key=lambda c: c["name"])
        standalone_containers.sort(key=lambda c: c["name"])
        return compose_projects, standalone_containers, running_count, len(containers)

    def _fetch_images(self, client) -> list[dict]:
        result = []
        for img in client.images.list():
            tags = img.tags or ["<none>:<none>"]
            # Was img.attrs.get("VirtualSize", 0) — VirtualSize is
            # deprecated in newer Docker Engine API versions and often
            # comes back unset (0) there, which is exactly why every
            # image was showing "0.0 MB" regardless of its real size.
            # "Size" is the current, consistently-populated field;
            # falling back to VirtualSize keeps this working against
            # older daemons that only report that one.
            size_bytes = img.attrs.get("Size", img.attrs.get("VirtualSize", 0))
            size_mb = round(size_bytes / (1024 * 1024), 1)
            short_id = img.short_id.replace("sha256:", "")
            for tag in tags:
                name, t = tag.rsplit(":", 1) if ":" in tag else (tag, "latest")
                result.append(
                    {
                        "id": short_id,
                        # What a delete removes: this tag only, or the image
                        # itself when it has no tag.
                        "ref": tag if img.tags else short_id,
                        "name": name,
                        "tag": t,
                        "size": f"{size_mb} MB",
                    }
                )
        # client.images.list() doesn't guarantee stable ordering
        # between calls — without this, the list visibly reordered on
        # every 3s poll refresh while the tab was open, even though
        # nothing had actually changed.
        result.sort(key=lambda r: (r["name"].lower(), r["tag"].lower()))
        return result

    def _fetch_volumes(self, client) -> list[dict]:
        # Same non-deterministic-ordering issue as images — sorted for
        # a stable list across refreshes.
        volumes = [
            {
                "name": vol.name,
                "driver": vol.attrs.get("Driver", "local"),
                "mountpoint": vol.attrs.get("Mountpoint", ""),
            }
            for vol in client.volumes.list()
        ]
        volumes.sort(key=lambda v: v["name"].lower())
        return volumes

    # ── Public API ────────────────────────────────────────────────

    def get_docker_status(self, include=("images", "volumes")) -> dict:
        """Containers always; images and volumes only when named in include,
        since they cost more and are shown only on their own tabs. A payload
        without them leaves what the client already has."""
        try:
            client = self._client()
            compose_projects, standalone, running, total = self._fetch_containers(
                client
            )
            payload = {
                "runningCount": running,
                "totalCount": total,
                "composeProjects": compose_projects,
                "standaloneContainers": standalone,
                "error": "",
            }
            if "images" in include:
                payload["images"] = self._fetch_images(client)
            if "volumes" in include:
                payload["volumes"] = self._fetch_volumes(client)
            return {"type": "docker_stats", "payload": payload}
        except Exception as e:
            logger.error("get_docker_status failed: %s", e)
            return {
                "type": "docker_stats",
                "payload": {"runningCount": -1, "error": str(e)},
            }

    def get_container_details(self, container_id: str, with_logs=True) -> dict:
        """with_logs=False for a refresh while the live log stream already
        delivers them."""
        try:
            client = self._client()
            c = client.containers.get(container_id)
            attrs = c.attrs
            payload = {
                "id": c.short_id,
                "name": c.name,
                "status": c.status,
                "image": attrs["Config"]["Image"],
                "created": attrs["Created"],
                "env": attrs["Config"].get("Env", []),
                "ports": attrs["NetworkSettings"]["Ports"],
            }
            if with_logs:
                payload["logs"] = c.logs(tail=50, stdout=True, stderr=True).decode(
                    "utf-8", errors="ignore"
                )
            return {"type": "container_details", "payload": payload}
        except Exception as e:
            logger.error("get_container_details failed for %s: %s", container_id, e)
            return {
                "type": "docker_error",
                "payload": {
                    "action": "inspect",
                    "target": container_id,
                    "error": error_text(e),
                },
            }

    def docker_action(self, action: str, target: str, action_type: str) -> str:
        """Runs one container, image or volume action. Returns "" when it
        worked, otherwise what went wrong, in words to show."""
        try:
            client = self._client()
            match action_type:
                case "container":
                    c = client.containers.get(target)
                    match action:
                        case "start":
                            c.start()
                        case "stop":
                            c.stop()
                        case "restart":
                            c.restart()
                        case "delete":
                            if c.status == "running":
                                c.stop()
                            c.remove(v=True, force=True)
                        case _:
                            return f"Unknown container action: {action}"
                case "image":
                    if action == "delete":
                        # target is a name:tag or, for an untagged image,
                        # its id. Without force, a tag the image shares with
                        # others is only untagged, and an image a container
                        # still uses is refused with a reason.
                        client.images.remove(target)
                    elif action == "prune":
                        # Dangling only (untagged <none>:<none> images), as
                        # plain `docker image prune`, not `-a`.
                        client.images.prune()
                    else:
                        return f"Unknown image action: {action}"
                case "volume":
                    if action == "delete":
                        client.volumes.get(target).remove()
                    elif action == "prune":
                        # Volumes no container uses, as plain
                        # `docker volume prune`.
                        client.volumes.prune()
                    else:
                        return f"Unknown volume action: {action}"
                case _:
                    return f"Unknown action type: {action_type}"
            return ""
        except Exception as e:
            logger.error(
                "docker_action [%s %s %s] failed: %s", action, action_type, target, e
            )
            return error_text(e)

    # What a compose project may be asked to do. Anything else, such as
    # exec or run, is refused rather than handed to docker compose.
    COMPOSE_ACTIONS = {
        "up": ["up", "-d"],
        "start": ["start"],
        "stop": ["stop"],
        "restart": ["restart"],
        "down": ["down"],
        "pull": ["pull"],
    }

    async def docker_action_async(
        self, action: str, target_obj: dict, action_type: str
    ) -> str:
        """Runs a docker compose command. Returns "" or the error."""
        args = self.COMPOSE_ACTIONS.get(action)
        if args is None:
            return f"Unknown compose action: {action}"
        if not isinstance(target_obj, dict):
            return "No compose project given"
        try:
            working_dir = target_obj.get("working_dir") or None
            config_files: list[str] = target_obj.get("config_files", [])

            cmd = ["docker", "compose"]
            for f in config_files:
                cmd.extend(["-f", f])
            cmd.extend(args)

            proc = await asyncio.create_subprocess_exec(
                *cmd,
                cwd=working_dir,
                stdout=asyncio.subprocess.DEVNULL,
                stderr=asyncio.subprocess.PIPE,
            )
            _, stderr = await proc.communicate()

            if proc.returncode != 0:
                text = stderr.decode("utf-8", errors="replace")
                logger.error("compose %s failed: %s", action, text)
                return _last_line(text) or f"docker compose {action} failed"
            return ""
        except Exception as e:
            logger.error("docker_action_async [%s] failed: %s", action, e)
            return error_text(e)


def _last_line(text: str) -> str:
    lines = [l.strip() for l in text.splitlines() if l.strip()]
    return lines[-1] if lines else ""


def error_text(e: Exception) -> str:
    """The reason behind an exception, without the request URL that
    docker-py's APIError puts in front of it."""
    explanation = getattr(e, "explanation", None)
    if explanation:
        if isinstance(explanation, bytes):
            explanation = explanation.decode("utf-8", errors="replace")
        return str(explanation).strip()
    return str(e).strip() or type(e).__name__
