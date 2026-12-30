-- SPDX-License-Identifier: LGPL-3.0-or-later
-- Copyright (C) 2026 Pranay Kiran

-- STAIR: a straight flight in plan, with its risers, the arrow of the way it goes and the cut line.

local common = require "common"
local sketch = require "sketch"

local stair = {}

local CUT_HEIGHT = 1200 -- mm above the floor where the plan is cut: the treads above are dashed

--- How many risers fit a rise, and how high each is, from the height that was asked for.
function stair.risers(rise, wanted)
    local n = math.max(2, math.floor(rise / wanted + 0.5))
    return n, rise / n
end

-- The flights, the landing and the path of the arrow, in the frame of the stair: x along the first
-- flight, y to the left of it. A flight starts at its first riser, in the middle (ox, oy), and goes
-- by (dx, dy). Its risers are the numbers r0 + 1 and up.
local function layout(p)
    local g, w = p.going, p.width
    local n1 = p.shape == "Straight" and p.risers or p.first
    local n2 = p.risers - n1
    local flights = {{ox = 0, oy = 0, dx = 1, dy = 0, m = n1, r0 = 0}}
    local x0 = (n1 - 1) * g
    local landing, axis, rail
    if p.shape == "Straight" then
        axis = {{g / 2, 0}, {x0 - g / 2, 0}}
        rail = {{0, 0}, {x0, 0}}
    else
        local ld = math.max(p.landing, w)
        local tx = x0 + ld - w / 2
        if p.shape == "L-shaped" then
            landing = {x0, -w / 2, x0 + ld, w / 2}
            flights[2] = {ox = tx, oy = w / 2, dx = 0, dy = 1, m = n2, r0 = n1}
            local top = w / 2 + (n2 - 1) * g
            axis = {{g / 2, 0}, {tx, 0}, {tx, top - g / 2}}
            rail = {{0, 0}, {tx, 0}, {tx, top}}
        else
            landing = {x0, -w / 2, x0 + ld, w + p.gap + w / 2}
            flights[2] = {ox = x0, oy = w + p.gap, dx = -1, dy = 0, m = n2, r0 = n1}
            local far = x0 - (n2 - 1) * g
            axis = {{g / 2, 0}, {tx, 0}, {tx, w + p.gap}, {far + g / 2, w + p.gap}}
            rail = {{0, 0}, {tx, 0}, {tx, w + p.gap}, {far, w + p.gap}}
        end
    end
    return flights, landing, axis, rail
end

--- The sketch of a stair that starts at 0, 0 and goes at `angle`. The sizes are in drawing units.
--- `cut` is the number of risers below the cut plane, or nil for a stair with no cut line. `shape` is
--- Straight, L-shaped or U-shaped; the second two have a landing, and turn to the left or the right.
function stair.sketch(p)
    local s = sketch.new(p.unit)
    p.shape = p.shape or "Straight"
    local g, w = p.going, p.width
    local c, sn = math.cos(p.angle), math.sin(p.angle)
    local sg = p.turn == "Right" and -1 or 1
    local function at(u, v) return {u * c - sg * v * sn, u * sn + sg * v * c} end
    local function line(a, b, style) s:line(a[1], a[2], b[1], b[2], style) end
    local function loop(points)
        local out = {}
        for i, q in ipairs(points) do out[i] = at(q[1], q[2]) end
        return out
    end
    local flights, landing, axis, rail = layout(p)

    for _, f in ipairs(flights) do
        local nx, ny = -f.dy, f.dx
        local function P(u, a) return {f.ox + f.dx * u + nx * a, f.oy + f.dy * u + ny * a} end
        local length = (f.m - 1) * g
        s:poly(loop({P(0, -w / 2), P(length, -w / 2), P(length, w / 2), P(0, w / 2)}), {closed = true, style = "medium"})
        for j = 1, f.m - 2 do
            local above = p.cut and f.r0 + 1 + j > p.cut
            line(loop({P(j * g, -w / 2)})[1], loop({P(j * g, w / 2)})[1], above and "hidden" or "medium")
        end
    end
    if landing then
        local x1, y1, x2, y2 = table.unpack(landing)
        s:poly(loop({{x1, y1}, {x2, y1}, {x2, y2}, {x1, y2}}), {closed = true, style = "medium"})
    end
    if p.cut then
        local drawn = false
        for _, f in ipairs(flights) do
            local j = p.cut - f.r0 - 1
            if j >= 0 and j <= f.m - 2 and not drawn then
                drawn = true
                local nx, ny = -f.dy, f.dx
                local cu = (j + 0.5) * g
                local function P(u, a) return {f.ox + f.dx * u + nx * a, f.oy + f.dy * u + ny * a} end
                s:poly(loop({P(cu - 0.2 * g, -w / 2), P(cu - 0.2 * g, -0.12 * w), P(cu + 0.2 * g, 0.12 * w), P(cu + 0.2 * g, w / 2)}),
                       {style = "thin"})
            end
        end
        if not drawn and landing then -- the cut falls on the landing
            local x1, y1, x2, y2 = table.unpack(landing)
            local cu = (x1 + x2) / 2
            s:poly(loop({{cu - 0.2 * g, y1}, {cu - 0.2 * g, y1 + 0.4 * (y2 - y1)}, {cu + 0.2 * g, y1 + 0.6 * (y2 - y1)}, {cu + 0.2 * g, y2}}),
                   {style = "thin"})
        end
    end

    -- Handrails: two thin lines a rail wide, along the side the rail is on, with a cap at each end.
    if p.rails and p.rails ~= "None" then
        local reach = w / 2 - p.rail_inset
        local rw = p.rail_width / 2
        local function one(distance)
            local path = {}
            for i, q in ipairs(rail) do path[i] = {x = q[1], y = q[2]} end
            local centre = common.offset_path(path, distance, false)
            local a, b = common.offset_path(centre, rw, false), common.offset_path(centre, -rw, false)
            local function list(points)
                local out = {}
                for i, q in ipairs(points) do out[i] = at(q.x, q.y) end
                return out
            end
            s:poly(list(a), {style = "thin"})
            s:poly(list(b), {style = "thin"})
            line(at(a[1].x, a[1].y), at(b[1].x, b[1].y), "thin")
            line(at(a[#a].x, a[#a].y), at(b[#b].x, b[#b].y), "thin")
        end
        -- Left and right are as seen walking up. A flip to the right turn swaps them in the frame.
        local left, right = sg, -sg
        if p.rails == "Left" or p.rails == "Both" then one(left * reach) end
        if p.rails == "Right" or p.rails == "Both" then one(right * reach) end
    end

    -- The arrow goes from a dot to its head, up or down, along the path of the stair.
    local path = {}
    for i, q in ipairs(axis) do path[i] = at(q[1], q[2]) end
    if p.direction == "Down" then
        local back = {}
        for i = #path, 1, -1 do back[#back + 1] = path[i] end
        path = back
    end
    local a, b = path[1], path[#path]
    local dot = 0.12 * math.min(g, w)
    local ring = {}
    for i = 0, 11 do
        local t = i * math.pi / 6
        ring[#ring + 1] = {a[1] + dot * math.cos(t), a[2] + dot * math.sin(t)}
    end
    s:poly(ring, {closed = true, style = "thin"})
    s:fill({ring})
    local head = math.min(0.8 * g, w / 4)
    local p1 = path[#path - 1]
    local dx, dy = b[1] - p1[1], b[2] - p1[2]
    local len = math.sqrt(dx * dx + dy * dy)
    local bx, by = b[1] - dx / len * head, b[2] - dy / len * head
    local shaft = {}
    for i = 1, #path - 1 do shaft[#shaft + 1] = path[i] end
    shaft[#shaft + 1] = {bx, by}
    s:poly(shaft, {style = "thin"})
    s:poly({{bx, by}, b}, {widths = {{head * 0.5, 0}, {0, 0}}})
    -- The text stands clear of the first riser, on the side away from the flight.
    local tw = cad.text_width(p.label, p.text)
    local away = math.abs(c) * tw / 2 + math.abs(sn) * p.text + 0.8 * p.text
    s:value("LABEL", p.label, -c * away, -sn * away - p.text / 2, p.text, {align = "middle", prompt = "Text"})
    for _, kv in ipairs(p.values) do s:hidden(kv[1], kv[2]) end
    common.record(s, "stair", p.form.unit, p.form.scale)
    return s
end

local last = {rise = 3000, riser = 150, going = 250, width = 1200, direction = "Up", cut = true, shape = "Straight", turn = "Left",
              first = 0, landing = 0, gap = 100, rails = "Both"}

local SHAPES = {"Straight", "L-shaped", "U-shaped"}
local RAIL_WIDTH, RAIL_INSET = 50, 30 -- mm: a rail, and the clear space from its edge to the side of the flight

local function fields(l, unit, scale)
    return {
        {key = "direction", label = "The arrow goes", type = "choice", choices = {"Up", "Down"}, default = l.direction},
        {key = "rise", label = "Rise, floor to floor (mm)", type = "number", default = l.rise},
        {key = "riser", label = "Riser height wanted (mm)", type = "number", default = l.riser},
        {key = "going", label = "Going of a tread (mm)", type = "number", default = l.going},
        {key = "width", label = "Width of the flight (mm)", type = "number", default = l.width},
        {key = "shape", label = "Shape", type = "choice", choices = SHAPES, default = l.shape},
        {key = "turn", label = "Turns to the", type = "choice", choices = {"Left", "Right"}, default = l.turn},
        {key = "first", label = "Risers in the first flight, 0 for half", type = "number", default = l.first},
        {key = "landing", label = "Depth of the landing (mm), 0 for the width", type = "number", default = l.landing},
        {key = "gap", label = "Well between the flights of a U (mm)", type = "number", default = l.gap},
        {key = "rails", label = "Handrails", type = "choice", choices = {"None", "Left", "Right", "Both"}, default = l.rails},
        {key = "cut", label = "Cut line", type = "check", default = l.cut},
        table.unpack(common.scale_fields(unit, scale)),
    }
end

-- Checks what a form gave. Gives a message when something is wrong.
local function check(v)
    local problem = common.positive(v.rise, "The rise") or common.positive(v.riser, "The riser height") or
                        common.positive(v.going, "The going") or common.positive(v.width, "The width") or common.check_scale(v)
    if problem then return problem end
    if v.rise / v.riser > 100 then return "A flight has at most 100 risers. Use a larger riser height." end
    if not (v.first and v.first >= 0 and v.first == math.floor(v.first)) then return "The risers in the first flight are a whole number, or 0." end
    if not (v.landing and v.landing >= 0) then return "The landing depth cannot be less than 0." end
    if not (v.gap and v.gap >= 0) then return "The well cannot be less than 0." end
    if v.shape ~= "Straight" then
        local n = stair.risers(v.rise, v.riser)
        if n < 4 then return "A stair with a landing needs at least 4 risers: two in each flight." end
        local first = v.first == 0 and n // 2 or v.first
        if first < 2 or n - first < 2 then return "Each flight needs at least 2 risers. The stair has " .. n .. "." end
    end
end

local function mm(x) return common.number(math.floor(x * 100 + 0.5) / 100) end

--- Draws the stair that a form described into `d`, with the middle of its first riser at `at`, and
--- gives the reference. `old` is a reference it takes the place of.
local function draw(d, v, at, angle, old)
    local n, riser = stair.risers(v.rise, v.riser)
    local cut = nil
    if v.cut then
        local below = math.floor(CUT_HEIGHT / riser)
        if below >= 1 and below <= n - 2 then cut = below end
    end
    local first = v.shape == "Straight" and n or (v.first == 0 and n // 2 or math.tointeger(v.first))
    local label = (v.direction == "Up" and "UP " or "DN ") .. n .. "R"
    local landing = v.landing == 0 and v.width or v.landing
    local s = stair.sketch({
        shape = v.shape, turn = v.turn, risers = n, first = first, going = common.real(v.going, v), width = common.real(v.width, v),
        landing = common.real(landing, v), gap = common.real(v.gap, v), angle = angle, cut = cut, rails = v.rails,
        rail_width = common.real(RAIL_WIDTH, v), rail_inset = common.real(RAIL_INSET + RAIL_WIDTH / 2, v),
        direction = v.direction, label = label, text = common.paper(2.5, v), unit = common.paper(1, v),
        values = {{"RISERS", n}, {"RISER_HEIGHT", mm(riser)}, {"GOING", mm(v.going)}, {"WIDTH", mm(v.width)}, {"RISE", mm(v.rise)},
                  {"DIRECTION", v.direction}, {"ANGLE", string.format("%.6f", math.deg(angle) % 360)},
                  {"CUT", v.cut and "Yes" or "No"}, {"SHAPE", v.shape}, {"TURN", v.turn}, {"FIRST", first},
                  {"LANDING", mm(landing)}, {"GAP", mm(v.gap)}, {"RAILS", v.rails}},
        form = v,
    })
    local r
    if old then r = common.put(d, s, "STAIR", old, 0) else r = s:place(d, "STAIR", at.x, at.y) end
    return r, n, riser, first, landing
end

local function report(v, n, riser, first, landing)
    if v.shape == "Straight" then
        cad.echo(n .. " risers of " .. mm(riser) .. " mm, " .. (n - 1) .. " treads of " .. mm(v.going) .. " mm, " ..
                     mm((n - 1) * v.going) .. " mm long.")
    else
        cad.echo(n .. " risers of " .. mm(riser) .. " mm in two flights of " .. first .. " and " .. (n - first) ..
                     ", treads of " .. mm(v.going) .. " mm, a landing of " .. mm(landing) .. " x " .. mm(v.width) .. " mm.")
    end
    local blondel = 2 * riser + v.going
    if blondel < 550 or blondel > 700 then
        cad.echo("2 x riser + going is " .. mm(blondel) .. " mm. Steps are comfortable between 550 and 700 mm.")
    end
end

function stair.command()
    local v = ask.form("Stair", fields(last))
    if not v then return end
    local problem = check(v)
    if problem then cad.echo(problem) return end
    last = {rise = v.rise, riser = v.riser, going = v.going, width = v.width, direction = v.direction, cut = v.cut, shape = v.shape,
            turn = v.turn, first = v.first, landing = v.landing, gap = v.gap, rails = v.rails}
    common.remember_scale(v)
    local at = ask.point("Specify the middle of the first riser")
    if not at then return end
    local to = ask.point("Specify the way the first flight goes", {from = at})
    local angle = 0
    if to and common.distance(at, to) > 1e-9 then angle = math.atan(to.y - at.y, to.x - at.x) end
    local d = cad.drawing()
    local r, n, riser, first, landing = draw(d, v, at, angle)
    common.layer(d, "stair", r)
    cad.place(d, {0, 0})
    report(v, n, riser, first, landing)
end

local function choice(list, value, default)
    for _, c in ipairs(list) do if c == value then return c end end
    return default
end

--- ARCHEDIT: a stair again, where it is.
function stair.edit(e)
    local ref = e.ref
    local a = ref:attributes()
    local unit, scale = common.recorded(a)
    local l = {
        direction = a.DIRECTION == "Down" and "Down" or "Up", rise = tonumber(a.RISE) or last.rise,
        riser = tonumber(a.RISER_HEIGHT) or last.riser, going = tonumber(a.GOING) or last.going,
        width = tonumber(a.WIDTH) or last.width, cut = a.CUT ~= "No",
        shape = choice(SHAPES, a.SHAPE, "Straight"), turn = choice({"Left", "Right"}, a.TURN, "Left"),
        first = tonumber(a.FIRST) or 0, landing = tonumber(a.LANDING) or 0, gap = tonumber(a.GAP) or last.gap,
        rails = choice({"None", "Left", "Right", "Both"}, a.RAILS, "None"),
    }
    if l.shape == "Straight" then l.first = 0 end
    if l.landing == tonumber(a.WIDTH) then l.landing = 0 end
    local v = ask.form("Stair", fields(l, unit, scale))
    if not v then return end
    local problem = check(v)
    if problem then cad.echo(problem) return end
    common.remember_scale(v)
    local angle = math.rad(tonumber(a.ANGLE) or 0) + ref.angle
    local d = cad.drawing()
    local _, n, riser, first, landing = draw(d, v, ref.position, angle, ref)
    cad.place(d, {0, 0})
    cad.erase({ref})
    report(v, n, riser, first, landing)
end

return stair
