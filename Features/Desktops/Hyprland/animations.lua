-- Animations (Niri: 452ms * slowdown 0.8 = 361.6ms ~= 3.6 deciseconds)

hl.curve("softLander", {
    type = "bezier",
    points = { { 0.2, 1.0 }, { 0.2, 1.0 } },
})

local anim_speed = 3.6
hl.animation({ leaf = "windows",     enabled = true, speed = anim_speed, bezier = "softLander" })
hl.animation({ leaf = "windowsIn",   enabled = true, speed = anim_speed, bezier = "softLander" })
hl.animation({ leaf = "windowsOut",  enabled = true, speed = anim_speed, bezier = "softLander" })
hl.animation({ leaf = "windowsMove", enabled = true, speed = anim_speed, bezier = "softLander" })
hl.animation({ leaf = "workspaces",  enabled = true, speed = anim_speed, bezier = "softLander", style = "slidevert" })
hl.animation({ leaf = "fade",        enabled = true, speed = anim_speed, bezier = "softLander" })
hl.animation({ leaf = "layers",      enabled = true, speed = anim_speed, bezier = "softLander" })
