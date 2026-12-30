-- SPDX-License-Identifier: LGPL-3.0-or-later
-- Copyright (C) 2026 Pranay Kiran

-- Doors and windows as plan symbols. Each is a block placed on a wall, at the middle of its
-- opening: the wall is cut there by WALLUPDATE, and by this command at once.

local common = require "common"
local sketch = require "sketch"
local arcwall = require "arcwall"
local walls = require "wall"

local opening = {}

local HALF_PI = math.pi / 2

local DOOR_KINDS = {"Single", "Double", "Sliding", "Opening"}
local WINDOW_KINDS = {"Fixed", "Casement", "Sliding", "Ventilator"}

-- A drawing in the frame of the wall: x along it from the middle of the opening, y across it. When
-- the block is turned half way round to read the right way up, everything is turned with it. `dy`
-- moves what is drawn across the wall, and `radius` is the radius of the axis of a curved wall, whose
-- centre is at 0, radius: lines along the wall become arcs.
local function frame(s, flip, dy, radius)
    local k = flip and -1 or 1
    dy = dy or 0
    local m = {}
    function m.line(x1, y1, x2, y2, style) s:line(k * x1, k * (y1 + dy), k * x2, k * (y2 + dy), style) end
    function m.rect(x1, y1, x2, y2, style)
        y1, y2 = y1 + dy, y2 + dy
        s:poly({{k * x1, k * y1}, {k * x2, k * y1}, {k * x2, k * y2}, {k * x1, k * y2}}, {closed = true, style = style})
    end
    function m.arc(x, y, r, from, to, style)
        local turn = flip and math.pi or 0
        s:arc(k * x, k * (y + dy), r, from + turn, to + turn, style)
    end
    function m.circle(x, y, r, style) s:circle(k * x, k * (y + dy), r, style) end
    function m.polygon(points, style)
        local list = {}
        for i, p in ipairs(points) do list[i] = {k * p[1], k * (p[2] + dy)} end
        s:poly(list, {closed = true, style = style})
    end
    function m.value(tag, value, x, y, height, options) s:value(tag, value, k * x, k * (y + dy), height, options) end
    --- A line along the wall at distance y across it, from x1 to x2 along it.
    function m.along(y, x1, x2, style)
        if not radius then return m.line(x1, y, x2, y, style) end
        m.arc(0, radius, radius - y, -math.pi / 2 + math.atan(x1 / radius), -math.pi / 2 + math.atan(x2 / radius), style)
    end
    --- A box from x1 to x2 along the wall and y1 to y2 across it.
    function m.band(x1, x2, y1, y2, style)
        if not radius then return m.rect(x1, y1, x2, y2, style) end
        local a1, a2 = math.atan(x1 / radius), math.atan(x2 / radius)
        local function at(r, a) return {k * r * math.sin(a), k * (radius - r * math.cos(a) + dy)} end
        local bulge = math.tan((a2 - a1) / 4)
        local r1, r2 = radius - y1, radius - y2
        s:poly({at(r1, a1), at(r1, a2), at(r2, a2), at(r2, a1)}, {closed = true, style = style, bulges = {bulge, 0, -bulge, 0}})
    end
    return m
end

-- An arc from one direction to another, the short way round, as two angles to draw counter-clockwise.
local function sweep(from, to)
    local turn = (to - from + math.pi) % (2 * math.pi) - math.pi
    if turn >= 0 then return from, from + turn end
    return to, to - turn
end

local function leaf(m, hinge, away, length, d, side)
    -- The open leaf stands at its hinge, `side` of the wall; the arc joins it to where it shut.
    local inward = -away -- toward the middle of the opening
    m.rect(hinge, 0, hinge + inward * d, side * length, "medium")
    local closed = away > 0 and math.pi or 0
    local open = side * HALF_PI
    local from, to = sweep(closed, open)
    m.arc(hinge, 0, length, from, to, "thin")
end

-- The tag with the mark, outside the wall: a circle for a door, a hexagon for a window.
local function tag(m, kind, mark, x, y, h)
    local r = cad.text_width("DD00", h) / 2 + 0.5 * h
    if kind == "door" then
        m.circle(x, y, r, "thin")
    else
        local points = {}
        for i = 0, 5 do points[#points + 1] = {x + r * 1.1 * math.cos(i * math.pi / 3), y + r * 1.1 * math.sin(i * math.pi / 3)} end
        m.polygon(points, "thin")
    end
    m.value("MARK", mark, x, y, h, {align = "middle", prompt = "Mark"})
    return r
end

--- The sketch of a door or a window. `p` has: kind ("door" or "window"), type, width and wall
--- thickness in drawing units, leaf thickness d, text height, mark, side (1 or -1, the side it
--- opens to, across the wall) and hinge (1 or -1, along it), flip, and the values to keep.
function opening.sketch(p)
    local s = sketch.new()
    local R = p.radius
    local m = frame(s, p.flip, 0, R)
    local w, t, d, h = p.width, p.thickness, p.leaf, p.height_text
    local side, hinge = p.side, p.hinge
    local gap = 0.5 * h
    -- On a curved wall a leaf stands on the chord between the two jambs, which is a little off the axis.
    local jx, jy, chord = w / 2, 0, w
    if R then
        local half = math.atan(w / (2 * R))
        jx, jy = R * math.sin(half), R * (1 - math.cos(half))
        chord = 2 * jx
    end
    local ms = frame(s, p.flip, jy)
    local tag_y
    if p.kind == "door" then
        local type = p.type
        if type == "Single" then
            leaf(ms, hinge * jx, hinge, chord, d, side)
        elseif type == "Double" then
            leaf(ms, -jx, -1, chord / 2, d, side)
            leaf(ms, jx, 1, chord / 2, d, side)
        elseif type == "Sliding" then
            local overlap = 0.06 * w
            local c = 0.6 * d
            -- The panel on the side it opens to goes toward the hinge side.
            local a1, a2 = hinge > 0 and -overlap or -w / 2, hinge > 0 and w / 2 or overlap
            m.band(a1, a2, side * c - d / 2, side * c + d / 2, "medium")
            m.band(-a2, -a1, -side * c - d / 2, -side * c + d / 2, "medium")
        end
        if type ~= "Opening" then m.along(0, -w / 2, w / 2, "thin") end
        -- The tag goes on the side the leaf does not swing to.
        tag_y = (type == "Single" or type == "Double") and -side * (t / 2 + gap) or t / 2 + gap
    else
        local type = p.type
        m.along(t / 2, -w / 2, w / 2, "medium")
        m.along(-t / 2, -w / 2, w / 2, "medium")
        local g = math.min(t / 6, 1.5 * d)
        if type == "Casement" then
            m.along(g, -w / 2, w / 2, "thin")
            m.along(-g, -w / 2, w / 2, "thin")
        elseif type == "Sliding" then
            local overlap = 0.06 * w
            m.along(g, -w / 2, overlap, "thin")
            m.along(-g, -overlap, w / 2, "thin")
        else
            m.along(0, -w / 2, w / 2, "thin")
        end
        tag_y = t / 2 + gap
    end
    local r = cad.text_width("DD00", h) / 2 + 0.5 * h
    local y = tag_y >= 0 and tag_y + r or tag_y - r
    tag(m, p.kind, p.mark, 0, y, h)
    for _, kv in ipairs(p.values) do s:hidden(kv[1], kv[2]) end
    return s
end

-- The marks that are there: by what they stand for, and the highest number of each letter.
local function known_marks(current)
    local by_kind, top = {}, {}
    local list = {}
    for _, pattern in ipairs({"DOOR_*", "WINDOW_*"}) do
        for _, r in ipairs(current:references(pattern)) do list[#list + 1] = r:attributes() end
    end
    for _, a in ipairs(list) do
        local mark = common.plain(a.MARK)
        local letters, n = mark:match("^(%a+)(%d+)$")
        if letters then top[letters] = math.max(top[letters] or 0, tonumber(n)) end
        if mark ~= "" then by_kind[table.concat({a.TYPE or "", a.WIDTH or "", a.HEIGHT or "", a.SILL or ""}, "|")] = mark end
    end
    return by_kind, top
end

local last = {door = {type = "Single", width = 900, height = 2100, material = "", mark = ""},
              window = {type = "Fixed", width = 1200, height = 1200, sill = 900, material = "", mark = ""}}

local function mm(x) return common.number(math.floor(x * 1000 + 0.5) / 1000) end

--- Draws a door or window into `d` at the middle of its opening on a wall, and gives the reference.
--- `p` has: what ("door" or "window"), type, width, height and sill in millimetres, material,
--- remarks, mark, side (1 left of the wall, -1 right) and hinge (-1 start of the wall, 1 end), unit
--- and scale, the thickness of the wall in drawing units, its angle, and x, y: the middle. On a
--- curved wall `radius` is the radius of its axis, and the angle is the way it goes there.
function opening.make(d, p)
    local v = {unit = p.unit, scale = p.scale}
    local w = common.real(p.width, v)
    local readable = p.angle > -HALF_PI + 1e-6 and p.angle <= HALF_PI + 1e-6
    local values = {
        {"TYPE", p.type}, {"WIDTH", mm(p.width)}, {"HEIGHT", mm(p.height)},
        {"SILL", p.what == "window" and mm(p.sill) or "0"}, {"MATERIAL", p.material}, {"REMARKS", p.remarks},
        {"OPEN", string.format("%.10g", w)}, {"WALLT", string.format("%.10g", p.thickness)},
        {"SIDE", p.side > 0 and "Left" or "Right"}, {"HINGE", p.hinge > 0 and "End" or "Start"},
    }
    local s = opening.sketch({
        kind = p.what, type = p.type, width = w, thickness = p.thickness, leaf = math.min(common.real(40, v), p.thickness / 4),
        height_text = common.paper(2.5, v), mark = p.mark, side = p.side, hinge = p.hinge, flip = not readable, values = values,
        radius = p.radius,
    })
    common.record(s, p.what, p.unit, p.scale)
    local ref = s:place(d, p.what == "door" and "DOOR" or "WINDOW", p.x, p.y, {angle = readable and p.angle or p.angle + math.pi})
    return ref, w
end

local function clamp(x, low, high) return math.min(math.max(x, low), high) end

--- The wall that a point is on, straight or curved, for an opening of width `w`: the middle of the
--- opening on its axis, the way the wall goes there and its thickness. Nil and a message when there is
--- none, or the wall is too short.
local function locate(list, arcs, p, w, what)
    local wall, along, across = walls.host(list, p.x, p.y, function(x) return x.t end)
    local arc, phi, off = arcwall.host(arcs, p.x, p.y, function(x) return x.t end)
    if arc and (not wall or math.abs(off) < math.abs(across)) then
        local half = arcwall.half(arc, w)
        if arc.sweep < 2 * half then return nil, "The wall is shorter than the " .. what .. "." end
        phi = clamp(phi, half, arc.sweep - half)
        local x, y, angle = arcwall.at(arc, phi)
        return {arc = arc, phi = phi, half = half, x = x, y = y, angle = angle, thickness = arc.t, radius = arc.radius}
    elseif wall then
        if wall.length < w then return nil, "The wall is shorter than the " .. what .. "." end
        along = clamp(along, w / 2, wall.length - w / 2)
        return {wall = wall, along = along, x = wall.ax + wall.ux * along, y = wall.ay + wall.uy * along,
                angle = math.atan(wall.uy, wall.ux), thickness = wall.t}
    end
    return nil, "There is no wall there."
end

--- Whether an opening of width `w` at a place found by `locate` is clear of the others: they are {x, y, width}.
local function free(others, loc, w)
    for _, o in ipairs(others) do
        if loc.arc then
            local phi, off = arcwall.where(loc.arc, o.x, o.y, loc.arc.t / 2)
            if phi and math.abs(phi - loc.phi) < loc.half + arcwall.half(loc.arc, o.width) - 1e-9 then return false end
        else
            local wall = loc.wall
            local ox, oy = walls.local_x(wall, o.x, o.y), walls.local_y(wall, o.x, o.y)
            if math.abs(oy) <= wall.t / 2 and math.abs(ox - loc.along) < (o.width + w) / 2 - 1e-6 then return false end
        end
    end
    return true
end

--- The side and hinge a second point asks for, seen from the middle of the opening: side 1 is left of
--- the wall, hinge 1 the end of it.
local function leaning(loc, q)
    local side, hinge = 1, -1
    if loc.arc then
        local a = loc.arc
        local rho = math.sqrt((q.x - a.cx) ^ 2 + (q.y - a.cy) ^ 2)
        if math.abs(rho - a.radius) > 1e-9 then side = rho < a.radius and 1 or -1 end
        local turn = ((math.atan(q.y - a.cy, q.x - a.cx) - a.start - loc.phi + math.pi) % (2 * math.pi)) - math.pi
        if math.abs(turn) > 1e-9 then hinge = turn > 0 and 1 or -1 end
    else
        local wall = loc.wall
        local qx, qy = walls.local_x(wall, q.x, q.y), walls.local_y(wall, q.x, q.y)
        if math.abs(qy) > 1e-9 then side = qy > 0 and 1 or -1 end
        if math.abs(qx - loc.along) > 1e-9 then hinge = qx > loc.along and 1 or -1 end
    end
    return side, hinge
end

local function place(what)
    local kinds = what == "door" and DOOR_KINDS or WINDOW_KINDS
    local l = last[what]
    local fields = {
        {key = "type", label = "Kind", type = "choice", choices = kinds, default = l.type},
        {key = "width", label = "Opening width (mm)", type = "number", default = l.width},
        {key = "height", label = "Height (mm)", type = "number", default = l.height},
    }
    if what == "window" then
        fields[#fields + 1] = {key = "sill", label = "Sill height (mm)", type = "number", default = l.sill}
    end
    fields[#fields + 1] = {key = "material", label = "Material", default = l.material}
    fields[#fields + 1] = {key = "mark", label = "Mark, empty for the next one", default = l.mark}
    for _, f in ipairs(common.scale_fields()) do fields[#fields + 1] = f end
    local v = ask.form(what == "door" and "Door" or "Window", fields)
    if not v then return end
    local problem = common.positive(v.width, "The width") or common.positive(v.height, "The height") or common.check_scale(v) or
                        (what == "window" and v.sill < 0 and "The sill height cannot be less than 0.") or nil
    if problem then cad.echo(problem) return end
    for k, value in pairs(v) do if l[k] ~= nil then l[k] = value end end
    common.remember_scale(v)

    local current = cad.current()
    local list, arcs = walls.read(current), arcwall.read(current)
    if #list + #arcs == 0 then
        cad.echo("There are no walls in the drawing. WALL draws them.")
        return
    end
    local others = walls.openings(current)
    local by_kind, top = known_marks(current)
    local pending = {}
    local d = cad.drawing()
    local w = common.real(v.width, v)
    local count = 0

    while true do
        local p = ask.point("Specify the middle of the " .. what .. " on a wall, or Enter to end")
        if not p then break end
        local loc, message = locate(list, arcs, p, w, what)
        if not loc then
            cad.echo(message)
        else
            local cx, cy, angle = loc.x, loc.y, loc.angle
            if not free(others, loc, w) then
                cad.echo("There is a door or a window there already.")
            else
                local side, hinge = 1, -1
                if what == "door" and v.type ~= "Opening" then
                    local q = ask.point("Specify the side it opens to and its hinge, or Enter for the left", {from = {x = cx, y = cy}})
                    if q then side, hinge = leaning(loc, q) end
                end
                local sig = table.concat({v.type, mm(v.width), mm(v.height), what == "window" and mm(v.sill) or "0"}, "|")
                local mark = common.plain(v.mark)
                if mark == "" then
                    mark = by_kind[sig]
                    if not mark then
                        local letters = (what == "door" and "D") or (v.type == "Ventilator" and "V" or "W")
                        top[letters] = (top[letters] or 0) + 1
                        mark = letters .. top[letters]
                        by_kind[sig] = mark
                    end
                end
                local r = opening.make(d, {
                    what = what, type = v.type, width = v.width, height = v.height, sill = v.sill, material = common.plain(v.material),
                    remarks = "", mark = mark, side = side, hinge = hinge, unit = v.unit, scale = v.scale, thickness = loc.thickness,
                    angle = angle, x = cx, y = cy, radius = loc.radius,
                })
                common.layer(d, what, r)
                pending[#pending + 1] = {x = cx, y = cy, angle = angle, width = w}
                others[#others + 1] = pending[#pending]
                count = count + 1
                local prefix = what == "door" and "Door" or "Window"
                cad.echo(prefix .. " " .. mark .. ": " .. mm(v.width) .. " x " .. mm(v.height) .. ", " .. v.type:lower() .. ".")
            end
        end
    end
    if count == 0 then return end
    local erase = walls.refresh(d, {}, pending, {current = current})
    cad.place(d, {0, 0})
    if #erase > 0 then cad.erase(erase) end
end

function opening.door() place("door") end
function opening.window() place("window") end

--- Draws an opening again because its wall changed thickness. Gives true when it did. A door or
--- window drawn by version 0.1.0 does not know its side and hinge, and stays as it is.
function opening.redo(d, o, wall)
    local a = o.ref:attributes()
    if not (a.SIDE and a.HINGE and a.TYPE and tonumber(a.WIDTH) and tonumber(a.HEIGHT)) then return false end
    local unit, scale, kept = common.recorded(a)
    if not kept then return false end
    local what = o.ref.block:sub(1, 4) == "DOOR" and "door" or "window"
    local r = opening.make(d, {
        what = what, type = a.TYPE, width = tonumber(a.WIDTH), height = tonumber(a.HEIGHT), sill = tonumber(a.SILL) or 0,
        material = a.MATERIAL or "", remarks = a.REMARKS or "", mark = a.MARK or "", side = a.SIDE == "Left" and 1 or -1,
        hinge = a.HINGE == "End" and 1 or -1, unit = unit, scale = scale, thickness = wall.t,
        angle = wall.radius and arcwall.tangent(wall, o.x, o.y) or math.atan(wall.uy, wall.ux), x = o.x, y = o.y, radius = wall.radius,
    })
    local layer = o.ref.layer
    pcall(d.add_layer, d, layer)
    r.layer = layer
    return true
end

--- ARCHEDIT: a door or a window again, in its place on its wall.
function opening.edit(e)
    local ref = e.ref
    local what = ref.block:sub(1, 4) == "DOOR" and "door" or "window"
    local a = ref:attributes()
    local unit, scale = common.recorded(a)
    local kinds = what == "door" and DOOR_KINDS or WINDOW_KINDS
    local l = last[what]
    local function kind_of(t) for _, k in ipairs(kinds) do if k == t then return k end end return l.type end
    local fields = {
        {key = "type", label = "Kind", type = "choice", choices = kinds, default = kind_of(a.TYPE)},
        {key = "width", label = "Opening width (mm)", type = "number", default = tonumber(a.WIDTH) or l.width},
        {key = "height", label = "Height (mm)", type = "number", default = tonumber(a.HEIGHT) or l.height},
    }
    if what == "window" then fields[#fields + 1] = {key = "sill", label = "Sill height (mm)", type = "number", default = tonumber(a.SILL) or l.sill} end
    fields[#fields + 1] = {key = "material", label = "Material", default = a.MATERIAL or ""}
    fields[#fields + 1] = {key = "remarks", label = "Remarks", default = a.REMARKS or ""}
    fields[#fields + 1] = {key = "mark", label = "Mark", default = a.MARK or ""}
    if what == "door" then
        fields[#fields + 1] = {key = "side", label = "Opens to the", type = "choice", choices = {"Left", "Right"}, default = a.SIDE == "Right" and "Right" or "Left"}
        fields[#fields + 1] = {key = "hinge", label = "Hinge at the", type = "choice", choices = {"Start", "End"}, default = a.HINGE == "End" and "End" or "Start"}
    end
    for _, f in ipairs(common.scale_fields(unit, scale)) do fields[#fields + 1] = f end
    local v = ask.form(what == "door" and "Door" or "Window", fields)
    if not v then return end
    local problem = common.positive(v.width, "The width") or common.positive(v.height, "The height") or common.check_scale(v) or
                        (what == "window" and v.sill < 0 and "The sill height cannot be less than 0.") or nil
    if problem then cad.echo(problem) return end
    common.remember_scale(v)

    local list, arcs = walls.read(e.drawing), arcwall.read(e.drawing)
    local w = common.real(v.width, v)
    local loc, message = locate(list, arcs, ref.position, w, what)
    if not loc then
        cad.echo(message == "There is no wall there." and "There is no wall under it. Move it onto a wall, run WALLUPDATE, and try again." or message)
        return
    end
    local others = walls.openings(e.drawing, {[ref.id] = true})
    if not free(others, loc, w) then cad.echo("It would run into another door or window.") return end
    local cx, cy, angle = loc.x, loc.y, loc.angle
    local mark = common.plain(v.mark)
    if mark == "" then mark = common.plain(a.MARK) end
    local d = cad.drawing()
    local r = opening.make(d, {
        what = what, type = v.type, width = v.width, height = v.height, sill = v.sill, material = common.plain(v.material),
        remarks = common.plain(v.remarks), mark = mark, side = (v.side or a.SIDE) == "Right" and -1 or 1,
        hinge = (v.hinge or a.HINGE) == "End" and 1 or -1, unit = v.unit, scale = v.scale, thickness = loc.thickness, angle = angle,
        x = cx, y = cy, radius = loc.radius,
    })
    local layer = ref.layer
    pcall(d.add_layer, d, layer)
    r.layer = layer
    local erase = walls.refresh(d, {}, {{x = cx, y = cy, angle = angle, width = w}}, {current = e.drawing, skip = {[ref.id] = true}})
    cad.place(d, {0, 0})
    cad.erase({ref, table.unpack(erase)})
    cad.echo((what == "door" and "Door " or "Window ") .. mark .. ": " .. mm(v.width) .. " x " .. mm(v.height) .. ", " .. v.type:lower() .. ".")
end

return opening
