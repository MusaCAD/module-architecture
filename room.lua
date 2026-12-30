-- SPDX-License-Identifier: LGPL-3.0-or-later
-- Copyright (C) 2026 Pranay Kiran

-- ROOMTAG: reads the area of a closed outline and writes the name, number and area of the room.

local common = require "common"
local sketch = require "sketch"

local room = {}

local function xy(p) return p.x or p[1], p.y or p[2] end

--- The area and the points of the outline of an object's geometry: {area, points}, or nil and a message.
function room.outline(g)
    if g.kind == "circle" then
        local points = {}
        for i = 0, 31 do
            local a = i * math.pi / 16
            points[#points + 1] = {g.center.x + g.radius * math.cos(a), g.center.y + g.radius * math.sin(a)}
        end
        return {area = math.pi * g.radius ^ 2, points = points}
    end
    if g.kind ~= "polyline" then return nil, "Pick a closed polyline or a circle. A rectangle or a closed polyline from PLINE or PEDIT will do." end
    local points = {}
    for i, p in ipairs(g.points) do points[i] = {xy(p)} end
    local n = #points
    local closed = g.closed
    if not closed and n >= 3 then
        local a, b = points[1], points[n]
        closed = math.abs(a[1] - b[1]) < 1e-9 and math.abs(a[2] - b[2]) < 1e-9
        if closed then points[n] = nil n = n - 1 end
    end
    if not closed or n < 3 then return nil, "The outline is not closed. Close it with PEDIT, or draw the room with RECTANG." end
    local twice, arcs = 0, 0
    for i = 1, n do
        local a, b = points[i], points[i % n + 1]
        twice = twice + a[1] * b[2] - b[1] * a[2]
        local bulge = g.bulges and g.bulges[i] or 0
        if bulge and bulge ~= 0 then
            local theta = 4 * math.atan(bulge)
            local chord2 = (b[1] - a[1]) ^ 2 + (b[2] - a[2]) ^ 2
            local sh = math.sin(theta / 2)
            arcs = arcs + chord2 / (8 * sh * sh) * (theta - math.sin(theta))
        end
    end
    local signed = twice / 2 + arcs
    if math.abs(signed) < 1e-12 then return nil, "The outline has no area." end
    return {area = math.abs(signed), points = points}
end

local function inside(points, x, y)
    local c, n = false, #points
    for i = 1, n do
        local a, b = points[i], points[i % n + 1]
        if (a[2] > y) ~= (b[2] > y) and x < (b[1] - a[1]) * (y - a[2]) / (b[2] - a[2]) + a[1] then c = not c end
    end
    return c
end

--- A point inside the outline, near its centre.
function room.middle(points)
    local n, twice, cx, cy = #points, 0, 0, 0
    for i = 1, n do
        local a, b = points[i], points[i % n + 1]
        local f = a[1] * b[2] - b[1] * a[2]
        twice, cx, cy = twice + f, cx + (a[1] + b[1]) * f, cy + (a[2] + b[2]) * f
    end
    if math.abs(twice) > 1e-12 then
        cx, cy = cx / (3 * twice), cy / (3 * twice)
        if inside(points, cx, cy) then return cx, cy end
    end
    -- An L-shape and the like: the middle of the longest stretch of the line through the centre.
    local xs = {}
    for i = 1, n do
        local a, b = points[i], points[i % n + 1]
        if (a[2] > cy) ~= (b[2] > cy) then xs[#xs + 1] = (b[1] - a[1]) * (cy - a[2]) / (b[2] - a[2]) + a[1] end
    end
    table.sort(xs)
    local best, bx = -1, points[1][1]
    for i = 1, #xs - 1, 2 do
        if xs[i + 1] - xs[i] > best then best, bx = xs[i + 1] - xs[i], (xs[i] + xs[i + 1]) / 2 end
    end
    return bx, cy
end

local function tag_sketch(name, number, area_text, area_m2, v)
    local s = sketch.new()
    local big, h = common.paper(3.5, v), common.paper(2.5, v)
    s:value("NAME", name, 0, 1.8 * h, big, {align = "middle", prompt = "Room name"})
    s:value("NUMBER", number, 0, 0, h, {align = "middle", prompt = "Room number"})
    s:value("AREA", area_text, 0, -1.8 * h, h, {align = "middle", prompt = "Area"})
    s:hidden("AREA_M2", area_m2)
    return s
end

local last = {name = "Room"}

function room.command()
    local v = ask.form("Room Tag", common.scale_fields())
    if not v then return end
    local problem = common.check_scale(v)
    if problem then cad.echo(problem) return end
    common.remember_scale(v)
    local f = common.UNITS[v.unit] / 1000 -- metres in one unit
    local current = cad.current()
    local top = 0
    for _, r in ipairs(current:references("ROOMTAG_*")) do
        local n = tonumber(common.plain(r:attributes().NUMBER))
        if n and n == math.floor(n) and n < 1e9 then top = math.max(top, n) end
    end
    local d, count = cad.drawing(), 0
    while true do
        local object, at = ask.object("Pick the closed outline of a room, or Enter to end", {"polyline", "circle"})
        if not at then break end
        local outline, message
        if object then outline, message = room.outline(object.geometry) else message = "There is no outline there." end
        if not outline then
            cad.echo(message)
        else
            local m2 = outline.area * f * f
            local name = common.plain(ask.text("Room name", last.name))
            if name == "" then name = last.name end
            local number = common.plain(ask.text("Room number", string.format("%.0f", top + 1)))
            if number == "" then number = string.format("%.0f", top + 1) end
            local n = tonumber(number)
            if n and n == math.floor(n) and n < 1e9 then top = math.max(top, n) end
            last.name = name
            local px, py = room.middle(outline.points)
            local q = ask.point("Specify the tag position, or Enter for the middle of the room")
            if q then px, py = q.x, q.y end
            local text = string.format("%.2f", m2) .. " m2"
            local s = tag_sketch(name, number, text, string.format("%.4f", m2), v)
            common.layer(d, "room", s:place(d, "ROOMTAG", px, py))
            count = count + 1
            cad.echo(name .. " " .. number .. ": " .. text .. ".")
        end
    end
    if count > 0 then cad.place(d, {0, 0}) end
end

return room
