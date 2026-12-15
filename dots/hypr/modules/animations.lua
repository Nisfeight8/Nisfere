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
-- md3_decel: Starts quickly and brakes gently (Perfect for windows that slide in)
hl.curve("md3_decel", { type = "bezier", points = { {0.05, 0.7}, {0.1, 1} } })

-- md3_accel: Starts slowly and accelerates (Perfect for windows closing/exiting)
hl.curve("md3_accel", { type = "bezier", points = { {0.3, 0}, {0.8, 0.15} } })

-- overshot: Performs a slight "bounce" at the end (Perfect for switching workspaces)
hl.curve("overshot", { type = "bezier", points = { {0.05, 0.9}, {0.1, 1.05} } })

-- smoothOut: Smooth fade-out
hl.curve("smoothOut", { type = "bezier", points = { {0.5, 0}, {0.99, 0.99} } })

-- bouncy: Goes past its place and comes back
hl.curve("bouncy", { type = "bezier", points = { {0.34, 1.3}, {0.4, 1} } })

-- soft: A long, gentle stop
hl.curve("soft", { type = "bezier", points = { {0.25, 0.8}, {0.2, 1} } })

--------------------------------------------------------------------------------
-- 3. Motion Styles
--------------------------------------------------------------------------------
-- One for each style of the shell (shell/services/Styles.qml). `time` is how
-- long everything takes next to the normal.
local motions = {
    glass    = { time = 1,    window = "slide",     curve = "md3_decel", workspace = "slide",         workspace_curve = "overshot" },
    material = { time = 1.1,  window = "popin 80%", curve = "bouncy",    workspace = "slide",         workspace_curve = "overshot" },
    minimal  = { time = 0.6,  window = "popin 95%", curve = "md3_decel", workspace = "fade",          workspace_curve = "md3_decel" },
    outline  = { time = 0.8,  window = "slide",     curve = "md3_decel", workspace = "slide",         workspace_curve = "md3_decel" },
    frosted  = { time = 1.35, window = "popin 90%", curve = "soft",      workspace = "slidefade 20%", workspace_curve = "soft" },
    manga    = { time = 0.55, window = "popin 92%", curve = "md3_decel", workspace = "slide",         workspace_curve = "md3_decel" },
    neon     = { time = 0.85, window = "popin 85%", curve = "md3_decel", workspace = "slide",         workspace_curve = "md3_decel" },
    terminal = { time = 0.4,  window = "popin 98%", curve = "md3_decel", workspace = "fade",          workspace_curve = "md3_decel" },
    aurora   = { time = 1.15, window = "popin 88%", curve = "soft",      workspace = "slidefade 15%", workspace_curve = "soft" },
    paper    = { time = 0.9,  window = "popin 94%", curve = "md3_decel", workspace = "slidefade 10%", workspace_curve = "md3_decel" },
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
hl.animation({ leaf = "windowsOut", enabled = true, speed = length(4), bezier = "md3_accel", style = motion.window })
hl.animation({ leaf = "windowsMove", enabled = true, speed = length(4), bezier = motion.curve, style = motion.window })

-- LAYERS (Quickshell Drawers & Menus)
hl.animation({ leaf = "layersIn", enabled = true, speed = length(4), bezier = "md3_decel", style = "slide" })
hl.animation({ leaf = "layersOut", enabled = true, speed = length(3), bezier = "md3_accel", style = "slide" })

-- FADES (Dimming): Smooth fade-in/fade-out
hl.animation({ leaf = "fade", enabled = true, speed = length(3), bezier = "md3_decel" })
hl.animation({ leaf = "fadeDim", enabled = true, speed = length(3), bezier = "smoothOut" })

-- WORKSPACES
hl.animation({ leaf = "workspaces", enabled = true, speed = length(5), bezier = motion.workspace_curve, style = motion.workspace })
hl.animation({ leaf = "specialWorkspace", enabled = true, speed = length(4), bezier = "md3_decel", style = "slidevert" })
