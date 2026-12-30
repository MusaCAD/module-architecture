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
}

--- Puts the references of a drawing on the layer of their kind.
function common.layer(d, kind, refs)
    local layer = common.LAYERS[kind]
    d:add_layer(layer[1], layer[2])
    if getmetatable(refs) ~= nil and refs.drawing then refs = {refs} end
    for _, r in ipairs(refs) do r.layer = layer[1] end
end

function common.plain(text) return (tostring(text or ""):match("^%s*(.-)%s*$")) end

--- 3 as "3", 2.5 as "2.5".
function common.number(n)
    if n == math.floor(n) and math.abs(n) < 1e15 then return string.format("%.0f", n) end
    return string.format("%.10g", n)
end

--- The two fields every form that draws to scale has.
function common.scale_fields()
    return {
        {key = "unit", label = "The drawing is in", type = "choice", choices = common.UNIT_NAMES, default = common.last.unit},
        {key = "scale", label = "Scale 1:", type = "number", default = common.last.scale},
    }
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

return common
