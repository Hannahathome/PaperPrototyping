# Design Space Visualisation

A figure tool, not a fabrication tool: it draws an overview table of ScaffoldShell shapes
for papers, like the binary morphological matrix, with hollow shapes included. Nothing is
cut or printed. Processing 4 + ControlP5.

Each shape is two stacked frustums: bottom, middle and top radius, each "small" or
"large" (the ratios are sliders, 0.5 and 1.0 by default). That gives 8 flush profiles:

| Index | [top, middle, bottom] | Name |
|---|---|---|
| 0 | [0.5, 0.5, 0.5] | Slim Prism |
| 1 | [0.5, 0.5, 1.0] | Flared Base |
| 2 | [0.5, 1.0, 0.5] | Bifrustum |
| 3 | [0.5, 1.0, 1.0] | Tapered Top |
| 4 | [1.0, 0.5, 0.5] | Tapered Bot |
| 5 | [1.0, 0.5, 1.0] | Hourglass |
| 6 | [1.0, 1.0, 0.5] | Conical Bot |
| 7 | [1.0, 1.0, 1.0] | Wide Prism |

### Stepped joints: shapes of different diameter

Turn on with the **Profiles** button (Flush / Stepped / All 16) or the single toggles.
A stepped profile has four radii, `[top, mid-upper, mid-lower, bottom]`: mid-upper is the
bottom of the upper shape and mid-lower the top of the lower shape, and they differ. The
smaller of the two faces sits centred on the larger one, as ScaffoldShellSnap mounts it
(tabs through slits in the larger lid), so the larger face shows a ledge. As soon as the
table holds a stepped profile, every vector is written with four values.

| Index | [top, mid-upper, mid-lower, bottom] | Name (proposal) |
|---|---|---|
| 8 | [0.5, 0.5, 1.0, 0.5] | Column on Cup |
| 9 | [0.5, 0.5, 1.0, 1.0] | Pedestal |
| 10 | [1.0, 0.5, 1.0, 0.5] | Stacked Cups |
| 11 | [1.0, 0.5, 1.0, 1.0] | Flared Pedestal |
| 12 | [0.5, 1.0, 0.5, 0.5] | Capped Stem |
| 13 | [0.5, 1.0, 0.5, 1.0] | Tiered Cone |
| 14 | [1.0, 1.0, 0.5, 0.5] | Mushroom |
| 15 | [1.0, 1.0, 0.5, 1.0] | Stepped Hourglass |

8–11 step in (a narrower shape on top), 12–15 step out (a wider shape on a narrower
one). The names live in `PROFILE_NAMES` in `Table.pde`.

Hollow + stepped is drawn as it would be built: each shape keeps its own hole, so the
smaller shape's ring stands partly over the larger one's hole. ScaffoldShellSnap shows such
a joint in red (its slits must all land on the ring), and the tool says so on screen.

## The table

Three factors can vary: **Profile**, **Sides** (N) and **Hollow** (solid / hollow). Put
one on the rows and one on the columns with the two buttons at the top; a factor on
neither uses its value from "if not in table" in the Shape section. The toggles under
"Values in the table" choose which profiles, side counts and solid/hollow appear.

"Wrap columns after" breaks a long column list onto more lines: columns = Profile, wrap
after 4 gives the paper's 2 x 4 matrix, and rows = Hollow adds a second 2 x 4 block of
hollow shapes below it (the default).

Labels: the profile is always named under the shape (ratio vector + name). Row and
column headers name the other factors; when the column factor wraps, or headers are off,
its value goes under the shape instead. The title gets "(N=6)" added when the number of
sides is not in the table. Optional circled figure letter at the bottom right.

## Hollow

As in ScaffoldShellSnap's hollow mode with the same polygon inside: the inner corners sit
at radius (r - wall), i.e. the wall is measured corner to corner, as the cut patterns do.
One wall thickness serves the whole table; it is limited to 0.8 of the narrowest hollow
radius (a note appears on screen when that happens).

## Use

- Drag on the figure: orbit (all cells turn together). Right/shift-drag: pan. Wheel: zoom.
- R reset view, O orthographic, H hide the sidebar, S save PNG.
- The PNG is the figure as on screen, rendered at "PNG scale" x the resolution, saved to
  `output/designspace_<timestamp>.png`. Optional transparent background.

## Files

- `DesignSpaceVisualisation.pde` palette, settings, main loop
- `Table.pde` factors, values, layout, labels
- `Geometry.pde` the stacked-frustum shape, solid or hollow
- `Camera.pde` shared orbit / pan / zoom
- `Render.pde` drawing one cell, primitives (from ScaffoldShellFigures)
- `UI.pde` sidebar
- `Export.pde` high-resolution PNG
