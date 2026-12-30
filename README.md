<!-- SPDX-License-Identifier: LGPL-3.0-or-later -->
<!-- Copyright (C) 2026 Pranay Kiran -->

# Architecture for Musa CAD

> **This needs a Musa CAD newer than 0.12.0.** It will not install on 0.12.0, the current release,
> because that version has no modules. Until the next release, use a nightly: Musa CAD
> [built from source](https://wiki.musacad.org/developer/building/) from its `main` branch.

Grid lines and their dimensions, walls (straight, arc and crossing), doors, windows, stairs with landings,
room tags, level and view marks, a north arrow, door, window and room schedules, an area summary and sheet
frames with a title block, for architectural and building drawings, as a module for
[Musa CAD](https://musacad.org). It is written for Module API 1.0. The set is small on purpose, and grows
with each version. Contributions are welcome.

## Commands

The commands are on two tabs of the ribbon. **Architecture** has the grid and its dimensions, the walls, doors, windows
and stairs, and room tags. **Architecture Annotate** has the marks, the schedules and the sheet frame. The arrow under
a button opens its kinds: Door has Single, Double, Sliding and Opening.

Every form asks for the unit of the drawing (mm, cm or m) and the scale. Building sizes are always
typed in millimetres. The unit turns them into drawing units, and the scale gives the texts and bubbles
their size on paper: a 2.5 mm text is 250 units at 1:100 in a drawing in millimetres.

### Changing what you drew

`ARCHEDIT` (`ARE`) opens the form of a grid line, wall, arc wall, door, window, stair or room tag with the
values it was drawn with. Change them, and it is drawn again in its place, on its layer. The values
are in the attributes of the block, so it works after you moved, turned or copied it. A double-click
does the same in a Musa CAD that has the `edit` setting of modules.

- A wall or an arc wall: thickness and fill. The walls it meets, and the doors and windows on it, are drawn again to fit.
- A door or window: kind, size, mark, material, remarks, and for a door the side it opens to and its
  hinge. The wall is cut again for the new size.
- A room tag: name and number. Pick its outline again to read the area again.
- A grid line: label, bubbles and length. A stair: its rise, steps, width, shape, landing, handrails and cut line.

Blocks drawn by version 0.1.0 can be changed too. The form asks for their unit and scale, and a door
or a window from that version keeps its symbol when the thickness of its wall changes.

### Grid

`GRIDLINES` (`GRL`) draws a row of grid lines with bubbles and labels. Choose vertical lines (1, 2, 3)
or horizontal ones (A, B, C), and type the spacings in millimetres: `4x6000,4500` is four bays of
6000 and one of 4500, which makes six lines. The label
counts on from the one you give, such as `A`, `AA` or `B7`. A check leaves out I and O. The lines are
dash-dot, and the bubbles can be at both ends or at one.

`GRIDDIM` (`GDM`) dimensions the spacing of grid lines. Pick one grid line, say what you want (a chain from line
to line, the overall size, or both), and pick where the dimension line goes, beyond one end of the lines. It
takes all the grid lines that run the same way and beside the one you picked, so a second grid elsewhere in
the drawing is left alone. The dimensions start at the edge of the bubbles. They are ordinary dimensions of
Musa CAD, linear for lines that run along an axis and aligned for turned ones, on the layer `A-ANNO-DIMS`. The
text is written by the command, in millimetres whatever the unit of the drawing. The size of the text and the
arrows is that of the current dimension style, so set its scale to the scale of the drawing first. Run the
command again after the grid changed, and erase the old dimensions.

### Walls, doors and windows

`WALL` (`WAL`) draws walls as two parallel lines. Pick the points of a chain, press Enter to end, or
pick the first point again to close it. The line you draw can be the centre of the wall, or its left
or right face. The fill is none, solid or hatched.

Each wall is one block, and the module works out how it ends from the walls around it:

- Two walls that meet at their ends get a mitred corner.
- Three or more get one corner between each pair of walls.
- A wall that ends on another wall stops at its face, and the face of the other wall is open between
  them: a T-join.
- Walls in a line run on without a seam, and a step shows where their thicknesses differ.
- Two walls that cross each other in the middle (an X) open the faces of both at the crossing, and the
  later wall is not filled there, so a hatch is not drawn twice. A crossing is only worked out when the whole
  of it is inside both walls.

`ARCWALL` (`AWL`) draws a wall along an arc. Pick the start, a point on the arc and the end, as for a
three-point arc. The thickness, the line you draw (centre, left or right face) and the fill are as for a
wall; for a left face the wall is on the inside of a line that goes round counter-clockwise. An arc wall
is at most 340 degrees round. It is one block, with its centre at the insertion point. Doors and windows
go on it the same way, and they are cut with two radial lines: the sill and glass lines of a window are
arcs, and a leaf stands on the chord between the jambs. **An arc wall does not join other walls**: its ends
are square, and a straight wall that meets it keeps its own end.

`WALLUPDATE` (`WLU`) does all of it again for the open space. Run it after you moved, stretched or
erased a wall or an opening. A very sharp corner (less than about 15 degrees) is not mitred: both walls
end at their own faces.

`DOOR` (`DRP`) puts a single, double or sliding door, or an opening without a leaf, on a wall.
`WINDOW` (`WDW`) puts a fixed, casement or sliding window, or a ventilator. Pick the middle of the
opening on a wall. For a door, pick a second point: the side it is on is the side the leaf opens to,
and the end of the wall it is nearer to is the hinge side. Enter gives the left side of the wall, and
the hinge at its start. **The wall is cut at once**: its faces stop at the opening, and its ends
get jamb lines. Erase a door or a window, then run `WALLUPDATE`, and the wall closes again.

Each gets a mark, `D1`, `D2`... for doors, `W1`... for windows and `V1`... for ventilators. A door or
window of the same kind and size gets the mark that kind already has. Type a mark to choose it
yourself. The mark is in a circle (doors) or a hexagon (windows) on the side the leaf does not open
to, and reads the right way up.

Doors and windows of different wall angles are all turned to read the right way up. The symbols are
plan symbols: they show the leaf and its swing, the sill lines and the glass, and not the frame.

### Stairs

`STAIR` (`STR`) draws a stair in plan: **Straight**, **L-shaped** (a quarter turn) or **U-shaped** (a half
turn), the last two with a landing. Give the rise from floor to floor and the riser you want. The number
of risers is the nearest whole number, and the riser height is then even. Each flight has a line for each
riser, an arrow from a dot to a head that follows the stair round the landing, the text such as `UP 20R`,
and a cut line 1200 mm above the floor: the treads above it are dashed, and so is the whole flight above
a landing that is already higher.

- **Turns to the** `Left` or `Right`, as you walk up.
- **Risers in the first flight**: 0 gives half of them. Each flight needs at least 2.
- **Depth of the landing**: 0 gives the width of the flight. In a U-shape you can leave a well between the
  two flights.
- **Handrails** `None`, `Left`, `Right` or `Both`, as you walk up. A rail is drawn as two thin lines with
  an end at each side of the flight, and follows the stair round the landing.

The command line says when 2 x riser + going is outside 550 to 700 mm.

### Rooms

`ROOMTAG` (`RMT`) reads the area of a closed polyline (a rectangle, a closed `PLINE`) or a circle you
pick, and puts the name, number and area at its middle, or where you click. The area comes from the
outline, arcs included, in square metres. The tag keeps the perimeter too, for the room schedule. The next number is the highest one in the drawing plus one.

### Marks

`LEVELMARK` (`LVM`) marks a level such as `+3.150` or `±0.000`, as a triangle on a line for sections and
elevations, or as a circle with two filled quarters in plan.

`SECTIONMARK` (`SCM`) draws a cutting plane: heavy bars at the ends, a dash-dot line between, arrows to
the side you look to, and bubbles with the label and, if you give one, the sheet. `ELEVATIONMARK` (`ELM`)
draws a circle with a pointer toward the view it names.

`NORTHARROW` (`NAR`) draws an arrow, an arrow in a circle or a compass, pointing where you say north is.

### Schedules

`DOORSCHEDULE` (`DSC`) and `WINDOWSCHEDULE` (`WSC`) draw a table of the doors or windows in the open
space, one row for each mark, with the type, size, material, quantity and remarks, and a total. Run the
command again and the table is brought up to date where it stands. The command line names marks whose
doors do not agree, and the doors that have no mark. The remarks are attributes you can edit.

`ROOMSCHEDULE` (`RSC`) lists the room tags of the open space, by number: number, name, area and perimeter,
with the total at the foot. `AREASUMMARY` (`ASM`) adds the areas up by room name: how many rooms have the
name, their area and its share of the whole, largest first. Both read the room tags, not the outlines, and
both are brought up to date where they stand when you run them again. The command line says when two rooms
have the same number, and when a tag has no perimeter. The perimeter is kept in tags made by version 0.2.0
or later: for an older tag, make it again with `ARCHEDIT` and pick its outline.

### Sheets

`SHEETFRAME` (`SHT`) draws a sheet from A4 to A0, landscape or portrait, with a frame, centring marks and a
title block for building drawings. Give the unit and scale of the drawing, and the sheet is drawn at that
scale: an A1 sheet at 1:100 in a drawing in millimetres is 84100 x 59400 units, and `SMARTPLOT` finds it and
plots it on A1. The sheet is one block, `SHEET_A1_LANDSCAPE_...`, on the layer `A-ANNO-TTLB`.

The title block has project, client, architect, drawing title, drawing number, sheet (such as `1 of 12`),
scale, date, drawn, checked and approved by, status, the current revision, a table of four revisions and a
north point. The form fills in the first revision. To fill in the rest later, double-click the title block
and change its attributes. **Scale shown** can say more than one scale, such as `1:50, 1:20`; it does not
change the size of the sheet. The north point is an arrow in a ring, pointing where you say north is: 90 is up.

## What it does not do yet

The Module API cannot change a block in place, so the walls are drawn again when something joins or cuts
them. It also cannot follow a move: if you move a wall and not its doors, the doors stay behind until you
move them too and run `WALLUPDATE`. It cannot set a dimension style either, so the size of the text of `GRIDDIM`
follows the style you have, and a double-click needs a Musa CAD that has the `edit` setting. Arc walls do not
join other walls, and a stair is not tied to a wall or a level. The title block has no logo. There are no
curtain walls, no elevations or sections made from the plan, and no 3D. [TAGS.md](TAGS.md) lists everything the blocks keep.

The symbols follow the practice of ISO 128 (line types and widths), ISO 4157 (names and numbers of
rooms), IS 962 (the letters D, W and V for the marks) and ISO 5457 (the sizes of sheets and the place of their
frame). The shapes and the words are my own.

## Installing

```
musacad --module install <zip or folder>
```

## Contributing

Bug reports, corrections against the standards and new symbols are all welcome. Open an issue
before a larger change. For a bug, give the commit Musa CAD was built from, the output of
`musacad --module list`, and what you typed.

To work on the module, put a link to this folder into a folder of its own and start Musa CAD with it:

```
mkdir ~/my-modules && ln -s "$PWD" ~/my-modules/architecture
MUSACAD_MODULES=~/my-modules musacad
```

[Writing a module](https://github.com/MusaCAD/MusaCAD/blob/main/docs/MODULES.md) describes the
functions. Run the test before a pull request:

```
test/run.sh path/to/musacad
```

What a command draws must stay ordinary blocks with attributes, and every new tag goes into
[TAGS.md](TAGS.md). Describe standards in your own words; do not copy their text or figures.

## License

LGPL-3.0-or-later. Contributions are under the same license.
