-- Keybinds & Lua Scrolling Helpers

local mod = "SUPER"

-- Helpers for Niri-equivalent scrolling navigation & sizing
local function focus_window_or_workspace(dir, ws_delta)
    local before = hl.get_active_window()
    hl.dispatch(hl.dsp.focus({ direction = dir }))
    local after = hl.get_active_window()

    local same_window = (before == nil and after == nil)
        or (before ~= nil and after ~= nil and before.address == after.address)

    if same_window then
        if ws_delta == "r-1" then
            local ws = hl.get_active_workspace()
            if ws and ws.id and ws.id <= 1 then
                return
            end
        end
        hl.dispatch(hl.dsp.focus({ workspace = ws_delta }))
    end
end

local function move_column_to_workspace(delta)
    local active = hl.get_active_window()
    if not active then
        return
    end
    local ws = hl.get_active_workspace()
    if not ws or not ws.id then
        return
    end

    local target_id = ws.id + delta
    if target_id < 1 then
        return
    end
    local target = tostring(target_id)

    if active.floating then
        hl.dispatch(hl.dsp.window.move({ workspace = target }))
        return
    end

    local col_x = (active.at and active.at[1]) or active.x
    local col_windows = {}
    for _, w in ipairs(hl.get_windows()) do
        local w_ws = (type(w.workspace) == "table") and w.workspace.id or w.workspace
        local w_x = (w.at and w.at[1]) or w.x
        if w_ws == ws.id and not w.floating and col_x and w_x and math.abs(w_x - col_x) <= 4 then
            table.insert(col_windows, w)
        end
    end

    if #col_windows <= 1 then
        hl.dispatch(hl.dsp.window.move({ workspace = target }))
        return
    end

    for _, w in ipairs(col_windows) do
        if w.address ~= active.address then
            hl.dispatch(hl.dsp.window.move({
                window = "address:" .. w.address,
                workspace = target,
                follow = false,
            }))
        end
    end
    hl.dispatch(hl.dsp.window.move({
        window = "address:" .. active.address,
        workspace = target,
        follow = true,
    }))
end

local prev_col_widths = {}
local function toggle_maximize_column()
    local w = hl.get_active_window()
    local m = hl.get_active_monitor()
    if not w or not m then
        hl.dispatch(hl.dsp.layout("colresize 1.0"))
        return
    end

    local win_w = (w.size and w.size[1]) or w.width or 0
    local mon_w = m.width or 0
    local scale = m.scale or 1
    local logical_mon_w = (scale > 0) and (mon_w / scale) or mon_w

    if logical_mon_w > 0 and (win_w / logical_mon_w) >= 0.95 then
        local restore = prev_col_widths[w.address] or 0.333333
        prev_col_widths[w.address] = nil
        hl.dispatch(hl.dsp.layout("colresize " .. string.format("%.6f", restore)))
    else
        if logical_mon_w > 0 and win_w > 0 then
            prev_col_widths[w.address] = math.max(0.1, math.min(0.95, win_w / logical_mon_w))
        end
        hl.dispatch(hl.dsp.layout("colresize 1.0"))
    end
end

local function resize_window_height_percent(pct)
    local m = hl.get_active_monitor()
    local mon_h = (m and m.height) or 1080
    local scale = (m and m.scale) or 1
    local logical_h = (scale > 0) and (mon_h / scale) or mon_h
    local delta_y = math.floor(logical_h * pct + 0.5)
    hl.dispatch(hl.dsp.window.resize({ x = 0, y = delta_y, relative = true }))
end

-- Binds - Applications
hl.bind(mod .. " + Return", hl.dsp.exec_cmd("foot"))
hl.bind(mod .. " + Y", hl.dsp.exec_cmd("foot -e yazi"))
hl.bind(mod .. " + SHIFT + W", hl.dsp.group.toggle())
hl.bind(mod .. " + ALT + H", hl.dsp.group.prev())
hl.bind(mod .. " + ALT + L", hl.dsp.group.next())
hl.bind(mod .. " + W", hl.dsp.window.close())

hl.bind(mod .. " + P", function()
    local focused = hl.get_active_monitor()
    if not focused then
        return
    end

    local dst = nil
    for _, m in ipairs(hl.get_monitors()) do
        if m.name ~= focused.name and (m.name:match("^HDMI") or m.name:match("^DP")) then
            dst = m.name
            break
        end
    end

    if dst then
        hl.exec_cmd(string.format("wl-mirror --fullscreen-output %q %q", dst, focused.name))
    else
        hl.exec_cmd('notify-send "No external display connected"')
    end
end)

-- Note: Print (screenshot) and Mod+Tab (window switcher) are wired via noctaliaBinds.lua

-- Binds - Workspaces
for i = 1, 9 do
    hl.bind(mod .. " + " .. tostring(i), hl.dsp.focus({ workspace = i }))
end
hl.bind(mod .. " + 0", hl.dsp.focus({ workspace = 10 }))

-- Binds - Navigation
hl.bind(mod .. " + H", hl.dsp.layout("focus l"))
hl.bind(mod .. " + J", function() focus_window_or_workspace("down", "r+1") end)
hl.bind(mod .. " + K", function() focus_window_or_workspace("up", "r-1") end)
hl.bind(mod .. " + L", hl.dsp.layout("focus r"))
hl.bind(mod .. " + bracketleft", hl.dsp.layout("consume_or_expel prev"))
hl.bind(mod .. " + bracketright", hl.dsp.layout("consume_or_expel next"))

-- Binds - Swapping
hl.bind(mod .. " + CTRL + H", hl.dsp.window.swap({ direction = "left" }))
hl.bind(mod .. " + CTRL + J", hl.dsp.window.move({ direction = "down" }))
hl.bind(mod .. " + CTRL + K", hl.dsp.window.move({ direction = "up" }))
hl.bind(mod .. " + CTRL + L", hl.dsp.window.swap({ direction = "right" }))

-- Binds - Moving
hl.bind(mod .. " + SHIFT + H", hl.dsp.layout("swapcol l"))
hl.bind(mod .. " + SHIFT + J", function() move_column_to_workspace(1) end)
hl.bind(mod .. " + SHIFT + K", function() move_column_to_workspace(-1) end)
hl.bind(mod .. " + SHIFT + L", hl.dsp.layout("swapcol r"))

-- Binds - Layout & Sizing
hl.bind(mod .. " + C", hl.dsp.layout("fit active"))
hl.bind(mod .. " + SHIFT + C", hl.dsp.layout("fit visible"))
hl.bind(mod .. " + F", toggle_maximize_column)
hl.bind(mod .. " + SHIFT + F", hl.dsp.window.fullscreen({ mode = "fullscreen", action = "toggle" }))
hl.bind(mod .. " + Q", function() resize_window_height_percent(0.25) end)
hl.bind(mod .. " + E", function() resize_window_height_percent(-0.25) end)
hl.bind(mod .. " + R", hl.dsp.layout("colresize -conf"))
hl.bind(mod .. " + SHIFT + R", hl.dsp.layout("colresize +conf"))

-- Binds - Hardware & Media
hl.bind("XF86AudioRaiseVolume", hl.dsp.exec_cmd("wpctl set-volume -l 1.5 @DEFAULT_AUDIO_SINK@ 5%+"), { locked = true, repeating = true })
hl.bind("XF86AudioLowerVolume", hl.dsp.exec_cmd("wpctl set-volume -l 1.5 @DEFAULT_AUDIO_SINK@ 5%-"), { locked = true, repeating = true })
hl.bind("XF86AudioMute", hl.dsp.exec_cmd("wpctl set-mute @DEFAULT_AUDIO_SINK@ toggle"), { locked = true })

hl.bind("CTRL + ALT + M", hl.dsp.exec_cmd("sh -c 'echo run-shortcut:toggleMute | nc -U -w1 $XDG_RUNTIME_DIR/vesktop.sock'"))
hl.bind("CTRL + ALT + K", hl.dsp.exec_cmd("hyprctl switchxkblayout all next"))
