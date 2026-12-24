// LIDFRAME.PDE - Canonical lid coordinate frame
//
// One frame, two projections. Everything that places something ON a lid -- in the flat
// pattern or in the 3D preview -- goes through here, so the two can never drift apart.
//
// Lid-local ("LF") coordinates are millimetres, origin at the polygon CENTROID:
//   +u = right on the printed page
//   +v = down on the printed page
// measured BEFORE the lid's own rotation (uiTopLidRotation / uiBotLidRotation) is applied.
// Edge 0's midpoint therefore sits at (0, -apothem), matching drawPolygonLid() in api.pde.
//
// Why this frame is safe to share with the 3D view:
//   drawPolygonLid() places edge i by rotate(i*angleIncrement) then translate(0,-apothem),
//   so edge 0's midpoint is at (0, -apothem) in the piece's (x, y-down).
//   getPolygonVertices() in tools.pde instead walks vertex-to-vertex from the origin along
//   +x, turning by TWO_PI/n, then re-centres on the centroid. Those look like different
//   conventions but they land on the same rotational phase: for n=4, L=1 that walk gives
//   vertices (0,0),(1,0),(1,1),(0,1), centroid (0.5,0.5), so edge 0's midpoint is
//   (0.5,0) - (0.5,0.5) = (0, -apothem) in (x, z). Edge 1 agrees too: 2D gives
//   (apothem*sin(aI), -apothem*cos(aI)) = (0.5, 0), 3D gives (1,0.5)-(0.5,0.5) = (0.5, 0).
//   So u -> x and v -> z is an exact match for the TOP face, with no phase constant.
//
// The BOTTOM face is mirrored (u -> -x, v -> z). That is not a fudge: a bottom lid is flipped
// over when it is folded onto the form, so the printed piece presents its mirror image to the
// outside world. It has to turn over SIDEWAYS, as the lid artwork in the 3D view does
// (drawTexturedLid): its edge 0 belongs on wall 0, at -z. Turning it over front to back
// (v -> -z) looks the same for an even-sided solid lid, but puts a triangle's corners where its
// edges are, and an odd-sided hole half a turn out. (Slit rings are mirrored on every face, for a different reason: the child's
// lid meets the face printed side to printed side -- see childLidToFaceMM in Connection.pde.)
//
// CUBOIDS fit the same frame. drawRectangularLid() puts edge 0 (a length) along the top and
// turns a quarter per edge, the same phase as a regular 4-gon, and getPolygonVertices() walks
// the rectangle the same way -- so a cuboid's lid is a regular square with two edge lengths,
// and only the centroid and the outline need to know (see LidRim below).
//
// Scope: uniform regular polygons, hollow or not, and cuboids. Per-edge shapes and hollow
// cuboids are rejected by lidFrameAvailable() rather than silently mis-placed. A hollow shape's
// lid is a ring; this frame describes its outer rim, and HollowJoint.pde the hole.

// ---------------------------------------------------------------------------
// Availability
// ---------------------------------------------------------------------------

// True when the CURRENT globals describe a lid this frame can address.
boolean lidFrameAvailable() {
  if (cuboidMode) return nSides == 4 && !hollowMode;
  return !perEdgeMode && nSides >= 3;
}

// Same test against a ShapeSpec, for callers that have not loaded its globals.
boolean lidFrameAvailable(ShapeSpec s) {
  if (s == null) return false;
  if (s.cuboidMode) return s.nSides == 4 && !s.hollowMode;
  return !s.perEdgeMode && s.nSides >= 3;
}

// True when the loaded shape's lids are rectangles rather than regular polygons.
boolean lidIsRect() {
  return cuboidMode && nSides == 4 && edgeTop_px != null && edgeBot_px != null;
}

// ---------------------------------------------------------------------------
// Rims: the outline a lid presents, for regular polygons and rectangles alike
// ---------------------------------------------------------------------------
//
// A regular n-gon and a cuboid's rectangle are both equiangular, so one description covers
// both: n edges that alternate between length a and length b, with a == b unless it is a
// rectangle. Edge 0 has length a and sits at (0, -b/2) -- for a regular polygon that is
// (0, -apothem), the phase the rest of this file uses.

class LidRim {
  int n;
  float a, b;   // mm; edges 0, 2, ... are a long, edges 1, 3, ... are b
  LidRim(int _n, float _a, float _b) { n = max(3, _n); a = _a; b = _b; }
  boolean isRect() { return n == 4 && abs(a - b) > 1e-4; }
}

// The rim of one of the loaded shape's lids.
LidRim lidRim(boolean isTop) {
  if (lidIsRect()) {
    float[] e = isTop ? edgeTop_px : edgeBot_px;
    return new LidRim(4, e[0] / MM_current, e[1] / MM_current);
  }
  float e = lidEdgePx(isTop) / MM_current;
  return new LidRim(nSides, e, e);
}

// The same for a shape that is not loaded. A cuboid's X and Y are its length and width,
// which syncEdgesFromPerimeters() puts on edges 0 and 1.
LidRim lidRim(ShapeSpec s, boolean isTop) {
  if (s.cuboidMode && s.nSides == 4) {
    return isTop ? new LidRim(4, s.uiCubTopLen, s.uiCubTopWid)
                 : new LidRim(4, s.uiCubBotLen, s.uiCubBotWid);
  }
  int n = max(3, s.nSides);
  float e = (isTop ? s.cylinder.x : s.cylinder.y) / n;
  return new LidRim(n, e, e);
}

// The rim's vertices in mm about its centre. Same phase as regularPolygonMM(), which it
// defers to for anything that is not a rectangle.
PVector[] rimPolygonMM(LidRim r) {
  if (!r.isRect()) return regularPolygonMM(r.n, r.a, 0);
  float ha = r.a / 2.0, hb = r.b / 2.0;
  return new PVector[] {
    new PVector(-ha, -hb), new PVector(ha, -hb), new PVector(ha, hb), new PVector(-ha, hb)
  };
}

// Centre to corner, mm.
float rimCircumradiusMM(LidRim r) {
  if (r.isRect()) return sqrt(sq(r.a) + sq(r.b)) / 2.0;
  return (r.a / 2.0) / sin(PI / (float)r.n);
}

// Centre to the nearest edge, mm.
float rimInradiusMM(LidRim r) {
  if (r.isRect()) return min(r.a, r.b) / 2.0;
  return (r.a / 2.0) / tan(PI / (float)r.n);
}

// ---------------------------------------------------------------------------
// Polygon metrics (current globals, current scale)
// ---------------------------------------------------------------------------

float lidEdgePx(boolean isTop) {
  return isTop ? cellTopL_px : cellBaseL_px;
}

float lidApothemPx(boolean isTop) {
  return (lidEdgePx(isTop) / 2.0) / tan(PI / (float)max(3, nSides));
}

float lidCircumradiusPx(boolean isTop) {
  return (lidEdgePx(isTop) / 2.0) / sin(PI / (float)max(3, nSides));
}

// Offset (px) from the lid piece's top-left corner to the polygon CENTROID.
// Mirrors the translate(rectWidth/2, rectWidth/2) at the top of drawPolygonLid() exactly.
// Note this is the centroid, NOT the bounding-box centre that getPolygonLidDimensions()
// implies -- the two differ for odd-sided polygons, where the bbox is not centred on the
// polygon. (getTopLidCenterMM() in Cutout.pde uses the bbox centre and is therefore
// slightly off for triangles; this function is the one to trust.)
PVector lidCentroidInPiecePx(boolean isTop) {
  // drawRectangularLid() puts the rectangle at (tab, tab), so its centre is half a side on.
  if (lidIsRect()) {
    float[] e = isTop ? edgeTop_px : edgeBot_px;
    return new PVector(tabDepth_px + e[0] / 2.0, tabDepth_px + e[1] / 2.0);
  }
  float half = lidApothemPx(isTop) + tabDepth_px;
  return new PVector(half, half);
}

// ---------------------------------------------------------------------------
// Projections out of the canonical frame
// ---------------------------------------------------------------------------

// LF mm -> offset (px) from the lid piece's top-left corner.
// Call this inside the lid's own matrix in drawPlan(), where the origin is the piece
// corner and the lid's rotation has already been applied by the surrounding pushMatrix.
PVector lidLocalToPiecePx(PVector localMM, boolean isTop) {
  PVector c = lidCentroidInPiecePx(isTop);
  return new PVector(c.x + localMM.x * MM_current,
                     c.y + localMM.y * MM_current);
}

// LF mm -> a point on that face, in the shape's own local 3D frame (px).
// P3D is y-down, so the top face sits at -halfH. See the header for why u maps straight
// to x on the top face and to -x on the (flipped) bottom face.
PVector lidLocalTo3D(PVector localMM, boolean isTop) {
  float halfH = cylinderVertH_px / 2.0;
  float u = localMM.x * MM_current;
  float v = localMM.y * MM_current;
  if (isTop) return new PVector(u, -halfH,  v);
  else       return new PVector(-u, halfH,  v);
}

// The lid polygon's own vertices, in LF mm. Vertex angles match getPolygonLidDimensions().
PVector[] lidPolygonLocalMM(boolean isTop) {
  if (lidIsRect()) return rimPolygonMM(lidRim(isTop));
  int n = max(3, nSides);
  float r  = lidCircumradiusPx(isTop) / MM_current;
  float aI = TWO_PI / n;
  float startAngle = -HALF_PI - aI / 2.0;
  PVector[] out = new PVector[n];
  for (int i = 0; i < n; i++) {
    float a = startAngle + i * aI;
    out[i] = new PVector(cos(a) * r, sin(a) * r);
  }
  return out;
}

// A regular n-gon's vertices in mm about its own centroid, for a given edge length (mm).
// Same phase as lidPolygonLocalMM(), so a child footprint can be tested against a parent lid.
PVector[] regularPolygonMM(int n, float edgeMM, float spinDeg) {
  n = max(3, n);
  float r  = (edgeMM / 2.0) / sin(PI / (float)n);
  float aI = TWO_PI / n;
  float startAngle = -HALF_PI - aI / 2.0 + radians(spinDeg);
  PVector[] out = new PVector[n];
  for (int i = 0; i < n; i++) {
    float a = startAngle + i * aI;
    out[i] = new PVector(cos(a) * r, sin(a) * r);
  }
  return out;
}

// ---------------------------------------------------------------------------
// Geometry helpers
// ---------------------------------------------------------------------------

// Standard ray-cast point-in-polygon test.
boolean pointInPoly(PVector[] poly, float x, float y) {
  if (poly == null || poly.length < 3) return false;
  boolean inside = false;
  for (int i = 0, j = poly.length - 1; i < poly.length; j = i++) {
    if (((poly[i].y > y) != (poly[j].y > y)) &&
        (x < (poly[j].x - poly[i].x) * (y - poly[i].y) / (poly[j].y - poly[i].y) + poly[i].x)) {
      inside = !inside;
    }
  }
  return inside;
}

// Point-in-polygon against a polygon given as parallel screen-coordinate arrays.
boolean pointInPolyXY(float[] px, float[] py, float x, float y) {
  if (px == null || px.length < 3) return false;
  boolean inside = false;
  for (int i = 0, j = px.length - 1; i < px.length; j = i++) {
    if (((py[i] > y) != (py[j] > y)) &&
        (x < (px[j] - px[i]) * (y - py[i]) / (py[j] - py[i]) + px[i])) {
      inside = !inside;
    }
  }
  return inside;
}
