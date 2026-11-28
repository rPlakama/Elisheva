-- General, Scrolling Layout, Decoration, Window Groups & Misc

hl.config({
    general = {
        layout = "scrolling",
        gaps_in = 3,
        gaps_out = 5,
        border_size = 0,
    },

    scrolling = {
        fullscreen_on_one_column = true,
        column_width = 0.333333,
        explicit_column_widths = "0.333333, 0.666667",
        focus_fit_method = 1, -- fit (matches Niri center-focused-column "never")
        follow_focus = 1,
        direction = "right",
    },

    decoration = {
        rounding = 0,
        active_opacity = 1.0,
        inactive_opacity = 0.92,
        blur = {
            enabled = true,
            passes = 5,
            size = 2,
            noise = 0.03,
            vibrancy = 0.6,
            ignore_opacity = true,
            new_optimizations = true,
        },
        shadow = {
            enabled = true,
            offset = "0 5",
            range = 10,
            render_power = 3,
            color = "rgba(00000070)",
        },
    },

    group = {
        col = {
            border_active = "rgba(ffffff40)",
            border_inactive = "rgba(00000040)",
        },
        groupbar = {
            enabled = true,
            disable_when_only = true,
            font_size = 10,
            height = 14,
            indicator_height = 2,
            col = {
                active = "rgba(ffffff66)",
                inactive = "rgba(202020aa)",
            },
        },
    },

    misc = {
        disable_hyprland_logo = true,
        disable_splash_rendering = true,
    },
})
