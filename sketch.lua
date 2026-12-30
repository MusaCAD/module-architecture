-- SPDX-License-Identifier: LGPL-3.0-or-later
-- Copyright (C) 2026 Pranay Kiran

-- A drawing in the making: lines, arcs and values that become one block. A drawing keeps one block
-- of each name, so the name ends with a checksum of the shape: the same shape shares a block, and
-- another shape gets another. Taken from module-mechanical and changed for building drawings.

local sketch = {}
sketch.__index = sketch

local THIN = 0.18 -- mm
local MEDIUM = 0.25 -- mm: doors, windows and stairs
local WIDE = 0.5 -- mm: what is cut, such as the walls

--- `unit` is how long a millimetre of the paper is in the drawing: the dashes of an axis or a hidden
--- line are as long on the paper whatever the scale.
function sketch.new(unit) return setmetatable({items = {}, values = {}, unit = unit or 1}, sketch) end

local function add(s, kind, style, ...)
    s.items[#s.items + 1] = {kind = kind, style = style or "", ...}
    return s
end

-- The styles: nothing for an outline, "thin", "medium", "wide", "center" for an axis, "hidden".
-- A line without a length is left out: two sizes can be the same, or a leader ends where it begins.
function sketch:line(x1, y1, x2, y2, style)
    if math.abs(x2 - x1) < 1e-9 and math.abs(y2 - y1) < 1e-9 then return self end
    return add(self, "line", style, x1, y1, x2, y2)
end
function sketch:circle(x, y, r, style) return add(self, "circle", style, x, y, r) end
function sketch:arc(x, y, r, from, to, style) return add(self, "arc", style, x, y, r, from, to) end
--- `points` is {{x, y}, ...}; the options are closed, bulges, width, widths and style.
function sketch:poly(points, options)
    options = options or {}
    return add(self, "poly", options.style, points, options)
end
function sketch:rectangle(x1, y1, x2, y2, style)
    return self:poly({{x1, y1}, {x2, y1}, {x2, y2}, {x1, y2}}, {closed = true, style = style})
end
--- A hatch inside loops of points. A loop can have `bulges`, as in a polyline, for arcs.
function sketch:hatch(loops, scale, angle) return add(self, "hatch", "thin", loops, scale or 1, angle or 0) end
--- The inside of loops of points, filled.
function sketch:fill(loops) return add(self, "hatch", "thin", loops, 1, 0, "SOLID") end
--- A text that never changes.
function sketch:text(x, y, text, height) return add(self, "text", "", x, y, text, height) end
--- A text that never changes, with its middle at x.
function sketch:centered(x, y, text, height) return add(self, "text", "", x - cad.text_width(text, height) / 2, y, text, height) end
--- A value that can be changed in the drawing and read by other programs.
function sketch:value(tag, value, x, y, height, options)
    options = options or {}
    self.values[tag] = tostring(value)
    return add(self, "value", "", tag, x, y, height, options.align or "left", options.hidden or false, options.prompt or "")
end
--- A value nobody sees, for parts lists and other programs.
function sketch:hidden(tag, value, height) return self:value(tag, value, 0, 0, height or 2.5, {hidden = true}) end

--- All of another sketch, moved.
function sketch:add(other, dx, dy)
    dx, dy = dx or 0, dy or 0
    local function moved(points)
        local out = {bulges = points.bulges}
        for i, p in ipairs(points) do out[i] = {p[1] + dx, p[2] + dy} end
        return out
    end
    for _, e in ipairs(other.items) do
        local c = {kind = e.kind, style = e.style, table.unpack(e)}
        if e.kind == "line" then c[1], c[2], c[3], c[4] = e[1] + dx, e[2] + dy, e[3] + dx, e[4] + dy
        elseif e.kind == "poly" then c[1] = moved(e[1])
        elseif e.kind == "hatch" then
            c[1] = {}
            for i, loop in ipairs(e[1]) do c[1][i] = moved(loop) end
        elseif e.kind == "value" then c[2], c[3] = e[2] + dx, e[3] + dy
        else c[1], c[2] = e[1] + dx, e[2] + dy end
        self.items[#self.items + 1] = c
    end
    for tag, v in pairs(other.values) do self.values[tag] = v end
    return self
end

--- A copy of it made `f` times as large: the sizes of its lines, texts and hatches, not their lineweights.
--- Plots tessellate the circles of a scaled block roughly, so a sheet is made this way, not by scaling its block.
function sketch:scaled(f)
    local out = sketch.new(self.unit * f)
    local function points(list)
        local copy = {bulges = list.bulges}
        for i, p in ipairs(list) do copy[i] = {p[1] * f, p[2] * f} end
        return copy
    end
    for _, e in ipairs(self.items) do
        local c = {kind = e.kind, style = e.style, table.unpack(e)}
        if e.kind == "line" then for i = 1, 4 do c[i] = e[i] * f end
        elseif e.kind == "circle" or e.kind == "arc" then for i = 1, 3 do c[i] = e[i] * f end
        elseif e.kind == "poly" then
            c[1] = points(e[1])
            c[2] = {}
            for key, value in pairs(e[2]) do c[2][key] = value end
            if e[2].width then c[2].width = e[2].width * f end
            if e[2].widths then
                c[2].widths = {}
                for i, w in ipairs(e[2].widths) do c[2].widths[i] = {w[1] * f, w[2] * f} end
            end
        elseif e.kind == "hatch" then
            c[1] = {}
            for i, loop in ipairs(e[1]) do c[1][i] = points(loop) end
            c[2] = e[2] * f
        elseif e.kind == "text" then c[1], c[2], c[4] = e[1] * f, e[2] * f, e[4] * f
        elseif e.kind == "value" then c[2], c[3], c[4] = e[2] * f, e[3] * f, e[4] * f
        end
        out.items[#out.items + 1] = c
    end
    for tag, value in pairs(self.values) do out.values[tag] = value end
    return out
end

-- FNV-1a over what the shape is made of.
local function checksum(items)
    local sum = 2166136261
    local function put(v)
        if type(v) == "number" then v = string.format("%.5f", v == 0 and 0.0 or v)
        elseif type(v) == "table" then
            local keys = {}
            for k in pairs(v) do keys[#keys + 1] = k end
            table.sort(keys, function(a, b) return tostring(a) < tostring(b) end)
            for _, k in ipairs(keys) do put(tostring(k)) put(v[k]) end
            v = ";"
        else v = tostring(v) end
        for i = 1, #v do sum = ((sum ~ v:byte(i)) * 16777619) & 0xFFFFFFFF end
    end
    put(items)
    return string.format("%08X", sum)
end

-- The dashes of an axis or a hidden line of some length, each as its start and end from 0 to 1. They
-- are drawn one by one: a block has no linetype scale of its own, and a short axis would come out
-- as one full line.
local function dashes(length, style, unit)
    length = length / unit
    local out = {}
    if style == "center" then
        local n = math.max(2, math.min(40, math.floor((length + 5) / 17 + 0.5)))
        local long = 1 / (n + (n - 1) * 0.45)
        for i = 0, n - 1 do
            local from = i * 1.45 * long
            out[#out + 1] = {from, from + long}
            if i < n - 1 then out[#out + 1] = {from + 1.15 * long, from + 1.3 * long} end
        end
    else
        local n = math.max(2, math.min(80, math.floor((length + 1) / 4 + 0.5)))
        local dash = 1 / (n + (n - 1) * 0.35)
        for i = 0, n - 1 do out[#out + 1] = {i * 1.35 * dash, i * 1.35 * dash + dash} end
    end
    return out
end

--- Draws it into `d` as loose objects. Gives them.
function sketch:draw(d, dx, dy)
    dx, dy = dx or 0, dy or 0
    local out = {}
    local function moved(points)
        local list = {}
        for i, p in ipairs(points) do list[i] = {p[1] + dx, p[2] + dy} end
        return list
    end
    for _, e in ipairs(self.items) do
        local made
        local broken = e.style == "center" or e.style == "hidden"
        if broken and e.kind == "line" then
            local wide, high = e[3] - e[1], e[4] - e[2]
            for _, k in ipairs(dashes(math.sqrt(wide * wide + high * high), e.style, self.unit)) do
                out[#out + 1] = d:line({e[1] + wide * k[1] + dx, e[2] + high * k[1] + dy}, {e[1] + wide * k[2] + dx, e[2] + high * k[2] + dy})
                out[#out].lineweight = THIN
            end
        elseif broken and (e.kind == "circle" or e.kind == "arc") then
            local from, turn = e[4] or 0, e[5] and (e[5] - e[4]) % (2 * math.pi) or 2 * math.pi
            for _, k in ipairs(dashes(e[3] * turn, e.style, self.unit)) do
                out[#out + 1] = d:arc({e[1] + dx, e[2] + dy}, e[3], from + turn * k[1], from + turn * k[2])
                out[#out].lineweight = THIN
            end
        elseif e.kind == "line" then made = d:line({e[1] + dx, e[2] + dy}, {e[3] + dx, e[4] + dy})
        elseif e.kind == "circle" then made = d:circle({e[1] + dx, e[2] + dy}, e[3])
        elseif e.kind == "arc" then made = d:arc({e[1] + dx, e[2] + dy}, e[3], e[4], e[5])
        elseif e.kind == "poly" then made = d:polyline(moved(e[1]), e[2])
        elseif e.kind == "text" then made = d:text({e[1] + dx, e[2] + dy}, e[3], {height = e[4]})
        elseif e.kind == "value" then
            made = d:attribute({e[2] + dx, e[3] + dy}, e[1], self.loose and self.values[e[1]] or "",
                               {height = e[4], align = e[5], hidden = e[6], prompt = e[7]})
        elseif e.kind == "hatch" then
            local loops = {}
            for i, loop in ipairs(e[1]) do loops[i] = d:polyline(moved(loop), {closed = true, bulges = loop.bulges}) end
            made = d:hatch(loops, {pattern = e[4], scale = e[2], angle = e[3]})
            for _, loop in ipairs(loops) do loop:delete() end
        end
        if made then
            if e.style == "wide" then made.lineweight = WIDE
            elseif e.style == "medium" then made.lineweight = MEDIUM
            elseif e.style ~= "" then made.lineweight = THIN end
            out[#out + 1] = made
        end
    end
    return out
end

-- The blocks each new drawing has already.
local defined = setmetatable({}, {__mode = "k"})

--- The name its block gets, which ends with the checksum of its shape.
function sketch:name(prefix) return prefix .. "_" .. checksum(self.items) end

--- Draws it into `d` as one block whose name begins with `prefix`, and puts it at x, y. The options
--- are angle and scale. Gives the reference.
function sketch:place(d, prefix, x, y, options)
    options = options or {}
    local name = self:name(prefix)
    defined[d] = defined[d] or {}
    if not defined[d][name] then
        d:block(name, self:draw(d), {0, 0})
        defined[d][name] = true
    end
    return d:insert(name, {x or 0, y or 0}, {angle = options.angle, scale = options.scale, attributes = self.values})
end

--- A new drawing with it as a block at 0, 0.
function sketch:drawing(prefix, options)
    local d = cad.drawing()
    self:place(d, prefix, 0, 0, options)
    return d
end

return sketch
