# ScaffoldShellFigures

A figure tool, not a fabrication tool. It draws a frustum **shell** and the 3D-printed
**scaffold** that goes inside it, as [ScaffoldShell](../ScaffoldShell/) builds them, in three
panels side by side:

| Panel | Shows |
|---|---|
| a, Shell | the closed paper shell on its own (opaque) |
| b, Scaffold | the strut cage and the component rigs, with each component as a translucent blue-outlined box |
| c, Shell + scaffold | the scaffold seen through a see-through shell |

All three use one camera, so they always face the same way. Nothing is cut or printed: the
only output is PNG, for papers and slides.

## Running

Open `ScaffoldShellFigures.pde` in Processing 4.3+ and press Run.
Requires the **ControlP5** library. It reads no files.

## Controls

| Input | Does |
|---|---|
| Left-drag on a panel | orbit (all panels) |
| Right-drag / Shift-drag | pan |
| Mouse wheel | zoom |
| `R` | reset the view |
| `O` | toggle orthographic / perspective |
| `D` | toggle the dimensions overlay |
| `H` | hide or show the sidebar, so the panels fill the window |
| `S` | save PNG |

The sidebar has these sections:

- **Shell:** sides, top and bottom diameter, height, the top and bottom lids, and
  the two sets of **inner flaps** (strip and lid) with their depth (see below).
- **Scaffold:** strut radius, clearance, wall flap length (ScaffoldShell's
  `wall_flap_length_mm`, default 8), two posts per rig face with their spacing, and
  **Half-sections in blue**, which colours the flat cut face of each wall strut's top
  (the wedge flap, where the strut is shaved down to half) so it stands out.
- **Component rigs:** add or remove up to 4 rigs, `<` `>` to pick one, a **Preset** button
  that cycles through ScaffoldShell's M5Atom / M5Core footprints, a **Hold** button that
  switches the selected rig between *Posts* and *Snap-fit* (see below), and size, offset
  and rotation.
- **View:** overlay opacity (the shell in panel c; panel a is always opaque), edge weight,
  orthographic, panel letters, and **Dimensions** (see below).
- **Export:** PNG scale (1–6×) and transparent background.

Diameters are **circumscribed** diameters (2 × centre-to-corner). ScaffoldShell's own
"diameter" field agrees, except for 4-sided shapes, where it reports the side length.

## Inner flaps

The shell has two sets of inner flaps, as in ScaffoldShell's templates. Each has its own
toggle:

- **Strip flaps:** on the wall strip, one on each panel's bottom and top edge, folded flat
  inward so they sit under the lids.
- **Lid flaps:** on the lids, one on each lid edge, folded so they lie flat against the
  inside of the walls.

All flaps have the template shape: half their edge wide, a short straight neck, then angled
sides toward the tip. Lid flaps are straight for only 0.2 of their depth, so they are clearly
angled; strip flaps are straight for 0.8 of it, so only their corners are cut off.
On every edge the strip's flap and the lid's flap take
the two different halves. Seen upright from outside, the bottom edge has the strip flap on
the left and the lid flap on the right; the top edge has them the other way round.
**Flap depth** defaults to ScaffoldShell's 10 mm and is clamped as there: at most half of
either edge, and half the panel's slant height.

The flaps are grey, a step darker than the paper, with dark-grey outlines like the shell.
**Colour flaps** tells the two sets apart instead. The strip is blue: its flaps, their
outlines and the shell's wall edges. The lids are orange: their flaps, outlines and the rims
of the lids that are shown. A rim whose lid is hidden takes the strip's blue. In panel c they show through the see-through shell, and take the **Overlay opacity** like the shell does: faces only, with the outlines kept solid. In panel a they are inside the
closed shell, so turn a lid off to see them. Outlines would show through opaque paper, so
panel a leaves out outlines under a lid that is shown, and draws lid-flap outlines only
while a lid is off.

## Snap-fit rigs

Each rig is held either by **posts** (ScaffoldShell's rig) or by a **snap-fit**
(ScaffoldShellSnap's rig); the **Hold** button switches the selected rig. A snap-fit rig
has:

- a floor bar under the component;
- two flexing beams on its long sides, with hooks that click over its top edge;
- four L-shaped corner walls with 45° ledges the component rests on;
- a floor ring with a sphere at each corner;
- a link to the cage's axis.

It gets no extra support structures. Every part is sheared off flat at the shell's inner
wall, as the exported .scad does, so a rig pushed to the edge does not poke through the
paper. The snap settings (beam thickness range, hook overlap and angles, fit, allowed strain)
are ScaffoldShellSnap's defaults; they are fixed here, in `SnapSpec` in `SnapFit.pde`. When a
rig cannot work (for example, beams too short for the allowed strain, hooks above the
scaffold top, or a rig too low for its ledges), a red warning names it on screen.

## Dimensions overlay

**Dimensions** (or `D`) labels each panel with the numbers behind it, drawn like a technical
drawing:

| Panel | Shows |
|---|---|
| a, Shell | height, top and bottom diameter as dimension lines; number of sides |
| b, Scaffold | each component's size (and preset name) on a leader; strut radius, wall flap and clearance |
| c, Shell + scaffold | the shell's dimension lines, the component labels, number of sides and clearance |

The lines follow the model as you orbit: each one is placed on the model, then pushed out
until it clears the shell's outline, so it never runs across the shape. The height sits on
the corner furthest to the right, and each diameter runs corner to corner along the
direction that looks most level. Values without a line to sit on are listed in the bottom
left of the panel. Numbers always use a decimal point, whatever the computer's language.

When it is on, the overlay is part of every exported PNG, including the single-panel files.

## Export

**Save PNG** draws the panels again off-screen at *PNG scale* × the on-screen size, with
the same camera, so the file frames exactly what you see. Written to `output/` (gitignored):

| File | Contents |
|---|---|
| `figure_<stamp>.png` | the three panels side by side, with letter tags if *Panel letters* is on |
| `figure_<stamp>_shell.png` | panel a alone, no tag |
| `figure_<stamp>_scaffold.png` | panel b alone, no tag |
| `figure_<stamp>_assembly.png` | panel c alone, no tag |

The single-panel files are for laying the figure out yourself (LaTeX subfigures, Illustrator).
The red warnings shown on screen are never included in an export.
To change the aspect ratio of a figure, resize the window or hide the sidebar (`H`) before
saving.

## Look

Matches the paper's folding figures: white background, light-grey paper faces with flat
shading (walls facing you near-white, the lid and turned-away walls a step darker), thin
dark-grey edges, blue as the single accent (component boxes), and a dark letter tag on a
thin rule under each panel. The controls follow `TEI27Software/SlidingFrustumBoxCP5`. Every
colour and light level is a constant at the top of `ScaffoldShellFigures.pde`.

## Relationship to ScaffoldShell

The scaffold geometry in `Geometry.pde` is a **copy** of `buildFrameGeometry()` and
`buildRigGeometry()` from [ScaffoldShell/Frame.pde](../ScaffoldShell/Frame.pde), including
its clearance and strut-radius insets and its rotational phase. So a figure shows the scaffold
ScaffoldShell would export for the same numbers.

The solid shapes follow the exported OpenSCAD (`ScaffoldShell/data/template_frame.txt`,
`template_helper.txt` and the assembly in `FrameSCAD.pde`), checked against an OpenSCAD
render of the same frame:

- **Flat, level tops.** Each wall strut runs one radius past its corner, has a wedge flap
  shaved off one side over its top `flap_length` (`_local_draw_half_edge()`), and is then
  cut by the top trimming slice along one horizontal plane. So all wall-strut tops end
  flat and at the same height, which is what the lid sits on. A rig post that reaches
  that plane is cut by it too.
- **The taper faces the lid flap (differs from the .scad).** The wedge makes room for the
  top lid's flap that folds down beside the strut, so here it is always on that flap's side.
  The exported .scad only does this when the shell widens upward. When the shell narrows
  upward its tapers are on the opposite side, and on a straight prism they all face the same
  direction.
- Every other strut is a plain `cylinder()` with flat ends. The only spheres are at the
  bottom cage corners and at each rig post's base.

**If the strut layout changes in Frame.pde, or the strut shapes or the trim change in
the OpenSCAD templates or FrameSCAD.pde, update Geometry.pde too.** Likewise, `SnapFit.pde` copies
`ScaffoldShellSnap/SnapFit.pde` (plus the ring-corner spheres of `rigSnapFit()` in its
`template_frame.txt`), and the inner flaps copy the tab sizes in ScaffoldShell's
`Param.pde` / `api.pde`.

**Orientation:** figures show the printed part as it is. ScaffoldShell's 3D preview maps
frame space to the screen as `(x, -z, y)`, which on Processing's y-down screen is the
**mirror image**. This doesn't matter for a symmetric cage, but it swaps the side of each
wedge flap and the position of an off-centre rig. This tool uses `(x, -z, -y)` instead.

Scope: uniform regular frustums (and prisms, with equal diameters), the same shells
ScaffoldShell can give a scaffold.

## Files

| File | Responsible for |
|---|---|
| `ScaffoldShellFigures.pde` | settings, palette, panel layout, draw loop, keys |
| `Geometry.pde` | shell vertices and inner flaps; scaffold geometry ported from ScaffoldShell |
| `SnapFit.pde` | snap-fit rigs, ported from ScaffoldShellSnap, and their shearing at the shell wall |
| `Camera.pde` | the shared orbit / pan / zoom camera and its mouse handling |
| `Render.pde` | drawing shell, struts and component boxes into a panel |
| `Dimensions.pde` | the dimensions overlay: dimension lines, component labels and the legend |
| `UI.pde` | ControlP5 sidebar and its events |
| `Export.pde` | high-resolution PNG export |
