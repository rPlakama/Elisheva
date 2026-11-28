-- Noctalia Shell binds & rules for Hyprland v0.55+ Lua
local mod = "SUPER"

hl.window_rule({
    name = "noctalia-btop-inhibit",
    match = {
        class = "^foot$",
        title = "^btop-systemd-inhibit$",
    },
    scrolling_width = 0.6,
})

hl.bind("CTRL + ALT + A", hl.dsp.exec_cmd("noctalia msg panel-toggle control-center"))
hl.bind("CTRL + ALT + S", hl.dsp.exec_cmd("noctalia msg panel-toggle session"))
hl.bind("CTRL + ALT + W", hl.dsp.exec_cmd("noctalia msg panel-toggle wallpaper"))
hl.bind("CTRL + ALT + D", hl.dsp.exec_cmd("noctalia msg wallpaper-random"))
hl.bind("CTRL + ALT + Q", hl.dsp.exec_cmd("noctalia msg power-cycle"))

hl.bind(mod .. " + Space", hl.dsp.exec_cmd("noctalia msg panel-toggle launcher"))
hl.bind(mod .. " + V", hl.dsp.exec_cmd("noctalia msg panel-toggle clipboard"))

-- Fills Niri's overview & built-in screenshot via Noctalia IPC
hl.bind(mod .. " + Tab", hl.dsp.exec_cmd("noctalia msg window-switcher"))
hl.bind("Print", hl.dsp.exec_cmd("noctalia msg screenshot-region"))

hl.bind("XF86MonBrightnessUp", hl.dsp.exec_cmd("noctalia msg brightness-up"), { locked = true, repeating = true })
hl.bind("XF86MonBrightnessDown", hl.dsp.exec_cmd("noctalia msg brightness-down"), { locked = true, repeating = true })
