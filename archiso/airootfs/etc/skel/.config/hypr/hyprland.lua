-- Hyprland's own example config, plus Kiln's Mars wallpaper. Replace this file
-- with your own config whenever you like; the example is
-- /usr/share/hypr/hyprland.lua.
dofile("/usr/share/hypr/hyprland.lua")

hl.config({
    misc = {
        force_default_wallpaper = 0,
        disable_hyprland_logo   = true,
    },
})

hl.on("hyprland.start", function ()
    hl.exec_cmd("swaybg -m fill -i /usr/share/kiln/background.png")
end)
