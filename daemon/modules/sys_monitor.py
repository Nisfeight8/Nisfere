import os
import time

import psutil

# Module-level state for network delta calculation
_prev_net_bytes: dict[str, tuple[int, int]] | None = None  # {name: (recv, sent)}
_prev_net_time: float | None = None


def _format_speed(bps: float) -> str:
    if bps < 1024:
        return f"{bps:.0f} B/s"
    if bps < 1024 * 1024:
        return f"{bps / 1024:.1f} KB/s"
    return f"{bps / (1024 * 1024):.1f} MB/s"


def get_cpu_temp() -> str:
    if not hasattr(psutil, "sensors_temperatures"):
        return "N/A"
    temperatures = psutil.sensors_temperatures()
    for name in ("coretemp", "k10temp", "zenpower"):
        sensors = temperatures.get(name, [])
        if sensors:
            return f"{int(sensors[0].current)}°C"
    return "N/A"


def _read_net_bytes() -> dict[str, tuple[int, int]]:
    """Counters of the real network cards (Wi-Fi, Ethernet, USB tethering).
    The virtual ones (loopback, Docker, VPN) only carry local traffic, or
    traffic that a real card counts as well."""
    counters = psutil.net_io_counters(pernic=True)
    real = {n for n in counters if os.path.exists(f"/sys/class/net/{n}/device")}
    # Without any real card (e.g. in a container) count all but loopback.
    names = real or counters.keys() - {"lo"}
    return {n: (counters[n].bytes_recv, counters[n].bytes_sent) for n in names}


async def get_system_stats() -> dict:
    global _prev_net_bytes, _prev_net_time

    # ── CPU ───────────────────────────────────────────────────────
    cpu_usage = psutil.cpu_percent(interval=None) / 100.0

    # ── RAM ───────────────────────────────────────────────────────
    mem = psutil.virtual_memory()
    ram_used_gib = (mem.total - mem.available) / (1024**3)
    ram_total_gib = mem.total / (1024**3)

    # ── Disk ──────────────────────────────────────────────────────
    disk = psutil.disk_usage("/")
    disk_used_gb = disk.used / (1024**3)
    disk_total_gb = disk.total / (1024**3)

    # ── Network speed (bytes delta / elapsed time) ────────────────
    net = _read_net_bytes()
    now = time.monotonic()
    dl_bytes = ul_bytes = 0
    dl_bps = ul_bps = 0.0

    if _prev_net_bytes is not None and _prev_net_time is not None:
        elapsed = now - _prev_net_time
        # Per card: one that just appeared has no previous value to compare
        # with, and one that was reset starts again from zero.
        for name, (recv, sent) in net.items():
            if name in _prev_net_bytes:
                prev_recv, prev_sent = _prev_net_bytes[name]
                dl_bytes += max(0, recv - prev_recv)
                ul_bytes += max(0, sent - prev_sent)
        if elapsed > 0:
            dl_bps = dl_bytes / elapsed
            ul_bps = ul_bytes / elapsed

    _prev_net_bytes = net
    _prev_net_time = now

    return {
        "type": "sys_stats",
        "payload": {
            # CPU
            "cpuUsage": cpu_usage,
            "cpuTempText": get_cpu_temp(),
            # RAM
            "ramUsage": mem.percent / 100.0,
            "ramUsedText": f"{ram_used_gib:.1f}GiB",
            "ramTotalText": f"{ram_total_gib:.1f}GiB",
            # Disk
            "diskUsage": f"{int(disk.percent)}%",
            "diskUsedText": f"{disk_used_gb:.1f}G",
            "diskTotalText": f"{disk_total_gb:.1f}G",
            # Network
            "netDownText": _format_speed(dl_bps),
            "netUpText": _format_speed(ul_bps),
            # Megabits per second, unlike the texts above
            "netDownMbps": round(dl_bps * 8 / 1e6, 2),
            "netUpMbps": round(ul_bps * 8 / 1e6, 2),
            # Bytes since the previous message
            "netDownBytes": dl_bytes,
            "netUpBytes": ul_bytes,
        },
    }
