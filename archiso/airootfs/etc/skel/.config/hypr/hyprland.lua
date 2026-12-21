-- Kiln's Hyprland: upstream's example config (keys, layouts, animations), then
-- the Kiln Mars look and the programs a desktop needs at login. Make it yours:
-- edit this file, or replace it entirely; the example is /usr/share/hypr/hyprland.lua.
dofile("/usr/share/hypr/hyprland.lua")

hl.config({
    general = {
        gaps_in     = 6,
        gaps_out    = 14,
        border_size = 2,
        col = {
            active_border   = { colors = { "rgba(e76b36ff)", "rgba(ff985fff)" }, angle = 45 },
            inactive_border = "rgba(3a302baa)",
        },
    },
    decoration = {
        rounding = 12,
        shadow = {
            enabled      = true,
            range        = 18,
            render_power = 3,
            color        = 0x66000000,
        },
        blur = {
            enabled  = true,
            size     = 8,
            passes   = 2,
            vibrancy = 0.17,
        },
    },
    misc = {
        force_default_wallpaper = 0,
        disable_hyprland_logo   = true,
    },
})

-- Workspaces slide in from the side they are on instead of upstream's plain fade.
hl.animation({ leaf = "workspaces",       enabled = true, speed = 3.5, bezier = "easeOutQuint", style = "slidefade 15%" })
hl.animation({ leaf = "specialWorkspace", enabled = true, speed = 3.5, bezier = "easeOutQuint", style = "slidefadevert 15%" })

-- Upstream starts nothing: add the wallpaper, a bar, notifications and the
-- password prompt apps use to ask for admin rights.
hl.on("hyprland.start", function ()
    hl.exec_cmd("swaybg -m fill -i /usr/share/kiln/background.png")
    hl.exec_cmd("waybar")
    hl.exec_cmd("mako")
    hl.exec_cmd("systemctl --user start hyprpolkitagent")
end)
