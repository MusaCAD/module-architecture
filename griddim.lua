-- SPDX-License-Identifier: LGPL-3.0-or-later
-- Copyright (C) 2026 Pranay Kiran

-- GRIDDIM: dimensions the spacing of grid lines: a chain from line to line, and the overall size.
-- It reads the GRID blocks that run the same way as the one you pick, and uses the dimensions of
-- the host.

local common = require "common"
local grid = require "grid"

local griddim = {}

--- The grid lines of the open space: {x, y, ux, uy, length, start, finish, ref}. x, y is where the
--- line starts, u its direction; `start` and `finish` say whether it has a bubble at that end.
function griddim.read(drawing)
    local out, space = {}, drawing:space()
    for _, r in ipairs(drawing:references("GRID_*")) do
        if r.space == space then
            local a = r:attributes()
            local length = tonumber(a.LENGTH)
            if length and length > 0 then
                local angle = grid.direction(r, a)
                out[#out + 1] = {
                    x = r.position.x, y = r.position.y, ux = math.cos(angle), uy = math.sin(angle), length = length * r.scale_factor,
                    start = a.LABEL ~= nil, finish = a.LABEL_END ~= nil, ref = r, label = a.LABEL or a.LABEL_END or "",
                }
            end
        end
    end
    return out
end

--- The lines that run the way `line` does and are beside it, not far along its length: lines of another
--- grid in the same drawing are left out. Each has its position across them (along the normal
--- n = (-uy, ux) of the picked line), nearest the first. Lines at the same place count once.
function griddim.parallel(lines, line)
    local out = {}
    local from = 0
    local to = line.length
    for _, g in ipairs(lines) do
        local cross = g.ux * line.uy - g.uy * line.ux
        local s0 = (g.x - line.x) * line.ux + (g.y - line.y) * line.uy
        local s1 = s0 + g.length * (g.ux * line.ux + g.uy * line.uy)
        if math.abs(cross) < 1e-6 and math.min(s0, s1) < to and math.max(s0, s1) > from then
            local across = (g.x - line.x) * -line.uy + (g.y - line.y) * line.ux
            g.across = across
            out[#out + 1] = g
        end
    end
    table.sort(out, function(a, b) return a.across < b.across end)
    local unique = {}
    for _, g in ipairs(out) do
        local last = unique[#unique]
        if not last or g.across - last.across > 1e-6 * (1 + math.abs(g.across)) then unique[#unique + 1] = g end
    end
    return unique
end

local last = {what = "Both", gap = 10}

function griddim.command()
    local object, at, drawing = ask.object("Select a grid line", {"block"})
    if not at then return end
    local picked
    if object and object.block:sub(1, 5) == "GRID_" then
        picked = object
    else
        local space, smallest = drawing:space(), math.huge
        for _, r in ipairs(drawing:references("GRID_*")) do
            local ok, low, high = pcall(r.bounds, r)
            if r.space == space and ok and low and at.x >= low.x and at.x <= high.x and at.y >= low.y and at.y <= high.y then
                local area = (high.x - low.x) * (high.y - low.y)
                if area < smallest then picked, smallest = r, area end
            end
        end
    end
    if not picked then
        cad.echo(object and "This is not a grid line." or "There is no grid line there.")
        return
    end
    local all = griddim.read(drawing)
    local line
    for _, g in ipairs(all) do if g.ref.id == picked.id then line = g end end
    if not line then cad.echo("This grid line has no length. Draw it again with GRIDLINES.") return end
    local lines = griddim.parallel(all, line)
    if #lines < 2 then
        cad.echo("There is only one grid line in that direction.")
        return
    end
    local unit, scale = common.recorded(picked:attributes())
    local fields = {
        {key = "what", label = "Dimension", type = "choice", choices = {"Both", "Chain", "Overall"}, default = last.what},
        {key = "gap", label = "Space between chain and overall (mm on paper)", type = "number", default = last.gap},
    }
    for _, f in ipairs(common.scale_fields(unit, scale)) do fields[#fields + 1] = f end
    local v = ask.form("Dimension Grid", fields)
    if not v then return end
    local problem = common.positive(v.gap, "The space") or common.check_scale(v)
    if problem then cad.echo(problem) return end
    last.what, last.gap = v.what, v.gap
    common.remember_scale(v)

    local p = ask.point("Specify where the dimension line goes, beyond one end of the grid lines")
    if not p then return end
    -- Everything is placed by its position across the lines and along them, from the picked line.
    local nx, ny = -line.uy, line.ux
    local function pos(across, s) return {line.x + nx * across + line.ux * s, line.y + ny * across + line.uy * s} end
    local function along(x, y) return (x - line.x) * line.ux + (y - line.y) * line.uy end
    local s_p = along(p.x, p.y)
    local across_p = (p.x - line.x) * nx + (p.y - line.y) * ny
    -- The side it is on: the start of the lines, or their end.
    local low, high = math.huge, -math.huge
    for _, g in ipairs(lines) do
        -- A line may run the other way: its two ends in the direction of the picked line.
        local s0 = along(g.x, g.y)
        local s1 = s0 + g.length * (g.ux * line.ux + g.uy * line.uy)
        g.low, g.high = math.min(s0, s1), math.max(s0, s1)
        g.bubble_low, g.bubble_high = g.start, g.finish
        if s1 < s0 then g.bubble_low, g.bubble_high = g.finish, g.start end
        low, high = math.min(low, g.low), math.max(high, g.high)
    end
    local side = s_p > (low + high) / 2 and 1 or -1
    local bubble = common.paper(5, v) * 2 -- a bubble is as wide as that, beyond the end of its line
    -- Where each line is dimensioned from: its end on that side, past its bubble.
    local axis = math.abs(line.ux) < 1e-9 or math.abs(line.uy) < 1e-9
    local reach = -math.huge
    for _, g in ipairs(lines) do
        g.s = side > 0 and g.high or g.low
        if (side > 0 and g.bubble_high) or (side < 0 and g.bubble_low) then g.s = g.s + side * bubble end
        reach = math.max(reach, side * g.s)
    end
    local points = {}
    for i, g in ipairs(lines) do points[i] = pos(g.across, axis and g.s or side * reach) end
    local d = cad.drawing()
    local function dimension(i, j, level)
        -- The line goes through the middle of the two, so that the dimension runs the way the lines are spaced.
        local through = pos((lines[i].across + lines[j].across) / 2, level)
        local distance = math.abs(lines[j].across - lines[i].across) * common.UNITS[v.unit]
        local options = {text = common.number(math.floor(distance * 10 + 0.5) / 10)}
        if axis then return d:linear_dimension(points[i], points[j], through, options) end
        return d:aligned_dimension(points[i], points[j], through, options)
    end
    local made = {}
    if v.what ~= "Overall" then
        for i = 1, #points - 1 do made[#made + 1] = dimension(i, i + 1, s_p) end
    end
    if v.what ~= "Chain" then
        made[#made + 1] = dimension(1, #points, s_p + (v.what == "Both" and common.paper(v.gap, v) * side or 0))
    end
    common.layer(d, "dimension", made)
    cad.place(d, {0, 0})
    local total = math.abs(lines[#lines].across - lines[1].across) * common.UNITS[v.unit]
    cad.echo(#lines .. " grid lines, " .. (#lines - 1) .. (#lines == 2 and " bay, " or " bays, ") .. common.number(math.floor(total * 100 + 0.5) / 100) ..
                 " mm overall.")
end

return griddim
