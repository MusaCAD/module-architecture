-- SPDX-License-Identifier: LGPL-3.0-or-later
-- Copyright (C) 2026 Pranay Kiran

-- ARCWALL: a wall along an arc. It is one block like a straight wall, with its centre at the
-- insertion point and its start at the angle of the block. Doors and windows on it cut it the way
-- they cut a straight wall, with two radial lines. It does not join other walls: its ends are square.

local common = require "common"
local sketch = require "sketch"

local arcwall = {}

local EPS = 1e-7
local TWO_PI = 2 * math.pi
local MAX_SWEEP = math.rad(340)

--- An arc wall: its centre, the angle it starts at, its sweep (counter-clockwise), the radius of its
--- axis and its thickness, all in drawing units.
function arcwall.new(cx, cy, start, sweep, radius, t, fill, hatch)
    return {cx = cx, cy = cy, start = start, sweep = sweep, radius = radius, t = t, fill = fill or "None", hatch = hatch or 1}
end

--- The arc walls of the open space of a drawing.
function arcwall.read(drawing)
    local out, space = {}, drawing:space()
    for _, r in ipairs(drawing:references("ARCWALL_*")) do
        if r.space == space then
            local a = r:attributes()
            local sf = r.scale_factor
            local radius, t, sweep = tonumber(a.RADIUS), tonumber(a.THICKNESS), tonumber(a.SWEEP)
            if radius and t and sweep and radius > 0 and t > 0 and sweep > 0 and sf > 0 and radius * sf > t * sf / 2 then
                local w = arcwall.new(r.position.x, r.position.y, r.angle, math.rad(sweep), radius * sf, t * sf, a.FILL, tonumber(a.HATCH))
                w.ref = r
                if tonumber(a.SCALE) and common.UNITS[a.UNIT or ""] then w.unit, w.scale = a.UNIT, tonumber(a.SCALE) end
                out[#out + 1] = w
            end
        end
    end
    return out
end

--- Where a point is on an arc wall: how far round from its start (radians) and how far from its
--- axis (negative toward the centre). Nil when it is not beside the wall.
function arcwall.where(w, x, y, reach)
    local dx, dy = x - w.cx, y - w.cy
    local rho = math.sqrt(dx * dx + dy * dy)
    if rho < EPS then return nil end
    local phi = (math.atan(dy, dx) - w.start) % TWO_PI
    if phi > w.sweep + 0.1 * w.t / w.radius then
        if TWO_PI - phi > 0.1 * w.t / w.radius then return nil end
        phi = 0
    end
    local across = rho - w.radius
    if math.abs(across) > reach then return nil end
    return math.min(phi, w.sweep), across
end

--- The nearest arc wall to a point: the wall, how far round, and how far across.
function arcwall.host(list, x, y, reach)
    local best, along, across
    for _, w in ipairs(list) do
        local phi, d = arcwall.where(w, x, y, reach(w))
        if phi and (not best or math.abs(d) < math.abs(across)) then best, along, across = w, phi, d end
    end
    return best, along, across
end

--- The point on the axis at `phi` radians from the start, and the direction of the wall there.
function arcwall.at(w, phi)
    local a = w.start + phi
    return w.cx + w.radius * math.cos(a), w.cy + w.radius * math.sin(a), a + math.pi / 2
end

--- Half the angle of an opening of a width: its radial cuts are this far from its middle.
function arcwall.half(w, width) return math.atan(width / (2 * w.radius)) end

--- The direction of the wall at the point of its axis nearest to x, y.
function arcwall.tangent(w, x, y) return math.atan(y - w.cy, x - w.cx) + math.pi / 2 end

-- Sorted, and merged where they touch.
local function merged(list)
    table.sort(list, function(a, b) return a[1] < b[1] end)
    local out = {}
    for _, c in ipairs(list) do
        local last = out[#out]
        if last and c[1] <= last[2] + EPS then last[2] = math.max(last[2], c[2]) else out[#out + 1] = {c[1], c[2]} end
    end
    return out
end

--- Cuts the holes of the openings into the arc walls. Sets `wall` on each opening that is on one.
function arcwall.layout(list, openings)
    for _, w in ipairs(list) do w.holes = {} end
    for _, o in ipairs(openings or {}) do
        local w, phi = arcwall.host(list, o.x, o.y, function(x) return x.t / 2 end)
        if w then
            local turn = (o.angle - arcwall.tangent(w, o.x, o.y)) % math.pi
            if math.min(turn, math.pi - turn) < 0.02 then
                local half = arcwall.half(w, o.width)
                local slack = 0.1 * w.t / w.radius
                if phi - half >= -slack and phi + half <= w.sweep + slack then
                    w.holes[#w.holes + 1] = {math.max(phi - half, 0), math.min(phi + half, w.sweep)}
                    o.wall = w
                end
            end
        end
    end
    for _, w in ipairs(list) do w.holes = merged(w.holes) end
end

-- The parts of from..to that are not under holes.
local function without(from, to, holes)
    local out, at = {}, from
    for _, c in ipairs(holes) do
        if c[2] > at and c[1] < to then
            if c[1] > at + EPS then out[#out + 1] = {at, c[1]} end
            at = math.max(at, c[2])
        end
    end
    if to > at + EPS then out[#out + 1] = {at, to} end
    return out
end

-- The loop of a piece of the wall from one angle to another, as points with the bulges of its arcs.
local function sector(r1, r2, from, to)
    local bulge = math.tan((to - from) / 4)
    local function p(r, a) return {r * math.cos(a), r * math.sin(a)} end
    return {p(r2, from), p(r2, to), p(r1, to), p(r1, from), bulges = {bulge, 0, -bulge, 0}}
end

--- The sketch of an arc wall that has been laid out, with its centre at 0, 0 and its start at angle 0.
function arcwall.sketch(w)
    local s = sketch.new()
    local h = w.t / 2
    local inner, outer = w.radius - h, w.radius + h
    for _, r in ipairs({inner, outer}) do
        for _, part in ipairs(without(0, w.sweep, w.holes)) do s:arc(0, 0, r, part[1], part[2], "wide") end
    end
    local function radial(a) s:line(inner * math.cos(a), inner * math.sin(a), outer * math.cos(a), outer * math.sin(a), "wide") end
    -- The ends are square, unless an opening runs to the end.
    local first, last = w.holes[1], w.holes[#w.holes]
    if not (first and first[1] <= EPS) then radial(0) end
    if not (last and last[2] >= w.sweep - EPS) then radial(w.sweep) end
    for _, hole in ipairs(w.holes) do
        if hole[1] > EPS then radial(hole[1]) end
        if hole[2] < w.sweep - EPS then radial(hole[2]) end
    end
    if w.fill ~= "None" then
        local at = 0
        local pieces = {}
        for _, hole in ipairs(w.holes) do
            pieces[#pieces + 1] = {at, hole[1]}
            at = hole[2]
        end
        pieces[#pieces + 1] = {at, w.sweep}
        for _, p in ipairs(pieces) do
            if p[2] - p[1] > EPS then
                local loop = sector(inner, outer, p[1], p[2])
                if w.fill == "Solid" then s:fill({loop}) else s:hatch({loop}, w.hatch, 0) end
            end
        end
    end
    s:hidden("RADIUS", string.format("%.10g", w.radius))
    s:hidden("SWEEP", string.format("%.10g", math.deg(w.sweep)))
    s:hidden("THICKNESS", common.number(math.floor(w.t * 1e6 + 0.5) / 1e6))
    s:hidden("FILL", w.fill)
    s:hidden("HATCH", string.format("%.10g", w.hatch))
    common.record(s, "arcwall", w.unit, w.scale)
    return s
end

-- The circle through three points: its centre and radius, or nil when they are on a line.
local function circle3(a, b, c)
    local d = 2 * (a.x * (b.y - c.y) + b.x * (c.y - a.y) + c.x * (a.y - b.y))
    local scale = (a.x - c.x) ^ 2 + (a.y - c.y) ^ 2 + (b.x - c.x) ^ 2 + (b.y - c.y) ^ 2
    if math.abs(d) < 1e-9 * scale then return nil end
    local a2, b2, c2 = a.x ^ 2 + a.y ^ 2, b.x ^ 2 + b.y ^ 2, c.x ^ 2 + c.y ^ 2
    local ux = (a2 * (b.y - c.y) + b2 * (c.y - a.y) + c2 * (a.y - b.y)) / d
    local uy = (a2 * (c.x - b.x) + b2 * (a.x - c.x) + c2 * (b.x - a.x)) / d
    return ux, uy, math.sqrt((a.x - ux) ^ 2 + (a.y - uy) ^ 2)
end

--- From three points on a line you draw (start, a point on it, end): the centre, radius, start angle and
--- sweep of the arc, counter-clockwise, and whether the line you drew goes counter-clockwise.
function arcwall.through(p1, p2, p3)
    local cx, cy, r = circle3(p1, p2, p3)
    if not cx then return nil, "The three points are on a line. Use WALL for a straight wall." end
    local turn = (p2.x - p1.x) * (p3.y - p2.y) - (p2.y - p1.y) * (p3.x - p2.x)
    local a1, a3 = math.atan(p1.y - cy, p1.x - cx), math.atan(p3.y - cy, p3.x - cx)
    local ccw = turn > 0
    local start, sweep
    if ccw then start, sweep = a1, (a3 - a1) % TWO_PI else start, sweep = a3, (a1 - a3) % TWO_PI end
    if sweep > MAX_SWEEP then return nil, "An arc wall is at most 340 degrees round. Draw it in two." end
    return cx, cy, r, start, sweep, ccw
end

local last = {thickness = 230, align = "Center", fill = "None"}

function arcwall.command(refresh)
    local v = ask.form("Arc Wall", {
        {key = "thickness", label = "Thickness (mm)", type = "number", default = last.thickness},
        {key = "align", label = "The line you draw is the", type = "choice", choices = {"Center", "Left", "Right"}, default = last.align},
        {key = "fill", label = "Fill", type = "choice", choices = {"None", "Solid", "Hatch"}, default = last.fill},
        table.unpack(common.scale_fields()),
    })
    if not v then return end
    local problem = common.positive(v.thickness, "The thickness") or common.check_scale(v)
    if problem then cad.echo(problem) return end
    last.thickness, last.align, last.fill = v.thickness, v.align, v.fill
    common.remember_scale(v)
    local t = common.real(v.thickness, v)
    local added, length = {}, 0
    while true do
        local p1 = ask.point("Specify the start of the arc wall, or Enter to end")
        if not p1 then break end
        local p2 = ask.point("Specify a point on the arc", {from = p1})
        if not p2 then break end
        local p3 = ask.point("Specify the end of the arc wall", {from = p2})
        if not p3 then break end
        local cx, cy, r, start, sweep, ccw = arcwall.through(p1, p2, p3)
        if not cx then
            cad.echo(cy) -- the message
        else
            -- The wall is on the left of the line you draw, on its right or centred on it. Left is the
            -- inside of a counter-clockwise line and the outside of a clockwise one.
            local shift = v.align == "Left" and t / 2 or v.align == "Right" and -t / 2 or 0
            local axis = ccw and r - shift or r + shift
            if axis <= t / 2 then
                cad.echo("The radius is too small for the thickness: the centre of the arc would be inside the wall.")
            else
                local w = arcwall.new(cx, cy, start, sweep, axis, t, v.fill, common.paper(0.6, v))
                w.unit, w.scale = v.unit, v.scale
                added[#added + 1] = w
                length = length + axis * sweep
                cad.echo("Arc wall, radius " .. common.number(math.floor(axis * common.UNITS[v.unit] * 10 + 0.5) / 10) .. " mm, " ..
                             common.number(math.floor(math.deg(sweep) * 10 + 0.5) / 10) .. " degrees, " ..
                             string.format("%.2f", axis * sweep * common.UNITS[v.unit] / 1000) .. " m along the axis.")
            end
        end
    end
    if #added == 0 then return end
    local d = cad.drawing()
    local erase = refresh(d, {}, {}, {arcs = added})
    cad.place(d, {0, 0})
    if #erase > 0 then cad.erase(erase) end
end

return arcwall
