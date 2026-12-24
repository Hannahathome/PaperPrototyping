# ScaffoldShellSnap

ScaffoldShell with **snap-fit rigs**: a component is pushed into its rig from above and
clicks into place, instead of standing loose between posts. See
[Snap-fit rigs](#snap-fit-rigs). Everything else is as in [ScaffoldShell](../ScaffoldShell/).

Open `ScaffoldShellSnap.pde` rather than `ScaffoldShell.pde`; the rest of this README
still uses ScaffoldShell's names.

---

# ScaffoldShell

Both halves of a prototype from one program: the **shell** — a foldable paper net, cut from
a 3D polygon specification — and the **scaffold** that goes inside it, a 3D-printable strut
cage carrying the electronics.

[PaperPolyhedra](../PaperPolyhedra/) and [FrustumSupport](../FrustumSupport/), merged.
The shell leaves as PDF and SVG, as before. The scaffold leaves as OpenSCAD.

Formerly developed as `PaperVoxels` / `kresling_dev_polyhdrea_V10`, plus
`FrustumSupportGenerator_GUI_v3Toggle`.

## Why merge them

FrustumSupport worked in circumradii and was driven by five numbers typed by hand. Its
README carried the warning that mattered: *"These must match the shell, or the frame will
not seat."* Nothing enforced it, and the two tools measured the same object in different
quantities — perimeters here, radii there.

In the merged tool the frustum is **derived** from the shape you already drew, so the two
cannot disagree. What is left to choose is what is genuinely about the scaffold: strut
thickness, clearance, and the component rigs inside it.

## Running

Open `ScaffoldShell.pde` in Processing 4.3+ and press Run.
Requires the **ControlP5** library. Rendering an exported scaffold needs
[OpenSCAD](https://openscad.org/).

On first run the sketch generates placeholder textures into `data/` so every
texture path has something to load — see [data/README.md](data/README.md).

## Features

- Uniform prisms and per-edge variable (irregular) prisms
- Frustums — independent top and bottom perimeters
- Cuboids — rectangular top and bottom, each with its own X and Y size: switch on **Cuboid**
  at the end of the *Number of sides* row, and the sides and diameter controls give way to
  *Top X / Top Y* and *Bottom X / Bottom Y*. *Same as top* makes the bottom follow the top
  for a straight-sided box. Switching Cuboid off restores the sides and diameters it had.
- Kresling fold patterns, including haptic button variants
- Base plates, cutouts and internal bar assemblies
- Connected shapes — mount one form on another's lid **or side wall**, with the mounting slits cut automatically
- Automatic tab and flap generation for assembly
- Texture mapping: per-panel, one strip bent across the whole perimeter, or one image
  wrapped over the **entire surface** — both lids and the wall, continuous across the rims
- ArUco fiducial markers for tracked prototypes
- JSON shape import (from [DataPhysicalisation](../DataPhysicalisation/))
- Print-and-cut export with calibration marks
- **Internal scaffolds** — a 3D-printable strut cage with component mounts, sized
  automatically from the shell it goes inside, exported as OpenSCAD

## Export

Click **Export** in the toolbar. Writes a timestamped set into `output/` (gitignored):

| File | Purpose |
|---|---|
| `<name>_<stamp>.pdf` | Print layer — artwork and fills |
| `<name>_fold_<stamp>.svg` | Cut and fold lines for the cutter |
| `<name>_calib_<stamp>.svg` | Registration marks for print/cut alignment |
| `<name>_<stamp>_frame_<shape>.scad` | Internal scaffold — one per different scaffold |
| `<name>_<stamp>_dimensions.json` | Every shape: its measurements, where each copy lies on the sheets, connections and scaffold |

Print the calibration SVG first to verify alignment before committing material.

### Arranging a template on the page

Point at a template and a blue frame appears around it. Drag any of its four sides to move the
whole template. Drag the strip, a lid or an inner wall to move only that piece; hold `Shift` to
move the whole template from there too.

### Multiple pages

Use the bar above the page to spread templates over several sheets. `<` `>` switch page, `+`
and `-` add or remove one, and **Move** sends the selected copy to the previous or next page.
Each copy stays whole, and repeats of a shape can sit on different pages. Removing a page moves
its templates to the page before it, so nothing is lost. Pages last for the session.

**Overview** (or scrolling down over the page) shows every page side by side. Drag a
template onto another sheet to move it there; it lands where you drop it. Click a sheet, or
scroll up over it, to open it. Use `+` to add a sheet to drag onto.

A multi-page export has one PDF with a page per sheet and calibration crosses on each, plus one
`<name>_fold_p<n>_<stamp>.svg` per sheet: `fold_p2` cuts PDF page 2. There is still one
calibration SVG, since the crosses are identical on every sheet. Empty pages are skipped. The
base plate goes on the page holding the first shape's first copy. Bar assembly stays single-page.

A red outline and "Outside cut area" mean a copy runs past the area the cutter can reach
(280 × 200 mm on A4). A template larger than that does not fit on any page.

The `.scad` is source, not a mesh: open it in OpenSCAD, render with `F6`, export STL, print.
`flap_length` is written near the top of each file so it can be tweaked without re-exporting.

With two or more shapes, the Scaffold tab lists what each one will do at export, and *Export
all scaffolds* writes them without the PDF and SVGs. A new shape starts with its scaffold
off, so turn on *Build a scaffold* for each shape that needs one. Shapes with identical
scaffolds, and copies of one shape, share a single file: print it as many times as you need.

The dimensions file records each shape and its scaffold in millimetres. Load it with **Load
JSON** to bring them back: perimeters, height, label, colour, tab and flap depths, hollow
settings, split strip and the full scaffold with its rigs. It also lists where every copy lies
(page, position, rotation, size on the sheet) and what stands on what. Placement, copies and
connections are a record only and are not restored, and cuboid and per-edge shapes load as regular shapes, with a
warning; their real measurements stay in the file. *Export all scaffolds* writes it too.

**Open:** loading a cuboid back as a cuboid is not decided yet. For now a cuboid comes back
as a square-sided shape with the same perimeters, and a cuboid scaffold comes back square;
the load dialog says when that applies.

## Keyboard shortcuts

Keyboard shortcuts are switched off: everything is done with the mouse, and Escape no longer
closes the window. The old handlers are still in `keyPressed()` in `events.pde`; set
`KEY_SHORTCUTS_ENABLED` there to `true` to bring them back. Typing in the image cropper and
holding `Shift` while dragging still work, as they are not shortcuts.

## Source layout

| File | Role |
|---|---|
| `ScaffoldShell.pde` | Main sketch — setup, draw, export orchestration |
| `Param.pde` | Global state, constants, mm/px conversion |
| `UI.pde`, `SidebarPanel.pde`, `Toolbar.pde` | ControlP5 interface |
| `events.pde` | Mouse and keyboard handling |
| `api.pde` | Tab, flap and lid drawing |
| `tools.pde` | Trapezoid drawing and tessellation |
| `variableprismtools.pde` | Per-edge mode and variable polygon solver |
| `edgeprofileclass.pde` | `EdgeProfile` — per-edge storage |
| `ShapeSpec.pde` | Shape definition passed between UI and geometry |
| `KreslingPattern.pde`, `KreslingHaptics.pde` | Kresling folds and haptic buttons |
| `BasePlate.pde`, `Cutout.pde`, `BarAssembly.pde` | Base plates, cutouts, assemblies |
| `LidFrame.pde` | Canonical lid coordinate frame shared by the pattern and the 3D view |
| `SidePanelFrame.pde` | The same, for one panel of the side strip |
| `Connection.pde` | Connected shapes — model, mounting slits, 3D face picking |
| `HollowSize.pde` | How big a hollow shape's inner wall is |
| `InnerWall.pde` | Drawing a hollow shape's inner wall, whole or in halves |
| `HollowJoint.pde` | Connecting hollow shapes — inner slits, ring checks, equal holes |
| `ConnectionUndo.pde` | Undo/redo for connection editing |
| `StripRotation.pde` | Rotating the bent-strip texture |
| `texturesnew.pde`, `textures_triangles.pde` | Texture loading, mapping, strip bending |
| `WrapFrame.pde` | Canonical surface frame for the whole-surface wrap |
| `WrapChain.pde` | One wrap across an assembly (shapes connected lid to lid) |
| `textures_wrap.pde` | Drawing the wrap — flat pattern, export and 3D |
| `InnerTexture.pde` | Fill and texture on a hollow shape's inner wall |
| `ImageCropper.pde`, `color_fill.pde` | Image cropping and solid fills |
| `marker.pde`, `marker_functions.pde` | ArUco marker generation |
| `PrintNCut.pde` | PDF/SVG export and calibration marks |
| `Pages.pde` | Spreading templates over several sheets |
| `json_import.pde` | Shape import from DataPhysicalisation and from dimensions files |
| `json_export.pde` | Dimensions file written with each export |
| `PlaceholderAssets.pde` | Generates placeholder textures on first run |
| `DistanceOverlay.pde` | On-canvas measurement overlay — hidden, see below |
| `Frame.pde` | Internal support frame — model, the shell→frustum bridge, geometry |
| `FrameView.pde` | Drawing the frame in the 3D preview |
| `FrameSCAD.pde` | OpenSCAD export |
| `FrameSidebar.pde` | The Scaffold tab |
| `RigCutout.pde` | Paper cutouts placed by the scaffold's rigs |
| `SnapFit.pde` | Snap-fit rigs: sizing, checks, geometry and the test coupon |
| `View3DStyle.pde` | The 3D view's Textured / Overlay / Scaffold / Wireframe switch |
| `FrameSelfTest.pde` | Frame geometry regression checks (`FRAME_SELFTEST`) |
| `SnapFitSelfTest.pde` | Snap-fit checks, run as part of `FRAME_SELFTEST` |
| `TextureSelfTest.pde` | Per-shape texture state regression checks (`TEXTURE_SELFTEST`) |
| `data/template_frame.txt` | `frustumCage()` / `rigSupport()` OpenSCAD modules |
| `data/template_helper.txt` | `_local_draw_edge` / `_local_draw_half_edge` primitives |

`GLOBALS_REFERENCE.md` documents the shared global variables.

### Known dead weight

Carried over from the old repository and safe to delete once confirmed unused:

- `zz_old_tesselation.pde` — superseded tessellation code
- `FoldingAnimationWindow.pde` — empty file
- `snippet.pde` — scratch code, though it holds the `platonic_templates_production.txt` writer

### Hidden behind a flag

- `DistanceOverlay.pde` — the on-canvas measurement overlay. Its numbers are not
  trustworthy yet, so it is kept out of the interface rather than shipped half-working.
  The code is intact; `FEATURE_DISTANCE_OVERLAY` at the top of that file is the only
  switch. Turning it on restores the *Distances* toggle to the bottom bar beside the
  2D/3D switch, the overlay itself, and the layout check that covers the toggle.
- The *Mesh* toggle (tessellation mesh overlay) — `FEATURE_MESH_TOGGLE` in `UI.pde`.
  Turning it on puts the toggle back in the bottom bar.

## Concepts

**Units.** User input is millimetres; drawing happens in pixels.
`MM = 2.8346` converts at 72 DPI. Vinyl cutter output uses 96 DPI —
`MM_V = MM * (96/72)`.

**Geometry.** Panels are trapezoid strips. Each connects to the next by a
rotation derived from its edge vectors; after `n` panels the total rotation
reaches 360° and the polygon closes.

**Variable polygons.** For irregular edge lengths the circumradius `R` is found
by binary search such that `Σ 2·arcsin(s[i]/(2R)) = 2π`, guaranteeing closure.

**Tessellation.** Panels subdivide into a `density × density` grid; world
positions come from bilinear interpolation of the corners, UVs map linearly.
Raise the density to 16 if texture seams appear.

**Connections.** A connection mounts one shape on a **face** of another — either lid, or any
panel of the side strip. In the 3D preview the child is posed on the host face; in the flat
pattern a ring of tab-through slits is cut into that face, so the child's bottom-lid tabs
push through and lock — the same joint the base plate uses. Each kind of face has one
canonical coordinate frame, `LidFrame.pde` for the lids and `SidePanelFrame.pde` for the
walls, and the preview and the cut file both read it, so they cannot disagree about where a
connection sits.

## Connecting two shapes

1. Switch to the 3D view in the toolbar, then click **Connect**.
2. Click a **lid** on the shape you want to attach. It lights up blue — this is the child's
   **mating lid**.
3. Click any face on another shape — a lid or a side wall. The two are joined, and the child
   lands centred on that face.

Because step 2 picks the child's own face, picking its **top** lid gives a top-to-top
joint: the child is turned over, and the slit ring is sized to its top lid rather than its
bottom.

Step 2 only accepts a lid, because a child always mates by one of its own lids. A wall can
*host* a shape but cannot be the face that attaches; clicking one selects it (and whatever
is mounted on it) instead of starting a join.

| Action | Result |
|---|---|
| Click a face | Pick it (or join it to an already-picked lid) |
| Click the same face again | Deselect it |
| Drag on a face | Move the child; snaps to the face's guides |
| Drag the ring on the flat pattern | Move a wall-mounted child, exactly |
| **Disconnect** | Detach the child — it becomes free-standing again |

Dragging never deselects: the toggle only fires on a click that does not move.

**Undo** (only while keyboard shortcuts are switched on) covers connection editing — joining,
detaching, moving, spinning, flipping — in either view, and nothing else: sliders, textures,
cutouts and markers are not on the history. A drag or a held arrow key is one step, not one per frame. Because a connection names its
shapes by index, deleting a shape or importing one clears the history rather than let undo
put back a connection pointing at the wrong shape; adding a shape is safe and keeps it.

**Selecting a shape in 3D.** With Connect off, clicking a shape selects it, the same as
clicking one on the flat pattern; `◄ ►` step through them too. The selected shape is outlined
in orange, matching the box the flat pattern draws around it, and the outline draws through
whatever is in front of it so a shape buried in an assembly still shows as selected. A drag
still orbits the camera — only a click that does not move changes the selection.

With Connect **on**, neither happens: clicks go to faces, and the face tints are the
highlight. A whole-shape outline there would compete with them for the same meaning.

## Pairing marks

Each connection gets its own coloured symbol, printed small on the paper that actually meets:

- on **every tab of the child** that goes through the host (outer tabs, plus the inner tabs of a
  tube that sits on a tube);
- on the **host**, beside each slit, on the side the child covers: towards the middle for the
  outer slits, away from it for the slits round a hole. If neither side of a slit has paper
  (a very thin ring), that slit gets no mark;
- in a **matching-rim joint** (no slits), on every tab of both lids that are glued together,
  inner tabs included when the holes are linked.

On screen one larger symbol also shows in the middle of the slit ring and the child lid, so
you can see the pairing at a glance. It is not printed. On the cut sheet the paired pieces
can be far apart and look alike, so the marks on the tabs tell you which goes with which, and
which tab goes in which slit, while you build.

Colour *and* symbol both change from one connection to the next — six colours against five
symbols, so a pairing does not repeat until the thirtieth connection and the marks stay
readable in a black-and-white print. The colours are the Okabe-Ito set, which stays
distinguishable for the common colour-vision deficiencies, and every symbol is
mirror-symmetric so it cannot be misread on the reverse of a lid that folds over.

Marks are artwork: they show on screen and print on the PDF, and are deliberately kept out of
the SVG cut file, which would otherwise cut them out. The drawing is in `PairMarks.pde`.
Shapes without a lid frame (per-edge shapes and hollow cuboids) keep only the on-screen mark.

**Placing a wall-mounted child.** The 3D view often shows a wall edge-on or hides it behind
the solid, and a face turned edge-on has no usable drag — so a drag there is ignored rather
than throwing the child across the panel. The slit ring can instead be dragged directly on the flat pattern, which is the most precise way to place it.

A lid snaps to its centre. A wall snaps to three lines: its vertical midline, its horizontal
midline, and **flush against each fold line** — which is how you mount something right at the
rim. The guides are drawn on the face while you drag.

The 3D view shows **all** shapes by default; **Selected** narrows it to the assembly the
selected shape belongs to.

A red slit ring, and a warning next to the buttons, mean the child's footprint runs off its
host face; move it inward before cutting. On a wall this fires 2mm early, because all four
of a panel's boundaries are fold lines and a cut that reaches one ruins the fold.

**Matching rims cut nothing.** When the child mates by a lid that is the same polygon as the
host lid — same side count, same edge length — the two rims coincide and there is nothing to
cut: each form's own lid tabs already land where the other's are, so they tab together at the
rim. Slits there would run along the host's tab bases and cut them off. Such a joint shows in
the preview as a dashed outline with a centre cross, is fixed at the centre (two identical
polygons meet in exactly one way), and puts nothing on the page. Two cuboids only match when
their rectangles line up: spin 0 or 180, or 90 or 270 if one is the other turned on its side.

**Hollow shapes** connect both ways round too: a tube on a solid lid or wall, anything on a
tube's ring-shaped lid or wall, and tubes on each other.

- A tube is held by its outer *and* its inner lid tabs, so the host gets two rings of slits.
  The host itself is never opened up: a solid lid under a tube stays closed.
- On a tube's wall, only the outer wall is cut. Fold the tabs flat in the gap behind it.
- On a ring lid, every slit needs 1 mm of paper on both sides. Where one lands in the hole, or
  too close to an edge, the joint turns red with a warning. It can still be exported.
- A tube whose end goes into slits stands in them **without its donut lid** at that end: the
  lid is left off the template, and the bottom tabs of its outer and inner walls go straight
  through the slits. So the slits sit where the walls' tabs come down, the half of each edge
  the donut lid's own tabs would leave free. Detaching it brings the lid back. A joint that
  cuts nothing (matching rims and holes) keeps both lids.
- A tube on a solid lid of its own size gets slits for the inner wall only, as the outer edges
  tab together.
- Two tubes of the same outer size get **equal holes**: the attached shape takes over the host's
  inner shape, size and rotation. After that, changing either one changes the other, and so on
  through a whole stack. Both the Connect notes and the size slider's caption say so. Detaching
  or undoing the joint ends the link but leaves the sizes as they are.
- A tube's pairing marks go on its outer and inner tabs (see Pairing marks); without its donut
  lid, on the mating tabs of its outer and inner walls.
- A tube **closed at the bottom** has a whole lid there, so that end connects as a solid lid:
  anything may stand in its middle, a tube standing on its closed end needs no inner slits,
  and a closed end never shares a hole with the tube it meets.

**Cuboids** connect both ways round, to regular shapes and to each other: a cuboid can stand
on a regular shape's lid or wall, and a regular shape (or another cuboid) can stand on any of
a cuboid's lids or walls. A cuboid child cuts a rectangular slit ring, and each cuboid wall is
fitted against its own width, so a child that fits the long wall can still be refused by the
end wall until it is turned.

**Slit handedness.** The child's lid meets the host face printed side to printed side, so the
slit ring is the mirror image of the child's own tab pattern, on every face. It also turns the
same way as the child does in the 3D view. Each slit therefore sits under the half of the
edge that carries the child's tab.

Scope: uniform regular polygons, hollow or not, and cuboids. Per-edge shapes and hollow cuboids
are refused rather than mis-placed, and so are kresling walls — the strip is
sheared as a whole, which would shear a slit ring without shearing the child pushing through
it. A shape can host many children and chains nest up to 8 deep, but a shape can only hang
off one parent. Giving a shape fewer sides detaches anything mounted on a wall that no longer
exists.

Connections live for the session only, like cutouts and marker placements — the sketch has
no shape-export format to persist them into.

## Whole-surface wrap

The **Wrap** tab in Texture puts a single image over a shape's entire outer surface — bottom
lid, wall, top lid — so artwork that crosses a rim stays continuous once the piece is folded.
Strip mode can only clothe the wall; the lids are separate images, and nothing makes the
three agree at the fold.

Every point on the surface gets a coordinate. **s** runs once around the perimeter, allocated
per panel by average width, with `s = 0` on panel 0's left fold — the edge that already
carries the glue tab, so the seam lands where the join is anyway. **t** runs along the
surface, measured on the paper: 0 at the bottom lid's centre, up the wall, 1 at the top
lid's centre. The wall therefore occupies the middle band of the image and each lid gets one
end of it, mapped radially.

Applying a wrap — picking the tab, or loading an image — switches both lid textures on,
since the image has nowhere to land at either end without them. Turning a lid off afterwards
still works; the wall simply keeps its band and that cap goes unprinted.

The lid's share of `t` is its apothem, which makes `t` constant along the whole rim — the
join is exact — at the cost of a little radial stretch towards the corners. The sidebar shows
the source aspect that maps without stretching (perimeter : total run), and the cropper opens
with that as its guide box.

The top of the image lands on the top of the model, as it does in strip and per-panel mode.

Seen from outside the model the image reads left to right, so text comes out the right way
round.

At `t = 0` and `t = 1` a whole image row collapses to a point, so detail at the very top and
bottom disappears — the bargain any map projection makes at its poles. Keep the extremes of
the artwork quiet.

Scope is uniform regular prisms and frustums, hollow or not, the same line `LidFrame.pde`
draws. Kresling is refused because the strip is sheared as a whole, and per-edge and cuboid because their lids are not the regular polygons the cap mesh
walks; the tab says which of these is in the way rather than mis-mapping quietly. Split strip
works — it only changes where the halves sit on the page.

On the printed sheet the wall artwork appears upside down: turned by half a turn, not
mirrored. That is the layout, not a fault: the strip is drawn with the model's bottom rim
along the top of the page. The same goes for strip and per-panel images: once folded, the top
of the image is at the top of the model. (Before, they were printed the right way up on the
sheet and so came out upside down on the model; artwork made to work around that needs
turning back.)

`data/wrap.jpg` is generated on first run as a calibration sheet — hue around, brightness up,
a percentage grid, a red seam line down both edges and the two poles captioned. Print it and
fold it: the grid lines say where each rim and fold landed, and the two red edges must meet.

### Wrapping a whole assembly

Connected shapes together are an **assembly**. Shapes joined lid to lid with matching rims —
same side count, same edge length — can share one wrap, so artwork runs straight over the
joint. Select any shape in the assembly and turn on **Wrap the whole assembly** in the Wrap
tab. The toggle only appears when there is a matching neighbour. It puts every shape in the
assembly on Wrap with the selected shape's image,
and from then on a new image, a crop or a restore reaches all of them.

**t** now runs from the centre of one end lid, up every wall in turn, to the centre of the
other end lid. The lids buried inside a joint take no share of it and print blank. **s** is
unchanged: every shape spans the full image width, so a narrower shape squeezes the artwork
rather than cropping it, the same bargain a frustum makes. The sidebar's best-fit aspect and
the cropper's guide box describe the whole assembly, with the perimeter averaged over its height.

A wrapped joint has to sit on the panels, or the rims would not meet. Switching on, or
flipping a wrapped joint, snaps its spin to the nearest panel.
 A shape that has been turned over or spun gets its artwork turned to suit, so it
stays continuous whichever way round it is mounted.

The assembly breaks into separate wraps at any joint it cannot carry, and the tab says why: a
shape on another texture mode, a shape the wrap refuses (see above), or two shapes on one
lid. Turning the toggle off leaves each shape holding the image, wrapping alone. Assemblies
with a step in them, and shapes mounted on walls, are out of scope.

**Hollow shapes** wrap too, alone or in an assembly, and only their outside takes part: the
outer wall and the lids. A donut lid gets the same picture a whole lid would, minus the part
that falls in the hole, so the artwork runs over the rim exactly as on a solid shape; the
hole is printed the bleed smaller so a slightly-off cut still meets ink. A different inner
shape and a closed bottom both work. The inner wall keeps its own fill or texture (see
Texture on the inner wall).

## Closed at one end

A hollow shape can be closed at the bottom, like a cup. Switch on **Closed at the bottom**,
just under *Hollow shape* in Advanced shapes. The bottom then gets a whole lid, labelled
*Closed lid (bottom)*, instead of the donut lid; the top stays open. The inner wall is
unchanged: glue its bottom tabs flat onto the inside of the closed lid. The 3D view shows the
bottom closed, and the JSON file records it as `"closed_bottom": true`. To close the top
instead, build it closed at the bottom and turn it over.

## Texture on the inner wall

A hollow shape's inner wall can have a fill and images of its own. On the Texture tab, switch
**Wall** to *Inside* (the switch only shows for a hollow shape). It offers a fill colour, one
image per panel, or one strip bent round the whole inner wall; wrap is for the outside only.
The editor is laid out as the outside one: *Per Panel* and *Strip* tabs, **Restore All to
Default** / **Apply to All**, and per panel an ON/OFF switch and **Upload** / **Edit**. Edit
opens the same crop editor (move, zoom, rotate, text, marker), with the crop box shaped to the
inner panel or the whole inner strip. Roll the inner wall with its printed side towards the hole (the sheet says so above it): that
way round its tabs fall between the donut lid's hole tabs. The printed side of the inner wall
faces into the hole,
so this is what you see through the shape. Panel 1 is the left one on the sheet. A split inner
wall keeps its images across both halves. The 3D view shows it from inside. The inner fill
colour is saved in the JSON as `inner_color`; the images are not.

## Strip texture rotation

`StripRotation.pde` can turn the artwork on a bent strip (`ShapeSpec.stripRotation`). It
rotates the source bitmap rather than the texture coordinates, so the strip re-fits to the
new aspect automatically and quarter turns stay pixel-exact. Angles that are not multiples
of 90 leave transparent corners, which show as gaps on the strip. There is no UI control
for it; it stays at 0 unless code sets it.

Cropping a strip texture resets its rotation, since the crop is taken from what you see.

**The whole image always covers the whole strip.** That is the design, not a bug: the strip
stretches whatever bitmap it is given across the full perimeter. So "zooming in" on a strip
means giving it a *smaller* bitmap — crop to the region you want and that region fills the
strip. There is no separate zoom or pan.

### A note for anyone editing the texture code

`stripImg`, `stripImgSrc` and `uiStripRotation` are draw-time **globals**, and `draw()`
reloads them from a `ShapeSpec` for every shape on every frame. A global is a scratch
register with a lifetime of one shape, not somewhere an edit can be kept — anything written
only there is reverted on the next frame, silently, looking exactly like the edit having
done nothing.

Every UI path that changes the artwork must therefore go through `applyStripEdit()`, which
writes through to the selected shape. `setStripSource()` touches globals only and exists
for one caller: the default-texture load in `setParams()`, which runs with another shape's
globals loaded. `TextureSelfTest.pde` guards this by simulating a frame.

## Fiducial markers

ArUco markers for tracked prototypes. Everything that controls them is on
**Texture > Tracking**.

| Setting | What it does |
|---|---|
| Top lid markers, Bottom lid markers | Which lids of the selected shape carry markers: either, both, or neither. Set per shape; a shape with neither is untracked. The marker atlas is loaded the first time one is ticked, not at startup. |
| Start ID | First ArUco ID for the selected shape. Stored per shape. |
| Marker size (mm) | Printed size. Detection depends on this being dimensionally accurate — never scale the artwork separately. |
| Markers per side | Tiles an N x N grid onto each lid, for shapes large enough that one marker is small in frame. |
| Auto IDs | Numbers every shape and every repeat in sequence, instead of each shape starting at its own Start ID. Untracked shapes take no IDs. |
| Drag to place | Place markers by hand on the flat pattern instead of auto-placing them. Each lid keeps its own layout. |

A shape with markers on both lids numbers its top lid first: with one marker per lid, the top
lid gets the Start ID and the bottom lid the next one. Each copy of a shape takes the next
block, top then bottom. The marker grid turns with its lid when the lid is rotated.

These used to be split between the bottom bar and this tab, as two sets of controls kept in
step by a sync function. There is now one set, here.

**Defaults changed.** Start ID and marker size are declared as 48 and 20 mm, but never
reached those values: ControlP5 broadcasts a change from `setRange()` *before* the chained
`setValue()` runs, so the event handler wrote the range minimum into the global and the
`setValue(global)` that followed stored the minimum back. Markers came out at ID 0 and 5 mm.
They are now 48 and 20 mm as intended — if you have artwork calibrated against the old 5 mm
markers, set the size back by hand.

## Internal scaffolds

A tall frustum folded from paper cannot hold its own profile or carry electronics. The
scaffold is the rigid wireframe that goes inside it: a strut cage following the shell's own
edges, plus cuboid rigs for mounting components. It is 3D printed, not cut.

Open the **Scaffold** tab, turn on *Build a scaffold for this shape*, and add rigs. The frustum
itself is not on the tab — it is read off the shape, and the tab shows you what it read:

```
8 sides   ·   R bottom 20.0   ·   R top 25.0   ·   H 40.0 mm
```

Change the shape's perimeters and those numbers follow. This is the whole point of the
merge, so there is deliberately no way to type them. A cuboid shows its sizes instead:

```
Cuboid   ·   bottom 70.0 × 40.0   ·   top 50.0 × 40.0   ·   H 60.0 mm
```

### Settings

| Setting | What it does |
|---|---|
| Strut radius | Thickness of every printed strut. Also the radius of the vertex spheres. |
| Clearance | Gap between the shell and the scaffold — see below. |
| Wall flap length | The wedge taper at the top of each wall strut. Tweakable in OpenSCAD afterwards. |
| Two posts per face | Two support posts on each side of a rig instead of one, spread by *Post spacing*. |

Each rig has a width, depth and height, an X/Y/Z offset from the frustum's axis and floor,
and a yaw about its own offset point. The *Component* selector fills the first three from a
preset: M5Atom, M5Core and M5Core+Ext, standing or lying.

### Paper cutouts from rigs

*Paper cutout* on a rig picks one of its faces — Top, Front (+Y), Back (−Y), Right (+X) or
Left (−X) — to cut a window in the shell, so the component's screen or button shows through.

- **Top** cuts into the top lid, at the rig's X/Y offset and turned with it, if the rig's
  top comes up to the lid.
- **A side face** cuts into the wall panel that face looks at, if it comes up to that wall.
  The face has to look at the wall roughly square-on (within 35°).

"Comes up to" means within one strut radius + 1 mm (2 mm at the default strut radius).
The tab always shows the face's distance to the paper under *Cutout size*, whether it cuts
or not; a negative distance means the rig pokes through.

The hole is a preset square, 16 or 50 mm. *Auto* takes the larger one when the face is at
least 50 mm across, else the smaller. On the flat pattern the cutout is blue with its rig's
number, and red when it runs over a fold line or the lid's edge — it is still cut, so move
the rig or pick the smaller size. Rig cutouts are placed automatically and cannot be dragged;
move the rig instead. In the 3D view they show in every style — as holes in the **Scaffold**
style, as dark openings on the textured casing.

### Snap-fit rigs

*Hold* on a rig picks how it holds its component: **Posts**, as above, or **Snap-fit**. A
snap-fit rig clamps the component, so it cannot lift out when the shell is turned over:

- **Corner walls.** An L-shaped wall around each corner (1.2 mm thick, 4 mm arms) stands on
  the bed and rises 2 mm past the component's bottom, so it cannot slide. A 45° sloped shelf,
  1.5 mm deep, on the inside of each wall is the ledge it rests on. The underside stays open for wires.
- **Two beams**, centred on the component's **long** sides. They spread as it is pushed in
  from above, and their hooks spring back over its top edge. A rig deeper than it is wide
  gets its beams on its X sides instead; equal sides put them on Y.
- **A floor bar** joins the two beams under the component. The beams start on that bar, not
  on the ledges, so even a short component gets a beam long enough to bend.

The component sits exactly where a post rig would put it, so switching *Hold* moves nothing.

**Beam thickness is sized for you.** The beams are printed upright, so they bend across the
layer lines, which is the weak direction. Each rig gets the thickest beam whose bending strain
(1.5 × thickness × overlap / length²) stays within 80% of *Allowed strain*, between 1.2 and
3 mm. The tab shows what it chose:

```
Beams 3.0 mm thick (sized automatically)   ·   35.5 mm long   ·   0.36% strain   ·   on the ±Y sides
```

| Setting | What it does |
|---|---|
| Hook overlap | How far each hook reaches over the component's top edge. More holds harder and bends the beam further. |
| Fit clearance | Gap between the component and the beams, ledges and lips, per side. Start at 0.2 mm, then use the coupon. |
| Hook clamp | The hooks' angled undersides meet the component's top edge this far below the top, so the seated component keeps the beams slightly bent and is pressed onto its ledges: no rattle. 0.1 mm by default; raise it if the component still moves. A 90° return face sits flush instead. |
| Return angle | The hook's underside, from vertical. 90° locks the component in; 45° lets a firm pull take it out. |
| Lead-in angle | The hook's top face, from vertical. Lower makes it easier to push in. |
| Beam width | Along the component's side. |
| Allowed strain | 1.2% suits PLA printed upright. PETG takes about 2–3%. |
| Corner lip height | Height of the corner lips above the ledges. |

These are shared by every snap-fit rig on the shape, because they describe the material
and the printer, not one component.

The tab warns, in orange, when a rig:

- sits too low for its ledges (raise *Offset Z*);
- has hooks that reach above the scaffold's top and would touch the lid paper;
- has beams too short to bend even at 1.2 mm;
- has a paper cutout on a face with a beam, which would show through the window.

**Prints without support.** Print the scaffold upright, floor on the bed. Nothing in a
snap-fit rig overhangs more than 45°: the floor bar, beams and corner walls start on the
bed, the ledges and beam fillets slope at 45°, and so does the hook's underside at the
default return angle. A return angle above 45° is allowed but flagged, because the hook's
underside then droops without support. The self-test checks every face of every snap part.
A rig sitting low gets shallower ledges (a 45° slope needs as much height as it reaches in),
and is flagged when they would be less than half their full depth.

**Test coupon.** *Export a test coupon for this rig* writes a `.scad` with the selected rig on
its own, without the cage, three times: fit 0.1, 0.2 and 0.3 mm, left to right. Print it,
push the board into each, and set *Fit clearance* to the one that clicks in without
rattling.

The `.scad` calls `rigSnapFit()` from `data/template_frame.txt`. `SnapFit.pde` does the same
arithmetic for the preview and the checks, so a change to one must go into the other.

### Seeing it in 3D

The switch in the 3D view's bottom-right corner picks what you see:

| Style | Shows |
|---|---|
| Textured | The casing as it will look, with fills and textures. Rig cutouts show as dark openings. No scaffold. |
| Overlay | The textured casing with the scaffold drawn through it. |
| Scaffold | The casing as see-through plain paper, the rig cutouts as holes, and the scaffold inside. |
| Wireframe | Edges only, to see how the shapes sit together. Rig cutouts show as outlines. |

Turning on *Build a scaffold* switches to Scaffold; the *Show scaffolds in the 3D view*
toggle on the Scaffold tab is the same switch. Wireframe used to be a button in the top bar.

### Clearance

**Set this from your own measurements before you print anything.** It is the one number the
merge could not derive, and the default of 0.4 mm is a starting guess, not a measurement.

FrustumSupport had no clearance setting: its radii were typed, so the slop between nominal
and folded paper was absorbed by typing a slightly smaller number. Derived radii leave
nowhere to do that, so the allowance has to be explicit. Fold a shell, measure it against
what the Shape tab says it should be, and set the difference here.

### Where the struts land

The wall struts are placed in the shell's **folded corners**, not in the middle of its
facets. This needs a rotation of `-90 - 180/n` degrees applied to the OpenSCAD vertex ring,
because the cut pattern and the OpenSCAD module use different conventions for where vertex
zero sits. It is written into every export as `phase` and is visible in the 3D preview: the
red vertex spheres sit on the shell's corners.

This is invisible at `n = 4` and obvious at `n = 3` and `n = 5`. If you edit
`data/template_frame.txt`, leave `phase` alone.

### Scope

Scaffolds are built for uniform regular frustums and for cuboids. Per-edge and hollow
shapes are refused with a note on the tab rather than given a scaffold that cannot seat.

A cuboid's scaffold is written with `boxCage()` instead of `frustumCage()`: it takes the
lengths and widths, not radii, and needs no `phase`. The clearance comes off each wall
square-on, so a 70 × 40 mm shell at 0.4 mm gets a 69.2 × 39.2 mm cage. Rig cutouts work on
a cuboid's top lid and on all four walls; each wall is checked against its own width.

A cuboid that changes size from bottom to top has its wall panels drawn a little taller than
its real walls: the panel height adds the change in perimeter to the wall's own lean. This
is older than cuboid scaffolds. The cutouts follow the panels as drawn, so they land in
the right place on the paper, but the folded shell stands slightly taller than the scaffold.

A shape connected to another gets its own scaffold, posed correctly in the preview, and its
own `.scad`. Scaffolds of connected shapes are not joined into one print.

### Checking the geometry

`FrameSelfTest.pde` holds the regression checks: the perimeter↔radius round trip, the
strut ring against the shell's own 3D polygon at seven vertex counts, parity with
FrustumSupport's defaults, the written `.scad` itself, and the Scaffold tab's click targets
against the rows it drew. Flip `FRAME_SELFTEST` to `true` and run the sketch; it prints a
pass/fail table and exits. 234 checks at the time of writing, snap-fit rigs among them, including rig cutouts
projected through the lid and wall frames onto the rig's own face, and the same for cuboids:
cage corners on the shell's, the `boxCage()` call, cutouts on each wall, and the Cuboid toggle.

The `.scad` check includes an assertion that no number was written with a decimal comma.
Processing's `nf()` formats through the machine's locale, so on a Dutch, German or French
machine it would emit `19,1` and produce a file OpenSCAD cannot parse. `scadNum()` pins
`Locale.US`; the test makes sure it stays pinned.

## Troubleshooting

| Symptom | Fix |
|---|---|
| Texture seams visible | Raise tessellation density to 16; prefer power-of-2 image dimensions |
| Polygon will not close | Enable *Lock Strip Length* |
| Export fails | Check `output/` exists and the console for errors |
| Print and cut misaligned | Print with no scaling ("actual size"); check the cutter uses mm |
| Textures look wrong | Delete the generated placeholders in `data/` and re-run to regenerate |
| Markers suddenly bigger than before | Intended — they were 5mm through a bug; set the size on Texture > Tracking |
| Strip edits seem to do nothing | Fixed — edits must go through `applyStripEdit()`; run `TEXTURE_SELFTEST` |
| Strip shows the whole image however you crop | By design: crop smaller, the crop fills the strip |
| Scaffold will not drop into the shell | Increase *Clearance*; measure a folded shell rather than guessing |
| Scaffold rattles inside the shell | Decrease *Clearance* |
| Struts sit mid-facet, not in the corners | `phase` has been edited out of `data/template_frame.txt` |
| No `.scad` in `output/` | The shape is out of scope, or *Build a scaffold* is off — check the Scaffold tab for the reason |
| Fewer `.scad` files than shapes | The Scaffold tab's export list gives the reason for each shape; identical scaffolds share one file |
| OpenSCAD reports a parse error | Check for decimal commas; run `FRAME_SELFTEST` |
| Wrap artwork stretched | Crop it to the aspect the Wrap tab names, or re-export the source at that shape |
| Wrap tab refuses the shape | Kresling, cuboid and per-edge are out of scope — use Strip or Per Panel |
| No "Wrap the whole assembly" toggle | The rims do not match, or the joint is on a wall — it needs the same side count and edge length, lid to lid |
