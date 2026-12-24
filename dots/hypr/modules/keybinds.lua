-- ~/.config/hypr/keybinds.lua

local mainMod = "SUPER"
local terminal = "alacritty"
local fileManager = "thunar"
local vars = require("modules.variables")

-- Each bind's description ("Group: what it does") is what the shell's
-- shortcut list shows (SUPER + /), grouped by the part before the colon.
-- A bind without one is listed under "Other".

-- What SUPER + J does in each window layout (Settings > Hyprland).
local layoutAction = ({
    dwindle   = "togglesplit",      -- side by side or stacked
    master    = "orientationcycle", -- the big window on the next side
    scrolling = "colresize +conf",  -- the next column width
    monocle   = "cyclenext",        -- the next window
})[vars.windowLayout] or "togglesplit"

-- ═══════════════════════════════════════════════════════════════════
-- CORE WINDOW / SESSION
-- ═══════════════════════════════════════════════════════════════════

hl.bind(mainMod .. " + Return", hl.dsp.exec_cmd(terminal), { description = "Apps: Terminal" })  -- open terminal
hl.bind(mainMod .. " + Q",      hl.dsp.window.close(), { description = "Windows: Close" })  -- close active window
hl.bind(mainMod .. " + E",      hl.dsp.exec_cmd(fileManager), { description = "Apps: File manager" })  -- open file manager
hl.bind(mainMod .. " + F",      hl.dsp.window.fullscreen({ mode = "fullscreen" }), { description = "Windows: Fullscreen" })  -- toggle fullscreen
hl.bind(mainMod .. " + SHIFT + F", hl.dsp.window.fullscreen({ mode = "maximized" }), { description = "Windows: Maximize" }) -- toggle maximize (keeps bar and gaps)
hl.bind(mainMod .. " + J",      hl.dsp.layout(layoutAction), { description = "Windows: Rearrange (split, side, width)" })  -- rearrange, in the way the layout has for it
hl.bind(mainMod .. " + SHIFT + T", hl.dsp.window.pin(), { description = "Windows: Pin on every workspace" })  -- pin the active floating window on all workspaces
hl.bind(mainMod .. " + V",      hl.dsp.window.float(), { description = "Windows: Float" })  -- toggle floating state
hl.bind(mainMod .. " + C",      hl.dsp.window.center(), { description = "Windows: Center" })  -- center the active floating window on screen
hl.bind(mainMod .. " + B",      hl.dsp.exec_cmd("firefox"), { description = "Apps: Browser" })  -- open browser

-- Focus the next window in the workspace, raising it if it's floating.
hl.bind("ALT + Tab", function()
    hl.dispatch(hl.dsp.window.cycle_next())
    hl.dispatch(hl.dsp.window.bring_to_top())
end, { description = "Windows: Next window" })

-- Pseudo-tiling (dwindle-only): keeps the window's set size instead of
-- filling its tile slot. Uncomment if you want a dedicated key for it.
-- hl.bind(mainMod .. " + P", hl.dsp.window.pseudo())

-- ═══════════════════════════════════════════════════════════════════
-- SHELL (Quickshell IPC panels)
-- ═══════════════════════════════════════════════════════════════════

-- Tap SUPER alone (press+release, no other key) to open the launcher.
hl.bind(mainMod .. " + SUPER_L", hl.dsp.exec_cmd("qs ipc call launcher toggle"), { release = true, description = "Shell: Launcher (tap Super)" })

hl.bind(mainMod .. " + X",           hl.dsp.exec_cmd("qs ipc call powermenu toggle"), { description = "Shell: Power menu" })  -- power menu
hl.bind(mainMod .. " + T",           hl.dsp.exec_cmd("qs ipc call search toggle looks"), { description = "Look: Themes" })  -- themes
hl.bind(mainMod .. " + M",           hl.dsp.exec_cmd("qs ipc call search toggle colors"), { description = "Look: Color schemes" })  -- color schemes
hl.bind(mainMod .. " + SPACE",       hl.dsp.exec_cmd("qs ipc call tool toggle settings"), { description = "Shell: Settings" })  -- settings
hl.bind(mainMod .. " + I",           hl.dsp.exec_cmd("qs ipc call tool toggle settings"), { description = "Shell: Settings" })  -- settings (secondary key)
hl.bind("CTRL + SHIFT + Escape",     hl.dsp.exec_cmd("qs ipc call tool toggle sysmon"), { description = "Tools: System monitor" })  -- system monitor
hl.bind(mainMod .. " + Y",           hl.dsp.exec_cmd("qs ipc call search toggle style"), { description = "Look: Shell style" })  -- shell style picker
hl.bind(mainMod .. " + SHIFT + Y",   hl.dsp.exec_cmd("qs ipc call style next"), { description = "Look: Next shell style" })  -- next shell style
hl.bind(mainMod .. " + SHIFT + B",   hl.dsp.exec_cmd("qs ipc call bar toggleFloating"), { description = "Look: Floating bar on/off" })  -- floating bar on/off
hl.bind(mainMod .. " + D",           hl.dsp.exec_cmd("qs ipc call dashboard toggle"), { description = "Shell: Dashboard" })  -- dashboard
hl.bind(mainMod .. " + N",           hl.dsp.exec_cmd("qs ipc call controlcenter toggle"), { description = "Shell: Control center" })  -- control center
hl.bind(mainMod .. " + W",           hl.dsp.exec_cmd("qs ipc call search toggle wallpapers"), { description = "Look: Wallpapers" })  -- wallpaper picker
hl.bind(mainMod .. " + SHIFT + W",   hl.dsp.exec_cmd("qs ipc call desktop toggle"), { description = "Look: Move the desktop widgets" })  -- move the desktop widgets around
hl.bind(mainMod .. " + L",           hl.dsp.exec_cmd("qs ipc call nisfere-lock trigger"), { description = "Shell: Lock" })  -- lock screen
hl.bind(mainMod .. " + SHIFT + L",   hl.dsp.exec_cmd("systemctl suspend"), { locked = true, description = "Shell: Suspend" })  -- suspend directly
hl.bind(mainMod .. " + SHIFT + V",   hl.dsp.exec_cmd("qs ipc call search toggle clipboard"), { description = "Tools: Clipboard" })  -- clipboard manager
hl.bind(mainMod .. " + semicolon",   hl.dsp.exec_cmd("qs ipc call search toggle emoji"), { description = "Tools: Emoji" })  -- emoji picker
hl.bind(mainMod .. " + P",           hl.dsp.exec_cmd("qs ipc call tool toggle screenshot"), { description = "Tools: Screenshot" })  -- screenshot tool
hl.bind(mainMod .. " + SHIFT + P",   hl.dsp.exec_cmd("qs ipc call tool toggle record"), { description = "Tools: Screen recorder" })  -- screen recorder
hl.bind("Print",                     hl.dsp.exec_cmd("qs ipc call tool toggle screenshot"), { description = "Tools: Screenshot" })  -- screenshot tool (secondary key)
hl.bind(mainMod .. " + A",           hl.dsp.exec_cmd("qs ipc call search toggle files"), { description = "Tools: File search" })  -- file search
hl.bind(mainMod .. " + SHIFT + D",   hl.dsp.exec_cmd("qs ipc call tool toggle docker"), { description = "Tools: Docker" })  -- docker manager
hl.bind(mainMod .. " + SHIFT + G",   hl.dsp.exec_cmd("qs ipc call search toggle git"), { description = "Tools: Git repos" })  -- git repos
hl.bind(mainMod .. " + SHIFT + H",   hl.dsp.exec_cmd("qs ipc call search toggle ssh"), { description = "Tools: SSH servers" })  -- ssh servers
hl.bind(mainMod .. " + grave", hl.dsp.exec_cmd("qs ipc call terminal toggle"), { description = "Shell: Terminal drawer" })  -- terminal
hl.bind(mainMod .. " + slash", hl.dsp.exec_cmd("qs ipc call shortcuts toggle"), { description = "Shell: Shortcuts (this list)" })
 

-- Color picker: grabs a hex color under the cursor, copies it, and
-- shows a notification with the picked value. Does nothing on cancel.
hl.bind(mainMod .. " + SHIFT + C", hl.dsp.exec_cmd(
    "color=$(hyprpicker -f hex); [ -n \"$color\" ] && wl-copy \"$color\" && notify-send 'Color picked' \"$color\" -a color-picker"
), { description = "Tools: Pick a color" })

-- ═══════════════════════════════════════════════════════════════════
-- FOCUS MOVEMENT
-- ═══════════════════════════════════════════════════════════════════

if vars.windowLayout == "monocle" then
    -- The windows are behind each other, there is nothing on the sides.
    hl.bind(mainMod .. " + left",  hl.dsp.layout("cycleprev"), { description = "Windows: Focus" })
    hl.bind(mainMod .. " + right", hl.dsp.layout("cyclenext"), { description = "Windows: Focus" })
else
    hl.bind(mainMod .. " + left",  hl.dsp.focus({ direction = "left" }), { description = "Windows: Focus" })
    hl.bind(mainMod .. " + right", hl.dsp.focus({ direction = "right" }), { description = "Windows: Focus" })
end
hl.bind(mainMod .. " + up",    hl.dsp.focus({ direction = "up" }), { description = "Windows: Focus" })
hl.bind(mainMod .. " + down",  hl.dsp.focus({ direction = "down" }), { description = "Windows: Focus" })

-- ═══════════════════════════════════════════════════════════════════
-- MOVE WINDOW (swap position within the layout) — SHIFT + arrows
-- ═══════════════════════════════════════════════════════════════════

hl.bind(mainMod .. " + SHIFT + left",  hl.dsp.window.move({ direction = "left" }), { description = "Windows: Move" })
hl.bind(mainMod .. " + SHIFT + right", hl.dsp.window.move({ direction = "right" }), { description = "Windows: Move" })
hl.bind(mainMod .. " + SHIFT + up",    hl.dsp.window.move({ direction = "up" }), { description = "Windows: Move" })
hl.bind(mainMod .. " + SHIFT + down",  hl.dsp.window.move({ direction = "down" }), { description = "Windows: Move" })

-- ═══════════════════════════════════════════════════════════════════
-- MOVE WINDOW TO ANOTHER MONITOR — SUPER + CTRL + arrows
-- ═══════════════════════════════════════════════════════════════════

hl.bind(mainMod .. " + CTRL + left",  hl.dsp.window.move({ monitor = "left" }), { description = "Windows: Move to the next monitor" })
hl.bind(mainMod .. " + CTRL + right", hl.dsp.window.move({ monitor = "right" }), { description = "Windows: Move to the next monitor" })
hl.bind(mainMod .. " + CTRL + up",    hl.dsp.window.move({ monitor = "up" }), { description = "Windows: Move to the next monitor" })
hl.bind(mainMod .. " + CTRL + down",  hl.dsp.window.move({ monitor = "down" }), { description = "Windows: Move to the next monitor" })

-- ═══════════════════════════════════════════════════════════════════
-- RESIZE — Minus/Equal (relative resize, repeats while held)
-- ═══════════════════════════════════════════════════════════════════

hl.bind(mainMod .. " + Minus",         hl.dsp.window.resize({ x = -10, y = 0, relative = true }), { repeating = true, description = "Windows: Narrower" })  -- shrink width
hl.bind(mainMod .. " + Equal",         hl.dsp.window.resize({ x = 10,  y = 0, relative = true }), { repeating = true, description = "Windows: Wider" })  -- grow width
hl.bind(mainMod .. " + SHIFT + Minus", hl.dsp.window.resize({ x = 0, y = -10, relative = true }), { repeating = true, description = "Windows: Shorter" })  -- shrink height
hl.bind(mainMod .. " + SHIFT + Equal", hl.dsp.window.resize({ x = 0, y = 10, relative = true }), { repeating = true, description = "Windows: Taller" })  -- grow height

-- ═══════════════════════════════════════════════════════════════════
-- GROUPS (tabbed windows) — auto_group is disabled in group.lua,
-- so windows only join a group through these binds or by dragging.
-- ═══════════════════════════════════════════════════════════════════

hl.bind(mainMod .. " + G",       hl.dsp.group.toggle(), { description = "Groups: Group or ungroup" })  -- make the active window a group / ungroup it
hl.bind(mainMod .. " + comma",   hl.dsp.group.prev(), { description = "Groups: Previous tab" })  -- switch to previous tab in the group
hl.bind(mainMod .. " + period",  hl.dsp.group.next(), { description = "Groups: Next tab" })  -- switch to next tab in the group
hl.bind(mainMod .. " + ALT + G", hl.dsp.window.move({ out_of_group = true }), { description = "Groups: Take the window out" })  -- remove the active window from its group
hl.bind(mainMod .. " + CTRL + G",  hl.dsp.group.lock(), { description = "Groups: Lock" })  -- lock/unlock the group (blocks new windows from joining)

-- ═══════════════════════════════════════════════════════════════════
-- WORKSPACES 1–10 + move window to workspace
-- ═══════════════════════════════════════════════════════════════════

local script_path = "bash $HOME/.config/hypr/scripts/smart_workspace.sh"
local per_mon = vars.workspacesPerMonitor

for i = 1, 10 do
  local key = tostring(i % 10)
  hl.bind(mainMod .. " + " .. key, hl.dsp.exec_cmd(script_path .. " " .. i .. " focus " .. per_mon), { description = "Workspaces: Go to" })
  hl.bind(mainMod .. " + SHIFT + " .. key, hl.dsp.exec_cmd(script_path .. " " .. i .. " movetoworkspace " .. per_mon), { description = "Workspaces: Move the window to" })
  -- Move the window without following it.
  hl.bind(mainMod .. " + ALT + " .. key, hl.dsp.exec_cmd(script_path .. " " .. i .. " movetoworkspacesilent " .. per_mon), { description = "Workspaces: Send the window to" })
end

-- Jump to the next/previous workspace on the current monitor.
hl.bind(mainMod .. " + bracketright", hl.dsp.focus({ workspace = "m+1" }), { description = "Workspaces: Next" })
hl.bind(mainMod .. " + bracketleft",  hl.dsp.focus({ workspace = "m-1" }), { description = "Workspaces: Previous" })

-- Move the active window to the next/previous workspace and follow it.
hl.bind(mainMod .. " + SHIFT + bracketright", hl.dsp.window.move({ workspace = "r+1" }), { description = "Workspaces: Move the window to the next" })
hl.bind(mainMod .. " + SHIFT + bracketleft",  hl.dsp.window.move({ workspace = "r-1" }), { description = "Workspaces: Move the window to the previous" })

-- Workspace overview grid.
hl.bind(mainMod .. " + Tab", hl.dsp.exec_cmd("qs ipc call overview toggle"), { description = "Workspaces: Overview" })

-- ═══════════════════════════════════════════════════════════════════
-- SPECIAL WORKSPACE (scratchpad) — a hidden workspace toggled on any monitor
-- ═══════════════════════════════════════════════════════════════════

hl.bind(mainMod .. " + S",         hl.dsp.workspace.toggle_special("magic"), { description = "Workspaces: Scratchpad" })  -- show/hide the scratchpad
hl.bind(mainMod .. " + SHIFT + S", hl.dsp.window.move({ workspace = "special:magic" }), { description = "Workspaces: Send the window to the scratchpad" })  -- send active window to the scratchpad

-- ═══════════════════════════════════════════════════════════════════
-- SCROLL THROUGH WORKSPACES — SUPER + mouse wheel
-- ═══════════════════════════════════════════════════════════════════

hl.bind(mainMod .. " + mouse_down", hl.dsp.focus({ workspace = "e+1" }), { description = "Workspaces: Next" })
hl.bind(mainMod .. " + mouse_up",   hl.dsp.focus({ workspace = "e-1" }), { description = "Workspaces: Previous" })

-- ═══════════════════════════════════════════════════════════════════
-- MOUSE — drag to move, drag to resize
-- ═══════════════════════════════════════════════════════════════════

hl.bind(mainMod .. " + mouse:272", hl.dsp.window.drag(), { mouse = true, description = "Windows: Move (drag)" })  -- SUPER + left click drag: move window
hl.bind(mainMod .. " + mouse:273", hl.dsp.window.resize(), { mouse = true, description = "Windows: Resize (drag)" })  -- SUPER + right click drag: resize window

-- ═══════════════════════════════════════════════════════════════════
-- MEDIA / VOLUME / BRIGHTNESS
-- ═══════════════════════════════════════════════════════════════════

hl.bind("XF86AudioRaiseVolume", hl.dsp.exec_cmd("wpctl set-volume -l 1 @DEFAULT_AUDIO_SINK@ 5%+"), { locked = true, repeating = true, description = "Media: Volume up" })
hl.bind("XF86AudioLowerVolume", hl.dsp.exec_cmd("wpctl set-volume @DEFAULT_AUDIO_SINK@ 5%-"), { locked = true, repeating = true, description = "Media: Volume down" })
hl.bind("XF86AudioMute",        hl.dsp.exec_cmd("wpctl set-mute @DEFAULT_AUDIO_SINK@ toggle"), { locked = true, description = "Media: Mute" })
hl.bind("XF86AudioMicMute",     hl.dsp.exec_cmd("wpctl set-mute @DEFAULT_AUDIO_SOURCE@ toggle"), { locked = true, description = "Media: Mute the mic" })
hl.bind("XF86MonBrightnessUp",   hl.dsp.exec_cmd("brightnessctl s 10%+"), { locked = true, repeating = true, description = "Media: Brightness up" })
hl.bind("XF86MonBrightnessDown", hl.dsp.exec_cmd("brightnessctl s 10%-"), { locked = true, repeating = true, description = "Media: Brightness down" })

-- Media control routed through the shell's MPRIS service, which picks
-- whichever player is actually playing instead of an arbitrary first match.
hl.bind("XF86AudioNext",  hl.dsp.exec_cmd("qs ipc call mpris next"), { locked = true, description = "Media: Next track" })
hl.bind("XF86AudioPause", hl.dsp.exec_cmd("qs ipc call mpris playPause"), { locked = true, description = "Media: Play or pause" })
hl.bind("XF86AudioPlay",  hl.dsp.exec_cmd("qs ipc call mpris playPause"), { locked = true, description = "Media: Play or pause" })
hl.bind("XF86AudioPrev",  hl.dsp.exec_cmd("qs ipc call mpris previous"), { locked = true, description = "Media: Previous track" })
