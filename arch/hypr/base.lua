-- Starling base Hyprland configuration (Hyprland 0.57+ Lua)
-- User overrides go in ~/.config/hypr/local.lua; shares DMS bar, dock, themes, plugins, and Starling hotkeys.

------------------
---- MONITORS ----
------------------

hl.monitor({
    output   = "",
    mode     = "preferred",
    position = "auto",
    scale    = "auto",
})

-------------------------------
---- ENVIRONMENT VARIABLES ----
-------------------------------

hl.env("XDG_CURRENT_DESKTOP", "Hyprland")
hl.env("XDG_SESSION_TYPE", "wayland")
hl.env("XDG_SESSION_DESKTOP", "Hyprland")
hl.env("QT_QPA_PLATFORM", "wayland")
hl.env("ELECTRON_OZONE_PLATFORM_HINT", "auto")
hl.env("XCURSOR_SIZE", "24")
hl.env("HYPRCURSOR_SIZE", "24")

-------------------
---- AUTOSTART ----
-------------------

hl.on("hyprland.start", function()
    hl.exec_cmd("dbus-update-activation-environment --systemd WAYLAND_DISPLAY XDG_CURRENT_DESKTOP XDG_SESSION_TYPE XDG_SESSION_DESKTOP HYPRLAND_INSTANCE_SIGNATURE")
    hl.exec_cmd("systemctl --user import-environment WAYLAND_DISPLAY XDG_CURRENT_DESKTOP XDG_SESSION_TYPE XDG_SESSION_DESKTOP HYPRLAND_INSTANCE_SIGNATURE")
    hl.exec_cmd("systemctl --user restart xdg-desktop-portal.service")
    hl.exec_cmd("systemctl --user start graphical-session.target dms.service dsearch.service")
end)

-----------------------
---- LOOK AND FEEL ----
-----------------------

hl.config({
    general = {
        gaps_in  = 4,
        gaps_out = 6,
        border_size = 2,
        col = {
            active_border   = "rgb(2fb5a0)",
            inactive_border = "rgba(3a3f55aa)",
        },
        resize_on_border = true,
        allow_tearing = false,
        layout = "dwindle",
    },

    decoration = {
        rounding       = 12,
        rounding_power = 2,
        active_opacity   = 1.0,
        inactive_opacity = 1.0,
        shadow = {
            enabled      = true,
            range        = 16,
            render_power = 3,
            color        = "rgba(00000055)",
        },
        blur = {
            enabled  = true,
            size     = 5,
            passes   = 2,
            vibrancy = 0.1696,
        },
    },

    animations = {
        enabled = true,
    },

    dwindle = {
        preserve_split = true,
        smart_split    = false,
    },

    master = {
        new_status = "master",
    },

    misc = {
        force_default_wallpaper  = 0,
        disable_hyprland_logo    = true,
        disable_splash_rendering = true,
    },

    xwayland = {
        force_zero_scaling = false,
    },

    layers = {
        allow_new_top_layers_over_existing_fullscreen = true,
    },

    input = {
        kb_layout          = "us",
        follow_mouse       = 1,
        numlock_by_default = true,
        touchpad = {
            natural_scroll       = true,
            tap_to_click         = true,
            clickfinger_behavior = true,
        },
    },
})

-- Curves & animations (snappy Starling feel)
hl.curve("easeOutQuint", { type = "bezier", points = { {0.23, 1},  {0.32, 1}  } })
hl.curve("almostLinear", { type = "bezier", points = { {0.5, 0.5}, {0.75, 1}  } })
hl.curve("quick",        { type = "bezier", points = { {0.15, 0},  {0.1, 1}   } })
hl.curve("easy",         { type = "spring", mass = 1, stiffness = 260, damping = 26 })

hl.animation({ leaf = "global",     enabled = true, speed = 10, bezier = "default" })
hl.animation({ leaf = "border",     enabled = true, speed = 5,  bezier = "easeOutQuint" })
hl.animation({ leaf = "windows",    enabled = true, speed = 4,  spring = "easy" })
hl.animation({ leaf = "windowsIn",  enabled = true, speed = 4,  spring = "easy",         style = "popin 87%" })
hl.animation({ leaf = "windowsOut", enabled = true, speed = 2,  bezier = "quick",        style = "popin 87%" })
hl.animation({ leaf = "fade",       enabled = true, speed = 3,  bezier = "quick" })
hl.animation({ leaf = "workspaces", enabled = true, speed = 3,  bezier = "easeOutQuint", style = "slide" })

-- 3-finger horizontal swipe switches workspaces
hl.gesture({
    fingers   = 3,
    direction = "horizontal",
    action    = "workspace",
})

-- Load DMS-managed theme, layout, input, outputs & window rules
pcall(require, "dms.colors")
pcall(require, "dms.layout")
pcall(require, "dms.input")
pcall(require, "dms.windowrules")
pcall(require, "dms.outputs")
pcall(require, "dms.cursor")

-- Ensure DMS overlays never tween/lag even before dms.layout regenerates
hl.layer_rule({ match = { namespace = "^(quickshell)$" }, no_anim = true })
hl.layer_rule({ match = { namespace = "^dms:.*" }, no_anim = true })

-- Moderate window rounding (8px instead of DMS default 16px) so Firefox/GTK tooltips don't clip
hl.config({
    decoration = {
        rounding = 8,
    },
})

--------------------------------
---- WINDOWS AND WORKSPACES ----
--------------------------------

-- 5 persistent workspaces (shown 1..5 in the numbered DMS bar switcher)
for i = 1, 5 do
    hl.workspace_rule({ workspace = tostring(i), persistent = true })
end

-- Drop-down console special workspace (Super + `)
hl.workspace_rule({
    workspace        = "special:console",
    on_created_empty = "foot --app-id starling-console",
})

hl.window_rule({
    name   = "starling-dialog",
    match  = { class = "^org\\.starling\\.dialog$" },
    float  = true,
    size   = "820 480",
    center = true,
})

hl.window_rule({
    name   = "starling-console",
    match  = { class = "^starling-console$" },
    float  = true,
    size   = "80% 60%",
    center = true,
})

hl.window_rule({
    name  = "picture-in-picture",
    match = { title = "^Picture-in-Picture$" },
    float = true,
    pin   = true,
})

hl.window_rule({
    name     = "steam-notifications",
    match    = { class = "^steam$", title = "^notificationtoasts_\\d+_desktop$" },
    float    = true,
    no_focus = true,
    rounding = 0,
})

hl.window_rule({
    name     = "fix-xwayland-drags",
    match    = {
        class      = "^$",
        title      = "^$",
        xwayland   = true,
        float      = true,
        fullscreen = false,
        pin        = false,
    },
    no_focus = true,
})

---------------------
---- KEYBINDINGS ----
---------------------

local mod = "SUPER"

-- Apps
hl.bind(mod .. " + Return",         hl.dsp.exec_cmd("xdg-terminal-exec"),               { desc = "Terminal" })
hl.bind(mod .. " + SHIFT + Return", hl.dsp.exec_cmd("starling browser"),                { desc = "Browser" })
hl.bind(mod .. " + SHIFT + B",      hl.dsp.exec_cmd("starling browser"),                { desc = "Browser" })
hl.bind(mod .. " + SHIFT + F",      hl.dsp.exec_cmd("nautilus"),                        { desc = "Files" })
hl.bind(mod .. " + SHIFT + T",      hl.dsp.exec_cmd("dms ipc call processlist toggle"), { desc = "Activity" })
hl.bind("CTRL + SHIFT + Escape",    hl.dsp.exec_cmd("dms ipc call processlist toggle"), { desc = "Activity" })

-- Starling & DMS Launcher / Menus
hl.bind(mod .. " + Space",            hl.dsp.exec_cmd("starling menu"),                       { desc = "Starling menu" })
hl.bind(mod .. " + ALT + Space",      hl.dsp.exec_cmd("dms ipc call launcher toggle"),        { desc = "App launcher" })
hl.bind(mod .. " + D",                hl.dsp.exec_cmd("dms ipc call launcher toggle"),        { desc = "App launcher" })
hl.bind(mod .. " + grave",            hl.dsp.workspace.toggle_special("console"),             { desc = "Drop-down console" })
hl.bind(mod .. " + SHIFT + U",        hl.dsp.exec_cmd("starling desktop show"),               { desc = "Agent desktop" })
hl.bind(mod .. " + O",                hl.dsp.exec_cmd("dms ipc call hypr toggleOverview"),    { desc = "Overview" })
hl.bind(mod .. " + CTRL + X",         hl.dsp.exec_cmd("starling panel"),                      { desc = "Agents panel" })
hl.bind(mod .. " + SHIFT + CTRL + A", hl.dsp.exec_cmd("starling agent"),                      { desc = "Agent" })
hl.bind("ALT + Space",                hl.dsp.exec_cmd("voxtype record toggle"),               { desc = "Dictation on/off" })
hl.bind(mod .. " + K",                hl.dsp.exec_cmd("dms ipc call hypr toggleBinds"),       { desc = "Keyboard shortcuts" })
hl.bind(mod .. " + Escape",           hl.dsp.exec_cmd("starling menu system"),                { desc = "System menu" })
hl.bind(mod .. " + CTRL + L",         hl.dsp.exec_cmd("dms ipc call lock lock"),              { desc = "Lock" })
hl.bind(mod .. " + CTRL + V",         hl.dsp.exec_cmd("dms ipc call clipboard toggle"),       { desc = "Clipboard history" })
hl.bind(mod .. " + CTRL + T",         hl.dsp.exec_cmd("starling theme"),                      { desc = "Themes" })
hl.bind(mod .. " + CTRL + comma",     hl.dsp.exec_cmd("dms ipc call settings focusOrToggle"), { desc = "Settings" })
hl.bind(mod .. " + CTRL + Space",     hl.dsp.exec_cmd("dms ipc call dankdash wallpaper"),     { desc = "Wallpapers" })

-- Window management (Hyprland dwindle + Starling binds)
hl.bind(mod .. " + W",         hl.dsp.window.close(),                      { desc = "Close window" })
hl.bind(mod .. " + Q",         hl.dsp.window.close(),                      { desc = "Close window" })
hl.bind(mod .. " + T",         hl.dsp.window.float({ action = "toggle" }), { desc = "Float / tile" })
hl.bind(mod .. " + V",         hl.dsp.window.float({ action = "toggle" }), { desc = "Float / tile" })
hl.bind(mod .. " + F",         hl.dsp.window.fullscreen({ mode = 0 }),     { desc = "Full screen" })
hl.bind(mod .. " + ALT + F",   hl.dsp.window.fullscreen({ mode = 1 }),     { desc = "Maximize" })
hl.bind(mod .. " + J",         hl.dsp.layout("togglesplit"),               { desc = "Toggle split" })
hl.bind(mod .. " + P",         hl.dsp.window.pseudo(),                     { desc = "Pseudotile" })
hl.bind(mod .. " + G",         hl.dsp.group.toggle(),                      { desc = "Tabbed group" })
hl.bind(mod .. " + SHIFT + E", hl.dsp.exit(),                              { desc = "Exit Hyprland" })

-- Focus & move windows / monitors
hl.bind(mod .. " + left",          hl.dsp.focus({ direction = "left" }))
hl.bind(mod .. " + right",         hl.dsp.focus({ direction = "right" }))
hl.bind(mod .. " + up",            hl.dsp.focus({ direction = "up" }))
hl.bind(mod .. " + down",          hl.dsp.focus({ direction = "down" }))
hl.bind(mod .. " + H",             hl.dsp.focus({ direction = "left" }))
hl.bind(mod .. " + L",             hl.dsp.focus({ direction = "right" }))
hl.bind(mod .. " + SHIFT + left",  hl.dsp.window.move({ direction = "left" }))
hl.bind(mod .. " + SHIFT + right", hl.dsp.window.move({ direction = "right" }))
hl.bind(mod .. " + SHIFT + up",    hl.dsp.window.move({ direction = "up" }))
hl.bind(mod .. " + SHIFT + down",  hl.dsp.window.move({ direction = "down" }))
hl.bind(mod .. " + ALT + left",    hl.dsp.focus({ monitor = "left" }))
hl.bind(mod .. " + ALT + right",   hl.dsp.focus({ monitor = "right" }))
hl.bind(mod .. " + ALT + up",      hl.dsp.focus({ monitor = "up" }))
hl.bind(mod .. " + ALT + down",    hl.dsp.focus({ monitor = "down" }))

-- Resize with mouse or keys
hl.bind(mod .. " + mouse:272",     hl.dsp.window.drag(),   { mouse = true })
hl.bind(mod .. " + mouse:273",     hl.dsp.window.resize(), { mouse = true })
hl.bind(mod .. " + minus",         hl.dsp.window.resize({ x = -40, y = 0, relative = true }), { repeating = true })
hl.bind(mod .. " + equal",         hl.dsp.window.resize({ x = 40,  y = 0, relative = true }), { repeating = true })
hl.bind(mod .. " + SHIFT + minus", hl.dsp.window.resize({ x = 0, y = -40, relative = true }), { repeating = true })
hl.bind(mod .. " + SHIFT + equal", hl.dsp.window.resize({ x = 0, y = 40,  relative = true }), { repeating = true })

-- Workspaces 1-10 & scratchpad
for i = 1, 10 do
    local key = i % 10
    hl.bind(mod .. " + " .. key,         hl.dsp.focus({ workspace = i }))
    hl.bind(mod .. " + SHIFT + " .. key, hl.dsp.window.move({ workspace = i }))
end
hl.bind(mod .. " + Tab",         hl.dsp.focus({ workspace = "e+1" }))
hl.bind(mod .. " + SHIFT + Tab", hl.dsp.focus({ workspace = "e-1" }))
hl.bind(mod .. " + CTRL + Tab",  hl.dsp.focus({ workspace = "previous" }))
hl.bind(mod .. " + mouse_down",  hl.dsp.focus({ workspace = "e+1" }))
hl.bind(mod .. " + mouse_up",    hl.dsp.focus({ workspace = "e-1" }))
hl.bind(mod .. " + S",           hl.dsp.workspace.toggle_special("scratchpad"),            { desc = "Scratchpad" })
hl.bind(mod .. " + CTRL + S",    hl.dsp.window.move({ workspace = "special:scratchpad" }), { desc = "Send to scratchpad" })

-- Screenshots & OCR
hl.bind("Print",               hl.dsp.exec_cmd("dms screenshot"),        { desc = "Screenshot region" })
hl.bind("CTRL + Print",        hl.dsp.exec_cmd("dms screenshot full"),   { desc = "Screenshot screen" })
hl.bind("ALT + Print",         hl.dsp.exec_cmd("dms screenshot window"), { desc = "Screenshot window" })
hl.bind(mod .. " + SHIFT + S", hl.dsp.exec_cmd("dms screenshot"),        { desc = "Screenshot region" })
hl.bind(mod .. " + Print",     hl.dsp.exec_cmd("starling-ocr"),          { desc = "Copy text from screen (OCR)" })

-- Media, Volume (DMS + starlingVolumeOsd), & Brightness
hl.bind("XF86AudioRaiseVolume",  hl.dsp.exec_cmd("dms ipc call audio increment 5"),           { locked = true, repeating = true })
hl.bind("XF86AudioLowerVolume",  hl.dsp.exec_cmd("dms ipc call audio decrement 5"),           { locked = true, repeating = true })
hl.bind("XF86AudioMute",         hl.dsp.exec_cmd("dms ipc call audio mute"),                  { locked = true })
hl.bind("XF86AudioMicMute",      hl.dsp.exec_cmd("dms ipc call mic mute"),                    { locked = true })
hl.bind("XF86AudioPlay",         hl.dsp.exec_cmd("dms ipc call mpris playPause"),             { locked = true })
hl.bind("XF86AudioPause",        hl.dsp.exec_cmd("dms ipc call mpris playPause"),             { locked = true })
hl.bind("XF86AudioNext",         hl.dsp.exec_cmd("dms ipc call mpris next"),                  { locked = true })
hl.bind("XF86AudioPrev",         hl.dsp.exec_cmd("dms ipc call mpris previous"),              { locked = true })
hl.bind("XF86MonBrightnessUp",   hl.dsp.exec_cmd("dms ipc call brightness increment 10 \"\""), { locked = true, repeating = true })
hl.bind("XF86MonBrightnessDown", hl.dsp.exec_cmd("dms ipc call brightness decrement 10 \"\""), { locked = true, repeating = true })
