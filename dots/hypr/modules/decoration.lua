-- ~/.config/hypr/modules/decoration.lua

local vars = require("modules.variables")

-- With an offset the shadow is a solid copy of the window, moved down and to
-- the right, instead of a blur around it.
local offset = vars.shadowOffset or 0
local hard = offset > 0

-- Light around the active window, in the color of its border. Hyprland's own
-- glow only shines inwards, over the window, so this is the shadow instead:
-- that one only goes outwards. Other windows keep the normal shadow, or none.
local glow = not hard and (vars.windowGlow or 0) or 0
local glowing = glow > 0
local glow_color = (vars.active_border or ""):gsub("%x%x%)$", "99)")

local shadow_range = vars.shadowRange
local shadow_power = vars.shadowRenderPower
local shadow_color = vars.shadow_color
local shadow_inactive = nil
if hard then
    shadow_range, shadow_color = 0, "rgb(000000)"
elseif glowing then
    shadow_range, shadow_power, shadow_color = glow, 3, glow_color
    shadow_inactive = vars.shadowEnabled and vars.shadow_color or "rgba(00000000)"
end

hl.config({
    decoration = {
        rounding = vars.windowRounding,

        -- Opacity
        active_opacity = vars.opacityActive,
        inactive_opacity = vars.opacityInactive,
        fullscreen_opacity = vars.opacityFullscreen,

        -- Blur settings
        blur = {
            enabled = vars.blurEnabled,
            size = vars.blurSize,
            passes = vars.blurPasses,
            ignore_opacity = true,
            new_optimizations = true,
            popups = vars.blurPopups,
            special = true,
        },

        -- Shadow settings
        shadow = {
            enabled = vars.shadowEnabled or glowing,
            range = shadow_range,
            render_power = shadow_power,
            color = shadow_color,
            color_inactive = shadow_inactive,
            sharp = hard,
            offset = { offset, offset },
        },
    }
})

-- A video wallpaper starts and stops on the same frame as the picture
-- under it, so it comes and goes without a transition of its own.
hl.layer_rule({
    name = "video-wallpaper",
    match = { namespace = "^mpvpaper$" },
    no_anim = true,
})

-- The shell moves what it shows by itself, the same on every window manager.
hl.layer_rule({
    name = "shell-motion",
    match = { namespace = "^nisfere-shell$" },
    no_anim = true,
})

-- Blur behind the shell, only while its panels are see-through. The shell
-- is one layer as big as the screen: ignore_alpha leaves out the parts
-- where it draws nothing.
if vars.blurShell then
    hl.layer_rule({
        name = "blur-shell",
        match = { namespace = "^nisfere-shell$" },
        blur = true,
        blur_popups = true,
        ignore_alpha = 0.2,
    })
end
