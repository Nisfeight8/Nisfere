-- What starts here also starts with nisfere-wm: templates/nisfere-wm.toml.template
-- has the same list, so change both.
hl.on("hyprland.start", function()
    -- ── Environment propagation — needed for XDG portals/dbus-aware
    -- services to correctly see WAYLAND_DISPLAY/XDG_CURRENT_DESKTOP ──
    hl.exec_cmd("systemctl --user import-environment WAYLAND_DISPLAY XDG_CURRENT_DESKTOP")
    hl.exec_cmd("dbus-update-activation-environment --systemd WAYLAND_DISPLAY XDG_CURRENT_DESKTOP")

    -- ── Portals ──────────────────────────────────────────────────────
    -- Idle, lock before sleep and suspend are the shell's own now
    -- (shell/services/IdleService.qml, LockGuard.qml): no hypridle.
    hl.exec_cmd("/usr/lib/xdg-desktop-portal-hyprland")
    hl.exec_cmd("/usr/lib/xdg-desktop-portal-gtk")
    hl.exec_cmd("/usr/lib/xdg-desktop-portal --replace")

    -- The polkit agent (the password prompt for pkexec and the like) is the
    -- shell's own now (shell/modules/PolkitDialog): no polkit-kde-agent.

    -- ── Wallpaper daemon (awww) ──────────────────────────────────────
    -- NOTE: awww recently DROPPED the `init` subcommand entirely (a
    -- breaking change) — you don't call anything to "restore" the
    -- wallpaper manually anymore. Per the official man page, the
    -- DAEMON ITSELF automatically restores the last-used wallpaper
    -- (cached under ~/.cache/awww) as soon as a monitor connects —
    -- starting awww-daemon is the only step needed.
    hl.exec_cmd("awww-daemon")

    -- ── Clipboard history — separate text/image watchers ──────────────────────────────
    hl.exec_cmd("wl-paste --type text --watch cliphist store")
    hl.exec_cmd("wl-paste --type image --watch cliphist store")

    -- ── Bluetooth media buttons -> MPRIS ─────────────────────
    hl.exec_cmd("mpris-proxy")

    -- ── Housekeeping — auto-empty trash older than 30 days ───────────
    hl.exec_cmd("trash-empty 30")

    -- ── Daemon + shell ──────────────────────────────────────────
    -- Again, if it runs: it is to know this session, and the commands here
    -- don't wait for each other.
    hl.exec_cmd("systemctl --user import-environment WAYLAND_DISPLAY XDG_CURRENT_DESKTOP; systemctl --user restart nisfere-daemon")
    -- MALLOC_CONF: quickshell uses jemalloc, whose defaults keep a lot of
    -- freed memory around (one set of arenas per CPU core). Fewer arenas
    -- and a faster purge return it to the system.
    hl.exec_cmd("MALLOC_CONF=narenas:2,dirty_decay_ms:1000,muzzy_decay_ms:0,background_thread:true quickshell > ~/.cache/nisfere/quickshell.log 2>&1")
end)