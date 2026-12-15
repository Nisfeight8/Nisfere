-- ~/.config/hypr/modules/decoration.lua

local vars = require("modules.variables")

-- With an offset the shadow is a solid copy of the window, moved down and to
-- the right, instead of a blur around it.
local offset = vars.shadowOffset or 0
local hard = offset > 0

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
            enabled = vars.shadowEnabled,
            range = hard and 0 or vars.shadowRange,
            render_power = vars.shadowRenderPower,
            color = hard and "rgb(000000)" or vars.shadow_color,
            sharp = hard,
            offset = { offset, offset },
        },
    }
})

-- Light around the active window, in the color of its border. Only set when
-- used: older versions of Hyprland don't have it.
local glow = vars.windowGlow or 0
if glow > 0 then
    hl.config({
        decoration = {
            glow = {
                enabled = true,
                range = glow,
                render_power = 3,
                color = vars.active_border,
                color_inactive = "rgba(00000000)",
            }
        }
    })
end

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
