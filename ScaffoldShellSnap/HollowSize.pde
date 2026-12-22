//----------------------------------------------------------------------
// HOLLOWSIZE.PDE - How big the inner wall of a hollow shape is
//
// The inner wall is sized in one of two ways, chosen per shape:
//   - WALL THICKNESS: the gap between the two walls, and the inner size follows;
//   - INNER DIAMETER: the size of the inner shape, and the gap follows.
// Both work with the outer polygon's own number of sides and with a different inner shape.
// The gap is the same at the top and the bottom, so a frustum's inner wall leans like its
// outer one; the inner diameter is the one at the TOP. "Diameter" means what it does for the
// outer shape in the sidebar: corner to corner, or the side length for a square.
//
// Everything that draws the inner shape (strip, donut lids, 3D) asks innerEdgePx(), and
// everything that needs the gap (fold lines, tab depths) reads wallThickness_px, which
// setParams() takes from hollowWallMM(). So the parts always fit each other.
//
// What the gap measures:
//   - same polygon: corner to corner, as it always was (calculateInsetEdges does the same);
//   - different inner shape: the narrowest spot between the two walls, the inner shape's
//     rotation included. Anywhere else there is more room.
//
// Per-edge shapes and cuboids have no single diameter and no different inner shape: they
// always use the wall thickness (calculateInsetEdges).
//----------------------------------------------------------------------

boolean innerSizeByDiameter = false;   // false = wall thickness, true = inner diameter
float   innerDiameterMM     = 20;

final float HOLLOW_MIN_WALL_MM   = 1.0;   // the thickness slider's lower end
final float HOLLOW_MAX_WALL_PART = 0.8;   // the gap takes at most this part of the radius

// Room between the outer wall's strip and the inner wall's on the page. In mm, not px: the
// print, texture and cut layers are drawn at different scales, and everything below the strip
// (the lids too) is placed from here. Everything that needs it calls innerWallTopPx().
final float HOLLOW_STRIP_GAP_MM    = 50 / 2.8346;    // the size it has always had on screen
final float HOLLOW_PEREDGE_ROOM_MM = 100 / 2.8346;   // per-edge strips: allowance for their bend

// Where the inner wall's strip starts below the outer one's, before the user's own offset.
// The gap was made for 10 mm tabs; longer ones push the inner wall down by what they add.
float innerWallTopPx(boolean perEdge) {
  float longTabs = max(0, tabDepth_px - 10 * MM_current);
  if (perEdge) return cylinderH_px + (HOLLOW_PEREDGE_ROOM_MM + HOLLOW_STRIP_GAP_MM) * MM_current + longTabs;
  return cylinderH_px + abs((cellTopL_px - cellBaseL_px) / (2.0 * tan(PI / max(3, nSides)))) * 2
       + HOLLOW_STRIP_GAP_MM * MM_current + longTabs;
}

boolean hollowSizeUniform() { return !perEdgeMode && !cuboidMode; }

// True when the inner wall really is a different polygon.
boolean innerShapeOn() { return hollowMode && enableInnerShape && hollowSizeUniform(); }

int innerSideCount() { return innerShapeOn() ? nSidesInner : nSides; }

// Centre to corner <-> the sidebar's diameter.
float radiusFromDiameter(float d, int n) { return n == 4 ? d / sqrt(2) : d / 2; }
float diameterFromRadius(float r, int n) { return n == 4 ? r * sqrt(2) : r * 2; }

float outerCornerRadiusMM(boolean top) {
  return (top ? cylinder.x : cylinder.y) / nSides / (2 * sin(PI / nSides));
}

// How far the inner polygon reaches toward the nearest outer wall, as a fraction of its own
// corner radius. Outer wall i faces -90 + i * 360/n; inner corners start half a step before
// -90, as drawPolygonLidHollow() and getPolygonVerticesInner() place them.
float innerReach(int nOuter, int nIn, float rotDeg) {
  float best = -1;
  for (int i = 0; i < nOuter; i++) {
    for (int j = 0; j < nIn; j++) {
      best = max(best, cos(radians(i * 360.0 / nOuter - ((j - 0.5) * 360.0 / nIn + rotDeg))));
    }
  }
  return best;
}

// The room the gap and the inner shape share at one end: gap = room - radius * reach.
float hollowRoomMM(boolean top) {
  float r = outerCornerRadiusMM(top);
  return innerShapeOn() ? r * cos(PI / nSides) : r;
}
float hollowReach() {
  return innerShapeOn() ? innerReach(nSides, nSidesInner, innerShapeRotation) : 1;
}

// The gap as asked for, before it is limited to what fits.
float requestedWallMM() {
  if (!innerSizeByDiameter || !hollowSizeUniform()) return wallThickness;
  return hollowRoomMM(true) - radiusFromDiameter(innerDiameterMM, innerSideCount()) * hollowReach();
}

// The gap that is used.
float hollowWallMM() {
  if (!hollowSizeUniform()) return wallThickness;
  float most = min(hollowRoomMM(true), hollowRoomMM(false)) * HOLLOW_MAX_WALL_PART;
  return min(max(requestedWallMM(), HOLLOW_MIN_WALL_MM), most);
}

float innerCornerRadiusMM(boolean top) {
  return (hollowRoomMM(top) - hollowWallMM()) / hollowReach();
}

float innerEdgePx(boolean top) {
  return 2 * innerCornerRadiusMM(top) * sin(PI / innerSideCount()) * MM_current;
}

float effectiveInnerDiameterMM() {
  return diameterFromRadius(innerCornerRadiusMM(true), innerSideCount());
}

// False when the size asked for does not fit and was limited.
boolean hollowSizeFits() { return abs(requestedWallMM() - hollowWallMM()) < 0.005; }

// ---------------------------------------------------------------------------
// Sidebar
// ---------------------------------------------------------------------------

// Switches between the two measures, keeping the inner shape the size it is now.
void setInnerSizeByDiameter(boolean on) {
  if (on == innerSizeByDiameter) return;
  float d = effectiveInnerDiameterMM(), t = hollowWallMM();
  innerSizeByDiameter = on;
  if (on) innerDiameterMM = d;
  else    wallThickness = constrain(t, 1, 20);
}

// A hollow shape can be closed at the bottom: that end gets a whole lid instead of a ring, and
// the inner wall's bottom tabs are glued flat onto the inside of it. Everything that draws or
// connects a lid asks this rather than hollowMode, so the closed end is a solid lid to all of it.
boolean lidIsRing(boolean isTop) { return hollowMode && (isTop || !hollowClosedBottom); }
boolean lidIsRing(ShapeSpec s, boolean isTop) {
  return s != null && s.hollowMode && (isTop || !s.hollowClosedBottom);
}

void updateHollowControlsVisible(boolean shown) {
  boolean on = shown && hollowMode;
  if (tClosedBottom     != null) tClosedBottom.setVisible(on);
  boolean byDiameter = innerSizeByDiameter && hollowSizeUniform();
  if (tInnerByDiameter  != null) tInnerByDiameter.setVisible(on && hollowSizeUniform());
  if (sWallThickness    != null) sWallThickness.setVisible(on && !byDiameter);
  if (sInnerDiameter    != null) sInnerDiameter.setVisible(on && byDiameter);
  if (tEnableInnerShape != null) tEnableInnerShape.setVisible(on && hollowSizeUniform());
  if (sInnerSides       != null) sInnerSides.setVisible(on && innerShapeOn());
  if (sInnerRotation    != null) sInnerRotation.setVisible(on && innerShapeOn());
}

// The slider's caption says what the other measure comes to, and when a size was limited.
// Called every frame from draw(), as any size slider can change it.
void updateHollowCaptions() {
  if (!hollowMode || sWallThickness == null || sInnerDiameter == null) return;
  String limited = hollowSizeFits() ? "" : "  (LIMITED TO FIT)";
  String wall = nf(hollowWallMM(), 0, 1), inner = nf(effectiveInnerDiameterMM(), 0, 1);
  // Kept equal to a connected shape's (HollowJoint.pde). There is no room to say both.
  String linked = limited.isEmpty() ? linkedHoleCaption() : "";
  sWallThickness.getCaptionLabel().setText(!hollowSizeUniform() ? "Wall thickness (mm)"
    : (linked.isEmpty() ? "Wall thickness (mm), inner diameter " : "Wall (mm), inner diameter ") + inner + limited + linked);
  sInnerDiameter.getCaptionLabel().setText("Inner diameter (mm), wall " + wall + limited + linked);
}
