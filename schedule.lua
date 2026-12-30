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
        same = {"TYPE", "WIDTH", "HEIGHT"},
    },
    window = {
        title = "WINDOW SCHEDULE", pattern = "WINDOW_*", prefix = "WINDOWSCHEDULE", what = "window",
        columns = {{"MARK", "Mark"}, {"TYPE", "Type"}, {"WIDTH", "Width"}, {"HEIGHT", "Height"}, {"SILL", "Sill"},
                   {"MATERIAL", "Material"}, {"QTY", "Qty"}, {"REMARKS", "Remarks"}},
        same = {"TYPE", "WIDTH", "HEIGHT", "SILL"},
    },
}

-- D2 before D10, and letters in order.
local function before(a, b)
    local la, na = a.MARK:match("^(%D*)(%d+)$")
    local lb, nb = b.MARK:match("^(%D*)(%d+)$")
    if la and lb then
        if la ~= lb then return la < lb end
        return tonumber(na) < tonumber(nb)
    end
    if la or lb then return la ~= nil end
    return a.MARK < b.MARK
end

--- The rows of a schedule from the doors or windows of the open space, and notes on what does not agree.
function schedule.rows(drawing, kind)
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

-- The table, with its upper left corner at 0, 0.
local function table_sketch(kind, rows, total, h)
    local s = sketch.new()
    local gap, step = 0.6 * h, 2 * h
    local widths, sum = {}, 0
    for i, c in ipairs(kind.columns) do
        local w = cad.text_width(c[2], h)
        for _, row in ipairs(rows) do w = math.max(w, cad.text_width(tostring(row[c[1]]), h)) end
        if c[1] == "QTY" then w = math.max(w, cad.text_width("Total", h), cad.text_width(tostring(total), h)) end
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
        if c[1] == "QTY" then
            s:value("TOTAL", tostring(total), x + gap, -lines * step + h / 2, h, {prompt = "Total"})
        elseif i == 1 then
            s:text(x + gap, -lines * step + h / 2, "Total", h)
        end
        x = x + widths[i]
    end
    s:hidden("ROWS", #rows)
    s:hidden("HEIGHT", string.format("%.10g", h))
    return s
end

local last = {}

local function run(kind)
    local drawing = cad.current()
    local rows, notes, total = schedule.rows(drawing, kind)
    local old = {}
    for _, r in ipairs(drawing:references(kind.prefix .. "_*")) do
        if r.space == drawing:space() and r:attributes().ROWS then old[#old + 1] = r end
    end
    if #rows == 0 then
        cad.echo("There are no " .. kind.what .. "s with a mark in the drawing. " .. kind.what:upper():sub(1, 1) ..
                     kind.what:sub(2) .. " places them.")
        return
    end
    for _, note in ipairs(notes) do cad.echo(note) end
    local function done(count)
        cad.echo("The " .. kind.what .. " schedule is up to date: " .. #rows .. (#rows == 1 and " mark, " or " marks, ") .. total ..
                     (total == 1 and " " or " ") .. kind.what .. (total == 1 and "." or "s."))
    end
    if #old > 0 then
        local d = cad.drawing()
        for _, r in ipairs(old) do
            local h = tonumber(r:attributes().HEIGHT) or common.paper(2.5, common.last)
            local ref = table_sketch(kind, rows, total, h):place(d, kind.prefix, r.position.x, r.position.y, {scale = r.scale_factor, angle = r.angle})
            common.layer(d, "table", ref)
        end
        cad.place(d, {0, 0})
        cad.erase(old)
        done()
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
    common.layer(d, "table", table_sketch(kind, rows, total, h):place(d, kind.prefix, at.x, at.y))
    cad.place(d, {0, 0})
    done()
end

function schedule.doors() run(KINDS.door) end
function schedule.windows() run(KINDS.window) end

return schedule
