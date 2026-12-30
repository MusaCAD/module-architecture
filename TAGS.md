<!-- SPDX-License-Identifier: LGPL-3.0-or-later -->
<!-- Copyright (C) 2026 Pranay Kiran -->

# Blocks and attribute tags

Everything these commands know is in the drawing, in block attributes. Any program that reads
attributes can use it, from the `.musa` or the DXF file. These names stay the same in every 1.x
version of the module; new ones can be added.

Find the blocks by the beginning of their name. What follows it is a checksum of the shape, and can
change. Lengths in the attributes are in the units of the drawing unless the table says millimetres.
Each kind of block is on a layer of its own, named after the usual building layers.

Each wall, door and window is its own block, placed where it is. A door or window sits at the
middle of its opening, on the axis of the wall, with the same angle as the wall or turned half way
round. `WALLUPDATE` reads these places to cut the walls again.

## Grid line: `GRID_*` (layer `A-GRID`)

| Tag | Shown | Value |
|---|---|---|
| `LABEL` | yes | Label in the bubble at the start of the line. Not there when the bubble is only at the end |
| `LABEL_END` | yes | Label in the bubble at the end. Not there when the bubble is only at the start |
| `LENGTH` | hidden | Length of the line |

The line goes from the insertion point to the point `LENGTH` away, in the direction of the block's
angle. Change both labels when you rename a line.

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

## Door: `DOOR_*` (layer `A-DOOR`) and window: `WINDOW_*` (layer `A-GLAZ`)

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

The area is read when the tag is made. Make the tag again after the outline changed.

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

The flight is drawn in the drawing's own directions: its texts stay upright whatever way it goes.

| Tag | Shown | Value |
|---|---|---|
| `LABEL` | yes | Text beside the flight, such as `UP 20R` |
| `RISERS` | hidden | Number of risers |
| `RISER_HEIGHT` | hidden | Height of a riser in millimetres |
| `GOING` | hidden | Going of a tread in millimetres |
| `WIDTH` | hidden | Width of the flight in millimetres |
| `RISE` | hidden | Height from floor to floor in millimetres |
| `DIRECTION` | hidden | `Up` or `Down` |
| `ANGLE` | hidden | The way the flight goes, in degrees counter-clockwise from the x axis |
