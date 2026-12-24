// HOLLOWSELFTEST.PDE - Checks on the inner wall's size (HollowSize.pde) and on connecting
// hollow shapes (HollowJoint.pde)
//
// The gap is measured on the vertices the 3D view draws, not taken from the formula that
// placed them. Set HOLLOW_SELFTEST to true to run at startup; results go to the console.

final boolean HOLLOW_SELFTEST = false;
int _htChecks = 0, _htFails = 0;

void htCheck(String what, boolean ok, String detail) {
  _htChecks++;
  if (!ok) _htFails++;
  println("  [" + (ok ? "PASS" : "FAIL") + "] " + what + (detail.isEmpty() ? "" : "   " + detail));
}

// Narrowest gap (mm) between the walls at one end: inner corners to outer wall lines.
// Negative when the inner shape pokes through.
float htGap(boolean top) {
  PVector[] o = getPolygonVertices(top), in = getPolygonVerticesInner(top);
  float best = Float.MAX_VALUE;
  for (int i = 0; i < o.length; i++) {
    PVector a = o[i], b = o[(i + 1) % o.length];
    float nx = b.z - a.z, nz = a.x - b.x, len = sqrt(nx * nx + nz * nz);
    float out = (a.x * nx + a.z * nz) / len;
    if (out < 0) { nx = -nx; nz = -nz; out = -out; }
    for (PVector v : in) best = min(best, out - (v.x * nx + v.z * nz) / len);
  }
  return best / MM_current;
}

float htInnerRadius(boolean top) {
  PVector v = getPolygonVerticesInner(top)[0];
  return sqrt(v.x * v.x + v.z * v.z) / MM_current;
}

void htShape(int n, float topD, float botD) {
  nSides = n;
  cylinder.set(n * radiusFromDiameter(topD, n) * 2 * sin(PI / n), n * radiusFromDiameter(botD, n) * 2 * sin(PI / n), 60);
  setParams(false);
}

void hollowSelfTestRun() {
  println("[HOLLOW SELFTEST]");
  ShapeSpec saved = shapeFromCurrentGlobals();
  PVector cyl = cylinder.copy();
  perEdgeMode = cuboidMode = false;
  hollowMode = true;

  // A different inner shape keeps the wall thickness asked for, at both ends
  innerSizeByDiameter = false;
  enableInnerShape = true;
  float worst = 0;
  for (int n = 3; n <= 8; n++) for (int ni = 3; ni <= 10; ni++) for (float rot : new float[]{ 0, 17, 45 })
    for (float t : new float[]{ 2, 5, 9 }) {
      nSidesInner = ni; innerShapeRotation = rot; wallThickness = t;
      htShape(n, 80, 110);
      worst = max(worst, max(abs(htGap(true) - t), abs(htGap(false) - t)));
    }
  htCheck("a different inner shape keeps the wall thickness", worst < 0.01, "worst error " + worst + " mm");

  // The same polygon is cut at the size it always was
  enableInnerShape = false;
  worst = 0;
  for (int n = 3; n <= 8; n++) for (float t : new float[]{ 2, 5, 9 }) {
    wallThickness = t;
    htShape(n, 80, 110);
    worst = max(worst, max(abs(htInnerRadius(true) - (outerCornerRadiusMM(true) - t)),
                           abs(htInnerRadius(false) - (outerCornerRadiusMM(false) - t))));
  }
  htCheck("the same polygon keeps its old size", worst < 0.01, "worst error " + worst + " mm");

  // The inner diameter sets the inner shape's size at the top
  innerSizeByDiameter = true;
  worst = 0;
  float uneven = 0;
  for (int n = 3; n <= 8; n++) for (int ni = 3; ni <= 10; ni++) for (int own = 0; own < 2; own++) {
    enableInnerShape = own == 0;
    nSidesInner = ni; innerShapeRotation = 10; innerDiameterMM = 25;
    htShape(n, 80, 110);
    worst = max(worst, abs(diameterFromRadius(htInnerRadius(true), innerSideCount()) - 25));
    uneven = max(uneven, abs(htGap(true) - htGap(false)));
  }
  htCheck("the inner diameter is the one set", worst < 0.01, "worst error " + worst + " mm");
  htCheck("the gap is the same at the top and bottom", uneven < 0.01, "worst " + uneven + " mm");

  // Switching measure does not change the size
  enableInnerShape = true; nSidesInner = 4; innerShapeRotation = 0;
  innerSizeByDiameter = false; wallThickness = 6;
  htShape(6, 60, 60);
  float r0 = innerCornerRadiusMM(true);
  setInnerSizeByDiameter(true);
  htCheck("switching to diameter keeps the size", abs(innerCornerRadiusMM(true) - r0) < 0.001, "");
  setInnerSizeByDiameter(false);
  htCheck("and back", abs(innerCornerRadiusMM(true) - r0) < 0.001 && abs(wallThickness - 6) < 0.001, "");

  // Too large is limited, not drawn through the wall
  setInnerSizeByDiameter(true);
  innerDiameterMM = 200;
  htShape(6, 60, 40);
  htCheck("an inner diameter that does not fit is limited", !hollowSizeFits() && htGap(true) > 0.99 && htGap(false) > 0.99,
          htGap(true) + " / " + htGap(false));
  innerSizeByDiameter = false;
  wallThickness = 20;
  htShape(6, 60, 20);
  htCheck("so is a wall that is too thick", !hollowSizeFits() && innerCornerRadiusMM(false) > 0, str(innerCornerRadiusMM(false)));

  hollowJointTests(saved);

  cylinder.set(cyl);
  loadGlobalsFrom(saved);
  setParams(false);
  println("[HOLLOW SELFTEST] " + (_htChecks - _htFails) + "/" + _htChecks + " passed"
        + (_htFails == 0 ? "" : "   <-- " + _htFails + " FAILED"));
}

// ---------------------------------------------------------------------------
// Connecting hollow shapes
// ---------------------------------------------------------------------------

ShapeSpec htTube(int n, float topEdge, float botEdge, boolean hollow, float wall) {
  ShapeSpec s = new ShapeSpec();
  s.nSides = n;
  s.cylinder = new PVector(n * topEdge, n * botEdge, 60);
  s.perEdgeMode = s.cuboidMode = false;
  s.hollowMode = hollow;
  s.wallThickness = wall;
  s.enableInnerShape = s.innerSizeByDiameter = false;
  return s;
}
void htInner(ShapeSpec s, int n, float rot) {
  s.enableInnerShape = true;
  s.nSidesInner = n;
  s.innerShapeRotation = rot;
}

// How far apart two polygons are, whichever corner they start at.
float htPolygonsApart(PVector[] a, PVector[] b) {
  if (a.length != b.length) return 1e6;
  float worst = 0;
  for (PVector p : a) {
    float near = 1e6;
    for (PVector q : b) near = min(near, PVector.dist(p, q));
    worst = max(worst, near);
  }
  return worst;
}

// The child's hole against the host's, both on the host lid, for every joint between two
// hollow shapes. Goes through childLidToFaceMM(), which the slits use, not through the
// rotation formulas under test.
float htHolesApart() {
  float worst = 0;
  for (Connection c : connections) {
    PVector[] child = lidHolePolygonMM(shapes.get(c.childShapeIdx), c.childFlipped);
    for (int i = 0; i < child.length; i++) child[i] = childLidToFaceMM(c, child[i]);
    worst = max(worst, htPolygonsApart(lidHolePolygonMM(shapes.get(c.parentShapeIdx), c.onTopLid()), child));
  }
  return worst;
}

// Every inner slit's middle lies half an edge away from the nearest hole tab of the child's
// donut lid: the slits take the inner wall's tabs, which interlock with the lid's.
boolean htSlitsBetweenHoleTabs(Connection c) {
  ShapeSpec ch = shapes.get(c.childShapeIdx);
  loadGlobalsFrom(ch);
  setParams(false);
  ArrayList<TabSpot> tabs = lidInnerTabSpots(c, c.childFlipped);
  InnerShape in = innerShapeOf(ch);
  float e = in.edgeMM(c.childFlipped), ap = (e / 2) / tan(PI / in.n);
  float half = atan2(e / 4, ap);   // a quarter edge round from the edge's middle
  for (PVector[] sl : innerSlitsMM(c)) {
    PVector m = PVector.add(sl[0], sl[1]).mult(0.5);
    float nearest = TWO_PI;
    for (TabSpot t : tabs) {
      PVector p = childLidToFaceMM(c, t.at);
      float d = abs(atan2(sin(m.heading() - p.heading()), cos(m.heading() - p.heading())));
      nearest = min(nearest, d);
    }
    if (nearest < half) return false;   // on a tab's own half it would be next to nothing
  }
  return tabs.size() > 0;
}

Connection htJoin(int host, int child, boolean onTop, boolean flipped) {
  Connection c = new Connection(host, child, onTop ? FACE_LID_TOP : FACE_LID_BOT, 0, new PVector(0, 0));
  c.childFlipped = flipped;
  connections.add(c);
  return c;
}

void hollowJointTests(ShapeSpec saved) {
  ArrayList<ShapeSpec> shapes0 = shapes;
  ArrayList<Connection> conns0 = connections;
  int sel0 = selectedShapeIdx;

  // The printed hole and rim against the ones in 3D, on both lids (lidLocalTo3D)
  float worst = 0;
  for (int n = 5; n <= 6; n++) for (int ni = 3; ni <= 7; ni++) for (float rot : new float[]{ 0, 11, 50 }) for (int t = 0; t < 2; t++) {
    ShapeSpec s = htTube(n, 40, 55, true, 6);
    htInner(s, ni, rot);
    loadGlobalsFrom(s);
    setParams(false);
    PVector[] hole = lidHolePolygonMM(s, t == 0), rim = lidPolygonLocalMM(t == 0);
    for (int i = 0; i < hole.length; i++) hole[i] = lidLocalTo3D(hole[i], t == 0);
    for (int i = 0; i < rim.length; i++) rim[i] = lidLocalTo3D(rim[i], t == 0);
    worst = max(worst, htPolygonsApart(getPolygonVerticesInner(t == 0), hole) / MM_current);
    worst = max(worst, htPolygonsApart(getPolygonVertices(t == 0), rim) / MM_current);
  }
  htCheck("both lids' hole and rim match the 3D shape", worst < 0.01, worst + " mm");

  ShapeSpec probe = htTube(6, 40, 55, true, 6);
  htInner(probe, 5, 20);
  loadGlobalsFrom(htTube(4, 33, 33, false, 3));
  setParams(false);
  String before = nSides + " " + cylinder + " " + hollowMode + " " + wallThickness + " " + nSidesInner;
  innerShapeOf(probe);
  htCheck("reading another shape's hole leaves the loaded shape alone",
          before.equals(nSides + " " + cylinder + " " + hollowMode + " " + wallThickness + " " + nSidesInner), "");

  shapes = new ArrayList<ShapeSpec>();
  connections = new ArrayList<Connection>();
  selectedShapeIdx = 0;

  // Which joints cut what
  shapes.add(htTube(6, 60, 60, false, 5));   // 0 solid, large
  shapes.add(htTube(6, 25, 25, true, 5));    // 1 tube
  shapes.add(htTube(6, 25, 25, false, 5));   // 2 solid, same rim
  shapes.add(htTube(6, 60, 60, true, 30));   // 3 tube with a wide ring (hole radius 30)
  shapes.add(htTube(3, 9, 9, false, 5));     // 4 small solid
  Connection c = htJoin(0, 1, true, false);
  htCheck("tube on a solid lid: outer and inner slits", outerSlitsMM(c).size() == 6 && innerSlitsMM(c).size() == 6, "");
  htCheck("and it fits", connectionFitsInParentFrame(c), "");
  c.posLocal.set(40, 0);
  htCheck("unless it hangs over", !connectionFitsInParentFrame(c), "");
  c = htJoin(2, 1, true, false);
  htCheck("tube on a solid lid of its own size: inner slits only", outerSlitsMM(c).size() == 0 && innerSlitsMM(c).size() == 6
          && !connectionCutsNothing(c), "");
  htCheck("it goes in without its donut lid", jointDropsChildLid(c) && !lidPrinted(shapes.get(1), false)
          && lidPrinted(shapes.get(1), true), "");
  htCheck("its inner slits miss the donut lid's hole tabs, half an edge over", htSlitsBetweenHoleTabs(c), "");
  ArrayList<Connection> joined = connections;
  connections = new ArrayList<Connection>();
  htCheck("detached, the lid comes back", lidPrinted(shapes.get(1), false), "");
  connections = joined;
  c = htJoin(1, 2, true, false);
  htCheck("solid on a tube of its own size: nothing cut", connectionCutsNothing(c), "");
  c = new Connection(3, 1, FACE_SIDE, 0, new PVector(0, 0));
  htCheck("tube on a tube's wall: both rings, and it fits", outerSlitsMM(c).size() == 6 && innerSlitsMM(c).size() == 6
          && connectionFitsInParentFrame(c), "");
  c = htJoin(3, 1, true, false);
  htCheck("slits that land in the hole do not fit", !connectionFitsInParentFrame(c), "");
  c = htJoin(3, 4, true, false);
  htCheck("a small shape in the middle of a ring does not fit", !connectionFitsInParentFrame(c), "");
  c.posLocal.set(0, 39);
  htCheck("on the ring itself it does", connectionFitsInParentFrame(c), "");
  c.posLocal.set(0, 47);
  htCheck("but not against the ring's edge", !connectionFitsInParentFrame(c), "");

  // Closed at the bottom: that end is a whole lid, the top is still a ring
  shapes.get(3).hollowClosedBottom = true;
  c = htJoin(3, 4, false, false);
  htCheck("closed at the bottom: a small shape fits in the middle of that lid", connectionFitsInParentFrame(c), "");
  c = htJoin(3, 4, true, false);
  htCheck("but not in the middle of its open top", !connectionFitsInParentFrame(c), "");
  shapes.get(3).hollowClosedBottom = false;
  shapes.get(1).hollowClosedBottom = true;
  c = htJoin(0, 1, true, false);
  htCheck("a tube that stands on its closed end cuts no inner slits", outerSlitsMM(c).size() == 6 && innerSlitsMM(c).size() == 0, "");
  c = htJoin(0, 1, true, true);
  htCheck("turned over, by its open end, it does", innerSlitsMM(c).size() == 6, "");
  shapes.add(htTube(6, 25, 25, true, 5));    // 5 an open tube of the same size
  c = htJoin(5, 1, true, false);
  htCheck("a closed end on a tube's ring links no holes", !holesLinked(c) && connectionCutsNothing(c), "");
  shapes.get(1).hollowClosedBottom = false;
  htCheck("an open one does", holesLinked(c), "");
  connections.remove(c);
  shapes.remove(5);

  // Slits sit on the child's tab bases: the outer ones on the drawn ring, the inner ones on
  // the hole's edges, each half an edge long.
  shapes.set(1, htTube(5, 30, 24, true, 6));
  htInner(shapes.get(1), 4, 25);
  worst = 0;
  for (int f = 0; f < 2; f++) {
    c = new Connection(0, 1, FACE_LID_BOT, 0, new PVector(0, 0));
    c.childFlipped = f == 1;
    c.spinDeg = 35;
    PVector[] hole = lidHolePolygonMM(shapes.get(1), c.childFlipped);
    for (int i = 0; i < hole.length; i++) hole[i] = childLidToFaceMM(c, hole[i]);
    for (PVector[] s : innerSlitsMM(c)) {
      float near = 1e6;
      for (int i = 0; i < hole.length; i++) {
        PVector a = hole[i], b = hole[(i + 1) % hole.length];
        near = min(near, max(pointSegment(s[0], a, b), pointSegment(s[1], a, b))
                       + abs(PVector.dist(s[0], s[1]) - PVector.dist(a, b) / 2));
      }
      worst = max(worst, near);
    }
  }
  htCheck("inner slits lie on the hole's edges", worst < 0.01, worst + " mm");

  // Equal holes, over every way two lids can meet
  worst = 0;
  boolean hostLeads = true, childLeads = true, steady = true;
  for (int n = 3; n <= 6; n++) for (int ni = 3; ni <= 6; ni++) for (int way = 0; way < 4; way++) for (int d = 0; d < 2; d++) {
    boolean onTop = way % 2 == 0, flipped = way >= 2;
    shapes.clear();
    connections.clear();
    _linkedInner.clear();
    ShapeSpec host = htTube(n, onTop ? 40 : 60, onTop ? 60 : 40, true, 4);
    htInner(host, ni, 17);
    ShapeSpec child = htTube(n, flipped ? 40 : 70, flipped ? 70 : 40, true, 9);
    child.innerSizeByDiameter = d == 1;
    shapes.add(host);
    shapes.add(child);
    c = htJoin(0, 1, onTop, flipped);
    c.spinDeg = 130;
    selectedShapeIdx = 1;          // a join leaves the child selected; the host still leads
    syncLinkedHoles();
    hostLeads &= abs(innerShapeOf(host).wallMM - 4) < 0.01 && host.nSidesInner == ni;
    worst = max(worst, htHolesApart());

    child.innerSizeByDiameter = false;
    child.wallThickness = 5.5;
    child.innerShapeRotation = 3;
    syncLinkedHoles();
    childLeads &= abs(innerShapeOf(host).wallMM - 5.5) < 0.01 && abs(child.innerShapeRotation - 3) < 0.01;
    worst = max(worst, htHolesApart());

    String was = innerSignature(host) + innerSignature(child);
    for (int i = 0; i < 5; i++) syncLinkedHoles();
    steady &= was.equals(innerSignature(host) + innerSignature(child));
  }
  htCheck("holes of two joined tubes line up", worst < 0.05, worst + " mm");
  htCheck("a new joint takes the host's hole", hostLeads, "");
  htCheck("after that the edited shape leads", childLeads, "");
  htCheck("and it settles", steady, "");

  // Through a stack, and no further than the joints that match
  shapes.clear();
  connections.clear();
  _linkedInner.clear();
  for (int i = 0; i < 4; i++) shapes.add(htTube(6, 40, 40, true, 3 + i));
  shapes.add(htTube(6, 20, 20, true, 7));
  htInner(shapes.get(0), 4, 10);
  htJoin(0, 1, true, false);
  htJoin(1, 2, true, true);
  htJoin(2, 3, false, false);
  selectedShapeIdx = 0;
  syncLinkedHoles();
  htCheck("a stack shares one hole", htHolesApart() < 0.05, htHolesApart() + " mm");
  selectedShapeIdx = 3;
  shapes.get(3).wallThickness = 8;
  syncLinkedHoles();
  htCheck("changed from its far end too", htHolesApart() < 0.05 && abs(innerShapeOf(shapes.get(0)).wallMM - 8) < 0.01, "");
  htJoin(3, 4, false, false);
  syncLinkedHoles();
  htCheck("a smaller tube on it keeps its own hole", abs(shapes.get(4).wallThickness - 7) < 0.01, "");
  htCheck("the caption counts the others", linkedHoleCaption().equals(", same as 3 others"), linkedHoleCaption());

  // A neighbour that tapers to a small end has room for less
  shapes.clear();
  connections.clear();
  _linkedInner.clear();
  shapes.add(htTube(6, 40, 40, true, 18));
  shapes.add(htTube(6, 12, 40, true, 3));
  htJoin(0, 1, true, false);
  selectedShapeIdx = 0;
  syncLinkedHoles();
  htCheck("a tapered neighbour limits both", htHolesApart() < 0.05 && innerShapeOf(shapes.get(0)).wallMM < 10, htHolesApart() + " mm");

  // Refused shapes
  ShapeSpec box = htTube(4, 40, 40, true, 4);
  box.cuboidMode = true;
  ShapeSpec rag = htTube(5, 40, 40, true, 4);
  rag.perEdgeMode = true;
  htCheck("hollow cuboids and per-edge shapes are refused", !lidFrameAvailable(box) && !lidFrameAvailable(rag)
          && !sidePanelFrameAvailable(box) && !sidePanelFrameAvailable(rag), "");
  shapes.get(0).hollowMode = true;
  shapes.get(0).sideTextureMode = TEX_WRAP_FULL;
  htCheck("a hollow shape can be wrapped", wrapShapeEligible(0), "");
  shapes.get(0).sideTextureMode = TEX_NONE;
  shapes.get(0).hollowMode = false;

  // Same layout whatever scale it is drawn at
  loadGlobalsFrom(htTube(6, 40, 50, true, 5));
  setParams(false);
  float screen = innerWallTopPx(false) / MM_current;
  setParams(true);
  float cut = innerWallTopPx(false) / MM_current;
  setParams(false);
  htCheck("the inner wall sits at the same mm on paper and in the cut file", abs(screen - cut) < 0.01, screen + " / " + cut);

  shapes = shapes0;
  connections = conns0;
  selectedShapeIdx = sel0;
  _linkedInner.clear();
  loadGlobalsFrom(saved);
  setParams(false);
  if (shapes != null && !shapes.isEmpty()) syncUIToSelectedShape();
}
