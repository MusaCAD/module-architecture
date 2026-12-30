-- SPDX-License-Identifier: LGPL-3.0-or-later
-- Copyright (C) 2026 Pranay Kiran

-- Level marks, section and elevation markers and the north arrow. Each is drawn upright in the
-- drawing, so its texts read the right way whatever way it points.

local common = require "common"
local sketch = require "sketch"

local marks = {}

local function turned(x, y, c, s) return x * c - y * s, x * s + y * c end

-- A circle with a label in it; with a sheet number the circle is split and the label is above.
local function bubble(s, x, y, r, label_tag, label, sheet_tag, sheet, h)
    s:circle(x, y, r, "thin")
    if sheet and sheet ~= "" then
        s:line(x - r, y, x + r, y, "thin")
        s:value(label_tag, label, x, y + r / 2, h, {align = "middle", prompt = "Label"})
        s:value(sheet_tag, sheet, x, y - r / 2, h, {align = "middle", prompt = "Sheet"})
    else
        s:value(label_tag, label, x, y, h, {align = "middle", prompt = "Label"})
    end
end

local function filled_triangle(s, a, b, c)
    s:poly({a, b, c}, {closed = true, style = "thin"})
    s:fill({{a, b, c}})
end

local function arrow(s, x1, y1, x2, y2, head, width)
    local dx, dy = x2 - x1, y2 - y1
    local length = math.sqrt(dx * dx + dy * dy)
    local bx, by = x2 - dx / length * head, y2 - dy / length * head
    s:line(x1, y1, bx, by, "thin")
    s:poly({{bx, by}, {x2, y2}}, {widths = {{width, 0}, {0, 0}}})
end

--- A level mark: a triangle on a line with the level above it, or in plan a circle with quarters.
function marks.level_sketch(kind, side, level, name, v)
    local s = sketch.new(common.paper(1, v))
    local a, h = common.paper(4, v), common.paper(2.5, v)
    local text = common.level_text(level)
    local align = side == "Left" and "right" or "left"
    local k = side == "Left" and -1 or 1
    if kind == "Plan" then
        local r = 0.6 * a
        s:circle(0, 0, r, "thin")
        s:line(-r, 0, r, 0, "thin")
        s:line(0, -r, 0, r, "thin")
        for _, q in ipairs({{0, 1}, {2, 3}}) do
            local loop = {{0, 0}}
            for i = 0, 6 do
                local angle = (q[1] + i / 6) * math.pi / 2
                loop[#loop + 1] = {r * math.cos(angle), r * math.sin(angle)}
            end
            s:fill({loop})
        end
        s:value("VALUE", text, k * (r + 0.4 * h), 0, h, {align = align, prompt = "Level"})
        if name ~= "" then s:value("NAME", name, k * (r + 0.4 * h), -1.6 * h, h, {align = align, prompt = "Name"}) end
    else
        local top = 0.85 * a
        local length = math.max(cad.text_width("+00.000", h), cad.text_width(name, h)) + 0.8 * h
        -- The point of the triangle is on the level; the line goes through it.
        filled_triangle(s, {0, 0}, {-a / 2, top}, {a / 2, top})
        s:line(-a / 2, 0, k * (a / 2 + length + 0.5 * h), 0, "thin")
        s:value("VALUE", text, k * (a / 2 + 0.4 * h), 0.4 * h, h, {align = align, prompt = "Level"})
        if name ~= "" then s:value("NAME", name, k * (a / 2 + 0.4 * h), -1.4 * h, h, {align = align, prompt = "Name"}) end
    end
    s:hidden("LEVEL", string.format("%.10g", level))
    return s
end

--- A cutting plane from 0, 0 by dx, dy, looking to the left (1) or to the right (-1) of it.
function marks.section_sketch(dx, dy, view, label, sheet, v)
    local s = sketch.new(common.paper(1, v))
    local length = math.sqrt(dx * dx + dy * dy)
    local ux, uy = dx / length, dy / length
    local vx, vy = -uy * view, ux * view
    local bar = math.min(common.paper(10, v), length / 3)
    local long, head, hw = common.paper(10, v), common.paper(3, v), common.paper(2, v)
    local h = common.paper(3, v)
    local r = math.max(common.paper(5, v), cad.text_width(sheet, h) / 2 + 0.4 * h)
    s:line(0, 0, ux * bar, uy * bar, "wide")
    s:line(dx - ux * bar, dy - uy * bar, dx, dy, "wide")
    s:line(ux * bar, uy * bar, dx - ux * bar, dy - uy * bar, "center")
    for i, e in ipairs({{0, 0}, {dx, dy}}) do
        local tx, ty = e[1] + vx * long, e[2] + vy * long
        arrow(s, e[1], e[2], tx, ty, head, hw)
        bubble(s, tx + vx * r, ty + vy * r, r, i == 1 and "LABEL" or "LABEL_END", label, i == 1 and "SHEET" or "SHEET_END", sheet, h)
    end
    s:hidden("VIEW", view == 1 and "Left" or "Right")
    return s
end

--- An elevation marker: a circle with a pointer toward what it looks at, at an angle.
function marks.elevation_sketch(angle, label, sheet, v)
    local s = sketch.new()
    local h = common.paper(3, v)
    local r = math.max(common.paper(6, v), cad.text_width(sheet, h) / 2 + 0.4 * h)
    local c, n = math.cos(angle), math.sin(angle)
    local base = 0.89 * r
    filled_triangle(s, {c * base - n * 0.45 * r, n * base + c * 0.45 * r}, {c * 1.7 * r, n * 1.7 * r},
                    {c * base + n * 0.45 * r, n * base - c * 0.45 * r})
    s:circle(0, 0, r, "thin")
    -- The circle is drawn over its own pointer's base, so the label goes in its own call.
    bubble(s, 0, 0, r, "LABEL", label, "SHEET", sheet, h)
    s:hidden("ANGLE", string.format("%.6f", math.deg(angle) % 360))
    return s
end

--- A north arrow of a style, size and the direction north points to, an angle.
function marks.north_sketch(style, size, angle, v)
    local s = sketch.new()
    local c, n = math.cos(angle - math.pi / 2), math.sin(angle - math.pi / 2)
    local function p(x, y) local a, b = turned(x, y, c, n) return {a, b} end
    local h = common.paper(5, v)
    local half = size / 2
    if style == "Compass" then
        local r = size / 3
        s:circle(0, 0, r, "thin")
        s:poly({p(0, half), p(r * 0.18, r * 0.18), p(half * 0.6, 0), p(r * 0.18, -r * 0.18), p(0, -half), p(-r * 0.18, -r * 0.18),
                p(-half * 0.6, 0), p(-r * 0.18, r * 0.18)}, {closed = true, style = "thin"})
        s:fill({{p(0, half), p(r * 0.18, r * 0.18), p(0, 0), p(-r * 0.18, r * 0.18)}})
    else
        if style == "Circle" then s:circle(0, 0, half, "thin") end
        local w = size / 6
        local tip, left, notch, right = p(0, half), p(-w, -half), p(0, -half / 2), p(w, -half)
        if style == "Circle" then
            tip, left, notch, right = p(0, 0.9 * half), p(-w, -0.9 * half), p(0, -0.45 * half), p(w, -0.9 * half)
        end
        s:poly({tip, right, notch, left}, {closed = true, style = "thin"})
        s:fill({{tip, notch, left}})
    end
    local tx, ty = turned(0, half + 0.9 * h, c, n)
    s:value("LABEL", "N", tx, ty, h, {align = "middle", prompt = "North"})
    s:hidden("ANGLE", string.format("%.6f", math.deg(angle) % 360))
    return s
end

local last = {
    level = {kind = "Elevation", side = "Right", name = "", level = 0},
    section = {label = "A", sheet = "-", view = "Left"},
    elevation = {label = "1", sheet = "-"},
    north = {style = "Arrow", size = 25},
}

local function sheet_of(text)
    text = common.plain(text)
    return text == "-" and "" or text
end

function marks.level()
    local l = last.level
    local v = ask.form("Level Mark", {
        {key = "kind", label = "Kind", type = "choice", choices = {"Elevation", "Plan"}, default = l.kind},
        {key = "side", label = "The text goes to the", type = "choice", choices = {"Right", "Left"}, default = l.side},
        {key = "name", label = "Name, such as FFL, or empty", default = l.name},
        table.unpack(common.scale_fields()),
    })
    if not v then return end
    local problem = common.check_scale(v)
    if problem then cad.echo(problem) return end
    common.remember_scale(v)
    l.kind, l.side, l.name = v.kind, v.side, v.name
    local d, count = cad.drawing(), 0
    while true do
        local at = ask.point("Specify the level mark, or Enter to end")
        if not at then break end
        local level = ask.number("Level in metres", l.level)
        if not level then break end
        if math.abs(level) >= 1e5 then
            cad.echo("That level is too far from zero.")
        else
            l.level = level
            local s = marks.level_sketch(v.kind, v.side, level, common.plain(v.name), v)
            common.layer(d, "symbol", s:place(d, "LEVEL", at.x, at.y))
            count = count + 1
            cad.echo("Level " .. common.level_text(level) .. ".")
        end
    end
    if count > 0 then cad.place(d, {0, 0}) end
end

function marks.section()
    local l = last.section
    local v = ask.form("Section Marker", {
        {key = "label", label = "Label", default = l.label},
        {key = "sheet", label = "Sheet of the section, or -", default = l.sheet},
        {key = "view", label = "Looking to the", type = "choice", choices = {"Left", "Right"}, default = l.view},
        table.unpack(common.scale_fields()),
    })
    if not v then return end
    local label = common.plain(v.label)
    local problem = label == "" and "The marker needs a label." or common.check_scale(v)
    if problem then cad.echo(problem) return end
    common.remember_scale(v)
    l.label, l.sheet, l.view = label, v.sheet, v.view
    local a = ask.point("Specify the start of the cutting plane")
    if not a then return end
    local b = ask.point("Specify the end of the cutting plane", {from = a})
    if not b then return end
    local length = common.distance(a, b)
    if length < common.paper(30, v) then
        cad.echo("The cutting plane is shorter than 30 mm on the paper.")
        return
    end
    local d = cad.drawing()
    local s = marks.section_sketch(b.x - a.x, b.y - a.y, v.view == "Left" and 1 or -1, label, sheet_of(v.sheet), v)
    s:hidden("SHEET_NO", sheet_of(v.sheet))
    common.layer(d, "symbol", s:place(d, "SECTIONMARK", a.x, a.y))
    cad.place(d, {0, 0})
    cad.echo("Section " .. label .. ", looking to the " .. v.view:lower() .. ".")
end

function marks.elevation()
    local l = last.elevation
    local v = ask.form("Elevation Marker", {
        {key = "label", label = "Label", default = l.label},
        {key = "sheet", label = "Sheet of the elevation, or -", default = l.sheet},
        table.unpack(common.scale_fields()),
    })
    if not v then return end
    local label = common.plain(v.label)
    local problem = label == "" and "The marker needs a label." or common.check_scale(v)
    if problem then cad.echo(problem) return end
    common.remember_scale(v)
    l.label, l.sheet = label, v.sheet
    local at = ask.point("Specify the middle of the marker")
    if not at then return end
    local to = ask.point("Specify the direction it looks in", {from = at})
    if not to or common.distance(at, to) < 1e-9 then return end
    local d = cad.drawing()
    local s = marks.elevation_sketch(math.atan(to.y - at.y, to.x - at.x), label, sheet_of(v.sheet), v)
    s:hidden("SHEET_NO", sheet_of(v.sheet))
    common.layer(d, "symbol", s:place(d, "ELEVATIONMARK", at.x, at.y))
    cad.place(d, {0, 0})
    cad.echo("Elevation " .. label .. ".")
end

function marks.north()
    local l = last.north
    local v = ask.form("North Arrow", {
        {key = "style", label = "Style", type = "choice", choices = {"Arrow", "Circle", "Compass"}, default = l.style},
        {key = "size", label = "Size on the paper (mm)", type = "number", default = l.size},
        table.unpack(common.scale_fields()),
    })
    if not v then return end
    local problem = common.positive(v.size, "The size") or common.check_scale(v)
    if problem then cad.echo(problem) return end
    common.remember_scale(v)
    l.style, l.size = v.style, v.size
    local at = ask.point("Specify the middle of the north arrow")
    if not at then return end
    local to = ask.point("Specify the direction of north, or Enter for up", {from = at})
    local angle = math.pi / 2
    if to and common.distance(at, to) > 1e-9 then angle = math.atan(to.y - at.y, to.x - at.x) end
    local d = cad.drawing()
    local s = marks.north_sketch(v.style, common.paper(v.size, v), angle, v)
    common.layer(d, "symbol", s:place(d, "NORTH", at.x, at.y))
    cad.place(d, {0, 0})
    cad.echo("North is " .. string.format("%.1f", math.deg(angle - math.pi / 2) % 360) .. " degrees counter-clockwise from up.")
end

return marks
