-- SPDX-License-Identifier: LGPL-3.0-or-later
-- Copyright (C) 2026 Pranay Kiran

-- What the commands share: the units and scale of the drawing, layers, numbers and a few points.

local common = {}

--- Millimetres in one unit of the drawing.
common.UNITS = {mm = 1, cm = 10, m = 1000}
common.UNIT_NAMES = {"mm", "cm", "m"}

--- What was asked last, so the next form starts with it.
common.last = {unit = "mm", scale = 100}

--- The layers of the module, after the usual building layer names.
common.LAYERS = {
    wall = {"A-WALL", 0xFFFFFF},
    door = {"A-DOOR", 0x2F80ED},
    window = {"A-GLAZ", 0x00A0A0},
    grid = {"A-GRID", 0xE04040},
    stair = {"A-FLOR-STRS", 0xB07020},
    room = {"A-AREA-IDEN", 0x20A060},
    symbol = {"A-ANNO-SYMB", 0xC09000},
    table = {"A-ANNO-TABL", 0x808080},
    sheet = {"A-ANNO-TTLB", 0x808080},
    dimension = {"A-ANNO-DIMS", 0x00A000},
}

--- Puts the references of a drawing on the layer of their kind.
function common.layer(d, kind, refs)
    local layer = common.LAYERS[kind]
    d:add_layer(layer[1], layer[2])
    if getmetatable(refs) ~= nil and refs.drawing then refs = {refs} end
    for _, r in ipairs(refs) do r.layer = layer[1] end
end

--- Places a sketch as a block where an old reference is, with its angle (or `angle`) and on its layer.
function common.put(d, s, prefix, old, angle)
    local r = s:place(d, prefix, old.position.x, old.position.y, {angle = angle or old.angle})
    local layer = old.layer
    pcall(d.add_layer, d, layer) -- the layer of the open drawing stays as it is
    r.layer = layer
    return r
end

function common.plain(text) return (tostring(text or ""):match("^%s*(.-)%s*$")) end

--- 3 as "3", 2.5 as "2.5".
function common.number(n)
    if n == math.floor(n) and math.abs(n) < 1e15 then return string.format("%.0f", n) end
    return string.format("%.10g", n)
end

--- The two fields every form that draws to scale has. `unit` and `scale` start them with the values
--- a drawn block kept, when they are given.
function common.scale_fields(unit, scale)
    return {
        {key = "unit", label = "The drawing is in", type = "choice", choices = common.UNIT_NAMES, default = unit or common.last.unit},
        {key = "scale", label = "Scale 1:", type = "number", default = scale or common.last.scale},
    }
end

--- The tag that says which command drew a block, so that ARCHEDIT and a double-click can open its form.
common.FORM = "ARCHFORM"

--- Hidden values a block keeps to be edited later: the kind, and the unit and scale it was drawn with.
function common.record(s, kind, unit, scale)
    s:hidden(common.FORM, kind)
    if unit and scale then
        s:hidden("UNIT", unit)
        s:hidden("SCALE", string.format("%.10g", scale))
    end
end

--- The unit and scale a block was drawn with, or the last ones when it has none. The third is true
--- when the block kept them.
function common.recorded(attributes)
    local unit, scale = attributes.UNIT, tonumber(attributes.SCALE)
    if common.UNITS[unit or ""] and scale and scale > 0 then return unit, scale, true end
    return common.last.unit, common.last.scale, false
end

--- Checks the unit and scale of a form. Gives a message when they are wrong.
function common.check_scale(v)
    if not common.UNITS[v.unit] then return "The unit is mm, cm or m." end
    if not (v.scale and v.scale > 0 and v.scale < 1e6) then return "The scale must be more than 0." end
end

function common.remember_scale(v)
    common.last.unit, common.last.scale = v.unit, v.scale
end

--- Millimetres on the paper, in the units of the drawing.
function common.paper(mm, v) return mm * v.scale / common.UNITS[v.unit] end

--- Millimetres of the building, in the units of the drawing.
function common.real(mm, v) return mm / common.UNITS[v.unit] end

--- A length that must be more than 0, from a form field.
function common.positive(value, what)
    if not (type(value) == "number" and value > 0 and value < 1e9) then return what .. " must be more than 0." end
end

function common.distance(a, b) return math.sqrt((b.x - a.x) ^ 2 + (b.y - a.y) ^ 2) end

--- The next label: 1 gives 2, A gives B, Z gives AA, B7 gives B8. `skip` leaves out I and O.
function common.next_label(label, skip)
    local head, digits = label:match("^(.-)(%d+)$")
    if digits then
        return head .. string.format("%0" .. #digits .. "d", tonumber(digits) + 1)
    end
    local letters = label:match("^(%a+)$")
    if not letters then return label .. "'" end
    local up = letters:upper() == letters
    local chars = {}
    for c in letters:gmatch(".") do chars[#chars + 1] = c:byte() end
    local lo, hi = up and 65 or 97, up and 90 or 122
    local i = #chars
    while i >= 1 do
        chars[i] = chars[i] + 1
        local c = string.char(chars[i]):upper()
        if skip and (c == "I" or c == "O") then chars[i] = chars[i] + 1 end
        if chars[i] <= hi then break end
        chars[i] = lo
        i = i - 1
    end
    local text = string.char(table.unpack(chars))
    if i < 1 then text = string.char(lo) .. text end
    return text
end

--- A number of metres as +3.150, ±0.000 or -0.450.
function common.level_text(metres)
    local text = string.format("%.3f", math.abs(metres))
    if tonumber(text) == 0 then return "\194\177" .. text end
    return (metres > 0 and "+" or "-") .. text
end

-- The points of a path moved to its left by `distance`, where it turns at the meeting of the moved
-- lines.
function common.offset_path(points, distance, closed)
    if distance == 0 then return points end
    local n = #points
    local lines = {}
    for i = 1, closed and n or n - 1 do
        local a, b = points[i], points[i % n + 1]
        local dx, dy = b.x - a.x, b.y - a.y
        local length = math.sqrt(dx * dx + dy * dy)
        local nx, ny = -dy / length, dx / length
        lines[i] = {a.x + nx * distance, a.y + ny * distance, dx / length, dy / length}
    end
    local out = {}
    for i = 1, n do
        local before = lines[closed and (i - 2) % n + 1 or i - 1]
        local after = lines[closed and i or i]
        if i == n and not closed then after = nil end
        if i == 1 and not closed then before = nil end
        if before and after then
            local den = before[3] * after[4] - before[4] * after[3]
            if math.abs(den) > 1e-9 then
                local s = ((after[1] - before[1]) * after[4] - (after[2] - before[2]) * after[3]) / den
                out[i] = {x = before[1] + before[3] * s, y = before[2] + before[4] * s}
            else
                out[i] = {x = after[1], y = after[2]}
            end
        elseif after then
            out[i] = {x = after[1], y = after[2]}
        else
            out[i] = {x = before[1] + before[3] * math.sqrt((points[i].x - points[i - 1].x) ^ 2 + (points[i].y - points[i - 1].y) ^ 2),
                      y = before[2] + before[4] * math.sqrt((points[i].x - points[i - 1].x) ^ 2 + (points[i].y - points[i - 1].y) ^ 2)}
        end
    end
    return out
end

return common
