-- SPDX-License-Identifier: LGPL-3.0-or-later
-- Copyright (C) 2026 Pranay Kiran

local edit = require "edit"
local grid = require "grid"
local griddim = require "griddim"
local marks = require "marks"
local opening = require "opening"
local room = require "room"
local schedule = require "schedule"
local sheet = require "sheet"
local stair = require "stair"
local walls = require "wall"

return {
    ARCHEDIT = edit.command,
    GRIDLINES = grid.command,
    GRIDDIM = griddim.command,
    WALL = walls.command,
    ARCWALL = walls.arc,
    WALLUPDATE = walls.update,
    DOOR = opening.door,
    WINDOW = opening.window,
    ROOMTAG = room.command,
    LEVELMARK = marks.level,
    SECTIONMARK = marks.section,
    ELEVATIONMARK = marks.elevation,
    NORTHARROW = marks.north,
    STAIR = stair.command,
    DOORSCHEDULE = schedule.doors,
    WINDOWSCHEDULE = schedule.windows,
    ROOMSCHEDULE = schedule.rooms,
    AREASUMMARY = schedule.areas,
    SHEETFRAME = sheet.command,
}
