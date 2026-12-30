#!/bin/sh
# SPDX-License-Identifier: LGPL-3.0-or-later
# Copyright (C) 2026 Pranay Kiran
# Runs each test script with the module and looks at the DXF files it gives.
set -eu
here=$(cd "$(dirname "$0")/.." && pwd)
musacad=$(command -v "$1")
work=$(mktemp -d)
trap 'rm -r "$work"' EXIT
mkdir "$work/modules"
ln -s "$here" "$work/modules/architecture"
cp "$here"/test/*.scr "$work"
export MUSACAD_MODULES="$work/modules" QT_QPA_PLATFORM=offscreen XDG_CONFIG_HOME="$work/config"
cd "$work"

draw() { # a script that draws NAME.dxf and others
    "$musacad" --script "$work/$1.scr" > "$work/log" || { cat "$work/log"; exit 1; }
    cp "$work/$2.dxf" "$work/result.dxf"
}
has() { tr -d '\r' < "$work/result.dxf" | grep -qF -- "$1" || { echo "missing: $1"; exit 1; }; }
number() { # a coordinate that is a line of its own
    tr -d '\r' < "$work/result.dxf" | grep -qx -- "$1" || { echo "no coordinate $1"; exit 1; }
}
said() { grep -qF -- "$1" "$work/log" || { echo "not said: $1"; exit 1; }; }
row() { # an attribute's tag and value: the value (1) comes before the tag (2)
    tr -d '\r' < "$work/result.dxf" | awk -v tag="$1" -v want="$2" '
        NR % 2 { code = $1; next } code == 1 { value = $0 } code == 2 && $0 == tag && value == want { found = 1 }
        END { exit !found }' || { echo "$1 is not $2"; exit 1; }
}
placed() { # how often a block is placed
    tr -d '\r' < "$work/result.dxf" | awk -v name="$1" '
        NR % 2 { code = $1; next } code == 0 { insert = $0 == "INSERT" } insert && code == 2 && index($0, name) == 1 { n++ }
        END { print n + 0 }'
}
exactly() { [ "$(placed "$1")" = "$2" ] || { echo "$1 is there $(placed "$1") times, not $2"; exit 1; }; }
first_wall() { # the name of the first wall block placed in a file
    tr -d '\r' < "$1" | awk 'NR % 2 { code = $1; next } code == 0 { insert = $0 == "INSERT" } insert && code == 2 && index($0, "WALL_") == 1 { print $0; exit }'
}

# Four walls with mitred corners and a partition that joins one of them in a T.
draw walls walls
said "4 walls, 20.00 m along the axis."
said "2 more joined to the new ones."
said "The thickness must be more than 0."
exactly WALL_ 5
row THICKNESS 230
row THICKNESS 115
row FILL Solid
row FILL None
for x in 5885 6115 -115 115; do number "$x"; done # the faces of the first wall run to the corners

# A door cuts the wall, and erasing it and running WALLUPDATE closes the gap again.
draw update plain
"$musacad" --script "$work/update.scr" > "$work/log"
said "1 of 1 walls drawn again."
said "The 1 wall is up to date."
[ "$(first_wall plain.dxf)" != "$(first_wall cut.dxf)" ] || { echo "the door did not cut the wall"; exit 1; }
[ "$(first_wall plain.dxf)" = "$(first_wall restored.dxf)" ] || { echo "the wall was not closed again"; exit 1; }

# Doors and windows on four walls, counted by mark in the schedules.
draw openings openings
for text in "DOOR_" "WINDOW_" "DOORSCHEDULE_" "WINDOWSCHEDULE_"; do has "$text"; done
said "There is no wall there."
said "There is a door or a window there already."
said "Door D2: 1500 x 2100, double."
said "Door D3: 1800 x 2100, sliding."
said "Door D4: 1000 x 2100, opening."
said "Window W1: 1200 x 1200, fixed."
said "Window V1: 600 x 450, ventilator."
said "The door schedule is up to date: 4 marks, 7 doors."
said "The door schedule is up to date: 4 marks, 8 doors."
said "The window schedule is up to date: 4 marks, 4 windows."
exactly DOOR_ 8
exactly WINDOW_ 4
row MARK_1 D1
row QTY_1 5
row MATERIAL_1 Timber
row TYPE_2 Double
row TYPE_3 Sliding
row TYPE_4 Opening
row TOTAL 8
row MARK_1 V1
row MARK_4 W3
row SILL_1 2100
row OPEN 1500

draw grid grid
said "5 grid lines, 1 to 5."
said "3 grid lines, H to K."
said "\"4y6000\" is not a spacing."
exactly GRID_ 8
for label in 1 5 H J K; do row LABEL "$label"; done
row LABEL_END 3

draw symbols symbols
for text in "LEVEL_" "SECTIONMARK_" "ELEVATIONMARK_" "NORTH_"; do has "$text"; done
said "Level +3.150."
said "Level -0.450."
said "The cutting plane is shorter than 30 mm on the paper."
said "North is 315.0 degrees counter-clockwise from up."
row VALUE "+3.150"
row NAME FFL
row LEVEL -0.45
row LABEL A
row SHEET A-301
row LABEL_END A
row SHEET_END A-301
row ANGLE 45.000000

draw rooms rooms
for text in "ROOMTAG_" "STAIR_"; do has "$text"; done
said "20 risers of 150 mm, 19 treads of 250 mm, 4750 mm long."
said "16 risers of 168.75 mm, 15 treads of 280 mm, 4200 mm long."
said "2 x riser + going is 800 mm. Steps are comfortable between 550 and 700 mm."
said "Living 1: 20.00 m2."
said "There is no outline there."
said "Hall 12: 16.00 m2."
row NAME Living
row AREA "20.00 m2"
row AREA_M2 20.0000
row NUMBER 12
row AREA_M2 16.0000
row RISERS 20
row RISER_HEIGHT 168.75
row LABEL "DN 16R"
# Sheet frames with a title block, drawn at the scale of the drawing.
draw sheet sheet
said "A1 landscape at 1:100: 84100 x 59400 in the drawing."
said "A4 portrait at 1:50, 1:20: 10.5 x 14.85 in the drawing."
exactly SHEET_A1_LANDSCAPE_ 1
exactly SHEET_A4_PORTRAIT_ 1
for x in 84100 59400 83100 2000 1000; do number "$x"; done
row PROJECT "Riverside Housing, Block B"
row CLIENT "Mr and Mrs Rao"
row ARCHITECT "Kiran and Partners"
row TITLE "Ground floor plan"
row DRAWING_NO A-101
row SCALE 1:100
row SCALE "1:50, 1:20"
row SHEET_NAME "1 of 12"
row DATE 2026-12-30
row DRAWN_BY PK
row CHECKED_BY AS
row APPROVED_BY RN
row STATUS "For approval"
row REVISION P1
row REV_1 P1
row REVDESC_1 "First issue"
row REVBY_1 PK
row NORTH_ANGLE 60.000000
row SHEET_SIZE A1
row SHEET_SIZE A4
row ORIENTATION Portrait

# The room schedule and the area summary, made again in place after a new room.
draw schedules schedules
said "There are no room tags in the drawing. ROOMTAG makes them."
said "The room schedule is up to date: 4 rooms, 51.14 m2."
said "The area summary is up to date: 3 names, 51.14 m2."
said "The room schedule is up to date: 5 rooms, 57.14 m2."
said "The area summary is up to date: 4 names, 57.14 m2."
said "Number 5 is on 2 rooms."
exactly ROOMSCHEDULE_ 1
exactly AREASUMMARY_ 1
row NUMBER_1 1
row NAME_1 Living
row AREA_1 20.00
row PERIMETER_1 18.00
row PERIMETER_3 6.28
row NUMBER_5 12
row TOTAL 57.14
row TOTAL_PERIMETER 66.28
row ROWS 5
row COUNT_3 2
row AREA_3 15.14
row SHARE_1 35.0%
row TOTAL_COUNT 5
row TOTAL_SHARE 100.0%
row ROWS 4

# A wall that crosses another one in the middle opens the faces of both. That is not drawn again
# by WALLUPDATE, because it is the same.
draw cross cross_x
said "The 3 walls are up to date."
[ "$(first_wall cross_plain.dxf)" != "$(first_wall cross_x.dxf)" ] || { echo "the crossing did not open the wall"; exit 1; }
exactly WALL_ 3

# A wall along an arc, with doors and windows cut into it.
draw arcs arcs_c
said "Arc wall, radius 3250 mm, 134.8 degrees, 7.64 m along the axis."
said "The three points are on a line. Use WALL for a straight wall."
said "The radius is too small for the thickness: the centre of the arc would be inside the wall."
said "An arc wall is at most 340 degrees round. Draw it in two."
said "1 of 2 walls drawn again."
said "Wall: 300 mm thick, solid fill."
said "Window W9: 1400 x 1200, sliding."
exactly ARCWALL_ 1
exactly WALL_ 1
exactly DOOR_ 1
exactly WINDOW_ 3
row ARCHFORM arcwall
row RADIUS 3250
row THICKNESS 300
row FILL Solid
row MARK W9
row WALLT 300
row TYPE Sliding

# Stairs with a landing, rails and the cut line, and a straight one changed into a U.
draw stairs stairs
said "20 risers of 150 mm in two flights of 10 and 10, treads of 250 mm, a landing of 1200 x 1200 mm."
said "20 risers of 150 mm in two flights of 8 and 12, treads of 250 mm, a landing of 1500 x 1200 mm."
said "20 risers of 150 mm in two flights of 10 and 10, treads of 250 mm, a landing of 1100 x 1100 mm."
said "16 risers of 168.75 mm in two flights of 8 and 8, treads of 260 mm, a landing of 1200 x 1000 mm."
said "A stair with a landing needs at least 4 risers: two in each flight."
said "Each flight needs at least 2 risers. The stair has 20."
said "20 risers of 150 mm in two flights of 12 and 8, treads of 250 mm, a landing of 1200 x 1200 mm."
exactly STAIR_ 6
row SHAPE L-shaped
row SHAPE U-shaped
row SHAPE Straight
row TURN Right
row FIRST 10
row FIRST 8
row FIRST 12
row LANDING 1500
row GAP 150
row GAP 200
row RAILS Left
row RAILS Both
row CUT No

# ARCHEDIT opens the forms of what was drawn and draws it again in its place.
draw edit edit_b
said "Grid line B, 7000 mm long."
said "Door D9: 1500 x 2100, double."
said "Window W7: 1800 x 1200, sliding."
said "Wall: 340 mm thick, solid fill. 2 more drawn again to fit."
said "20 risers of 165 mm, 19 treads of 260 mm, 4940 mm long."
said "Wall: 280 mm thick, hatch fill. 2 more drawn again to fit."
said "Entrance 12: 17.98 m2."
said "There is nothing to change there."
said "This is not one of the blocks of this module."
exactly GRID_ 2
exactly WALL_ 4
exactly DOOR_ 1
exactly WINDOW_ 1
exactly STAIR_ 1
exactly ROOMTAG_ 1
for kind in grid wall door window stair room; do row ARCHFORM "$kind"; done
row LABEL B
row THICKNESS 340
row FILL Solid
row MARK D9
row TYPE Double
row REMARKS "Check me"
row SIDE Right
row HINGE End
row OPEN 1500
row WALLT 280
row MARK W7
row MATERIAL Alu
row DIRECTION Down
row RISER_HEIGHT 165
row CUT No
row NAME Entrance
row NUMBER 12
row UNIT mm
row SCALE 100

# Dimensions of the spacing of grid lines: chain and overall, in millimetres whatever the unit.
draw griddim griddim
said "5 grid lines, 4 bays, 135 mm overall."
said "3 grid lines, 2 bays, 80 mm overall."
said "4 grid lines, 3 bays, 18000 mm overall."
said "There is no grid line there."
said "There is only one grid line in that direction."
dimensions() { # how many dimensions a file has
    tr -d '\r' < "$work/result.dxf" | awk 'NR % 2 { code = $1; next } code == 0 && $0 == "DIMENSION" { n++ } END { print n + 0 }'
}
text() { # a text of a dimension: group 1 with the value
    tr -d '\r' < "$work/result.dxf" | awk -v want="$1" 'NR % 2 { code = $1; next } code == 1 && $0 == want { found = 1 } END { exit !found }' || { echo "no text $1"; exit 1; }
}
[ "$(dimensions)" = 11 ] || { echo "$(dimensions) dimensions, not 11"; exit 1; }
for t in 30 45 135 40 6000 18000; do text "$t"; done

echo ok
