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
-- 2. Animation Curves (Bezier)
--------------------------------------------------------------------------------
-- glide: Starts fast and brakes gently, without a jump. Curves that start
-- much steeper do half the move in the first frame: a snap, then a crawl.
hl.curve("glide", { type = "bezier", points = { {0.25, 0.9}, {0.3, 1} } })

-- springy: Like glide, a little past its place and back
hl.curve("springy", { type = "bezier", points = { {0.3, 1.15}, {0.4, 1} } })

-- exit: Starts and stops gently. A plain speed-up barely moves until the end,
-- so a closing window seems to hang and then vanish.
hl.curve("exit", { type = "bezier", points = { {0.4, 0}, {0.6, 1} } })

-- smoothOut: Smooth fade-out
hl.curve("smoothOut", { type = "bezier", points = { {0.5, 0}, {0.99, 0.99} } })

-- bouncy: Goes past its place and comes back
hl.curve("bouncy", { type = "bezier", points = { {0.34, 1.3}, {0.4, 1} } })

-- soft: A long, gentle stop
hl.curve("soft", { type = "bezier", points = { {0.25, 0.8}, {0.2, 1} } })

--------------------------------------------------------------------------------
-- 3. Motion Styles
--------------------------------------------------------------------------------
-- One for each style of the shell (shell/services/Styles.qml), and the same in
-- templates/nisfere-wm.toml.template for the shell's own window manager. `time`
-- is how long everything takes next to the normal.
local motions = {
    glass    = { time = 1,    window = "slide",     curve = "glide",  workspace = "slide",         workspace_curve = "springy" },
    material = { time = 1.1,  window = "popin 80%", curve = "bouncy", workspace = "slide",         workspace_curve = "springy" },
    minimal  = { time = 0.7,  window = "popin 90%", curve = "glide",  workspace = "fade",          workspace_curve = "glide" },
    outline  = { time = 0.9,  window = "slide",     curve = "glide",  workspace = "slide",         workspace_curve = "glide" },
    frosted  = { time = 1.35, window = "popin 90%", curve = "soft",   workspace = "slidefade 20%", workspace_curve = "soft" },
    manga    = { time = 0.7,  window = "popin 92%", curve = "glide",  workspace = "slide",         workspace_curve = "glide" },
    neon     = { time = 0.95, window = "popin 85%", curve = "glide",  workspace = "slide",         workspace_curve = "glide" },
    terminal = { time = 0.6,  window = "popin 98%", curve = "glide",  workspace = "fade",          workspace_curve = "glide" },
    aurora   = { time = 1.15, window = "popin 88%", curve = "soft",   workspace = "slidefade 15%", workspace_curve = "soft" },
    paper    = { time = 0.9,  window = "popin 94%", curve = "glide",  workspace = "slidefade 10%", workspace_curve = "glide" },
}
local motion = motions[vars.windowMotion] or motions.glass

-- Hyprland counts the length of an animation in tenths of a second.
local function length(tenths)
    return tenths * motion.time / (vars.animationSpeed or 1)
end

--------------------------------------------------------------------------------
-- 4. Animation Rules
--------------------------------------------------------------------------------

-- WINDOWS
hl.animation({ leaf = "windows", enabled = true, speed = length(4), bezier = motion.curve, style = motion.window })
hl.animation({ leaf = "windowsIn", enabled = true, speed = length(4), bezier = motion.curve, style = motion.window })
hl.animation({ leaf = "windowsOut", enabled = true, speed = length(3), bezier = "exit", style = motion.window })
hl.animation({ leaf = "windowsMove", enabled = true, speed = length(4), bezier = motion.curve, style = motion.window })

-- LAYERS (Quickshell Drawers & Menus)
hl.animation({ leaf = "layersIn", enabled = true, speed = length(4), bezier = "glide", style = "slide" })
hl.animation({ leaf = "layersOut", enabled = true, speed = length(3), bezier = "exit", style = "slide" })

-- FADES (Dimming): Smooth fade-in/fade-out
hl.animation({ leaf = "fade", enabled = true, speed = length(3), bezier = "glide" })
hl.animation({ leaf = "fadeDim", enabled = true, speed = length(3), bezier = "smoothOut" })

-- WORKSPACES
hl.animation({ leaf = "workspaces", enabled = true, speed = length(5), bezier = motion.workspace_curve, style = motion.workspace })
hl.animation({ leaf = "specialWorkspace", enabled = true, speed = length(4), bezier = "glide", style = "slidevert" })
