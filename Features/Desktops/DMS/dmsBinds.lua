-- DankMaterialShell (DMS) binds for Hyprland v0.55+ Lua
local mod = "SUPER"

hl.bind("CTRL + ALT + A", hl.dsp.exec_cmd("dms ipc call control-center toggle"))
hl.bind("CTRL + ALT + S", hl.dsp.exec_cmd("dms ipc call sessions open"))
hl.bind("CTRL + ALT + W", hl.dsp.exec_cmd("dms ipc call dash toggle wallpaper"))
hl.bind("CTRL + ALT + D", hl.dsp.exec_cmd("dms ipc call wallpaper next"))
hl.bind("CTRL + ALT + Q", hl.dsp.exec_cmd("dms ipc call powermenu toggle"))

hl.bind(mod .. " + Space", hl.dsp.exec_cmd("dms ipc call spotlight toggle"))
hl.bind(mod .. " + V", hl.dsp.exec_cmd("dms ipc call clipboard toggle"))

hl.bind("XF86MonBrightnessUp", hl.dsp.exec_cmd("dms ipc call brightness increment 5 ''"), { locked = true, repeating = true })
hl.bind("XF86MonBrightnessDown", hl.dsp.exec_cmd("dms ipc call brightness decrement 5 ''"), { locked = true, repeating = true })
