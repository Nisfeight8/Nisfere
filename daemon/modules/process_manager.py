"""
process_manager.py — process listing for the System Monitor tool.

Everything else the System Monitor UI needs (overall CPU%, RAM%, uptime,
username, distro name) already exists via SystemInfo/SystemStatsService.
This module's only job is the per-process breakdown.
"""

import asyncio
import logging
import os
import time
from dataclasses import dataclass

import psutil

logger = logging.getLogger(__name__)

_current_uid = os.getuid()
_TICKS_PER_SECOND = os.sysconf("SC_CLK_TCK")
_PAGE_BYTES = os.sysconf("SC_PAGE_SIZE")

# CPU usage is the difference between two samples. If the previous one is
# missing or older than this (the tool was just opened, or the refresh was
# paused), take two quick ones instead of showing the average since then.
_MAX_SAMPLE_AGE_SECONDS = 20.0
_QUICK_SAMPLE_SECONDS = 0.5


@dataclass
class _Process:
    # PIDs get reused, so a PID is the same process only if this matches too.
    start_time: int
    comm: str
    name: str
    is_system: bool
    cpu_ticks: int
    rss_bytes: int
    cpu_percent: float = 0.0


_tracked: dict[int, _Process] = {}
_last_sample: float | None = None  # time.monotonic()

# The state above belongs to one request at a time.
_lock = asyncio.Lock()


def _read_process(pid: int) -> _Process:
    """One read of /proc/<pid>/stat has everything that changes. psutil would
    need several reads per process to get the same."""
    with open(f"/proc/{pid}/stat", "rb") as f:
        stat = f.read().decode(errors="replace")
    # The name is in parentheses and may itself contain spaces and ")".
    comm = stat[stat.index("(") + 1 : stat.rindex(")")]
    # Starts at field 3 of proc_pid_stat(5), so field N is fields[N - 3].
    fields = stat[stat.rindex(")") + 2 :].split()
    start_time = int(fields[22 - 3])

    old = _tracked.get(pid)
    if old and old.start_time == start_time and old.comm == comm:
        name, is_system = old.name, old.is_system
    else:
        proc = psutil.Process(pid)
        # The kernel cuts names at 15 characters, psutil finds the rest.
        name = proc.name()
        is_system = proc.uids().real != _current_uid

    return _Process(
        start_time=start_time,
        comm=comm,
        name=name,
        is_system=is_system,
        cpu_ticks=int(fields[14 - 3]) + int(fields[15 - 3]),
        rss_bytes=int(fields[24 - 3]) * _PAGE_BYTES,
    )


def _sample() -> None:
    global _tracked, _last_sample

    now = time.monotonic()
    elapsed = now - _last_sample if _last_sample is not None else 0.0
    current: dict[int, _Process] = {}

    for entry in os.listdir("/proc"):
        if not entry.isdigit():
            continue
        pid = int(entry)
        try:
            process = _read_process(pid)
        except (OSError, ValueError, psutil.Error):
            continue  # Ended meanwhile
        old = _tracked.get(pid)
        if old and old.start_time == process.start_time and elapsed > 0:
            seconds = (process.cpu_ticks - old.cpu_ticks) / _TICKS_PER_SECOND
            process.cpu_percent = max(0.0, seconds / elapsed * 100)
        current[pid] = process

    _tracked = current
    _last_sample = now


def list_processes() -> list[dict]:
    """All processes, heaviest first. Blocks, so call it in a thread."""
    age = time.monotonic() - _last_sample if _last_sample is not None else None
    if age is None or age > _MAX_SAMPLE_AGE_SECONDS:
        _sample()
        time.sleep(_QUICK_SAMPLE_SECONDS)
    _sample()

    results = [
        {
            "pid": pid,
            "name": p.name,
            "cpuPercent": round(p.cpu_percent, 1),
            "memMb": round(p.rss_bytes / (1024 * 1024), 1),
            "isSystem": p.is_system,
        }
        for pid, p in _tracked.items()
        # Idle kernel threads: a couple of hundred rows of zeros.
        if p.rss_bytes > 0 or p.cpu_percent >= 0.05
    ]
    results.sort(key=lambda p: p["memMb"], reverse=True)
    return results


async def handle_command(action: str, payload: dict, sock) -> None:
    match action:
        case "get_processes":
            async with _lock:
                processes = await asyncio.to_thread(list_processes)
            await sock.send(
                {
                    "type": "process_list",
                    "payload": {
                        "processes": processes,
                        "count": len(processes),
                    },
                }
            )

        case _:
            logger.warning("Unknown process action: '%s'", action)
