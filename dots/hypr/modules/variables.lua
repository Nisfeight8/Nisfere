return {
    ------------------
    ---- COLORS ------
    ------------------
    bg_color              = "rgb(1a1b26)",
    fg_color              = "rgb(c0caf5)",
    active_border         = "rgba(7aa2f7ee)",
    active_border_2       = "",
    inactive_border       = "rgba(252630aa)",
    shadow_color          = "rgba(00000066)",
    ------------------
    ---- LAYOUT ------
    ------------------
    windowLayout          = "dwindle",
    ------------------
    ---- GAPS --------
    ------------------
    workspaceGaps         = 20,
    windowGapsIn          = 6,
    windowGapsOut         = 20,

    ------------------
    ---- BORDERS -----
    ------------------
    windowRounding        = 20,
    windowBorderSize      = 2,
    ------------------
    ---- OPACITY -----
    ------------------
    opacityActive         = 0.95,
    opacityInactive       = 0.85,
    opacityFullscreen     = 1.0,
    ------------------
    ---- BLUR --------
    ------------------
    blurEnabled           = true,
    blurSize              = 8,
    blurPasses            = 3,
    blurPopups            = true,
    blurShell             = false,
    ------------------
    ---- ANIMATIONS --
    ------------------
    animationsEnabled     = true,
    animationSpeed        = 1.0,
    -- From templates/motion.json.
    motion = {
        time = 1,
        windows = "slide",
        windows_curve = { 0.25, 0.9, 0.3, 1.0 },
        workspaces = "slide",
        workspaces_curve = { 0.3, 1.15, 0.4, 1.0 },
    },
    ------------------
    ---- SHADOW ------
    ------------------
    shadowEnabled         = true,
    shadowRange           = 15,
    shadowRenderPower     = 4,
    shadowOffset          = 0,
    windowGlow            = 0,
    ------------------
    ---- MISC --------
    ------------------
    cursorTheme           = "Bibata-Modern-Classic",
    cursorSize            = 24,
    gameTearing           = false,
    ------------------
    ---- FONT --------
    ------------------
    fontName              = "Noto Sans",
    ------------------
    ---- GENERAL SETTINGS --------
    ------------------
    workspacesPerMonitor              = 10,
    ------------------
    ---- APPS --------
    ------------------
    -- The terminal picked in Settings > Default Apps (SUPER + Return).
    terminal = "alacritty",
    ------------------
    ---- KEYBINDS ----
    ------------------
    -- Shortcuts changed in the shell's shortcut list (SUPER + /): the
    -- default keys, and the keys now ("" when turned off).
    keybinds = {
    },
    ------------------
    ---- MONITORS ----
    ------------------
    -- Screens set in Settings > Displays, by description (or name, for
    -- the ones without one). The others get monitors.lua's default.
    monitors = {
    },
}