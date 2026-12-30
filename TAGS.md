<!-- SPDX-License-Identifier: LGPL-3.0-or-later -->
<!-- Copyright (C) 2026 Pranay Kiran -->

# Blocks and attribute tags

Everything these commands know is in the drawing, in block attributes. Any program that reads
attributes can use it, from the `.musa` or the DXF file. These names stay the same in every 1.x
version of the module; new ones can be added.

Find the blocks by the beginning of their name. What follows it is a checksum of the shape, and can
change. Lengths in the attributes are in the units of the drawing unless the table says millimetres.
Each kind of block is on a layer of its own, named after the usual building layers.

Each wall, arc wall, door and window is its own block, placed where it is. A door or window sits at the
middle of its opening, on the axis of the wall, with the same angle as the wall or turned half way
round. `WALLUPDATE` reads these places to cut the walls again.

Grid lines, walls, doors, windows, stairs and room tags also keep what `ARCHEDIT` needs to open their
form again. A double-click on one does the same in a Musa CAD that has it.

| Tag | Shown | Value |
|---|---|---|
| `ARCHFORM` | hidden | The kind: `grid`, `wall`, `arcwall`, `door`, `window`, `stair` or `room`. A double-click looks for this tag |
| `UNIT` | hidden | The unit of the drawing when it was drawn: `mm`, `cm` or `m` |
| `SCALE` | hidden | The scale it was drawn for, such as `100` for 1:100 |

Blocks of version 0.1.0 do not have these. `ARCHEDIT` opens them as well, and asks for the unit and
scale. A double-click on them opens their attributes.

## Grid line: `GRID_*` (layer `A-GRID`)

| Tag | Shown | Value |
|---|---|---|
| `LABEL` | yes | Label in the bubble at the start of the line. Not there when the bubble is only at the end |
| `LABEL_END` | yes | Label in the bubble at the end. Not there when the bubble is only at the start |
| `LENGTH` | hidden | Length of the line |
| `ANGLE` | hidden | The way the line goes, in degrees counter-clockwise from the x axis. Up is 90 |

The line goes from the insertion point to the point `LENGTH` away, in the direction `ANGLE`, added to
the angle of the block. The block itself is inserted without an angle, so that its bubbles read
upright. Change both labels when you rename a line.

## Wall: `WALL_*` (layer `A-WALL`)

The block lies along its x axis from 0 to `LENGTH`, with y to the left. Its insertion point is the
start of the axis, and its angle the way the wall goes.

| Tag | Shown | Value |
|---|---|---|
| `THICKNESS` | hidden | Thickness of the wall |
| `LENGTH` | hidden | Length of the axis, from end to end |
| `FILL` | hidden | `None`, `Solid` or `Hatch` |
| `HATCH` | hidden | Scale of the hatch |

How the ends join and where the openings are is not stored. It follows from the other walls and from
the `OPEN` of the doors and windows that are on the wall.

## Arc wall: `ARCWALL_*` (layer `A-WALL`)

The block has its centre at the insertion point, and the wall starts at the angle of the block and goes
counter-clockwise.

| Tag | Shown | Value |
|---|---|---|
| `RADIUS` | hidden | Radius of the axis |
| `SWEEP` | hidden | The angle the wall goes round, in degrees |
| `THICKNESS` | hidden | Thickness of the wall |
| `FILL` | hidden | `None`, `Solid` or `Hatch` |
| `HATCH` | hidden | Scale of the hatch |

Openings are cut from the doors and windows on the wall, as for a straight wall. The `ARCHFORM` of the
block is `arcwall`.

## Door: `DOOR_*` (layer `A-DOOR`) and window: `WINDOW_*` (layer `A-GLAZ`)

On an arc wall a door or window sits on the axis, and its angle is the direction of the wall there.

| Tag | Shown | Value |
|---|---|---|
| `MARK` | yes | Mark, such as `D1`, `W2` or `V1` |
| `TYPE` | hidden | Door: `Single`, `Double`, `Sliding` or `Opening`. Window: `Fixed`, `Casement`, `Sliding` or `Ventilator` |
| `WIDTH` | hidden | Width of the opening in millimetres |
| `HEIGHT` | hidden | Height in millimetres |
| `SILL` | hidden | Height of the sill above the floor in millimetres. `0` for a door |
| `MATERIAL` | hidden | Material, as typed. Can be empty |
| `REMARKS` | hidden | Free text for the schedule. Empty at first |
| `OPEN` | hidden | Width of the opening in drawing units. The wall is cut by this much |
| `WALLT` | hidden | Thickness of the wall when it was placed, in drawing units |
| `SIDE` | hidden | The side of the wall the leaf opens to, looking from the start of the wall to its end: `Left` or `Right` |
| `HINGE` | hidden | The end of the wall the hinge is at: `Start` or `End` |

Two doors with the same `MARK` are one mark in the schedule. Their quantity is how many there are.

## Door schedule: `DOORSCHEDULE_*` and window schedule: `WINDOWSCHEDULE_*` (layer `A-ANNO-TABL`)

Row 1 is the first mark, below the headings.

| Tag | Shown | Value |
|---|---|---|
| `MARK_1`, `MARK_2`, ... | yes | Mark of the row |
| `TYPE_1`, ... | yes | Type |
| `WIDTH_1`, `HEIGHT_1`, ... | yes | Width and height in millimetres |
| `SILL_1`, ... | yes | In the window schedule: sill height in millimetres |
| `MATERIAL_1`, ... | yes | Material. The first one that is not empty |
| `QTY_1`, ... | yes | How many doors or windows have the mark |
| `REMARKS_1`, ... | yes | The first remark that is not empty |
| `TOTAL` | yes | Total number |
| `ROWS` | hidden | Number of rows |
| `HEIGHT` | hidden | Text height |

## Room tag: `ROOMTAG_*` (layer `A-AREA-IDEN`)

| Tag | Shown | Value |
|---|---|---|
| `NAME` | yes | Name of the room |
| `NUMBER` | yes | Number of the room |
| `AREA` | yes | Area as shown, such as `20.00 m2` |
| `AREA_M2` | hidden | Area in square metres, with four decimals |
| `PERIMETER_M` | hidden | Length of the outline in metres, with four decimals. Not there on a tag of version 0.1.0 |

The area is read when the tag is made. Make the tag again after the outline changed.

## Room schedule: `ROOMSCHEDULE_*` and area summary: `AREASUMMARY_*` (layer `A-ANNO-TABL`)

The room schedule lists the room tags by number; row 1 is the first, below the headings.

| Tag | Shown | Value |
|---|---|---|
| `NUMBER_1`, `NUMBER_2`, ... | yes | Number of the room |
| `NAME_1`, ... | yes | Name |
| `AREA_1`, ... | yes | Area in square metres, such as `20.00` |
| `PERIMETER_1`, ... | yes | Perimeter in metres. `-` when the tag has none |
| `TOTAL` | yes | Total area |
| `TOTAL_PERIMETER` | yes | Total perimeter |
| `ROWS` | hidden | Number of rows |
| `HEIGHT` | hidden | Text height |

The area summary has one row for each name, largest area first.

| Tag | Shown | Value |
|---|---|---|
| `NAME_1`, ... | yes | Name of the rooms in the row. Rooms are the same when their names are the same without case |
| `COUNT_1`, ... | yes | How many rooms have the name |
| `AREA_1`, ... | yes | Their area in square metres |
| `SHARE_1`, ... | yes | Their share of the total, such as `35.0%` |
| `TOTAL_COUNT`, `TOTAL`, `TOTAL_SHARE` | yes | Number of rooms, total area and `100.0%` |
| `ROWS`, `HEIGHT` | hidden | Number of rows, and text height |

## Sheet frame: `SHEET_*` (layer `A-ANNO-TTLB`)

The name goes on with the size and the orientation, as in `SHEET_A1_LANDSCAPE_...`. The block has its
lower left corner at the insertion point and is drawn at the scale of the drawing, not scaled as a block.
The tags are shown in the title block.

| Tag | Shown | Value |
|---|---|---|
| `PROJECT`, `CLIENT`, `ARCHITECT` | yes | Project, client and architect |
| `TITLE` | yes | Drawing title |
| `DRAWING_NO` | yes | Drawing number |
| `SHEET_NAME` | yes | The sheet, such as `1 of 12` |
| `SCALE` | yes | The scale as shown, such as `1:100`. Not a number; the size of the sheet does not follow it |
| `DATE` | yes | Date of issue, such as `2026-12-30` |
| `DRAWN_BY`, `CHECKED_BY`, `APPROVED_BY` | yes | Who drew, checked and approved the drawing |
| `STATUS` | yes | Status, such as `For approval` |
| `REVISION` | yes | The current revision |
| `REV_1`, `REVDATE_1`, `REVDESC_1`, `REVBY_1`, ... to `_4` | yes | Revision, date, description and who made it, in the table of revisions. Row 1 is at the top |
| `SHEET_SIZE` | hidden | `A4`, `A3`, `A2`, `A1` or `A0` |
| `ORIENTATION` | hidden | `Landscape` or `Portrait` |
| `NORTH_ANGLE` | hidden | Direction of north in degrees counter-clockwise from the x axis, as drawn. Not there without a north point |

## Level mark: `LEVEL_*` (layer `A-ANNO-SYMB`)

| Tag | Shown | Value |
|---|---|---|
| `VALUE` | yes | The level as shown: `+3.150`, `±0.000` or `-0.450` |
| `NAME` | yes | Name, such as `FFL`. Not there when it was left empty |
| `LEVEL` | hidden | The level in metres |

## Section marker: `SECTIONMARK_*` and elevation marker: `ELEVATIONMARK_*` (layer `A-ANNO-SYMB`)

| Tag | Shown | Value |
|---|---|---|
| `LABEL` | yes | Label of the section or view |
| `LABEL_END` | yes | In a section marker: the label at the other end |
| `SHEET` | yes | Number of the sheet that has the section or view. Not there when it was left out |
| `SHEET_END` | yes | In a section marker: the sheet at the other end. Not there when it was left out |
| `SHEET_NO` | hidden | The sheet again, empty when none was given |
| `VIEW` | hidden | In a section marker: `Left` or `Right`, the side it looks to when you go from the first point to the second |
| `ANGLE` | hidden | In an elevation marker: the direction it looks in, in degrees counter-clockwise from the x axis |

## North arrow: `NORTH_*` (layer `A-ANNO-SYMB`)

| Tag | Shown | Value |
|---|---|---|
| `LABEL` | yes | The letter `N` |
| `ANGLE` | hidden | Direction of north in degrees counter-clockwise from the x axis, as picked. Up is 90 |

## Stair: `STAIR_*` (layer `A-FLOR-STRS`)

The stair is drawn in the drawing's own directions: its texts stay upright whatever way it goes. A
stair with a landing is one block with all its flights.

| Tag | Shown | Value |
|---|---|---|
| `LABEL` | yes | Text beside the flight, such as `UP 20R` |
| `RISERS` | hidden | Number of risers, in all flights |
| `RISER_HEIGHT` | hidden | Height of a riser in millimetres |
| `GOING` | hidden | Going of a tread in millimetres |
| `WIDTH` | hidden | Width of a flight in millimetres |
| `RISE` | hidden | Height from floor to floor in millimetres |
| `DIRECTION` | hidden | `Up` or `Down` |
| `SHAPE` | hidden | `Straight`, `L-shaped` or `U-shaped` |
| `TURN` | hidden | `Left` or `Right`: the way a stair with a landing turns, as you walk up |
| `FIRST` | hidden | Number of risers in the first flight. All of them for a straight stair |
| `LANDING` | hidden | Depth of the landing in millimetres, along the first flight. Equal to the width when none was given |
| `GAP` | hidden | Width of the well between the flights of a U-shaped stair, in millimetres |
| `RAILS` | hidden | `None`, `Left`, `Right` or `Both`: the sides that have a handrail, as you walk up |
| `CUT` | hidden | `Yes` when the flight has a cut line, else `No` |
| `ANGLE` | hidden | The way the first flight goes, in degrees counter-clockwise from the x axis |
