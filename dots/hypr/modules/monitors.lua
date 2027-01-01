local vars = require("modules.variables")

-- Any screen: its best mode, next to the others.
hl.monitor({
    output = "",
    mode = "preferred",
    position = "auto",
    scale = 1
})

-- The ones set in Settings > Displays (vars.monitors, from the shell's
-- settings) come after, so they win over the default above.
for _, m in pairs(vars.monitors or {}) do
    if m.disabled then
        hl.monitor({ output = m.output, disabled = true })
    else
        local rule = {
            output = m.output,
            mode = m.mode,
            position = m.position,
            scale = m.scale,
            transform = m.transform,
            -- Without these, one that was off stays off, and one that
            -- showed another keeps showing it ("" is none).
            disabled = false,
            mirror = m.mirror,
        }
        -- Adaptive sync. Only when it was ever set in there: misc.vrr decides
        -- for the others.
        if m.vrr ~= nil then
            rule.vrr = m.vrr and 1 or 0
        end
        hl.monitor(rule)
    end
end
