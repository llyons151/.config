-- Hyprland 0.57+ Lua config.
-- Ported 2026-11-03 from hyprland.conf (Hyprland 0.57 dropped hyprlang .conf support).
-- The old hyprland.conf is kept for reference only; it is no longer read.

-- ---------- WALLPAPER-DERIVED COLORS (pywal) ----------
-- pywal still writes ~/.cache/wal/colors-hypr.conf in the old `$name = value` format
-- (and apply_wal.sh edits it), so parse that file instead of changing the pipeline.
local function read_wal_colors()
    local colors = {
        col_active   = "rgba(cfdee9ff)",
        col_inactive = "rgba(909ba3ff)",
    }
    local f = io.open(os.getenv("HOME") .. "/.cache/wal/colors-hypr.conf", "r")
    if f then
        for line in f:lines() do
            local name, value = line:match("^%s*%$([%w_]+)%s*=%s*(.-)%s*$")
            if name and value ~= "" then colors[name] = value end
        end
        f:close()
    end
    return colors
end
local wal = read_wal_colors()

-- ---------- ENV ----------
hl.env("LIBVA_DRIVER_NAME", "nvidia")
hl.env("__GLX_VENDOR_LIBRARY_NAME", "nvidia")
hl.env("GBM_BACKEND", "nvidia-drm")
hl.env("ELECTRON_OZONE_PLATFORM_HINT", "auto")
hl.env("XDG_SESSION_TYPE", "wayland")
hl.env("XDG_CURRENT_DESKTOP", "Hyprland")
hl.env("QT_QPA_PLATFORMTHEME", "gtk3")
hl.env("MOZ_ENABLE_WAYLAND", "1")

-- ---------- MONITORS ----------
-- External monitor (DP-2) on the LEFT, laptop (eDP-2) on the RIGHT
hl.monitor({ output = "DP-2",  mode = "1920x1080@60",  position = "0x0",    scale = 1 })
hl.monitor({ output = "eDP-2", mode = "1920x1080@165", position = "1920x0", scale = 1 })
hl.monitor({ output = "",      mode = "preferred",     position = "auto",   scale = 1 })

-- ----- Workspace → Monitor mapping -----
-- Laptop screen (eDP-2) gets workspaces 1–5
for i = 1, 5 do
    hl.workspace_rule({ workspace = tostring(i), monitor = "eDP-2" })
end
-- External monitor (DP-1) gets workspaces 6–8 (kept as DP-1, same as the old config)
for i = 6, 8 do
    hl.workspace_rule({ workspace = tostring(i), monitor = "DP-1" })
end

-- ---------- LOOK, FEEL, INPUT ----------
hl.config({
    input = {
        kb_layout     = "us",
        follow_mouse  = 1,
        sensitivity   = -0.25,
        accel_profile = "adaptive",

        touchpad = {
            natural_scroll          = true,
            disable_while_typing    = true,
            tap_to_click            = true,
            clickfinger_behavior    = true,
            middle_button_emulation = true,
            drag_lock               = true,
            scroll_factor           = 0.60,
        },
    },

    general = {
        layout      = "dwindle",
        gaps_in     = 2,
        gaps_out    = 2,
        border_size = 1,
        col = {
            active_border   = wal.col_active,
            inactive_border = wal.col_inactive,
        },
    },

    decoration = {
        rounding = 2,
        blur = {
            enabled = true,
            size    = 8,
            passes  = 3,
        },
    },

    animations = {
        enabled = true,
    },

    misc = {
        disable_splash_rendering = true, -- was `splash = false`
    },
})

-- Animations
hl.curve("snappy", { type = "bezier", points = { {0.25, 0.9}, {0.3, 1} } })
hl.curve("smooth", { type = "bezier", points = { {0.4, 0.0}, {0.2, 1} } })

hl.animation({ leaf = "windows",    enabled = true, speed = 4, bezier = "snappy", style = "slide" })
hl.animation({ leaf = "windowsIn",  enabled = true, speed = 4, bezier = "snappy", style = "slide" })
hl.animation({ leaf = "windowsOut", enabled = true, speed = 3, bezier = "snappy", style = "slide" })
hl.animation({ leaf = "fade",       enabled = true, speed = 4, bezier = "smooth" })
hl.animation({ leaf = "border",     enabled = true, speed = 5, bezier = "smooth" })
hl.animation({ leaf = "workspaces", enabled = true, speed = 4, bezier = "snappy", style = "slidefade" })
hl.animation({ leaf = "layers",     enabled = true, speed = 4, bezier = "snappy", style = "fade" })

-- Glass effect for waybar (was: blurls + layerrule blur/ignorezero)
hl.layer_rule({
    name         = "waybar-glass",
    match        = { namespace = "waybar" },
    blur         = true,
    ignore_alpha = 0,
})

-- Window rules
hl.window_rule({
    name  = "waypaper-float",
    match = { class = "waypaper" },
    float = true,
})

-- ---------- AUTOSTART ----------
hl.on("hyprland.start", function()
    -- Bring up the systemd user session so graphical-session.target activates.
    -- Without this, xdg-desktop-portal (Requisite=graphical-session.target) never
    -- starts, and Flameshot can't capture on Wayland. Must run before anything else.
    hl.exec_cmd("systemctl --user import-environment WAYLAND_DISPLAY XDG_CURRENT_DESKTOP DISPLAY XDG_SESSION_TYPE HYPRLAND_INSTANCE_SIGNATURE")
    hl.exec_cmd("dbus-update-activation-environment --systemd WAYLAND_DISPLAY XDG_CURRENT_DESKTOP DISPLAY XDG_SESSION_TYPE HYPRLAND_INSTANCE_SIGNATURE")
    hl.exec_cmd("systemctl --user start hyprland-session.target")

    -- hyprpaper 0.8.5 no longer accepts `hyprctl hyprpaper` commands (what waypaper uses),
    -- so waypaper's backend is now swww (changed 2026-11-03).
    hl.exec_cmd("swww-daemon")
    -- themer boot runs `waypaper --restore` itself unless a theme is active
    hl.exec_cmd(os.getenv("HOME") .. "/.local/bin/themer boot || waypaper --restore")
    hl.exec_cmd(os.getenv("HOME") .. "/.local/opt/waybar-0.16/bin/waybar") -- 0.16: workspace clicks work with Lua config; back to "waybar" once pacman has >= 0.16
end)

-- ---------- KEYS ----------
local mod = "SUPER"
local function key(k) return mod .. " + " .. k end
local function skey(k) return mod .. " + SHIFT + " .. k end
local HOME = os.getenv("HOME")

hl.bind(key("T"), hl.dsp.exec_cmd("kitty"))
hl.bind(key("W"), hl.dsp.exec_cmd("firefox"))
hl.bind(key("E"), hl.dsp.exec_cmd("dolphin"))
hl.bind(key("P"), hl.dsp.exec_cmd("waypaper"))
hl.bind(key("D"), hl.dsp.exec_cmd("wofi --show drun --normal-window --conf ~/.config/wofi/config --style ~/.config/wofi/style.css"))
hl.bind(key("Q"), hl.dsp.window.close())
hl.bind(key("M"), hl.dsp.window.float({ action = "toggle" }))

-- Volume
hl.bind(key("minus"), hl.dsp.exec_cmd("pactl set-sink-volume @DEFAULT_SINK@ -5%"))
hl.bind(key("equal"), hl.dsp.exec_cmd("pactl set-sink-volume @DEFAULT_SINK@ +5%"))
hl.bind(key("0"),     hl.dsp.exec_cmd("pactl set-sink-volume @DEFAULT_SINK@ 0%"))
hl.bind(key("9"),     hl.dsp.exec_cmd("pactl set-sink-volume @DEFAULT_SINK@ 100%"))

-- Session
hl.bind(skey("R"), hl.dsp.reload_config())
hl.bind(skey("E"), hl.dsp.exit())
hl.bind(skey("P"), hl.dsp.exec_cmd("systemctl poweroff"))
hl.bind(skey("R"), hl.dsp.exec_cmd("systemctl reboot")) -- NOTE: same key as reload above (was like this in the old config too)

-- wayvnc remote desktop toggle (added 2026-09-07)
hl.bind(skey("V"), hl.dsp.exec_cmd(HOME .. "/.config/hypr/scripts/vnc-toggle.sh"))
hl.bind(key("F"),  hl.dsp.exec_cmd(HOME .. "/.config/hypr/scripts/focus_mode.sh"))

-- Screenshots (grim + slurp): select a region, copy it to the clipboard
hl.bind("Print", hl.dsp.exec_cmd('grim -g "$(slurp)" - | wl-copy'))

-- Workspaces 1–8: switch / move window
for i = 1, 8 do
    hl.bind(key(tostring(i)),  hl.dsp.focus({ workspace = i }))
    hl.bind(skey(tostring(i)), hl.dsp.window.move({ workspace = i }))
end

-- Focus windows with arrow keys
hl.bind(key("left"),  hl.dsp.focus({ direction = "left" }))
hl.bind(key("right"), hl.dsp.focus({ direction = "right" }))
hl.bind(key("up"),    hl.dsp.focus({ direction = "up" }))
hl.bind(key("down"),  hl.dsp.focus({ direction = "down" }))

-- Move window with mouse, resize with SUPER+SHIFT+arrows
hl.bind(key("mouse:272"), hl.dsp.window.drag(), { mouse = true })
hl.bind(skey("left"),  hl.dsp.window.resize({ x = -80, y = 0,   relative = true }))
hl.bind(skey("right"), hl.dsp.window.resize({ x = 80,  y = 0,   relative = true }))
hl.bind(skey("up"),    hl.dsp.window.resize({ x = 0,   y = -80, relative = true }))
hl.bind(skey("down"),  hl.dsp.window.resize({ x = 0,   y = 80,  relative = true }))

-- --- Claude Code voice I/O ---
hl.bind(key("V"),      hl.dsp.exec_cmd(HOME .. "/.claude/voice/arm.sh"))   -- mic on/off
-- hl.on("hyprland.start", function() hl.exec_cmd(HOME .. "/.claude/voice/arm.sh start") end) -- paused 2026-08-27
hl.bind(skey("V"),     hl.dsp.exec_cmd(HOME .. "/.claude/voice/mute.sh"))  -- toggle spoken replies (NOTE: shares SUPER+SHIFT+V with vnc-toggle, as before)
hl.bind(key("Escape"), hl.dsp.exec_cmd(HOME .. "/.claude/voice/shush.sh")) -- stop talking right now

-- --- Screen brightness (repeats while held, works on lock screen) ---
hl.bind("XF86MonBrightnessUp",   hl.dsp.exec_cmd("brightnessctl set +5%"), { locked = true, repeating = true })
hl.bind("XF86MonBrightnessDown", hl.dsp.exec_cmd("brightnessctl set 5%-"), { locked = true, repeating = true })

-- --- Screen off/on (for overnight runs) ---
hl.bind(key("O"), hl.dsp.dpms({ action = "toggle" }))

-- ---------- OPENSKY (added 2026-12-16) ----------
hl.bind("SUPER + ALT + O",      hl.dsp.exec_cmd(HOME .. "/.local/bin/opensky"))         -- open / show bar
hl.bind("SUPER + ALT + Escape", hl.dsp.exec_cmd(HOME .. "/.local/bin/opensky --stop"))  -- stop session, hide bar
hl.window_rule({
    name  = "opensky-bar",
    match = { title = "^Opensky$" },
    float = true,
    pin   = true,
    decorate = false,  -- no Hyprland border/shadow; the popup draws its own
    move  = { "monitor_w * 0.5 - window_w * 0.5", 42 },
})
hl.window_rule({
    name             = "opensky-annotations",
    match            = { title = "^Opensky Overlay$" },
    float            = true,
    no_focus         = true,
    no_initial_focus = true,
    move             = { 0, 0 },
    size             = { "monitor_w", "monitor_h" },
})

-- ---------- THEMER (added 2026-12-21) ----------
hl.bind(skey("T"),         hl.dsp.exec_cmd(HOME .. "/.local/bin/themer"))       -- theme picker
hl.bind("SUPER + ALT + T", hl.dsp.exec_cmd(HOME .. "/.local/bin/themer next"))  -- next theme
hl.layer_rule({ name = "themer-overlay", match = { namespace = "^themer$" }, no_anim = true })
hl.layer_rule({ name = "themer-picker",  match = { namespace = "^themer-picker$" }, no_anim = true, blur = true })
-- Look of the active theme. No file means no theme: everything above applies as is.
do
    local path = HOME .. "/.config/themer/current/hyprland.lua"
    local f = io.open(path, "r")
    if f then f:close(); pcall(dofile, path) end
end
