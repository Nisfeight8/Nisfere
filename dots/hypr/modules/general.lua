local vars = require("modules.variables")

hl.config({
    binds = {
        hide_special_on_workspace_change = false,  -- keep the scratchpad open when switching workspaces (set true if you want it to auto-hide)
    },
    general = {
        layout = vars.windowLayout or "dwindle", -- Settings > Hyprland
        
        -- Gaps & Borders
        gaps_in = vars.windowGapsIn,
        gaps_out = vars.windowGapsOut,
        gaps_workspaces = vars.workspaceGaps,
        border_size = vars.windowBorderSize,
        
        -- Colors
        col = {
            -- A gradient when the style has one (see shell/services/Styles.qml).
            active_border = (vars.active_border_2 or "") ~= ""
                and { colors = { vars.active_border, vars.active_border_2 }, angle = 45 }
                or vars.active_border,
            inactive_border = vars.inactive_border,
        },

        resize_on_border = true,
        hover_icon_on_border = true,
        -- Settings > Hyprland. Only for fullscreen games that ask for it, and
        -- those of windowrules.lua.
        allow_tearing = vars.gameTearing or false,
    },

    dwindle = {
        preserve_split = true,
        smart_split = false,
        smart_resizing = true,
    },
})