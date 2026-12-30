-- SPDX-License-Identifier: LGPL-3.0-or-later
-- Copyright (C) 2026 Pranay Kiran

local opening = require "opening"
local walls = require "wall"

return {
    WALL = walls.command,
    WALLUPDATE = walls.update,
    DOOR = opening.door,
    WINDOW = opening.window,
}
