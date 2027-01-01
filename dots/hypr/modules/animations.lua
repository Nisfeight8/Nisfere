-- ~/.config/hypr/modules/animations.lua

local vars = require("modules.variables")

--------------------------------------------------------------------------------
-- 1. Animation Master Switch
--------------------------------------------------------------------------------
hl.config({
    animations = {
        enabled = vars.animationsEnabled ~= false,
    }
})

--------------------------------------------------------------------------------
-- 2. The Style's Motion
--------------------------------------------------------------------------------
-- From templates/motion.json, where the shell and nisfere-wm have theirs from
-- too. Without it, variables.lua is from before that.
local motion = vars.motion or {
    time = 1,
    windows = "slide",
    windows_curve = { 0.25, 0.9, 0.3, 1 },
    workspaces = "slide",
    workspaces_curve = { 0.3, 1.15, 0.4, 1 },
}

--------------------------------------------------------------------------------
-- 3. Animation Curves (Bezier)
--------------------------------------------------------------------------------
local function curve(name, p)
    hl.curve(name, { type = "bezier", points = { {p[1], p[2]}, {p[3], p[4]} } })
end
curve("windows", motion.windows_curve)
curve("workspaces", motion.workspaces_curve)

-- glide: Starts fast and brakes gently, without a jump. Curves that start
-- much steeper do half the move in the first frame: a snap, then a crawl.
curve("glide", { 0.25, 0.9, 0.3, 1 })

-- exit: Starts and stops gently. A plain speed-up barely moves until the end,
-- so a closing window seems to hang and then vanish.
curve("exit", { 0.4, 0, 0.6, 1 })

-- smoothOut: Smooth fade-out
curve("smoothOut", { 0.5, 0, 0.99, 0.99 })

-- Hyprland counts the length of an animation in tenths of a second.
local function length(tenths)
    return tenths * motion.time / (vars.animationSpeed or 1)
end

--------------------------------------------------------------------------------
-- 4. Animation Rules
--------------------------------------------------------------------------------

-- WINDOWS
hl.animation({ leaf = "windows", enabled = true, speed = length(4), bezier = "windows", style = motion.windows })
hl.animation({ leaf = "windowsIn", enabled = true, speed = length(4), bezier = "windows", style = motion.windows })
hl.animation({ leaf = "windowsOut", enabled = true, speed = length(3), bezier = "exit", style = motion.windows })
hl.animation({ leaf = "windowsMove", enabled = true, speed = length(4), bezier = "windows", style = motion.windows })

-- LAYERS (of other programs: the shell's move by themselves, see decoration.lua)
hl.animation({ leaf = "layersIn", enabled = true, speed = length(4), bezier = "glide", style = "slide" })
hl.animation({ leaf = "layersOut", enabled = true, speed = length(3), bezier = "exit", style = "slide" })

-- FADES (Dimming): Smooth fade-in/fade-out
hl.animation({ leaf = "fade", enabled = true, speed = length(3), bezier = "glide" })
hl.animation({ leaf = "fadeDim", enabled = true, speed = length(3), bezier = "smoothOut" })

-- WORKSPACES
hl.animation({ leaf = "workspaces", enabled = true, speed = length(5), bezier = "workspaces", style = motion.workspaces })
hl.animation({ leaf = "specialWorkspace", enabled = true, speed = length(4), bezier = "glide", style = "slidevert" })
