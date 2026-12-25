import asyncio
import logging
import os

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

            status_text = c.get("Status", "")
            container_info = {
                "id": c["Id"][:12],
                "name": names[0].lstrip("/") if names else c["Id"][:12],
                "status": state,
                # "Up 2 hours (healthy)", "Exited (137) 3 minutes ago"
                "statusText": status_text,
                "health": _health(status_text),
                "image": c.get("Image", ""),
                "ports": _published_ports(c.get("Ports") or []),
                "service": labels.get("com.docker.compose.service", "N/A"),
                # The compose files it was made from, as compose wrote them.
                "configFiles": labels.get(
                    "com.docker.compose.project.config_files", ""
                ),
                "created": c.get("Created", 0),
            }

            if project_name:
                if project_name not in compose_projects:
                    compose_projects[project_name] = {
                        "name": project_name,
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
            project["stacks"] = _stacks(project["containers"])
        standalone_containers.sort(key=lambda c: c["name"])
        return compose_projects, standalone_containers, running_count, len(containers)

    def _fetch_images(self, client) -> list[dict]:
        result = []
        # Which images some container (running or not) is made from.
        used = {c.get("ImageID") for c in client.api.containers(all=True)}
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
                        "size": _human_size(size_bytes),
                        "sizeBytes": size_bytes,
                        "inUse": img.id in used,
                        "dangling": not img.tags,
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
        # Which containers (running or not) mount each volume: an unused one
        # is what a prune removes.
        used_by: dict[str, list[str]] = {}
        for c in client.api.containers(all=True):
            names = c.get("Names") or []
            name = names[0].lstrip("/") if names else c["Id"][:12]
            for m in c.get("Mounts") or []:
                if m.get("Type") == "volume" and m.get("Name"):
                    used_by.setdefault(m["Name"], []).append(name)
        volumes = [
            {
                "name": vol.name,
                "driver": vol.attrs.get("Driver", "local"),
                "mountpoint": vol.attrs.get("Mountpoint", ""),
                "usedBy": sorted(used_by.get(vol.name, [])),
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
            config = attrs.get("Config") or {}
            state = attrs.get("State") or {}
            host = attrs.get("HostConfig") or {}
            labels = config.get("Labels") or {}
            restart = host.get("RestartPolicy") or {}
            payload = {
                "id": c.short_id,
                "name": c.name,
                "status": c.status,
                "image": config.get("Image", ""),
                "created": attrs.get("Created", ""),
                "startedAt": state.get("StartedAt", ""),
                "finishedAt": state.get("FinishedAt", ""),
                "exitCode": state.get("ExitCode", 0),
                "health": (state.get("Health") or {}).get("Status", ""),
                "command": " ".join(
                    (config.get("Entrypoint") or []) + (config.get("Cmd") or [])
                ),
                "workingDir": config.get("WorkingDir", ""),
                "restartPolicy": restart.get("Name", "") or "no",
                "project": labels.get("com.docker.compose.project", ""),
                "service": labels.get("com.docker.compose.service", ""),
                "env": config.get("Env") or [],
                "ports": _inspect_ports(
                    (attrs.get("NetworkSettings") or {}).get("Ports") or {}
                ),
                "networks": [
                    {"name": name, "ip": (net or {}).get("IPAddress", "")}
                    for name, net in (
                        (attrs.get("NetworkSettings") or {}).get("Networks") or {}
                    ).items()
                ],
                "mounts": [
                    {
                        "type": m.get("Type", ""),
                        "source": m.get("Name") or m.get("Source", ""),
                        "destination": m.get("Destination", ""),
                        "rw": m.get("RW", True),
                    }
                    for m in attrs.get("Mounts") or []
                ],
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
    #
    # A project can be several compose files brought up apart under one
    # name (infra, apis, ...). Stopping, starting, restarting and tearing
    # down go by the project's name alone (`-p`), so they act on all of it
    # and no file can get in the way, even one that is gone. Bringing up
    # needs the files: each stack (one set of files) is brought up on its
    # own, in the order it was first made, never merged with the others.
    _BY_NAME = {"start", "stop", "restart", "down"}
    _BY_FILES = {
        "up": [["up", "-d"]],
        "pull": [["pull"]],
        # Newer images, then the containers made again from them.
        "pull_up": [["pull"], ["up", "-d"]],
    }

    async def docker_action_async(
        self, action: str, target_obj: dict, action_type: str
    ) -> str:
        """Runs a docker compose action on a project, or on one of its stacks
        when the target names files. Returns "" or the error."""
        if not isinstance(target_obj, dict) or not target_obj.get("name"):
            return "No compose project given"
        name = target_obj["name"]
        working_dir = target_obj.get("working_dir") or None
        files = target_obj.get("files")

        try:
            if action in self._BY_NAME:
                if files:
                    return await self._stack_by_name(action, target_obj)
                # From / so no compose file in a folder is read along.
                return await _compose(["-p", name, action], "/")

            steps = self._BY_FILES.get(action)
            if steps is None:
                return f"Unknown compose action: {action}"

            if files:
                stacks = [(files, target_obj.get("container_ids") or [])]
            else:
                stacks = [
                    (st["files"], st["containers"])
                    for st in target_obj.get("stacks") or []
                ] or [(target_obj.get("config_files") or [], [])]
            errors = []
            for stack_files, ids in stacks:
                missing = [f for f in stack_files if not os.path.exists(f)]
                if missing:
                    # Without its files a stack can't be made again, but the
                    # containers it made can still start as they are.
                    if action == "up" and ids:
                        error = await self._stack_by_name(
                            "start", {"container_ids": ids}
                        )
                    else:
                        error = f"{os.path.basename(missing[0])} no longer exists"
                    if error:
                        errors.append(error)
                    continue
                base = ["-p", name]
                for f in stack_files:
                    base.extend(["-f", f])
                for args in steps:
                    error = await _compose(base + args, working_dir)
                    if error:
                        errors.append(error)
                        break
            return "; ".join(errors)
        except Exception as e:
            logger.error("docker_action_async [%s] failed: %s", action, e)
            return error_text(e)

    async def _stack_by_name(self, action: str, target_obj: dict) -> str:
        """Start, stop or restart one stack: its own containers, by id, so it
        works when its files are gone. Down is for the whole project."""
        if action == "down":
            return "Tear down works on the whole project"
        ids = target_obj.get("container_ids") or []
        if not ids:
            return "No containers in this stack"

        def run():
            client = self._client()
            for cid in ids:
                c = client.containers.get(cid)
                getattr(c, action)()

        try:
            await asyncio.to_thread(run)
            return ""
        except Exception as e:
            return error_text(e)


async def _compose(args: list[str], cwd) -> str:
    proc = await asyncio.create_subprocess_exec(
        "docker",
        "compose",
        *args,
        cwd=cwd,
        stdout=asyncio.subprocess.DEVNULL,
        stderr=asyncio.subprocess.PIPE,
    )
    _, stderr = await proc.communicate()
    if proc.returncode != 0:
        text = stderr.decode("utf-8", errors="replace")
        logger.error("docker compose %s failed: %s", " ".join(args), text)
        return _last_line(text) or f"docker compose {args[-1]} failed"
    return ""


def _stacks(containers: list[dict]) -> list[dict]:
    """A project's containers by the compose files they came from, oldest
    first: the order they were brought up in."""
    by_files: dict[str, dict] = {}
    for c in containers:
        key = c.get("configFiles", "")
        st = by_files.get(key)
        if st is None:
            files = [f.strip() for f in key.split(",") if f.strip()]
            st = by_files[key] = {
                "key": key,
                "files": files,
                "missing": [f for f in files if not os.path.exists(f)],
                "containers": [],
                "created": c.get("created", 0),
            }
        st["containers"].append(c["id"])
        st["created"] = min(st["created"], c.get("created", 0))
    return sorted(by_files.values(), key=lambda st: (st["created"], st["key"]))


def _health(status_text: str) -> str:
    """healthy, unhealthy or starting, from the list's status text; "" for a
    container without a health check."""
    if "(healthy)" in status_text:
        return "healthy"
    if "(unhealthy)" in status_text:
        return "unhealthy"
    if "(health: starting)" in status_text:
        return "starting"
    return ""


def _published_ports(ports: list) -> list[dict]:
    """The ports published on the host, once each: Docker lists a port for
    IPv4 and again for IPv6."""
    seen = set()
    out = []
    for p in ports:
        public = p.get("PublicPort")
        if not public:
            continue
        key = (public, p.get("PrivatePort"), p.get("Type", "tcp"))
        if key in seen:
            continue
        seen.add(key)
        out.append(
            {
                "public": public,
                "private": p.get("PrivatePort"),
                "type": p.get("Type", "tcp"),
                "ip": p.get("IP", ""),
            }
        )
    out.sort(key=lambda p: p["public"])
    return out


def _inspect_ports(ports: dict) -> list[dict]:
    """Inspect's {"80/tcp": [{"HostIp", "HostPort"}, ...] | None} as the
    list's shape; an exposed port that isn't published has public 0."""
    seen = set()
    out = []
    for spec, bindings in ports.items():
        private, _, proto = spec.partition("/")
        for b in bindings or [{}]:
            public = int(b.get("HostPort") or 0)
            key = (public, private, proto)
            if key in seen:
                continue
            seen.add(key)
            out.append(
                {
                    "public": public,
                    "private": int(private) if private.isdigit() else private,
                    "type": proto or "tcp",
                    "ip": b.get("HostIp", ""),
                }
            )
    out.sort(key=lambda p: (p["public"] == 0, p["public"], str(p["private"])))
    return out


def _human_size(n: float) -> str:
    for unit in ("B", "KB", "MB", "GB"):
        if n < 1000 or unit == "GB":
            return f"{n:.0f} {unit}" if unit in ("B", "KB") else f"{n:.1f} {unit}"
        n /= 1000
    return f"{n:.1f} GB"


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
