-- Window Rules

hl.window_rule({
    name = "steam-notification-toasts",
    match = {
        class = "^(steam)$",
        title = "^notificationtoasts_\\d+_desktop$",
    },
    float = true,
    no_initial_focus = true,
    move = { "monitor_w - window_w - 10", "monitor_h - window_h - 10" },
})

hl.window_rule({
    name = "generic-pip",
    match = {
        title = "^Picture in picture$",
    },
    float = true,
    size = { "480", "270" },
    move = { "10", "monitor_h - window_h - 10" },
})

hl.window_rule({
    name = "helium-pip",
    match = {
        class = "^(helium)$",
        title = "^Picture-in-Picture.*",
    },
    float = true,
    move = { "20", "monitor_h - window_h - 20" },
})
