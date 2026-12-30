-- SPDX-License-Identifier: LGPL-3.0-or-later
-- Copyright (C) 2026 Pranay Kiran

-- GRIDLINES: structural grid lines, each a block with a bubble and a label at one or both ends.

local common = require "common"
local sketch = require "sketch"

local grid = {}

--- "4x6000, 4500" as {6000, 6000, 6000, 6000, 4500}; nil and a message when it is not one. In millimetres.
function grid.spacings(text)
    local out = {}
    for part in text:gmatch("[^,]+") do
        part = common.plain(part)
        local n, value = part:match("^(%d+)[xX](.+)$")
        if not n then n, value = "1", part end
        local distance = tonumber(value)
        if not (distance and distance > 0 and distance < 1e7) or tonumber(n) < 1 or tonumber(n) > 200 then
            return nil, "\"" .. part .. "\" is not a spacing. Type 6000 or 4x6000, and separate them with commas."
        end
        for _ = 1, tonumber(n) do out[#out + 1] = distance end
    end
    if #out == 0 then return nil, "Type the spacings of the grid, such as 4x6000,4500." end
    if #out > 200 then return nil, "A grid has at most 200 lines." end
    return out
end

--- One grid line that starts at 0, 0 and goes by dx, dy. `bubbles` is Both, Start or End.
function grid.sketch(dx, dy, label, bubbles, r, h, unit)
    local s = sketch.new(unit)
    local length = math.sqrt(dx * dx + dy * dy)
    local ux, uy = dx / length, dy / length
    s:line(0, 0, dx, dy, "center")
    if bubbles ~= "End" then
        s:circle(-ux * r, -uy * r, r, "thin")
        s:value("LABEL", label, -ux * r, -uy * r, h, {align = "middle", prompt = "Label"})
    end
    if bubbles ~= "Start" then
        s:circle(dx + ux * r, dy + uy * r, r, "thin")
        s:value("LABEL_END", label, dx + ux * r, dy + uy * r, h, {align = "middle", prompt = "Label at the end"})
    end
    s:hidden("LENGTH", string.format("%.10g", length))
    return s
end

local last = {direction = "Vertical", first = "", spacings = "4x6000", length = 20000, bubbles = "Both", skip = false}

function grid.command()
    local v = ask.form("Grid Lines", {
        {key = "direction", label = "The lines run", type = "choice", choices = {"Vertical", "Horizontal"}, default = last.direction},
        {key = "first", label = "First label, empty for 1 or A", default = last.first},
        {key = "spacings", label = "Spacings (mm), such as 4x6000,4500", default = last.spacings},
        {key = "length", label = "Length of a line (mm)", type = "number", default = last.length},
        {key = "bubbles", label = "Bubbles at the", type = "choice", choices = {"Both", "Start", "End"}, default = last.bubbles},
        {key = "skip", label = "Leave out I and O", type = "check", default = last.skip},
        table.unpack(common.scale_fields()),
    })
    if not v then return end
    local spacings, problem = grid.spacings(v.spacings)
    problem = problem or common.positive(v.length, "The length") or common.check_scale(v)
    if problem then cad.echo(problem) return end
    last = {direction = v.direction, first = v.first, spacings = v.spacings, length = v.length, bubbles = v.bubbles, skip = v.skip}
    common.remember_scale(v)
    local label = common.plain(v.first)
    if label == "" then label = v.direction == "Vertical" and "1" or "A" end
    if v.skip and label:match("^[IiOo]$") then label = common.next_label(label, true) end

    local vertical = v.direction == "Vertical"
    local length = common.real(v.length, v)
    local r, h = common.paper(5, v), common.paper(3.5, v)
    local at = ask.point("Specify the start of the first grid line")
    if not at then return end
    local d, first, offset = cad.drawing(), label, 0
    for i = 0, #spacings do
        local s = grid.sketch(vertical and 0 or length, vertical and length or 0, label, v.bubbles, r, h, common.paper(1, v))
        local ref = s:place(d, "GRID", vertical and at.x + offset or at.x, vertical and at.y or at.y + offset)
        common.layer(d, "grid", ref)
        if i < #spacings then
            offset = offset + common.real(spacings[i + 1], v)
            label = common.next_label(label, v.skip)
        end
    end
    cad.place(d, {0, 0})
    cad.echo((#spacings + 1) .. " grid lines, " .. first .. " to " .. label .. ".")
end

return grid
