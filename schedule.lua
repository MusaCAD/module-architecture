-- SPDX-License-Identifier: LGPL-3.0-or-later
-- Copyright (C) 2026 Pranay Kiran

-- DOORSCHEDULE and WINDOWSCHEDULE: a table of the doors or windows in the drawing, counted by mark,
-- as one block with a value of each cell in an attribute. Run again, it brings the table up to date.

local common = require "common"
local sketch = require "sketch"

local schedule = {}

local KINDS = {
    door = {
        title = "DOOR SCHEDULE", pattern = "DOOR_*", prefix = "DOORSCHEDULE", what = "door",
        columns = {{"MARK", "Mark"}, {"TYPE", "Type"}, {"WIDTH", "Width"}, {"HEIGHT", "Height"}, {"MATERIAL", "Material"},
                   {"QTY", "Qty"}, {"REMARKS", "Remarks"}},
        same = {"TYPE", "WIDTH", "HEIGHT"}, totals = {QTY = "TOTAL"},
    },
    window = {
        title = "WINDOW SCHEDULE", pattern = "WINDOW_*", prefix = "WINDOWSCHEDULE", what = "window",
        columns = {{"MARK", "Mark"}, {"TYPE", "Type"}, {"WIDTH", "Width"}, {"HEIGHT", "Height"}, {"SILL", "Sill"},
                   {"MATERIAL", "Material"}, {"QTY", "Qty"}, {"REMARKS", "Remarks"}},
        same = {"TYPE", "WIDTH", "HEIGHT", "SILL"}, totals = {QTY = "TOTAL"},
    },
    room = {
        title = "ROOM SCHEDULE", prefix = "ROOMSCHEDULE", what = "room",
        columns = {{"NUMBER", "No."}, {"NAME", "Name"}, {"AREA", "Area (m2)"}, {"PERIMETER", "Perimeter (m)"}},
        totals = {AREA = "TOTAL", PERIMETER = "TOTAL_PERIMETER"},
    },
    area = {
        title = "AREA SUMMARY", prefix = "AREASUMMARY", what = "area",
        columns = {{"NAME", "Name"}, {"COUNT", "Rooms"}, {"AREA", "Area (m2)"}, {"SHARE", "Share"}},
        totals = {COUNT = "TOTAL_COUNT", AREA = "TOTAL", SHARE = "TOTAL_SHARE"},
    },
}

-- D2 before D10, and letters in order. `key` is the field to sort by.
local function before_by(key)
    return function(a, b)
        local la, na = a[key]:match("^(%D*)(%d+)$")
        local lb, nb = b[key]:match("^(%D*)(%d+)$")
        if la and lb then
            if la ~= lb then return la < lb end
            return tonumber(na) < tonumber(nb)
        end
        if la or lb then return la ~= nil end
        return a[key] < b[key]
    end
end
local before = before_by("MARK")

--- The rows of a schedule from the doors or windows of the open space, and notes on what does not agree.
function schedule.rows(drawing, kind)
    if kind.collect then return kind.collect(drawing) end
    local rows, by_mark, notes, unmarked = {}, {}, {}, 0
    local space = drawing:space()
    for _, r in ipairs(drawing:references(kind.pattern)) do
        if r.space == space then
            local a = r:attributes()
            local mark = common.plain(a.MARK)
            if mark == "" then
                unmarked = unmarked + 1
            else
                local row = by_mark[mark]
                if not row then
                    row = {MARK = mark, QTY = 0}
                    for _, c in ipairs(kind.columns) do if c[1] ~= "MARK" and c[1] ~= "QTY" then row[c[1]] = common.plain(a[c[1]]) end end
                    by_mark[mark] = row
                    rows[#rows + 1] = row
                else
                    for _, tag in ipairs(kind.same) do
                        local value = common.plain(a[tag])
                        if value ~= row[tag] then
                            notes[#notes + 1] = "Mark " .. mark .. ": " .. tag:lower() .. " is \"" .. row[tag] .. "\" and \"" .. value ..
                                                    "\". The first is used."
                            row[tag] = row[tag] -- the first stays
                        end
                    end
                    for _, tag in ipairs({"MATERIAL", "REMARKS"}) do
                        if row[tag] == nil or row[tag] == "" then row[tag] = common.plain(a[tag]) end
                    end
                end
                row.QTY = row.QTY + 1
            end
        end
    end
    if unmarked > 0 then notes[#notes + 1] = unmarked .. (unmarked == 1 and " " or " ") .. kind.what .. (unmarked == 1 and " has" or "s have") .. " no mark and " .. (unmarked == 1 and "is" or "are") .. " left out." end
    table.sort(rows, before)
    local total = 0
    for _, row in ipairs(rows) do total = total + row.QTY end
    return rows, notes, total
end

-- The room tags of the open space: {NUMBER, NAME, area in square metres, perimeter in metres or nil}.
local function room_tags(drawing, notes)
    local out, space, bad = {}, drawing:space(), 0
    for _, r in ipairs(drawing:references("ROOMTAG_*")) do
        if r.space == space then
            local a = r:attributes()
            local area = tonumber(a.AREA_M2)
            if area and area >= 0 then
                out[#out + 1] = {NUMBER = common.plain(a.NUMBER), NAME = common.plain(a.NAME), m2 = area, perimeter = tonumber(a.PERIMETER_M)}
            else
                bad = bad + 1
            end
        end
    end
    if bad > 0 then notes[#notes + 1] = bad .. (bad == 1 and " room tag has" or " room tags have") .. " no area and " .. (bad == 1 and "is" or "are") .. " left out." end
    return out
end

function KINDS.room.collect(drawing)
    local notes, rows = {}, {}
    local tags = room_tags(drawing, notes)
    table.sort(tags, before_by("NUMBER"))
    local total, around, used, missing = 0, 0, {}, 0
    for _, t in ipairs(tags) do
        used[t.NUMBER] = (used[t.NUMBER] or 0) + 1
        total = total + t.m2
        if t.perimeter then around = around + t.perimeter else missing = missing + 1 end
        rows[#rows + 1] = {NUMBER = t.NUMBER, NAME = t.NAME, AREA = string.format("%.2f", t.m2),
                           PERIMETER = t.perimeter and string.format("%.2f", t.perimeter) or "-"}
    end
    local numbers = {}
    for number, n in pairs(used) do if n > 1 then numbers[#numbers + 1] = number end end
    table.sort(numbers)
    for _, number in ipairs(numbers) do notes[#notes + 1] = "Number " .. number .. " is on " .. used[number] .. " rooms." end
    if missing > 0 then
        notes[#notes + 1] = missing .. (missing == 1 and " room tag has" or " room tags have") ..
                                " no perimeter, from an older version. Make it again with ROOMTAG or ARCHEDIT, picking the outline."
    end
    return rows, notes, {AREA = string.format("%.2f", total), PERIMETER = missing == #tags and "-" or string.format("%.2f", around)},
           total, #tags
end

function KINDS.area.collect(drawing)
    local notes, rows, by_name = {}, {}, {}
    local tags = room_tags(drawing, notes)
    local total = 0
    for _, t in ipairs(tags) do
        local key = t.NAME:lower()
        local row = by_name[key]
        if not row then
            row = {NAME = t.NAME, count = 0, m2 = 0}
            by_name[key] = row
            rows[#rows + 1] = row
        end
        row.count, row.m2, total = row.count + 1, row.m2 + t.m2, total + t.m2
    end
    table.sort(rows, function(a, b)
        if a.m2 ~= b.m2 then return a.m2 > b.m2 end
        return a.NAME < b.NAME
    end)
    for _, row in ipairs(rows) do
        row.COUNT = tostring(row.count)
        row.AREA = string.format("%.2f", row.m2)
        row.SHARE = total > 0 and string.format("%.1f%%", 100 * row.m2 / total) or "-"
    end
    return rows, notes, {COUNT = tostring(#tags), AREA = string.format("%.2f", total), SHARE = total > 0 and "100.0%" or "-"}, total, #tags
end

-- The table, with its upper left corner at 0, 0.
local function table_sketch(kind, rows, totals, h)
    local s = sketch.new()
    local gap, step = 0.6 * h, 2 * h
    local widths, sum = {}, 0
    for i, c in ipairs(kind.columns) do
        local w = cad.text_width(c[2], h)
        for _, row in ipairs(rows) do w = math.max(w, cad.text_width(tostring(row[c[1]]), h)) end
        if totals[c[1]] then w = math.max(w, cad.text_width(totals[c[1]], h)) end
        if i == 1 then w = math.max(w, cad.text_width("Total", h)) end
        widths[i] = math.ceil((w + 2 * gap) / h * 10) / 10 * h
        sum = sum + widths[i]
    end
    local lines = #rows + 3 -- the title, the headings, the rows and the total
    s:line(0, 0, sum, 0, "medium")
    s:text(gap, -step + h / 2, kind.title, h)
    for n = 1, lines do s:line(0, -n * step, sum, -n * step, n == 1 and "medium" or "thin") end
    s:line(0, 0, 0, -lines * step, "medium")
    s:line(sum, 0, sum, -lines * step, "medium")
    local x = 0
    for i, c in ipairs(kind.columns) do
        if i > 1 then s:line(x, -step, x, -lines * step, "thin") end
        s:text(x + gap, -2 * step + h / 2, c[2], h)
        for n, row in ipairs(rows) do
            s:value(c[1] .. "_" .. n, tostring(row[c[1]]), x + gap, -(n + 2) * step + h / 2, h, {prompt = c[2] .. " " .. n})
        end
        if totals[c[1]] then
            s:value(kind.totals[c[1]], totals[c[1]], x + gap, -lines * step + h / 2, h, {prompt = "Total " .. c[2]})
        elseif i == 1 then
            s:text(x + gap, -lines * step + h / 2, "Total", h)
        end
        x = x + widths[i]
    end
    s:hidden("ROWS", #rows)
    s:hidden("HEIGHT", string.format("%.10g", h))
    return s
end

-- What is said when a table is up to date, and when there is nothing to list.
local function summary(kind, rows, total, count)
    if kind.what == "room" then
        return "The room schedule is up to date: " .. #rows .. (#rows == 1 and " room, " or " rooms, ") .. string.format("%.2f", total) .. " m2."
    elseif kind.what == "area" then
        return "The area summary is up to date: " .. #rows .. (#rows == 1 and " name, " or " names, ") .. string.format("%.2f", total) .. " m2."
    end
    return "The " .. kind.what .. " schedule is up to date: " .. #rows .. (#rows == 1 and " mark, " or " marks, ") .. total .. " " ..
               kind.what .. (total == 1 and "." or "s.")
end

local function nothing(kind)
    if kind.what == "room" or kind.what == "area" then return "There are no room tags in the drawing. ROOMTAG makes them." end
    return "There are no " .. kind.what .. "s with a mark in the drawing. " .. kind.what:upper():sub(1, 1) .. kind.what:sub(2) ..
               " places them."
end

local function run(kind)
    local drawing = cad.current()
    local rows, notes, totals, total = schedule.rows(drawing, kind)
    if type(totals) ~= "table" then total, totals = totals, {QTY = tostring(totals)} end
    local old = {}
    for _, r in ipairs(drawing:references(kind.prefix .. "_*")) do
        if r.space == drawing:space() and r:attributes().ROWS then old[#old + 1] = r end
    end
    if #rows == 0 then
        cad.echo(nothing(kind))
        return
    end
    for _, note in ipairs(notes) do cad.echo(note) end
    if #old > 0 then
        local d = cad.drawing()
        for _, r in ipairs(old) do
            local h = tonumber(r:attributes().HEIGHT) or common.paper(2.5, common.last)
            local ref = table_sketch(kind, rows, totals, h):place(d, kind.prefix, r.position.x, r.position.y, {scale = r.scale_factor, angle = r.angle})
            common.layer(d, "table", ref)
        end
        cad.place(d, {0, 0})
        cad.erase(old)
        cad.echo(summary(kind, rows, total))
        return
    end
    local v = ask.form(kind.title:sub(1, 1) .. kind.title:sub(2):lower(), common.scale_fields())
    if not v then return end
    local problem = common.check_scale(v)
    if problem then cad.echo(problem) return end
    common.remember_scale(v)
    local h = common.paper(2.5, v)
    local at = ask.point("Specify the upper left corner of the schedule")
    if not at then return end
    local d = cad.drawing()
    common.layer(d, "table", table_sketch(kind, rows, totals, h):place(d, kind.prefix, at.x, at.y))
    cad.place(d, {0, 0})
    cad.echo(summary(kind, rows, total))
end

function schedule.doors() run(KINDS.door) end
function schedule.windows() run(KINDS.window) end
function schedule.rooms() run(KINDS.room) end
function schedule.areas() run(KINDS.area) end

return schedule
