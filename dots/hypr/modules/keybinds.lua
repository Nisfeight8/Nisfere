-- ~/.config/hypr/keybinds.lua

local mainMod = "SUPER"
local vars = require("modules.variables")
-- The apps picked in Settings > Default Apps: the terminal from the
-- shell's settings, the browser and file manager as the system's defaults
-- (mimeapps.list), looked up each time so a new pick works at once.
local terminal = vars.terminal or "alacritty"
local fileManager = 'app=$(xdg-mime query default inode/directory); gtk-launch "${app:-thunar.desktop}"'
local browser = 'app=$(xdg-settings get default-web-browser); gtk-launch "${app:-firefox.desktop}"'

-- Each bind's description ("Group: what it does") is what the shell's
-- shortcut list shows (SUPER + /), grouped by the part before the colon.
-- A bind without one is listed under "Other".
--
-- Binds go through bind() below, so that the keys changed in that list
-- (vars.keybinds, from the shell's settings) take the place of the ones
-- written here, which stay the defaults.

local overrides = vars.keybinds or {}
local names = vars.keybindNames or {}
local modOrder = { "SUPER", "CTRL", "ALT", "SHIFT" }

-- The same combination always written the same way ("SUPER + SHIFT + F"),
-- as the shell writes it, so a changed one is found by its default keys.
local function canonical(keys)
    local mods, key = {}, nil
    for raw in keys:gmatch("[^+]+") do
        local part = raw:match("^%s*(.-)%s*$")
        local up = part:upper()
        if up == "CONTROL" then up = "CTRL" end
        if up == "SUPER" or up == "CTRL" or up == "ALT" or up == "SHIFT" then
            mods[up] = true
        else
            key = part
        end
    end
    local out = {}
    for _, mod in ipairs(modOrder) do
        if mods[mod] then out[#out + 1] = mod end
    end
    out[#out + 1] = key
    return table.concat(out, " + ")
end

local function bind(keys, action, opts)
    local default = canonical(keys)
    local to = overrides[default]
    -- Changed for what nisfere-wm does with these keys, not for this.
    local name = names[default] or ""
    if name ~= "" and name ~= (opts and opts.description) then to = nil end
    if to == "" then return end -- turned off
    hl.bind(to or keys, action, opts)
end

-- While the shell records new keys for a shortcut it switches to this
-- submap, where no shortcut takes the keys first. SUPER + Escape always
-- gets out of it, should the shell go away while it's there.
hl.define_submap("nisfere-capture", function()
    hl.bind("SUPER + Escape", hl.dsp.submap("reset"))
end)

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

bind(mainMod .. " + Return", hl.dsp.exec_cmd(terminal), { description = "Apps: Terminal" })  -- open terminal
bind(mainMod .. " + Q",      hl.dsp.window.close(), { description = "Windows: Close" })  -- close active window
bind(mainMod .. " + E",      hl.dsp.exec_cmd(fileManager), { description = "Apps: File manager" })  -- open file manager
bind(mainMod .. " + F",      hl.dsp.window.fullscreen({ mode = "fullscreen" }), { description = "Windows: Fullscreen" })  -- toggle fullscreen
bind(mainMod .. " + SHIFT + F", hl.dsp.window.fullscreen({ mode = "maximized" }), { description = "Windows: Maximize" }) -- toggle maximize (keeps bar and gaps)
bind(mainMod .. " + J",      hl.dsp.layout(layoutAction), { description = "Windows: Rearrange (split, side, width)" })  -- rearrange, in the way the layout has for it
bind(mainMod .. " + SHIFT + T", hl.dsp.window.pin(), { description = "Windows: Pin on every workspace" })  -- pin the active floating window on all workspaces
bind(mainMod .. " + V",      hl.dsp.window.float(), { description = "Windows: Float" })  -- toggle floating state
bind(mainMod .. " + C",      hl.dsp.window.center(), { description = "Windows: Center" })  -- center the active floating window on screen
bind(mainMod .. " + B",      hl.dsp.exec_cmd(browser), { description = "Apps: Browser" })  -- open browser

-- Focus the next window in the workspace, raising it if it's floating.
bind("ALT + Tab", function()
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
bind(mainMod .. " + SUPER_L", hl.dsp.exec_cmd("qs ipc call launcher toggle"), { release = true, description = "Shell: Launcher (tap Super)" })

bind(mainMod .. " + X",           hl.dsp.exec_cmd("qs ipc call powermenu toggle"), { description = "Shell: Power menu" })  -- power menu
bind(mainMod .. " + T",           hl.dsp.exec_cmd("qs ipc call search toggle looks"), { description = "Look: Themes" })  -- themes
bind(mainMod .. " + M",           hl.dsp.exec_cmd("qs ipc call search toggle colors"), { description = "Look: Color schemes" })  -- color schemes
bind(mainMod .. " + SPACE",       hl.dsp.exec_cmd("qs ipc call tool toggle settings"), { description = "Shell: Settings" })  -- settings
bind(mainMod .. " + I",           hl.dsp.exec_cmd("qs ipc call tool toggle settings"), { description = "Shell: Settings" })  -- settings (secondary key)
bind("CTRL + SHIFT + Escape",     hl.dsp.exec_cmd("qs ipc call tool toggle sysmon"), { description = "Tools: System monitor" })  -- system monitor
bind(mainMod .. " + Y",           hl.dsp.exec_cmd("qs ipc call search toggle style"), { description = "Look: Shell style" })  -- shell style picker
bind(mainMod .. " + SHIFT + Y",   hl.dsp.exec_cmd("qs ipc call style next"), { description = "Look: Next shell style" })  -- next shell style
bind(mainMod .. " + SHIFT + B",   hl.dsp.exec_cmd("qs ipc call bar toggleFloating"), { description = "Look: Floating bar on/off" })  -- floating bar on/off
bind(mainMod .. " + D",           hl.dsp.exec_cmd("qs ipc call dashboard toggle"), { description = "Shell: Dashboard" })  -- dashboard
bind(mainMod .. " + N",           hl.dsp.exec_cmd("qs ipc call controlcenter toggle"), { description = "Shell: Control center" })  -- control center
bind(mainMod .. " + W",           hl.dsp.exec_cmd("qs ipc call search toggle wallpapers"), { description = "Look: Wallpapers" })  -- wallpaper picker
bind(mainMod .. " + SHIFT + W",   hl.dsp.exec_cmd("qs ipc call desktop toggle"), { description = "Look: Move the desktop widgets" })  -- move the desktop widgets around
bind(mainMod .. " + L",           hl.dsp.exec_cmd("qs ipc call nisfere-lock trigger"), { description = "Shell: Lock" })  -- lock screen
bind(mainMod .. " + SHIFT + L",   hl.dsp.exec_cmd("systemctl suspend"), { locked = true, description = "Shell: Suspend" })  -- suspend directly
bind(mainMod .. " + SHIFT + V",   hl.dsp.exec_cmd("qs ipc call search toggle clipboard"), { description = "Tools: Clipboard" })  -- clipboard manager
bind(mainMod .. " + semicolon",   hl.dsp.exec_cmd("qs ipc call search toggle emoji"), { description = "Tools: Emoji" })  -- emoji picker
bind(mainMod .. " + P",           hl.dsp.exec_cmd("qs ipc call tool toggle screenshot"), { description = "Tools: Screenshot" })  -- screenshot tool
bind(mainMod .. " + SHIFT + P",   hl.dsp.exec_cmd("qs ipc call tool toggle record"), { description = "Tools: Screen recorder" })  -- screen recorder
bind("Print",                     hl.dsp.exec_cmd("qs ipc call tool toggle screenshot"), { description = "Tools: Screenshot" })  -- screenshot tool (secondary key)
bind(mainMod .. " + A",           hl.dsp.exec_cmd("qs ipc call search toggle files"), { description = "Tools: File search" })  -- file search
bind(mainMod .. " + SHIFT + D",   hl.dsp.exec_cmd("qs ipc call tool toggle docker"), { description = "Tools: Docker" })  -- docker manager
bind(mainMod .. " + SHIFT + G",   hl.dsp.exec_cmd("qs ipc call search toggle git"), { description = "Tools: Git repos" })  -- git repos
bind(mainMod .. " + SHIFT + H",   hl.dsp.exec_cmd("qs ipc call search toggle ssh"), { description = "Tools: SSH servers" })  -- ssh servers
bind(mainMod .. " + grave", hl.dsp.exec_cmd("qs ipc call terminal toggle"), { description = "Shell: Terminal drawer" })  -- terminal
bind(mainMod .. " + slash", hl.dsp.exec_cmd("qs ipc call shortcuts toggle"), { description = "Shell: Shortcuts (this list)" })
 

-- Color picker: grabs a hex color under the cursor, copies it, and
-- shows a notification with the picked value. Does nothing on cancel.
bind(mainMod .. " + SHIFT + C", hl.dsp.exec_cmd(
    "color=$(hyprpicker -f hex); [ -n \"$color\" ] && wl-copy \"$color\" && notify-send 'Color picked' \"$color\" -a color-picker"
), { description = "Tools: Pick a color" })

-- ═══════════════════════════════════════════════════════════════════
-- FOCUS MOVEMENT
-- ═══════════════════════════════════════════════════════════════════

if vars.windowLayout == "monocle" then
    -- The windows are behind each other, there is nothing on the sides.
    bind(mainMod .. " + left",  hl.dsp.layout("cycleprev"), { description = "Windows: Focus" })
    bind(mainMod .. " + right", hl.dsp.layout("cyclenext"), { description = "Windows: Focus" })
else
    bind(mainMod .. " + left",  hl.dsp.focus({ direction = "left" }), { description = "Windows: Focus" })
    bind(mainMod .. " + right", hl.dsp.focus({ direction = "right" }), { description = "Windows: Focus" })
end
bind(mainMod .. " + up",    hl.dsp.focus({ direction = "up" }), { description = "Windows: Focus" })
bind(mainMod .. " + down",  hl.dsp.focus({ direction = "down" }), { description = "Windows: Focus" })

-- ═══════════════════════════════════════════════════════════════════
-- MOVE WINDOW (swap position within the layout) — SHIFT + arrows
-- ═══════════════════════════════════════════════════════════════════

bind(mainMod .. " + SHIFT + left",  hl.dsp.window.move({ direction = "left" }), { description = "Windows: Move" })
bind(mainMod .. " + SHIFT + right", hl.dsp.window.move({ direction = "right" }), { description = "Windows: Move" })
bind(mainMod .. " + SHIFT + up",    hl.dsp.window.move({ direction = "up" }), { description = "Windows: Move" })
bind(mainMod .. " + SHIFT + down",  hl.dsp.window.move({ direction = "down" }), { description = "Windows: Move" })

-- ═══════════════════════════════════════════════════════════════════
-- MOVE WINDOW TO ANOTHER MONITOR — SUPER + CTRL + arrows
-- ═══════════════════════════════════════════════════════════════════

bind(mainMod .. " + CTRL + left",  hl.dsp.window.move({ monitor = "left" }), { description = "Windows: Move to the next monitor" })
bind(mainMod .. " + CTRL + right", hl.dsp.window.move({ monitor = "right" }), { description = "Windows: Move to the next monitor" })
bind(mainMod .. " + CTRL + up",    hl.dsp.window.move({ monitor = "up" }), { description = "Windows: Move to the next monitor" })
bind(mainMod .. " + CTRL + down",  hl.dsp.window.move({ monitor = "down" }), { description = "Windows: Move to the next monitor" })

-- ═══════════════════════════════════════════════════════════════════
-- RESIZE — Minus/Equal (relative resize, repeats while held)
-- ═══════════════════════════════════════════════════════════════════

bind(mainMod .. " + Minus",         hl.dsp.window.resize({ x = -10, y = 0, relative = true }), { repeating = true, description = "Windows: Narrower" })  -- shrink width
bind(mainMod .. " + Equal",         hl.dsp.window.resize({ x = 10,  y = 0, relative = true }), { repeating = true, description = "Windows: Wider" })  -- grow width
bind(mainMod .. " + SHIFT + Minus", hl.dsp.window.resize({ x = 0, y = -10, relative = true }), { repeating = true, description = "Windows: Shorter" })  -- shrink height
bind(mainMod .. " + SHIFT + Equal", hl.dsp.window.resize({ x = 0, y = 10, relative = true }), { repeating = true, description = "Windows: Taller" })  -- grow height

-- ═══════════════════════════════════════════════════════════════════
-- GROUPS (tabbed windows) — auto_group is disabled in group.lua,
-- so windows only join a group through these binds or by dragging.
-- ═══════════════════════════════════════════════════════════════════

bind(mainMod .. " + G",       hl.dsp.group.toggle(), { description = "Groups: Group or ungroup" })  -- make the active window a group / ungroup it
bind(mainMod .. " + comma",   hl.dsp.group.prev(), { description = "Groups: Previous tab" })  -- switch to previous tab in the group
bind(mainMod .. " + period",  hl.dsp.group.next(), { description = "Groups: Next tab" })  -- switch to next tab in the group
bind(mainMod .. " + ALT + G", hl.dsp.window.move({ out_of_group = true }), { description = "Groups: Take the window out" })  -- remove the active window from its group
bind(mainMod .. " + CTRL + G",  hl.dsp.group.lock(), { description = "Groups: Lock" })  -- lock/unlock the group (blocks new windows from joining)

-- ═══════════════════════════════════════════════════════════════════
-- WORKSPACES 1–10 + move window to workspace
-- ═══════════════════════════════════════════════════════════════════

local script_path = "bash $HOME/.config/hypr/scripts/smart_workspace.sh"
local per_mon = vars.workspacesPerMonitor

for i = 1, 10 do
  local key = tostring(i % 10)
  bind(mainMod .. " + " .. key, hl.dsp.exec_cmd(script_path .. " " .. i .. " focus " .. per_mon), { description = "Workspaces: Go to" })
  bind(mainMod .. " + SHIFT + " .. key, hl.dsp.exec_cmd(script_path .. " " .. i .. " movetoworkspace " .. per_mon), { description = "Workspaces: Move the window to" })
  -- Move the window without following it.
  bind(mainMod .. " + ALT + " .. key, hl.dsp.exec_cmd(script_path .. " " .. i .. " movetoworkspacesilent " .. per_mon), { description = "Workspaces: Send the window to" })
end

-- Jump to the next/previous workspace on the current monitor.
bind(mainMod .. " + bracketright", hl.dsp.focus({ workspace = "m+1" }), { description = "Workspaces: Next" })
bind(mainMod .. " + bracketleft",  hl.dsp.focus({ workspace = "m-1" }), { description = "Workspaces: Previous" })

-- Move the active window to the next/previous workspace and follow it.
bind(mainMod .. " + SHIFT + bracketright", hl.dsp.window.move({ workspace = "r+1" }), { description = "Workspaces: Move the window to the next" })
bind(mainMod .. " + SHIFT + bracketleft",  hl.dsp.window.move({ workspace = "r-1" }), { description = "Workspaces: Move the window to the previous" })

-- Workspace overview grid.
bind(mainMod .. " + Tab", hl.dsp.exec_cmd("qs ipc call overview toggle"), { description = "Workspaces: Overview" })

-- ═══════════════════════════════════════════════════════════════════
-- SPECIAL WORKSPACE (scratchpad) — a hidden workspace toggled on any monitor
-- ═══════════════════════════════════════════════════════════════════

bind(mainMod .. " + S",         hl.dsp.workspace.toggle_special("magic"), { description = "Workspaces: Scratchpad" })  -- show/hide the scratchpad
bind(mainMod .. " + SHIFT + S", hl.dsp.window.move({ workspace = "special:magic" }), { description = "Workspaces: Send the window to the scratchpad" })  -- send active window to the scratchpad

-- ═══════════════════════════════════════════════════════════════════
-- SCROLL THROUGH WORKSPACES — SUPER + mouse wheel
-- ═══════════════════════════════════════════════════════════════════

bind(mainMod .. " + mouse_down", hl.dsp.focus({ workspace = "e+1" }), { description = "Workspaces: Next" })
bind(mainMod .. " + mouse_up",   hl.dsp.focus({ workspace = "e-1" }), { description = "Workspaces: Previous" })

-- ═══════════════════════════════════════════════════════════════════
-- MOUSE — drag to move, drag to resize
-- ═══════════════════════════════════════════════════════════════════

bind(mainMod .. " + mouse:272", hl.dsp.window.drag(), { mouse = true, description = "Windows: Move (drag)" })  -- SUPER + left click drag: move window
bind(mainMod .. " + mouse:273", hl.dsp.window.resize(), { mouse = true, description = "Windows: Resize (drag)" })  -- SUPER + right click drag: resize window

-- ═══════════════════════════════════════════════════════════════════
-- MEDIA / VOLUME / BRIGHTNESS
-- ═══════════════════════════════════════════════════════════════════

bind("XF86AudioRaiseVolume", hl.dsp.exec_cmd("wpctl set-volume -l 1 @DEFAULT_AUDIO_SINK@ 5%+"), { locked = true, repeating = true, description = "Media: Volume up" })
bind("XF86AudioLowerVolume", hl.dsp.exec_cmd("wpctl set-volume @DEFAULT_AUDIO_SINK@ 5%-"), { locked = true, repeating = true, description = "Media: Volume down" })
bind("XF86AudioMute",        hl.dsp.exec_cmd("wpctl set-mute @DEFAULT_AUDIO_SINK@ toggle"), { locked = true, description = "Media: Mute" })
bind("XF86AudioMicMute",     hl.dsp.exec_cmd("wpctl set-mute @DEFAULT_AUDIO_SOURCE@ toggle"), { locked = true, description = "Media: Mute the mic" })
bind("XF86MonBrightnessUp",   hl.dsp.exec_cmd("brightnessctl s 10%+"), { locked = true, repeating = true, description = "Media: Brightness up" })
bind("XF86MonBrightnessDown", hl.dsp.exec_cmd("brightnessctl s 10%-"), { locked = true, repeating = true, description = "Media: Brightness down" })

-- Media control routed through the shell's MPRIS service, which picks
-- whichever player is actually playing instead of an arbitrary first match.
bind("XF86AudioNext",  hl.dsp.exec_cmd("qs ipc call mpris next"), { locked = true, description = "Media: Next track" })
bind("XF86AudioPause", hl.dsp.exec_cmd("qs ipc call mpris playPause"), { locked = true, description = "Media: Play or pause" })
bind("XF86AudioPlay",  hl.dsp.exec_cmd("qs ipc call mpris playPause"), { locked = true, description = "Media: Play or pause" })
bind("XF86AudioPrev",  hl.dsp.exec_cmd("qs ipc call mpris previous"), { locked = true, description = "Media: Previous track" })
