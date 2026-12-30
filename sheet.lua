-- SPDX-License-Identifier: LGPL-3.0-or-later
-- Copyright (C) 2026 Pranay Kiran

-- SHEETFRAME: a sheet A4 to A0 with its frame and a title block for building drawings: project,
-- client, architect, drawing title and number, scale, date, who drew, checked and approved it, a
-- table of revisions and a north point. The sheet is drawn at the scale of the drawing, so that
-- SMARTPLOT finds it and plots it on its paper. The layout is my own.

local common = require "common"
local sketch = require "sketch"

local sheet = {}

-- Trimmed sizes, long side first, in millimetres.
local SIZES = {A4 = {297, 210}, A3 = {420, 297}, A2 = {594, 420}, A1 = {841, 594}, A0 = {1189, 841}}
sheet.SIZES = {"A4", "A3", "A2", "A1", "A0"}

local BLOCK_W, BLOCK_H = 180, 80 -- the title block, in millimetres on the paper
local REVISIONS = 4 -- rows in the table of revisions

--- The text fitted to a width: the height it is asked for, or smaller, down to 60 % of it.
local function fitted(text, height, width)
    local w = cad.text_width(text, height)
    if w <= width or w <= 0 then return height end
    return math.max(height * 0.6, height * width / w)
end

-- A cell of the title block: a box with its label small at the top and its value, an attribute, below.
local function cell(s, v, tag, label, x, y, w, h, big)
    s:rectangle(x, y, x + w, y + h, "thin")
    s:text(x + 1.2, y + h - 2.6, label, 1.8)
    local text = v.values[tag] or ""
    local height = fitted(text, big or 2.5, w - 3)
    s:value(tag, text, x + 1.5, y + (big and (h - 2.6 - big) / 2 or 1.6), height, {prompt = label})
end

-- The north point: a ring with a half-filled arrow that points where north is, and the letter N.
local function north_point(s, cx, cy, angle)
    local r = 8
    local a = math.rad(angle)
    local ux, uy = math.cos(a), math.sin(a)
    local nx, ny = -uy, ux
    s:circle(cx, cy, r, "thin")
    local tip = {cx + ux * r, cy + uy * r}
    local left = {cx - ux * r * 0.55 + nx * r * 0.4, cy - uy * r * 0.55 + ny * r * 0.4}
    local right = {cx - ux * r * 0.55 - nx * r * 0.4, cy - uy * r * 0.55 - ny * r * 0.4}
    local back = {cx - ux * r * 0.25, cy - uy * r * 0.25}
    s:poly({tip, left, back, right}, {closed = true, style = "thin"})
    s:fill({{tip, left, back}})
    local h = 3.5
    local tx, ty = cx + ux * (r + 3.2), cy + uy * (r + 3.2)
    s:centered(tx, ty - h / 2, "N", h)
end

--- The sheet as a sketch at paper size, its lower left corner at 0, 0. `v` has the size, the
--- orientation, `values` (the title block by tag) and `north`, the angle of north or nil.
function sheet.sketch(v)
    local size = SIZES[v.size]
    if not size then error(tostring(v.size) .. " is not a sheet from A4 to A0.", 0) end
    local w, h = size[1], size[2]
    if v.orientation == "Portrait" then w, h = h, w end
    local s = sketch.new()
    s:rectangle(0, 0, w, h, "thin")
    -- The frame: 20 mm from the edge on the left, where the sheet is filed, and 10 mm on the other sides.
    local x1, y1, x2, y2 = 20, 10, w - 10, h - 10
    s:poly({{x1, y1}, {x2, y1}, {x2, y2}, {x1, y2}}, {closed = true, width = 0.7})
    -- Centring marks across the frame on all four sides.
    local mx, my = (x1 + x2) / 2, (y1 + y2) / 2
    s:poly({{mx, 0}, {mx, y1 + 5}}, {width = 0.7})
    s:poly({{mx, h}, {mx, y2 - 5}}, {width = 0.7})
    s:poly({{0, my}, {x1 + 5, my}}, {width = 0.7})
    s:poly({{w, my}, {x2 - 5, my}}, {width = 0.7})

    local ox, oy = x2 - BLOCK_W, y1 -- the lower left corner of the title block
    local size_name, orientation = v.size, v.orientation
    local values = v.values or {}
    v = {values = values}
    -- From the bottom: number, drawn, title on the right of the north point; then project, client and the revisions.
    local right = ox + 40 -- the north point has the 40 mm on the left
    cell(s, v, "DRAWING_NO", "Drawing number", right, oy, 50, 10, 3.5)
    cell(s, v, "REVISION", "Rev.", right + 50, oy, 15, 10)
    cell(s, v, "SCALE", "Scale", right + 65, oy, 25, 10)
    cell(s, v, "DATE", "Date", right + 90, oy, 25, 10)
    cell(s, v, "SHEET_NAME", "Sheet", right + 115, oy, 25, 10)
    cell(s, v, "DRAWN_BY", "Drawn", right, oy + 10, 35, 10)
    cell(s, v, "CHECKED_BY", "Checked", right + 35, oy + 10, 35, 10)
    cell(s, v, "APPROVED_BY", "Approved", right + 70, oy + 10, 35, 10)
    cell(s, v, "STATUS", "Status", right + 105, oy + 10, 35, 10)
    cell(s, v, "TITLE", "Drawing title", right, oy + 20, 140, 15, 5)
    cell(s, v, "PROJECT", "Project", ox, oy + 35, BLOCK_W, 12, 5)
    cell(s, v, "CLIENT", "Client", ox, oy + 47, BLOCK_W / 2, 8)
    cell(s, v, "ARCHITECT", "Architect", ox + BLOCK_W / 2, oy + 47, BLOCK_W / 2, 8)
    -- The north point.
    s:rectangle(ox, oy, ox + 40, oy + 35, "thin")
    if v.values.NORTH_ANGLE then
        north_point(s, ox + 20, oy + 15, tonumber(v.values.NORTH_ANGLE) or 90)
        s:hidden("NORTH_ANGLE", v.values.NORTH_ANGLE)
    end
    -- The revisions, the latest last, under a row of headings.
    local top = oy + 55
    local row = 5
    local columns = {{"REV", "Rev.", 15}, {"REVDATE", "Date", 28}, {"REVDESC", "Description", 112}, {"REVBY", "By", 25}}
    local at = ox
    for _, c in ipairs(columns) do
        s:rectangle(at, top + REVISIONS * row, at + c[3], top + (REVISIONS + 1) * row, "thin")
        s:text(at + 1.2, top + REVISIONS * row + 1.5, c[2], 1.8)
        for n = 1, REVISIONS do
            local y = top + (REVISIONS - n) * row
            s:rectangle(at, y, at + c[3], y + row, "thin")
            s:value(c[1] .. "_" .. n, values[c[1] .. "_" .. n] or "", at + 1.2, y + 1.3, math.min(2.5, fitted(values[c[1] .. "_" .. n] or "", 2.5, c[3] - 2)),
                    {prompt = c[2] .. " " .. n})
        end
        at = at + c[3]
    end
    s:poly({{ox, oy}, {x2, oy}, {x2, top + (REVISIONS + 1) * row}, {ox, top + (REVISIONS + 1) * row}}, {closed = true, width = 0.7})
    s:hidden("SHEET_SIZE", size_name)
    s:hidden("ORIENTATION", orientation or "Landscape")
    return s, w, h
end

--- The value of a title block by tag, from a form.
local function values_of(v, scale_text, north)
    local out = {
        PROJECT = common.plain(v.project), CLIENT = common.plain(v.client), ARCHITECT = common.plain(v.architect),
        TITLE = common.plain(v.title), DRAWING_NO = common.plain(v.number), REVISION = common.plain(v.revision),
        SCALE = scale_text, DATE = common.plain(v.date), SHEET_NAME = common.plain(v.sheet),
        DRAWN_BY = common.plain(v.drawn), CHECKED_BY = common.plain(v.checked), APPROVED_BY = common.plain(v.approved),
        STATUS = common.plain(v.status), REV_1 = common.plain(v.revision), REVDATE_1 = common.plain(v.date),
        REVDESC_1 = common.plain(v.description), REVBY_1 = common.plain(v.drawn),
    }
    if north then out.NORTH_ANGLE = string.format("%.6f", north) end
    return out
end

local last = {size = "A1", orientation = "Landscape", project = "", client = "", architect = "", title = "", number = "",
              scale_text = "", date = nil, drawn = "", checked = "", approved = "", status = "For approval", revision = "A",
              description = "First issue", sheet = "1 of 1", north = "Show", north_angle = 90}

function sheet.command()
    local fields = {
        {key = "size", label = "Sheet", type = "choice", choices = sheet.SIZES, default = last.size},
        {key = "orientation", label = "Orientation", type = "choice", choices = {"Landscape", "Portrait"}, default = last.orientation},
    }
    for _, f in ipairs(common.scale_fields()) do fields[#fields + 1] = f end
    for _, f in ipairs({
        {key = "scale_text", label = "Scale shown, empty for 1:scale", default = last.scale_text},
        {key = "project", label = "Project", default = last.project},
        {key = "client", label = "Client", default = last.client},
        {key = "architect", label = "Architect", default = last.architect},
        {key = "title", label = "Drawing title", default = last.title},
        {key = "number", label = "Drawing number", default = last.number},
        {key = "sheet", label = "Sheet, such as 1 of 12", default = last.sheet},
        {key = "date", label = "Date", default = last.date or (cad.today and cad.today() or "")},
        {key = "drawn", label = "Drawn by", default = last.drawn},
        {key = "checked", label = "Checked by", default = last.checked},
        {key = "approved", label = "Approved by", default = last.approved},
        {key = "status", label = "Status", default = last.status},
        {key = "revision", label = "Revision", default = last.revision},
        {key = "description", label = "What the revision is", default = last.description},
        {key = "north", label = "North point", type = "choice", choices = {"Show", "None"}, default = last.north},
        {key = "north_angle", label = "North is at (degrees, 90 is up)", type = "number", default = last.north_angle},
    }) do fields[#fields + 1] = f end
    local v = ask.form("Sheet Frame", fields, function(values)
        local s = sheet.sketch({size = values.size, orientation = values.orientation,
                                values = values_of(values, "", values.north == "Show" and (values.north_angle or 90) or nil)})
        return s:drawing("SHEET_PREVIEW")
    end)
    if not v then return end
    local problem = common.check_scale(v)
    if problem then cad.echo(problem) return end
    common.remember_scale(v)
    for k, value in pairs(v) do if k ~= "unit" and k ~= "scale" then last[k] = value end end
    local scale_text = common.plain(v.scale_text)
    if scale_text == "" then scale_text = "1:" .. common.number(v.scale) end
    local s, w, h = sheet.sketch({size = v.size, orientation = v.orientation,
                                  values = values_of(v, scale_text, v.north == "Show" and v.north_angle or nil)})
    local factor = v.scale / common.UNITS[v.unit] -- drawing units on the sheet for each millimetre of paper
    local prefix = "SHEET_" .. v.size .. "_" .. v.orientation:upper()
    s = s:scaled(factor)
    local d = cad.drawing()
    s:place(d, prefix, 0, 0)
    local at = ask.point("Specify the lower left corner of the sheet", {preview = d})
    if not at then return end
    local placed = cad.drawing()
    common.layer(placed, "sheet", s:place(placed, prefix, 0, 0))
    cad.place(placed, at)
    cad.echo(v.size .. " " .. v.orientation:lower() .. " at " .. scale_text .. ": " .. common.number(math.floor(w * factor * 100 + 0.5) / 100) ..
                 " x " .. common.number(math.floor(h * factor * 100 + 0.5) / 100) .. " in the drawing. Double-click the title block to fill it in.")
end

return sheet
