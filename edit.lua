-- SPDX-License-Identifier: LGPL-3.0-or-later
-- Copyright (C) 2026 Pranay Kiran

-- ARCHEDIT: opens the form of a grid line, wall, door, window, stair or room tag with the values it
-- was drawn with, and draws it again in its place. The values are in the block's attributes, so it
-- works after the block was moved, turned or copied, and on another computer.

local grid = require "grid"
local opening = require "opening"
local room = require "room"
local stair = require "stair"
local walls = require "wall"

local edit = {}

-- What is edited, by the beginning of the block's name. The functions get {ref, drawing}.
local KINDS = {
    {"GRID_", grid.edit},
    {"WALL_", function(e) walls.edit(e, opening.redo) end},
    {"ARCWALL_", function(e) walls.edit(e, opening.redo) end},
    {"DOOR_", opening.edit},
    {"WINDOW_", opening.edit},
    {"STAIR_", stair.edit},
    {"ROOMTAG_", room.edit},
}

local function kind_of(ref)
    local name = ref.block
    for _, k in ipairs(KINDS) do
        if name:sub(1, #k[1]) == k[1] then return k[2] end
    end
end

--- The block that was picked, or the smallest one of the module whose box holds the point.
local function find(object, at, drawing)
    if object and kind_of(object) then return object end
    local space, smallest, found = drawing:space(), math.huge, nil
    for _, r in ipairs(drawing:references("*")) do
        if r.space == space and kind_of(r) then
            local ok, low, high = pcall(r.bounds, r)
            if ok and low and at.x >= low.x and at.x <= high.x and at.y >= low.y and at.y <= high.y then
                local area = (high.x - low.x) * (high.y - low.y)
                if area < smallest then found, smallest = r, area end
            end
        end
    end
    return found
end

function edit.command()
    local object, at, drawing = ask.object("Select a grid line, wall, door, window, stair or room tag to change", {"block"})
    if not at then return end
    local ref = find(object, at, drawing)
    if not ref then
        cad.echo(object and "This is not one of the blocks of this module. ATTEDIT changes the values of a block." or "There is nothing to change there.")
        return
    end
    kind_of(ref)({ref = ref, drawing = drawing})
end

return edit
