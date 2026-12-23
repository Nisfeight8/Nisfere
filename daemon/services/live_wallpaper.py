"""
LiveWallpaper — videos as wallpapers, played by mpvpaper.

Everything else in Nisfere sees a picture: a still frame of the video is
what colors are taken from, what awww shows under the video, what the lock
screen and the desktop clock look at. Only playing it is done here.

A video much bigger than the screen costs far more to play (a 4K video took
four times the power of the same one made 1080p), so it is made to fit the
screen once, on the graphics card when it can, and kept in the cache.

mpvpaper runs on its own, so a crash there only loses the video. Pausing it
while it can't be seen is the shell's work: it knows when the wallpaper is
covered, and talks to mpv through `socket_path`.
"""

import hashlib
import json
import logging
import os
import shutil
import signal
import socket
import subprocess
import threading
import time
from pathlib import Path

logger = logging.getLogger(__name__)

VIDEO_EXTENSIONS = {".mp4", ".webm", ".mkv", ".mov", ".m4v"}

# Where the shell finds mpv, to pause it.
SOCKET_NAME = "nisfere-mpv.sock"

_THUMB_WIDTH = 480
# A video this close to the screen size is played as it is.
_SIZE_SLACK = 1.1
_FFMPEG_TIMEOUT = 600
_VAAPI_DEVICE = "/dev/dri/renderD128"
# How long a stopping video may take to show the frame under it.
_SETTLE_SECONDS = 0.5


# What a video in a theme from someone else may be. Read by its first bytes
# and then only by that one demuxer: ffmpeg's guessing would also open
# playlists, and those can point anywhere.
_CONTAINERS = (
    (4, b"ftyp", "mov", ".mp4"),
    (0, b"\x1a\x45\xdf\xa3", "matroska", ".mkv"),
)
_CODECS = {"h264", "hevc", "vp8", "vp9", "av1"}
_MAX_VIDEO_SIDE = 7680


def check_video(path: Path) -> str:
    """Returns the suffix for what the video really is, or raises
    ValueError. For files that come from strangers."""
    with open(path, "rb") as f:
        head = f.read(8)
    container = next((c for c in _CONTAINERS if head[c[0]:c[0] + len(c[1])] == c[1]), None)
    if not container:
        raise ValueError("The video in the theme is not an mp4, mkv or webm")
    _, _, demuxer, suffix = container
    try:
        out = subprocess.run(
            [
                "ffprobe", "-v", "error", "-f", demuxer, "-protocol_whitelist", "file",
                "-select_streams", "v:0", "-show_entries", "stream=codec_name,width,height",
                "-of", "json", f"file:{path}",
            ],
            capture_output=True, check=True, timeout=30,
        ).stdout
        stream = json.loads(out)["streams"][0]
        width, height = int(stream["width"]), int(stream["height"])
        codec = stream["codec_name"]
    except FileNotFoundError:
        raise ValueError("Video themes need ffmpeg") from None
    except (OSError, subprocess.SubprocessError, ValueError, KeyError, IndexError, TypeError) as e:
        raise ValueError("The video in the theme is damaged") from e
    if codec not in _CODECS:
        raise ValueError(f"The video in the theme uses a format that isn't supported ({codec:.20})")
    if not (0 < width <= _MAX_VIDEO_SIDE and 0 < height <= _MAX_VIDEO_SIDE):
        raise ValueError("The video in the theme is too big")
    if suffix == ".mkv" and codec in ("vp8", "vp9", "av1"):
        suffix = ".webm"
    return suffix


def is_video(path: str) -> bool:
    return Path(path).suffix.lower() in VIDEO_EXTENSIONS


class LiveWallpaper:
    def __init__(self, cache_dir: Path):
        self.dir = cache_dir / "live"
        runtime = os.environ.get("XDG_RUNTIME_DIR") or "/tmp"
        self.socket_path = str(Path(runtime) / SOCKET_NAME)
        self._pid_path = self.dir / "mpvpaper.pid"
        self._playing = ""
        # The video it was made from, "" when not known (after a restart).
        self.source = ""
        # Started by this daemon, so it can be waited for when it ends.
        self._process: subprocess.Popen | None = None
        # Where the still is taken from, by file: where a video starts and
        # where it goes back to before it stops.
        self._still_times: dict[str, float] = {}
        # Stopped by requests and by the background job.
        self._lock = threading.RLock()
        # Already back on its still, about to stop.
        self._settled = False

    @staticmethod
    def available() -> bool:
        return shutil.which("mpvpaper") is not None and shutil.which("ffmpeg") is not None

    # ── Pictures of a video ──────────────────────────────────────────────

    def thumbnail(self, video: str) -> str:
        """A small frame for the wallpaper picker, "" if there is none."""
        target = self.dir / "thumbs" / f"{self._key(video)}.jpg"
        if not target.exists():
            self._frame(video, target, f"scale={_THUMB_WIDTH}:-2")
        return str(target) if target.exists() else ""

    def still(self, video: str, size: tuple[int, int]) -> str:
        """A frame the size of the screen, cut the way it will be shown:
        what colors are taken from and what is under the video."""
        w, h = size
        target = self.dir / self._key(video) / f"still-{w}x{h}.jpg"
        if not target.exists():
            cover = f"scale={w}:{h}:force_original_aspect_ratio=increase,crop={w}:{h}"
            self._frame(video, target, cover)
        if not target.exists():
            raise ValueError(f"Cannot read the video: {video}")
        return str(target)

    def _still_time(self, video: str) -> float:
        if video not in self._still_times:
            # Not the very first frame, which is often black; half way
            # through a short loop.
            self._still_times[video] = min(1.0, self._probe(video).get("duration", 0) / 2)
        return self._still_times[video]

    def _frame(self, video: str, target: Path, scale: str) -> None:
        at = self._still_time(video)
        target.parent.mkdir(parents=True, exist_ok=True)
        tmp = target.with_name(target.stem + ".tmp" + target.suffix)
        self._ffmpeg(
            ["-ss", f"{at:.2f}", "-i", video, "-frames:v", "1", "-vf", scale, "-q:v", "3", str(tmp)]
        )
        if tmp.exists():
            os.replace(tmp, target)

    # ── Made to fit the screen ───────────────────────────────────────────

    def prepare(self, video: str, size: tuple[int, int], fps: int) -> str:
        """The file to play: the video itself if it already fits the screen
        and the frame rate, or a copy made to fit, kept in the cache."""
        info = self._probe(video)
        w, h, rate = info.get("width", 0), info.get("height", 0), info.get("fps", 0)
        if not w or not h:
            raise ValueError(f"Cannot read the video: {video}")
        # Fill the screen the way mpv will: the side that runs short sets it.
        scale = max(size[0] / w, size[1] / h)
        fits = scale * _SIZE_SLACK >= 1
        if fits and rate <= fps + 1:
            return video

        out_w, out_h = (w, h) if fits else (_even(w * scale), _even(h * scale))
        target = self.dir / self._key(video) / f"{out_w}x{out_h}-{fps}.mp4"
        if target.exists():
            return str(target)

        target.parent.mkdir(parents=True, exist_ok=True)
        tmp = target.with_name(target.stem + ".tmp.mp4")
        started = time.monotonic()
        rate_filter = f"fps={fps}," if rate > fps + 1 else ""
        on_card = self._ffmpeg(
            [
                "-hwaccel", "vaapi", "-hwaccel_output_format", "vaapi",
                "-vaapi_device", _VAAPI_DEVICE, "-i", video, "-an",
                "-vf", f"{rate_filter}scale_vaapi=w={out_w}:h={out_h}",
                "-c:v", "h264_vaapi", "-qp", "23", str(tmp),
            ]
        )
        if not on_card:
            logger.info("Could not convert %s on the graphics card, using the processor", video)
            self._ffmpeg(
                [
                    "-i", video, "-an",
                    "-vf", f"{rate_filter}scale={out_w}:{out_h}",
                    "-c:v", "libx264", "-preset", "veryfast", "-crf", "23", str(tmp),
                ]
            )
        if not tmp.exists() or tmp.stat().st_size == 0:
            tmp.unlink(missing_ok=True)
            raise ValueError(f"Cannot convert the video: {video}")
        os.replace(tmp, target)
        logger.info(
            "Made %s fit the screen (%dx%d, %d fps) in %.0fs",
            Path(video).name, out_w, out_h, fps, time.monotonic() - started,
        )
        return str(target)

    # ── Playing ──────────────────────────────────────────────────────────

    def plays(self, path: str) -> bool:
        pid = self._running_pid()
        return bool(pid) and (path == self._playing or _plays(pid, path))

    def play(self, path: str, source: str) -> None:
        with self._lock:
            self._play(path, source)

    def _play(self, path: str, source: str) -> None:
        if self.plays(path):
            # Already on: also one left by the daemon before a restart.
            self._playing = path
            self.source = source
            return
        self._stop()
        options = " ".join(
            [
                "no-audio",
                "loop",
                "hwdec=auto-safe",
                # Fill the screen, cut like the still under it, and from
                # that frame on: it takes over from the still unseen.
                "panscan=1.0",
                f"start={self._still_time(path):.3f}",
                f"input-ipc-server={self.socket_path}",
            ]
        )
        self.dir.mkdir(parents=True, exist_ok=True)
        process = subprocess.Popen(
            ["mpvpaper", "-o", options, "ALL", path],
            stdin=subprocess.DEVNULL,
            stdout=subprocess.DEVNULL,
            stderr=subprocess.DEVNULL,
            # Its own process group: not stopped by a Ctrl+C meant for the
            # daemon, and stopped as a whole below.
            start_new_session=True,
        )
        self._settled = False
        self._pid_path.write_text(str(process.pid))
        self._process = process
        self._playing = path
        self.source = source
        logger.info("Playing %s", Path(path).name)

    def stop(self) -> None:
        with self._lock:
            self._stop()

    def settle(self) -> None:
        """Back to the frame the still under it shows, paused: then its
        going isn't seen. For a stop that comes a moment later."""
        with self._lock:
            if self._running_pid() and self._playing and not self._settled:
                self._settle(self._still_time(self._playing))
                self._settled = True

    def _stop(self) -> None:
        pid = self._running_pid()
        if pid and self._playing and not self._settled:
            self._settle(self._still_time(self._playing))
        self._settled = False
        process, self._process = self._process, None
        self._playing = ""
        self.source = ""
        self._pid_path.unlink(missing_ok=True)
        if pid:
            try:
                os.killpg(pid, signal.SIGTERM)
                if not _ended(pid, process):
                    # It sometimes ignores the first, when its screen is gone.
                    os.killpg(pid, signal.SIGKILL)
                    _ended(pid, process)
            except ProcessLookupError:
                pass
            logger.info("Stopped the video wallpaper")
        elif process:
            # Ended on its own: only collected.
            process.poll()

    def _settle(self, at: float) -> None:
        commands = [["set_property", "pause", True], ["seek", at, "absolute+exact"]]
        deadline = time.monotonic() + _SETTLE_SECONDS
        try:
            with socket.socket(socket.AF_UNIX) as s:
                s.settimeout(_SETTLE_SECONDS)
                s.connect(self.socket_path)
                s.sendall(b"".join(json.dumps({"command": c}).encode() + b"\n" for c in commands))
                # Sent once the frame from the seek is shown.
                received = b""
                while b'"playback-restart"' not in received:
                    s.settimeout(max(0.01, deadline - time.monotonic()))
                    chunk = s.recv(4096)
                    if not chunk:
                        return
                    received += chunk
            # On the screen too, a frame later.
            time.sleep(0.04)
        except OSError as e:  # timeouts too: it only looks less smooth
            logger.debug("The video didn't go back to its still: %s", e)

    def _running_pid(self) -> int:
        """The mpvpaper started here, also by a daemon that ran before."""
        try:
            pid = int(self._pid_path.read_text())
            cmdline = Path(f"/proc/{pid}/cmdline").read_bytes()
        except (OSError, ValueError):
            return 0
        return pid if cmdline.startswith(b"mpvpaper\0") else 0

    # ── Helpers ──────────────────────────────────────────────────────────

    def _key(self, video: str) -> str:
        """Changes when the file does, so an edited video is read again.
        Not when it's moved: a theme's video is, when the theme is deleted."""
        path = Path(video).expanduser().resolve()
        stat = path.stat()
        return hashlib.sha1(
            f"{path.name}|{stat.st_size}|{stat.st_mtime_ns}".encode()
        ).hexdigest()[:16]

    @staticmethod
    def _probe(video: str) -> dict:
        try:
            out = subprocess.run(
                [
                    "ffprobe", "-v", "error", "-select_streams", "v:0",
                    "-show_entries", "stream=width,height,avg_frame_rate:format=duration",
                    "-of", "json", video,
                ],
                capture_output=True, check=True, timeout=30,
            ).stdout
            data = json.loads(out)
            stream = data["streams"][0]
            num, _, den = stream.get("avg_frame_rate", "0/1").partition("/")
            return {
                "width": int(stream.get("width", 0)),
                "height": int(stream.get("height", 0)),
                "fps": float(num) / float(den or 1) if float(den or 1) else 0,
                "duration": float(data.get("format", {}).get("duration", 0)),
            }
        except (OSError, subprocess.SubprocessError, ValueError, KeyError, IndexError) as e:
            logger.warning("Cannot read %s: %s", video, e)
            return {}

    @staticmethod
    def _ffmpeg(args: list[str]) -> bool:
        try:
            subprocess.run(
                ["ffmpeg", "-v", "error", "-y", "-nostdin", *args],
                capture_output=True, check=True, timeout=_FFMPEG_TIMEOUT,
            )
            return True
        except subprocess.CalledProcessError as e:
            logger.debug("ffmpeg failed: %s", e.stderr.decode(errors="replace")[-500:])
        except (OSError, subprocess.SubprocessError) as e:
            logger.warning("ffmpeg failed: %s", e)
        return False


def _even(value: float) -> int:
    # Video encoders want even sizes.
    return max(2, int(round(value / 2)) * 2)


def _plays(pid: int, path: str) -> bool:
    try:
        return Path(f"/proc/{pid}/cmdline").read_bytes().split(b"\0")[-2] == path.encode()
    except (OSError, IndexError):
        return False


def _ended(pid: int, process: subprocess.Popen | None) -> bool:
    """Waits a second for it to end. One started by an earlier daemon is
    not a child of this one, so it can only be looked for."""
    if process and process.pid == pid:
        try:
            process.wait(timeout=1)
            return True
        except subprocess.TimeoutExpired:
            return False
    for _ in range(20):
        time.sleep(0.05)
        try:
            os.kill(pid, 0)
        except ProcessLookupError:
            return True
    return False
