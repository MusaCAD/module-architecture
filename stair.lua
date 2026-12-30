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

--- The sketch of a flight that starts at 0, 0 and goes at `angle`. The sizes are in drawing units.
--- `cut` is the number of risers below the cut plane, or nil for a flight with no cut line.
function stair.sketch(p)
    local s = sketch.new(p.unit)
    local n, g, w = p.risers, p.going, p.width
    local length = (n - 1) * g
    local c, sn = math.cos(p.angle), math.sin(p.angle)
    local function at(u, v) return {u * c - v * sn, u * sn + v * c} end
    local function line(u1, v1, u2, v2, style)
        local a, b = at(u1, v1), at(u2, v2)
        s:line(a[1], a[2], b[1], b[2], style)
    end
    s:poly({at(0, -w / 2), at(length, -w / 2), at(length, w / 2), at(0, w / 2)}, {closed = true, style = "medium"})
    for k = 1, n - 2 do
        line(k * g, -w / 2, k * g, w / 2, (p.cut and k >= p.cut) and "hidden" or "medium")
    end
    if p.cut then
        local cu = (p.cut - 0.5) * g
        local pts = {at(cu - 0.2 * g, -w / 2), at(cu - 0.2 * g, -0.12 * w), at(cu + 0.2 * g, 0.12 * w), at(cu + 0.2 * g, w / 2)}
        s:poly(pts, {style = "thin"})
    end
    -- The arrow goes from a dot to its head, up or down.
    local from, to = g / 2, length - g / 2
    if p.direction == "Down" then from, to = to, from end
    local a, b = at(from, 0), at(to, 0)
    local dot = 0.12 * math.min(g, w)
    local loop = {}
    for i = 0, 11 do
        local t = i * math.pi / 6
        loop[#loop + 1] = {a[1] + dot * math.cos(t), a[2] + dot * math.sin(t)}
    end
    s:poly(loop, {closed = true, style = "thin"})
    s:fill({loop})
    local head = math.min(0.8 * g, w / 4)
    local dx, dy = b[1] - a[1], b[2] - a[2]
    local len = math.sqrt(dx * dx + dy * dy)
    local bx, by = b[1] - dx / len * head, b[2] - dy / len * head
    s:line(a[1], a[2], bx, by, "thin")
    s:poly({{bx, by}, b}, {widths = {{head * 0.5, 0}, {0, 0}}})
    -- The text stands clear of the first riser, on the side away from the flight.
    local tw = cad.text_width(p.label, p.text)
    local away = math.abs(c) * tw / 2 + math.abs(sn) * p.text + 0.8 * p.text
    s:value("LABEL", p.label, -c * away, -sn * away - p.text / 2, p.text, {align = "middle", prompt = "Text"})
    for _, kv in ipairs(p.values) do s:hidden(kv[1], kv[2]) end
    common.record(s, "stair", p.form.unit, p.form.scale)
    return s
end

local last = {rise = 3000, riser = 150, going = 250, width = 1200, direction = "Up", cut = true}

local function fields(l, unit, scale)
    return {
        {key = "direction", label = "The arrow goes", type = "choice", choices = {"Up", "Down"}, default = l.direction},
        {key = "rise", label = "Rise, floor to floor (mm)", type = "number", default = l.rise},
        {key = "riser", label = "Riser height wanted (mm)", type = "number", default = l.riser},
        {key = "going", label = "Going of a tread (mm)", type = "number", default = l.going},
        {key = "width", label = "Width of the flight (mm)", type = "number", default = l.width},
        {key = "cut", label = "Cut line", type = "check", default = l.cut},
        table.unpack(common.scale_fields(unit, scale)),
    }
end

-- Checks what a form gave. Gives a message when something is wrong.
local function check(v)
    local problem = common.positive(v.rise, "The rise") or common.positive(v.riser, "The riser height") or
                        common.positive(v.going, "The going") or common.positive(v.width, "The width") or common.check_scale(v)
    if not problem and v.rise / v.riser > 100 then problem = "A flight has at most 100 risers. Use a larger riser height." end
    return problem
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
    local label = (v.direction == "Up" and "UP " or "DN ") .. n .. "R"
    local s = stair.sketch({
        risers = n, going = common.real(v.going, v), width = common.real(v.width, v), angle = angle, cut = cut,
        direction = v.direction, label = label, text = common.paper(2.5, v), unit = common.paper(1, v),
        values = {{"RISERS", n}, {"RISER_HEIGHT", mm(riser)}, {"GOING", mm(v.going)}, {"WIDTH", mm(v.width)}, {"RISE", mm(v.rise)},
                  {"DIRECTION", v.direction}, {"ANGLE", string.format("%.6f", math.deg(angle) % 360)},
                  {"CUT", v.cut and "Yes" or "No"}},
        form = v,
    })
    local r
    if old then r = common.put(d, s, "STAIR", old, 0) else r = s:place(d, "STAIR", at.x, at.y) end
    return r, n, riser
end

local function report(v, n, riser)
    cad.echo(n .. " risers of " .. mm(riser) .. " mm, " .. (n - 1) .. " treads of " .. mm(v.going) .. " mm, " ..
                 mm((n - 1) * v.going) .. " mm long.")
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
    last = {rise = v.rise, riser = v.riser, going = v.going, width = v.width, direction = v.direction, cut = v.cut}
    common.remember_scale(v)
    local at = ask.point("Specify the middle of the first riser")
    if not at then return end
    local to = ask.point("Specify the way the flight goes", {from = at})
    local angle = 0
    if to and common.distance(at, to) > 1e-9 then angle = math.atan(to.y - at.y, to.x - at.x) end
    local d = cad.drawing()
    local r, n, riser = draw(d, v, at, angle)
    common.layer(d, "stair", r)
    cad.place(d, {0, 0})
    report(v, n, riser)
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
    }
    local v = ask.form("Stair", fields(l, unit, scale))
    if not v then return end
    local problem = check(v)
    if problem then cad.echo(problem) return end
    common.remember_scale(v)
    local angle = math.rad(tonumber(a.ANGLE) or 0) + ref.angle
    local d = cad.drawing()
    local _, n, riser = draw(d, v, ref.position, angle, ref)
    cad.place(d, {0, 0})
    cad.erase({ref})
    report(v, n, riser)
end

return stair
