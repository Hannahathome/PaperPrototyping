// WRAPFRAME.PDE - Canonical whole-surface texture frame
//
// One frame, three projections. TEX_WRAP_FULL puts a SINGLE image over a shape's entire
// outer surface - bottom lid, side wall, top lid - so artwork crossing a rim stays
// continuous when the piece is folded. The flat pattern, the 3D preview and the PDF export
// all read the coordinates below and nothing else, which is what stops them drifting apart.
// Same arrangement as LidFrame.pde and SidePanelFrame.pde; see those for the house style.
//
// SURFACE COORDINATES
//
//   s  0..1   once around the perimeter. Allocated per panel in proportion to the panel's
//             AVERAGE width, (top + bottom) / 2, then linear inside the panel. Panel 0's
//             left fold is s = 0 - that edge already carries the glue tab, so the seam
//             lands where the join is anyway.
//
//   t  0..1   arc length along the surface, measured ON THE PAPER: 0 at the bottom lid's
//             centre, up over the wall, 1 at the top lid's centre. The wall therefore uses
//             cylinderH_px (the SLANT height) and not cylinderVertH_px - the texture is
//             printed on the panel, and the panel is the slant.
//
//              t=1     top lid centre
//              t=tTop  top rim      <- fold. Artwork must not break here.
//              t=tBot  bottom rim   <- fold. Artwork must not break here.
//              t=0     bottom lid centre
//
// WHY THE CAPS USE THE APOTHEM
//
// A cap's rim is a polygon, so the distance from centre to rim varies between an edge
// midpoint (the apothem) and a corner (the circumradius). The t budget takes the APOTHEM,
// and inside the cap t runs linearly along the radial ray out to whatever the rim actually
// is at that s. That makes t CONSTANT along the whole rim - the join is exact - at the cost
// of a little radial stretch towards the corners. Continuity at the fold is the thing worth
// buying; nobody can see a few percent of radial stretch.
//
// At t = 0 and t = 1 a whole image row collapses to a point. That pinch is inherent to
// wrapping a rectangle onto a closed surface, the same bargain a globe makes at its poles.
//
// IMAGE ORIENTATION
//
// The top of the image lands on the top of the model: v = (1 - t) * img.height.
//
// Strip and per-panel images now take the same half turn (SIDE_TEXTURE_HALF_TURN in
// textures_triangles.pde); they used to land with the image's top on the BOTTOM rim.
//
// Across, the image reads left to right when the model is seen from OUTSIDE, so text comes
// out the right way round: u = (1 - s) * img.width. Both axes are reversed, and that is the
// point. Reversing only v would print a mirror image, which no amount of turning the model
// can undo; reversing both is a half turn, which is all the printed sheet needs, since the
// strip is laid out with the model's bottom rim along the top of the page. s itself still
// runs with the panels - only the step into the image reverses it.
//
// SCOPE
//
// Uniform regular prisms and frustums only, matching lidFrameAvailable(); kresling is out
// because the strip is sheared as a whole, per-edge and cuboid because their lids are not the
// regular polygons the cap mesh walks. wrapFrameAvailable() refuses rather than mis-map.
//
// Hollow shapes are in. Only the OUTSIDE takes part: the outer wall and the lids. A donut lid
// keeps a whole lid's t budget (rim to centre), so nothing about the wall or the rims changes
// with the hole; the part of the picture that would fall in the hole is cut away with it
// (drawWrapRing in textures_wrap.pde). The inner wall keeps its own texture (InnerTexture.pde).
//
// A stack of connected shapes can share one wrap: WrapChain.pde extends s and t across the
// joints, and the functions below answer for the loaded shape's part of the chain.

// ---------------------------------------------------------------------------
// State (per shape, mirrored through ShapeSpec like the other texture fields)
// ---------------------------------------------------------------------------

PImage wrapImg = null;          // the image wrapped over the whole surface
PImage originalWrapImg = null;  // pre-crop original, for the cropper's Reset

// ---------------------------------------------------------------------------
// Availability
// ---------------------------------------------------------------------------

boolean wrapFrameAvailable() {
  return !perEdgeMode && !cuboidMode && !kreslingMode && nSides >= 3;
}

// True when wrap mode is selected AND able to draw. Every draw site tests this.
boolean wrapActive() {
  return sideTextureMode == TEX_WRAP_FULL && wrapImg != null && wrapFrameAvailable();
}

// Why the current shape cannot be wrapped, for the sidebar to show. "" when it can.
String wrapUnavailableReason() {
  if (perEdgeMode) return "Per-edge mode";
  if (cuboidMode)  return "Cuboid mode";
  if (kreslingMode) return "Kresling folds";
  if (nSides < 3)  return "Needs 3+ sides";
  return "";
}

// ---------------------------------------------------------------------------
// s - around the perimeter
// ---------------------------------------------------------------------------

// Panel boundaries in s: n+1 values from 0 to 1, so panel i spans [out[i], out[i+1]].
// THE single allocation - the flat pattern, the 3D wall and both caps all read this, which
// is what keeps them from disagreeing. Written to handle variable edge widths even though
// wrapFrameAvailable() currently refuses them, so per-edge support is a scope change here
// and not a rewrite.
float[] wrapPanelSpansS() {
  int n = max(3, nSides);
  boolean variable = (perEdgeMode || cuboidMode) && edgeTop_px != null && edgeBot_px != null;

  float[] w = new float[n];
  float sum = 0;
  for (int i = 0; i < n; i++) {
    float t = (variable && i < edgeTop_px.length) ? edgeTop_px[i] : cellTopL_px;
    float b = (variable && i < edgeBot_px.length) ? edgeBot_px[i] : cellBaseL_px;
    w[i] = 0.5 * (max(0.001, t) + max(0.001, b));
    sum += w[i];
  }
  if (sum <= 0) sum = 1;

  float[] out = new float[n + 1];
  float acc = 0;
  for (int i = 0; i < n; i++) {
    out[i] = acc / sum;
    acc += w[i];
  }
  out[n] = 1;
  return out;
}

// s at each end of each panel: {left[], right[]}, n values each. What the renderers read.
// Alone, a panel's right is the next panel's left. In a chain (WrapChain.pde) a panel can run
// backwards, and the panel holding the image's edge does not have to be panel 0.
float[][] wrapPanelEndsS() {
  int n = max(3, nSides);
  WrapSegment seg = wrapSegmentLoaded();
  if (seg != null) return wrapSegmentPanelEndsS(seg, n);

  float[] span = wrapPanelSpansS();
  float[][] out = new float[2][n];
  for (int i = 0; i < n; i++) {
    out[0][i] = span[i];
    out[1][i] = span[i + 1];
  }
  return out;
}

// Total perimeter (px) under the same average-width measure s is allocated by.
float wrapPerimeterPx() {
  WrapChain chain = wrapChainLoaded();
  if (chain != null) return chain.perimMM * MM_current;
  int n = max(3, nSides);
  boolean variable = (perEdgeMode || cuboidMode) && edgeTop_px != null && edgeBot_px != null;
  float sum = 0;
  for (int i = 0; i < n; i++) {
    float t = (variable && i < edgeTop_px.length) ? edgeTop_px[i] : cellTopL_px;
    float b = (variable && i < edgeBot_px.length) ? edgeBot_px[i] : cellBaseL_px;
    sum += 0.5 * (max(0.001, t) + max(0.001, b));
  }
  return sum;
}

// ---------------------------------------------------------------------------
// t - along the surface
// ---------------------------------------------------------------------------

// Total run of t, in px: bottom apothem + slant height + top apothem.
float wrapSurfaceRunPx() {
  WrapChain chain = wrapChainLoaded();
  if (chain != null) return chain.runMM * MM_current;
  return lidApothemPx(false) + cylinderH_px + lidApothemPx(true);
}

float wrapTBottomRim() {
  WrapSegment seg = wrapSegmentLoaded();
  if (seg != null) return seg.tBotRim;
  float run = wrapSurfaceRunPx();
  return run <= 0 ? 0 : lidApothemPx(false) / run;
}

float wrapTTopRim() {
  WrapSegment seg = wrapSegmentLoaded();
  if (seg != null) return seg.tTopRim;
  float run = wrapSurfaceRunPx();
  return run <= 0 ? 1 : (lidApothemPx(false) + cylinderH_px) / run;
}

// t at a lid's centre.
float wrapTPole(boolean isTop) {
  WrapSegment seg = wrapSegmentLoaded();
  if (seg != null) return isTop ? seg.tTopPole : seg.tBotPole;
  return isTop ? 1.0 : 0.0;
}

// A lid buried inside a joint gets no artwork: nobody will see it, and it has no t budget.
boolean wrapCapHidden(boolean isTop) {
  WrapSegment seg = wrapSegmentLoaded();
  return seg != null && (isTop ? seg.topHidden : seg.botHidden);
}

// ---------------------------------------------------------------------------
// Projection into the image
// ---------------------------------------------------------------------------

// t -> vertical position in the image, as a 0..1 fraction. Top of the image is the top of
// the model; see IMAGE ORIENTATION above.
float wrapImgVFrac(float t) {
  return 1.0 - t;
}

// s -> horizontal position in the image, as a 0..1 fraction. Reads left to right from
// outside the model; see IMAGE ORIENTATION above.
float wrapImgUFrac(float s) {
  return 1.0 - s;
}

// wrapPanelEndsS(), as image columns: {left[], right[]} in 0..1 fractions of image width.
float[][] wrapPanelEndsU() {
  float[][] s = wrapPanelEndsS();
  float[][] out = new float[2][s[0].length];
  for (int i = 0; i < s[0].length; i++) {
    out[0][i] = wrapImgUFrac(s[0][i]);
    out[1][i] = wrapImgUFrac(s[1][i]);
  }
  return out;
}

// (s, t) -> IMAGE-mode texture coordinates for img.
PVector wrapUV(float s, float t, PImage img) {
  if (img == null) return new PVector(0, 0);
  return new PVector(wrapImgUFrac(s) * img.width, wrapImgVFrac(t) * img.height);
}

// The source aspect that maps onto the surface without stretching: perimeter : surface run.
// Shown in the sidebar and used as the cropper's guide box.
float wrapIdealAspect() {
  float run = wrapSurfaceRunPx();
  return run <= 0 ? 1 : wrapPerimeterPx() / run;
}

// ---------------------------------------------------------------------------
// Cap geometry
// ---------------------------------------------------------------------------

// A lid's vertices (px) about its centroid, in the lid's own plane. Same phase as
// lidPolygonLocalMM(): edge i runs from vertex i to vertex i+1, and edge 0's midpoint sits
// at (0, -apothem), which is where drawPolygonLid() puts it. Getting this phase right is
// the whole game - the mesh has to sit on the outline it is printed inside.
PVector[] wrapCapVertsPx(boolean isTop) {
  int n = max(3, nSides);
  float r  = lidCircumradiusPx(isTop);
  float aI = TWO_PI / n;
  float a0 = -HALF_PI - aI / 2.0;
  PVector[] out = new PVector[n];
  for (int i = 0; i < n; i++) {
    float a = a0 + i * aI;
    out[i] = new PVector(cos(a) * r, sin(a) * r);
  }
  return out;
}
