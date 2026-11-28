-- Output / Monitor Configuration

hl.monitor({
    output = "@monitor@",
    mode = "preferred",
    position = "auto",
    scale = 1,
    vrr = tonumber("@vrr@") or 0,
})

-- Fallback for hotplugged / secondary monitors
hl.monitor({
    output = "",
    mode = "preferred",
    position = "auto",
    scale = 1,
})
