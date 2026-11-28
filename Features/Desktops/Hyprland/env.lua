-- Cursor & Environment Variables

local cursor_theme = "@cursorTheme@"
local cursor_size = "@cursorSize@"

hl.env("XCURSOR_THEME", cursor_theme)
hl.env("XCURSOR_SIZE", cursor_size)
hl.env("HYPRCURSOR_THEME", cursor_theme)
hl.env("HYPRCURSOR_SIZE", cursor_size)

hl.on("hyprland.start", function()
    hl.exec_cmd(string.format("hyprctl setcursor %q %s", cursor_theme, cursor_size))
    hl.exec_cmd("dbus-update-activation-environment --systemd XCURSOR_THEME XCURSOR_SIZE HYPRCURSOR_THEME HYPRCURSOR_SIZE")
    hl.exec_cmd("xrdb -merge ~/.Xresources")
end)
