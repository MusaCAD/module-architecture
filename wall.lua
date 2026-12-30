-- SPDX-License-Identifier: LGPL-3.0-or-later
-- Copyright (C) 2026 Pranay Kiran

-- Walls: each is one block of two parallel lines. How its ends meet the other walls, and where
-- doors and windows cut it, is worked out from the walls and openings that are in the drawing, so
-- WALLUPDATE can do it again after anything changed.

local common = require "common"
local arcwall = require "arcwall"
local sketch = require "sketch"

local walls = {}

local EPS = 1e-7

-- A wall is {ax, ay, ux, uy, length, t, fill, hatch, ref}: where it starts, the way it goes (a unit
-- vector), how long and thick it is. Its block lies along x from 0, with y to the left.

local function new_wall(ax, ay, bx, by, t, fill, hatch)
    local dx, dy = bx - ax, by - ay
    local length = math.sqrt(dx * dx + dy * dy)
    if length < EPS then return nil end
    return {ax = ax, ay = ay, ux = dx / length, uy = dy / length, nx = -dy / length, ny = dx / length,
            length = length, t = t, fill = fill or "None", hatch = hatch or 1}
end
walls.new = new_wall

--- The walls of the open space of a drawing.
function walls.read(drawing)
    local out, space = {}, drawing:space()
    for _, r in ipairs(drawing:references("WALL_*")) do
        if r.space == space then
            local a = r:attributes()
            local sf = r.scale_factor
            local t, length = tonumber(a.THICKNESS), tonumber(a.LENGTH)
            if t and length and t > 0 and length > 0 and sf > 0 then
                local p, angle = r.position, r.angle
                local ax, ay = p.x, p.y
                local w = new_wall(ax, ay, ax + math.cos(angle) * length * sf, ay + math.sin(angle) * length * sf, t * sf,
                                   a.FILL, tonumber(a.HATCH))
                if w then
                    w.ref = r
                    if tonumber(a.SCALE) and common.UNITS[a.UNIT or ""] then w.unit, w.scale = a.UNIT, tonumber(a.SCALE) end
                    out[#out + 1] = w
                end
            end
        end
    end
    return out
end

--- The doors and windows of the open space: {x, y, angle, width, ref, mark}. Their position is the
--- middle of the opening on the axis of the wall.
function walls.openings(drawing, skip)
    local out, space = {}, drawing:space()
    skip = skip or {}
    for _, pattern in ipairs({"DOOR_*", "WINDOW_*"}) do
        for _, r in ipairs(drawing:references(pattern)) do
            if r.space == space and not skip[r.id] then
                local a = r:attributes()
                local width = tonumber(a.OPEN)
                if width and width > 0 then
                    local p = r.position
                    out[#out + 1] = {x = p.x, y = p.y, angle = r.angle, width = width * r.scale_factor, ref = r, mark = a.MARK or ""}
                end
            end
        end
    end
    return out
end

local function local_x(w, x, y) return (x - w.ax) * w.ux + (y - w.ay) * w.uy end
local function local_y(w, x, y) return (x - w.ax) * w.nx + (y - w.ay) * w.ny end
walls.local_x, walls.local_y = local_x, local_y

-- Sorted, and merged where they touch.
local function merged(list)
    table.sort(list, function(a, b) return a[1] < b[1] end)
    local out = {}
    for _, c in ipairs(list) do
        local last = out[#out]
        if last and c[1] <= last[2] + EPS then
            last[2] = math.max(last[2], c[2])
        else
            out[#out + 1] = {c[1], c[2]}
        end
    end
    return out
end

--- Where the wall is on the axis of another wall: its distance along it and across it, or nil.
function walls.host(list, x, y, reach)
    local best, along, across
    for _, w in ipairs(list) do
        local px, py = local_x(w, x, y), local_y(w, x, y)
        if px >= 0 and px <= w.length and math.abs(py) <= reach(w) and (not best or math.abs(py) < math.abs(across)) then
            best, along, across = w, px, py
        end
    end
    return best, along, across
end

-- Where the band of wall b meets the two faces of wall a, as {{left face, right face}, ...} for the
-- two edges of the band, in the coordinates of a. Nil when the axes do not cross inside both walls.
local function band_on(a, b)
    local det = a.ux * b.uy - a.uy * b.ux
    if math.abs(det) < 0.02 then return nil end -- nearly parallel: not a crossing
    -- The axes meet where a.p + a.u * s = b.p + b.u * r.
    local dx, dy = b.ax - a.ax, b.ay - a.ay
    local s = (dx * b.uy - dy * b.ux) / det
    local sa = a.nx * b.ux + a.ny * b.uy -- the direction of b across a
    local ca = a.ux * b.ux + a.uy * b.uy -- and along a
    local out = {}
    for _, edge in ipairs({b.t / 2, -b.t / 2}) do
        local face = {}
        for k, y in ipairs({a.t / 2, -a.t / 2}) do
            local lambda = (y - edge * ca) / sa
            face[k] = s + edge * -sa + lambda * ca
        end
        out[#out + 1] = face
    end
    return out, s
end

--- When two walls cross each other, with the whole crossing inside both: opens their faces there, and
--- leaves the second one unfilled in the crossing.
function walls.cross(a, b)
    local on_a, sa = band_on(a, b)
    local on_b, sb = band_on(b, a)
    if not (on_a and on_b) then return end
    local function inside(w, band)
        for _, edge in ipairs(band) do
            for _, x in ipairs(edge) do
                if x < EPS or x > w.length - EPS then return false end
            end
        end
        return true
    end
    if not (inside(a, on_a) and inside(b, on_b)) then return end
    local function cut(w, band)
        for k, faces in ipairs({w.cuts.L, w.cuts.R}) do
            local lo, hi = math.min(band[1][k], band[2][k]), math.max(band[1][k], band[2][k])
            faces[#faces + 1] = {lo, hi}
        end
    end
    cut(a, on_a)
    cut(b, on_b)
    -- The gap in the fill of b: left and right face, in the order along the wall.
    local first, second = on_b[1], on_b[2]
    if first[1] > second[1] then first, second = second, first end
    b.gaps[#b.gaps + 1] = {first[1], first[2], second[1], second[2]}
end

-- Works out the ends, the cuts of the faces and the holes of each wall.
function walls.layout(list, openings)
    for _, w in ipairs(list) do
        w.ends, w.cuts, w.holes, w.extra, w.gaps = {}, {L = {}, R = {}}, {}, {}, {}
    end
    local ends = {}
    for _, w in ipairs(list) do
        ends[#ends + 1] = {w = w, i = 1, x = w.ax, y = w.ay, ox = w.ux, oy = w.uy, fx = {}}
        ends[#ends + 1] = {w = w, i = 2, x = w.ax + w.ux * w.length, y = w.ay + w.uy * w.length, ox = -w.ux, oy = -w.uy, fx = {}}
    end

    -- Ends that meet in one point.
    local clusters = {}
    for i, e in ipairs(ends) do
        if not e.cluster then
            e.cluster = {e}
            clusters[#clusters + 1] = e.cluster
            for j = i + 1, #ends do
                local f = ends[j]
                local reach = 0.1 * math.min(e.w.t, f.w.t)
                if not f.cluster and f.w ~= e.w and math.abs(f.x - e.x) <= reach and math.abs(f.y - e.y) <= reach then
                    f.cluster = e.cluster
                    e.cluster[#e.cluster + 1] = f
                end
            end
        end
    end

    -- Where the face of e that is left of its way out meets the face of f that is right of its way out.
    local function corner(e, f)
        local te, tf = e.w.t / 2, f.w.t / 2
        local p0x, p0y = e.x - e.oy * te, e.y + e.ox * te
        local q0x, q0y = f.x + f.oy * tf, f.y - f.ox * tf
        local den = e.ox * f.oy - e.oy * f.ox
        local px, py
        if math.abs(den) > 1e-6 then
            local s = ((q0x - p0x) * f.oy - (q0y - p0y) * f.ox) / den
            px, py = p0x + e.ox * s, p0y + e.oy * s
            -- A very sharp corner would put the point far away: both walls stop at their own faces.
            if (px - e.x) ^ 2 + (py - e.y) ^ 2 > (4 * math.max(e.w.t, f.w.t)) ^ 2 then px = nil end
        end
        if px then return px, py, px, py end
        return p0x, p0y, q0x, q0y
    end

    local function set(e, side, x, y) -- side: "left" or "right" of the way out
        e.fx[side] = local_x(e.w, x, y)
    end

    for _, cluster in ipairs(clusters) do
        if #cluster >= 2 then
            table.sort(cluster, function(a, b) return math.atan(a.oy, a.ox) < math.atan(b.oy, b.ox) end)
            for i, e in ipairs(cluster) do
                local f = cluster[i % #cluster + 1]
                local px, py, qx, qy = corner(e, f)
                set(e, "left", px, py)
                set(f, "right", qx, qy)
                if math.abs(px - qx) > EPS or math.abs(py - qy) > EPS then
                    e.w.extra[#e.w.extra + 1] = {px, py, qx, qy}
                end
            end
        end
    end

    -- A wall that ends on another one: its faces stop at the face of the other, which is open between them.
    for _, e in ipairs(ends) do
        if #e.cluster == 1 then
            local best, bestdist
            for _, v in ipairs(list) do
                if v ~= e.w then
                    local reach = 0.1 * math.min(e.w.t, v.t)
                    local px, py = local_x(v, e.x, e.y), local_y(v, e.x, e.y)
                    local across = e.ox * v.nx + e.oy * v.ny
                    if px > -reach and px < v.length + reach and math.abs(py) <= v.t / 2 + reach and math.abs(across) > 0.1 and
                        (not bestdist or math.abs(py) < bestdist) then
                        best, bestdist = v, math.abs(py)
                    end
                end
            end
            if best then
                local v = best
                local across = e.ox * v.nx + e.oy * v.ny
                local side = across > 0 and 1 or -1
                local te = e.w.t / 2
                local cut = {}
                for _, sign in ipairs({1, -1}) do -- left of the way out, then right
                    local x0, y0 = e.x - e.oy * te * sign, e.y + e.ox * te * sign
                    local s = (side * v.t / 2 - local_y(v, x0, y0)) / across
                    local px, py = x0 + e.ox * s, y0 + e.oy * s
                    set(e, sign == 1 and "left" or "right", px, py)
                    cut[#cut + 1] = local_x(v, px, py)
                end
                local faces = side > 0 and v.cuts.L or v.cuts.R
                faces[#faces + 1] = {math.min(cut[1], cut[2]), math.max(cut[1], cut[2])}
                e.tee = true
            end
        end
    end

    -- Two walls that cross each other: the faces of both are open where the other runs through, and
    -- the later wall is not filled there, so a hatch is not drawn twice.
    for i = 1, #list - 1 do
        for j = i + 1, #list do
            walls.cross(list[i], list[j])
        end
    end

    -- What each wall does at its two ends.
    for k, w in ipairs(list) do
        for i = 1, 2 do
            local e = ends[2 * (k - 1) + i]
            local left, right = e.fx.left, e.fx.right
            local x = i == 1 and 0 or w.length
            -- The left of the way out is the left face at the start, and the right face at the end.
            if i == 1 then
                w.ends[i] = {l = left or x, r = right or x, link = left == nil}
            else
                w.ends[i] = {l = right or x, r = left or x, link = left == nil}
            end
        end
    end

    -- Doors and windows.
    for _, o in ipairs(openings or {}) do
        local v, along, across = walls.host(list, o.x, o.y, function(w) return w.t / 2 end)
        if v then
            local parallel = math.abs(math.cos(o.angle) * v.ux + math.sin(o.angle) * v.uy)
            if parallel > 0.999 then
                local a, b = along - o.width / 2, along + o.width / 2
                local reach = 0.1 * v.t
                if a >= -reach and b <= v.length + reach then
                    v.holes[#v.holes + 1] = {math.max(a, 0), math.min(b, v.length)}
                    o.wall = v
                end
            end
        end
    end
    for _, w in ipairs(list) do
        w.holes = merged(w.holes)
        w.cuts.L, w.cuts.R = merged(w.cuts.L), merged(w.cuts.R)
    end
end

-- The parts of from..to that are not under cuts.
local function without(from, to, cuts)
    local out, at = {}, from
    for _, c in ipairs(cuts) do
        if c[2] > at and c[1] < to then
            if c[1] > at + EPS then out[#out + 1] = {at, c[1]} end
            at = math.max(at, c[2])
        end
    end
    if to > at + EPS then out[#out + 1] = {at, to} end
    return out
end

local function union(a, b)
    local out = {}
    for _, c in ipairs(a) do out[#out + 1] = c end
    for _, c in ipairs(b) do out[#out + 1] = c end
    return merged(out)
end

--- The sketch of a wall that has been laid out.
function walls.sketch(w)
    local s = sketch.new()
    local h = w.t / 2
    local e1, e2 = w.ends[1], w.ends[2]
    for _, face in ipairs({{"L", h, e1.l, e2.l}, {"R", -h, e1.r, e2.r}}) do
        local cuts = union(w.cuts[face[1]], w.holes)
        for _, part in ipairs(without(face[3], face[4], cuts)) do s:line(part[1], face[2], part[2], face[2], "wide") end
    end
    for _, e in ipairs({e1, e2}) do
        if e.link then s:line(e.l, h, e.r, -h, "wide") end
    end
    for _, hole in ipairs(w.holes) do
        s:line(hole[1], -h, hole[1], h, "wide")
        s:line(hole[2], -h, hole[2], h, "wide")
    end
    for _, x in ipairs(w.extra) do
        s:line(local_x(w, x[1], x[2]), local_y(w, x[1], x[2]), local_x(w, x[3], x[4]), local_y(w, x[3], x[4]), "wide")
    end
    if w.fill ~= "None" then
        -- The solid parts of the wall: between the holes, and between the places where another wall crosses.
        local gaps = {}
        for _, hole in ipairs(w.holes) do gaps[#gaps + 1] = {hole[1], hole[1], hole[2], hole[2]} end
        for _, gap in ipairs(w.gaps) do gaps[#gaps + 1] = gap end
        table.sort(gaps, function(x, y) return math.min(x[1], x[2]) < math.min(y[1], y[2]) end)
        -- Gaps that touch or overlap are one.
        local joined = {}
        for _, gap in ipairs(gaps) do
            local last = joined[#joined]
            if last and (gap[1] <= last[3] + EPS or gap[2] <= last[4] + EPS) then
                last[1], last[2] = math.min(last[1], gap[1]), math.min(last[2], gap[2])
                last[3], last[4] = math.max(last[3], gap[3]), math.max(last[4], gap[4])
            else
                joined[#joined + 1] = {gap[1], gap[2], gap[3], gap[4]}
            end
        end
        local from_l, from_r = e1.l, e1.r
        local pieces = {}
        for _, gap in ipairs(joined) do
            pieces[#pieces + 1] = {from_l, from_r, gap[1], gap[2]}
            from_l, from_r = gap[3], gap[4]
        end
        pieces[#pieces + 1] = {from_l, from_r, e2.l, e2.r}
        for _, p in ipairs(pieces) do
            if math.max(p[3] - p[1], p[4] - p[2]) > EPS and p[3] >= p[1] - EPS and p[4] >= p[2] - EPS then
                local loop = {{p[2], -h}, {p[4], -h}, {p[3], h}, {p[1], h}}
                if w.fill == "Solid" then s:fill({loop}) else s:hatch({loop}, w.hatch, 0) end
            end
        end
    end
    s:hidden("THICKNESS", common.number(math.floor(w.t * 1e6 + 0.5) / 1e6))
    s:hidden("LENGTH", string.format("%.10g", w.length))
    s:hidden("FILL", w.fill)
    s:hidden("HATCH", string.format("%.10g", w.hatch))
    common.record(s, "wall", w.unit, w.scale)
    return s
end

--- Lays out the walls of the open drawing with the new ones and the new openings, and puts the
--- walls that are new or changed into `d`. Gives the references to erase, how many walls
--- were drawn (the new ones, and the old ones that changed) and the walls.
--- `ctx` is for changes of what is there: `current`, the copy of the drawing to read, `skip`, the
--- references (by `id`) of openings that are being replaced, `change`, what to change in walls by
--- the `id` of their reference (`t`, `fill`, `hatch`, `unit`, `scale`), and `redo(d, opening, wall)`,
--- which draws an opening again when its wall changed, and gives what it drew.
function walls.refresh(d, added, openings, ctx)
    ctx = ctx or {}
    local current = ctx.current or cad.current()
    local list, arcs = walls.read(current), arcwall.read(current)
    local function apply(w)
        local c = ctx.change and w.ref and ctx.change[w.ref.id]
        if c then
            for k, value in pairs(c) do w[k] = value end
            w.edited = true
        end
    end
    for _, w in ipairs(list) do apply(w) end
    for _, w in ipairs(arcs) do apply(w) end
    for _, w in ipairs(added or {}) do list[#list + 1] = w end
    for _, w in ipairs(ctx.arcs or {}) do arcs[#arcs + 1] = w end
    local all = walls.openings(current, ctx.skip)
    for _, o in ipairs(openings or {}) do all[#all + 1] = o end
    walls.layout(list, all)
    arcwall.layout(arcs, all)
    local erase, drawn = {}, 0
    local function draw(w, s, prefix, x, y, angle)
        local name = s:name(prefix)
        if w.edited or not (w.ref and w.ref.block == name) then
            local r = s:place(d, prefix, x, y, {angle = angle})
            if w.ref then
                local layer = w.ref.layer
                pcall(d.add_layer, d, layer) -- the layer of the open drawing stays as it is
                r.layer = layer
                erase[#erase + 1] = w.ref
            else
                common.layer(d, "wall", r)
            end
            drawn = drawn + 1
        end
    end
    for _, w in ipairs(list) do draw(w, walls.sketch(w), "WALL", w.ax, w.ay, math.atan(w.uy, w.ux)) end
    for _, w in ipairs(arcs) do draw(w, arcwall.sketch(w), "ARCWALL", w.cx, w.cy, w.start) end
    if ctx.redo then
        for _, o in ipairs(all) do
            if o.ref and o.wall and o.wall.edited and ctx.redo(d, o, o.wall) then erase[#erase + 1] = o.ref end
        end
    end
    for _, w in ipairs(arcs) do list[#list + 1] = w end
    return erase, drawn, list
end

local last = {thickness = 230, align = "Center", fill = "None"}

function walls.command()
    local v = ask.form("Wall", {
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

    local first = ask.point("Specify the start of the wall")
    if not first then return end
    local points, closed = {first}, false
    while true do
        local p = ask.point("Specify the next point, or Enter to end", {from = points[#points]})
        if not p then break end
        if common.distance(p, points[#points]) > 0.1 * t then
            if #points >= 3 and common.distance(p, points[1]) <= 0.1 * t then
                closed = true
                break
            end
            points[#points + 1] = p
        end
    end
    if #points < 2 then
        cad.echo("A wall needs two points.")
        return
    end
    -- The wall is on the left of the line you draw, on its right or centred on it.
    local shift = v.align == "Left" and t / 2 or v.align == "Right" and -t / 2 or 0
    local path = common.offset_path(points, shift, closed)
    local added, length = {}, 0
    for i = 1, closed and #path or #path - 1 do
        local a, b = path[i], path[i % #path + 1]
        local w = new_wall(a.x, a.y, b.x, b.y, t, v.fill, common.paper(0.6, v))
        if w then
            w.unit, w.scale = v.unit, v.scale
            added[#added + 1] = w
            length = length + w.length
        end
    end
    local d = cad.drawing()
    local erase, drawn = walls.refresh(d, added, {})
    cad.place(d, {0, 0})
    if #erase > 0 then cad.erase(erase) end
    cad.echo(#added .. (#added == 1 and " wall" or " walls") .. ", " .. string.format("%.2f", length * common.UNITS[v.unit] / 1000) ..
                 " m along the axis." .. (drawn > #added and " " .. (drawn - #added) .. " more joined to the new ones." or ""))
end

--- ARCHEDIT: the thickness and fill of a wall again. The walls around it and the doors and windows
--- on it are drawn again to fit. `redo` draws an opening again on its wall.
function walls.edit(e, redo)
    local ref = e.ref
    local a = ref:attributes()
    local unit, scale = common.recorded(a)
    local t = tonumber(a.THICKNESS)
    if not t then cad.echo("This wall has no thickness. Draw it again with WALL.") return end
    local fill = (a.FILL == "Solid" or a.FILL == "Hatch") and a.FILL or "None"
    local v = ask.form("Wall", {
        {key = "thickness", label = "Thickness (mm)", type = "number",
         default = tonumber(string.format("%.8g", t * ref.scale_factor * common.UNITS[unit]))},
        {key = "fill", label = "Fill", type = "choice", choices = {"None", "Solid", "Hatch"}, default = fill},
        table.unpack(common.scale_fields(unit, scale)),
    })
    if not v then return end
    local problem = common.positive(v.thickness, "The thickness") or common.check_scale(v)
    if problem then cad.echo(problem) return end
    common.remember_scale(v)
    local change = {t = common.real(v.thickness, v), fill = v.fill, hatch = common.paper(0.6, v), unit = v.unit, scale = v.scale}
    local d = cad.drawing()
    local erase, drawn = walls.refresh(d, {}, {}, {current = e.drawing, change = {[ref.id] = change}, redo = redo})
    cad.place(d, {0, 0})
    cad.erase(erase)
    cad.echo("Wall: " .. common.number(v.thickness) .. " mm thick, " .. v.fill:lower() .. " fill." ..
                 (drawn > 1 and " " .. (drawn - 1) .. " more drawn again to fit." or ""))
end

function walls.arc() arcwall.command(walls.refresh) end

function walls.update()
    local d = cad.drawing()
    local erase, drawn, list = walls.refresh(d, {}, {})
    if #list == 0 then
        cad.echo("There are no walls in the drawing. WALL draws them.")
        return
    end
    if drawn == 0 then
        cad.echo("The " .. #list .. (#list == 1 and " wall is" or " walls are") .. " up to date.")
        return
    end
    cad.place(d, {0, 0})
    cad.erase(erase)
    cad.echo(drawn .. " of " .. #list .. " walls drawn again.")
end

return walls
