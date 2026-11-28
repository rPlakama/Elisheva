-- Input, Cursor Warping, Workspace Back-and-Forth & Dynamic Touchpad Sensitivity

hl.config({
    input = {
        kb_layout = "@keyboardLayout@",
        kb_options = "caps:swapescape",
        repeat_delay = 600,
        repeat_rate = 25,
        numlock_by_default = true,
        follow_mouse = 0,
        sensitivity = -0.5, -- global mouse accel-speed; touchpads overridden dynamically below
        scroll_method = "2fg",
        touchpad = {
            tap_to_click = true,
            disable_while_typing = true,
            natural_scroll = true,
        },
    },

    cursor = {
        no_warps = false,
        warp_on_change_workspace = 1,
    },

    binds = {
        workspace_back_and_forth = 1,
    },
})

-- Auto-detect touchpad devices via hl.get_devices() and apply Niri's touchpad accel settings
local touchpad_patterns = {
    "touchpad",
    "trackpad",
    "synaptics",
    "bcm5974",
    "cirque",
}

local function is_touchpad_name(name)
    local lower = name:lower()
    if lower:match("%-mouse$") then
        return false
    end
    for _, pat in ipairs(touchpad_patterns) do
        if lower:find(pat, 1, true) then
            return true
        end
    end
    return false
end

local function configure_touchpads()
    local ok, devices = pcall(hl.get_devices)
    if not ok or type(devices) ~= "table" then
        return
    end

    local seen = {}
    for _, d in ipairs(devices) do
        local name = d.name
        if d.type == "pointer" and name and not seen[name] and is_touchpad_name(name) then
            seen[name] = true
            hl.device({
                name = name,
                sensitivity = 0.1,
                accel_profile = "adaptive",
            })
        end
    end
end

hl.on("hyprland.start", configure_touchpads)

-- Re-apply touchpad overrides on live config reloads
if os.getenv("HYPRLAND_INSTANCE_SIGNATURE") ~= nil then
    configure_touchpads()
end
