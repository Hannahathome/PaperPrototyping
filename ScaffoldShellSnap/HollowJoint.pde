//----------------------------------------------------------------------
// HOLLOWJOINT.PDE - Connecting hollow shapes (Connection.pde)
//
// A hollow shape's lid is a ring with tabs on its outer AND its inner edge. Connected to
// another shape it is held by both, so the host gets a second, smaller ring of slits. The host
// is never opened up: a solid face stays closed, and a ring stays the ring it was.
//
//   - On a hollow shape's WALL only the outer wall is cut. Tabs fold flat in the gap.
//   - On a RING lid every slit has to land on the ring, with RING_CLEARANCE_MM of paper left
//     on both sides of it. Otherwise the joint shows red; it is still allowed.
//   - Two hollow shapes joined by the same outer rim get the same hole: see "Equal holes".
//   - A pairing mark that would fall in a hole goes on one of the lid's outer tabs instead.
//
// Scope: regular hollow shapes, straight or tapered, with or without a different inner shape.
// Hollow cuboids and per-edge shapes are refused by lidFrameAvailable().
//
// Directions: an inner shape turned by innerShapeRotation turns that way seen from ABOVE. The
// bottom lid is printed to be seen from below, so on that piece the hole turns the other way.
//----------------------------------------------------------------------

final float RING_CLEARANCE_MM = 1.0;

boolean hollowConnectable(ShapeSpec s) {
  return s != null && s.hollowMode && !s.perEdgeMode && !s.cuboidMode;
}

// The inner shape of a ShapeSpec, as HollowSize.pde works it out.
class InnerShape {
  boolean own;        // a different inner shape is on
  int n;
  float rot;          // degrees, 0 unless own
  float wallMM;       // the gap that is used
  float diameterMM;   // at the top, as in the sidebar
  float edgeTopMM, edgeBotMM;
  float edgeMM(boolean top) { return top ? edgeTopMM : edgeBotMM; }
}

// HollowSize.pde works on the globals. This puts the shape's own in their place for the
// calculation and puts them back; nothing it uses comes from setParams().
InnerShape innerShapeOf(ShapeSpec s) {
  int n0 = nSides, ni0 = nSidesInner;
  float cx = cylinder.x, cy = cylinder.y, cz = cylinder.z;
  float rot0 = innerShapeRotation, d0 = innerDiameterMM, w0 = wallThickness;
  boolean h0 = hollowMode, e0 = enableInnerShape, m0 = innerSizeByDiameter, p0 = perEdgeMode, c0 = cuboidMode;

  nSides = max(3, s.nSides); nSidesInner = s.nSidesInner;
  cylinder.set(s.cylinder.x, s.cylinder.y, s.cylinder.z);
  innerShapeRotation = s.innerShapeRotation; innerDiameterMM = s.innerDiameterMM; wallThickness = s.wallThickness;
  hollowMode = s.hollowMode; enableInnerShape = s.enableInnerShape; innerSizeByDiameter = s.innerSizeByDiameter;
  perEdgeMode = s.perEdgeMode; cuboidMode = s.cuboidMode;

  InnerShape in = new InnerShape();
  in.own = innerShapeOn();
  in.n = innerSideCount();
  in.rot = in.own ? innerShapeRotation : 0;
  in.wallMM = hollowWallMM();
  in.diameterMM = effectiveInnerDiameterMM();
  in.edgeTopMM = 2 * innerCornerRadiusMM(true) * sin(PI / in.n);
  in.edgeBotMM = 2 * innerCornerRadiusMM(false) * sin(PI / in.n);

  nSides = n0; nSidesInner = ni0;
  cylinder.set(cx, cy, cz);
  innerShapeRotation = rot0; innerDiameterMM = d0; wallThickness = w0;
  hollowMode = h0; enableInnerShape = e0; innerSizeByDiameter = m0; perEdgeMode = p0; cuboidMode = c0;
  return in;
}

// How far the hole is turned on the printed lid.
float holePageRotation(float rot, boolean isTop) { return isTop ? rot : -rot; }

// The hole in one of a shape's lids, in lid-local mm.
PVector[] lidHolePolygonMM(ShapeSpec s, boolean isTop) {
  InnerShape in = innerShapeOf(s);
  return regularPolygonMM(in.n, in.edgeMM(isTop), holePageRotation(in.rot, isTop));
}

// ---------------------------------------------------------------------------
// Slits
// ---------------------------------------------------------------------------

// True when the child's inner tabs need slits. Not when the host has the same hole: then the
// two inner rims tab together just like the outer ones.
boolean connectionCutsInner(Connection c) {
  if (c == null || shapes == null || c.childShapeIdx < 0 || c.childShapeIdx >= shapes.size()) return false;
  ShapeSpec ch = shapes.get(c.childShapeIdx);
  // A child that mates by its closed end has no hole there, so no inner tabs either.
  return hollowConnectable(ch) && lidIsRing(ch, c.childFlipped) && !holesLinked(c);
}

// A hollow child tabbed to its host at the outer rim. Its corners have to sit on the host's:
// the rim holds it there, and the hole turns with it.
boolean hollowOnMatchingRim(Connection c) {
  return connectionNeedsNoCut(c) && hollowConnectable(shapes.get(c.childShapeIdx));
}

// True when nothing at all is cut for this joint.
boolean connectionCutsNothing(Connection c) {
  return connectionNeedsNoCut(c) && !connectionCutsInner(c);
}

// A tube whose open end is slit into its host goes in without its donut lid: that lid is
// left off the template, and its outer and inner walls' bottom tabs go straight through the
// slits. A joint that cuts nothing (rims and holes that match) keeps its lids, which tab
// together at the rims.
boolean jointDropsChildLid(Connection c) {
  if (c == null || shapes == null || c.childShapeIdx < 0 || c.childShapeIdx >= shapes.size()) return false;
  if (c.parentShapeIdx < 0 || c.parentShapeIdx >= shapes.size()) return false;
  ShapeSpec ch = shapes.get(c.childShapeIdx);
  return hollowConnectable(ch) && lidIsRing(ch, c.childFlipped) && !connectionCutsNothing(c);
}

// Is this lid of the shape left out because the shape stands in a joint by it?
boolean lidDroppedByJoint(ShapeSpec s, boolean isTop) {
  if (s == null || connections == null || shapes == null) return false;
  int idx = shapes.indexOf(s);
  if (idx < 0) return false;
  for (Connection c : connections) {
    if (c.childShapeIdx == idx && c.childFlipped == isTop && jointDropsChildLid(c)) return true;
  }
  return false;
}

// The lid is on the template: not switched off, and not left out by a joint.
boolean lidPrinted(ShapeSpec s, boolean isTop) {
  return (isTop ? s.printTopLid : s.printBotLid) && !lidDroppedByJoint(s, isTop);
}

// lidDroppedByJoint() for the shape whose globals are loaded, for the 3D view.
boolean loadedLidDropped(boolean isTop) {
  return shapes != null && _loadedShapeIdx >= 0 && _loadedShapeIdx < shapes.size()
      && lidDroppedByJoint(shapes.get(_loadedShapeIdx), isTop);
}

// One slit per edge of a regular polygon, from x1 to x2 along it (mm from its middle), as
// { start, end } on the host face relative to posLocal.
void addRingSlits(ArrayList<PVector[]> out, Connection c, int n, float edge, float x1, float x2, float pageRot) {
  float ap = (edge / 2.0) / tan(PI / n);
  for (int i = 0; i < n; i++) {
    float deg = i * 360.0 / n + pageRot;
    out.add(new PVector[]{ childLidToFaceMM(c, rotatedBy(x1, -ap, deg)),
                           childLidToFaceMM(c, rotatedBy(x2, -ap, deg)) });
  }
}

// The inner ring: where the inner wall's bottom tabs come down, which is the second half of
// each hole edge. The donut lid's own hole tabs take the first half; that lid is left out here
// (jointDropsChildLid), and the wall's tabs are the ones that interlock with them.
ArrayList<PVector[]> innerSlitsMM(Connection c) {
  ArrayList<PVector[]> out = new ArrayList<PVector[]>();
  if (!connectionCutsInner(c)) return out;
  InnerShape in = innerShapeOf(shapes.get(c.childShapeIdx));
  float e = in.edgeMM(c.childFlipped);
  addRingSlits(out, c, in.n, e, 0, e / 2, holePageRotation(in.rot, c.childFlipped));
  return out;
}

// The outer ring, as drawOneConnectionSlitRing() cuts it: the child lid's tab bases, the
// second half of each edge, or for a tube without its lid there the outer wall's bottom tabs,
// which take the first half.
ArrayList<PVector[]> outerSlitsMM(Connection c) {
  ArrayList<PVector[]> out = new ArrayList<PVector[]>();
  if (connectionNeedsNoCut(c)) return out;
  LidRim rim = childMateRim(c);
  if (!rim.isRect()) {
    if (jointDropsChildLid(c)) addRingSlits(out, c, rim.n, rim.a, -rim.a / 2, 0, 0);
    else                       addRingSlits(out, c, rim.n, rim.a, 0, rim.a / 2, 0);
    return out;
  }
  for (int i = 0; i < 4; i++) {
    float edge = (i % 2 == 0) ? rim.a : rim.b, dist = (i % 2 == 0) ? rim.b : rim.a;
    out.add(new PVector[]{ childLidToFaceMM(c, rotatedBy(0, -dist / 2, i * 90)),
                           childLidToFaceMM(c, rotatedBy(edge / 2, -dist / 2, i * 90)) });
  }
  return out;
}

// Centred at the current origin, like drawOneConnectionSlitRing(). Style set by the caller.
void drawInnerSlitRing(Connection c) {
  for (PVector[] s : innerSlitsMM(c)) {
    line(s[0].x * MM_current, s[0].y * MM_current, s[1].x * MM_current, s[1].y * MM_current);
  }
}

// Shortest distance between two segments.
float segmentDistance(PVector a, PVector b, PVector c, PVector d) {
  float d1 = _side(c, d, a), d2 = _side(c, d, b), d3 = _side(a, b, c), d4 = _side(a, b, d);
  if (d1 * d2 < 0 && d3 * d4 < 0) return 0;
  return min(min(pointSegment(a, c, d), pointSegment(b, c, d)),
             min(pointSegment(c, a, b), pointSegment(d, a, b)));
}
float _side(PVector a, PVector b, PVector p) {
  return (b.x - a.x) * (p.y - a.y) - (b.y - a.y) * (p.x - a.x);
}
float pointSegment(PVector p, PVector a, PVector b) {
  float dx = b.x - a.x, dy = b.y - a.y, len2 = dx * dx + dy * dy;
  float t = len2 < 1e-9 ? 0 : constrain(((p.x - a.x) * dx + (p.y - a.y) * dy) / len2, 0, 1);
  return dist(p.x, p.y, a.x + t * dx, a.y + t * dy);
}

// Does every slit of a joint on a ring lid land on the ring, clear of both its edges?
boolean ringSlitsFit(Connection c) {
  ShapeSpec host = shapes.get(c.parentShapeIdx);
  boolean isTop = c.onTopLid();
  PVector[] rim = rimPolygonMM(lidRim(host, isTop)), hole = lidHolePolygonMM(host, isTop);
  ArrayList<PVector[]> slits = outerSlitsMM(c);
  slits.addAll(innerSlitsMM(c));
  for (PVector[] s : slits) {
    PVector a = PVector.add(s[0], c.posLocal), b = PVector.add(s[1], c.posLocal);
    for (PVector p : new PVector[]{ a, b }) {
      if (!pointInPoly(rim, p.x, p.y) || pointInPoly(hole, p.x, p.y)) return false;
    }
    for (PVector[] poly : new PVector[][]{ rim, hole }) {
      for (int i = 0; i < poly.length; i++) {
        if (segmentDistance(a, b, poly[i], poly[(i + 1) % poly.length]) < RING_CLEARANCE_MM - 1e-3) return false;
      }
    }
  }
  return true;
}

// Pairing marks on a hollow shape's tabs: PairMarks.pde

// ---------------------------------------------------------------------------
// Equal holes
// ---------------------------------------------------------------------------
//
// Two hollow shapes joined lid to lid by the same outer rim run on into each other, so their
// holes are kept equal. A new joint gives the attached shape the host's inner shape; after
// that, changing either one changes the other, and so on through a whole stack. The gap, the
// inner sides, and the inner shape's rotation are shared, as is the way the size is set. The
// rotation is carried over through the joint, so the walls line up however the child is turned.
//
// Checked once per frame rather than at every edit: a joint can start or stop matching through
// any of the size sliders, undo, flipping, or the hollow toggle.

boolean holesLinked(Connection c) {
  if (c == null || shapes == null || !c.onLid() || !connectionNeedsNoCut(c)) return false;
  ShapeSpec host = shapes.get(c.parentShapeIdx), ch = shapes.get(c.childShapeIdx);
  // Both lids that meet have to be rings: a closed end has no hole to match.
  return hollowConnectable(host) && hollowConnectable(ch)
      && lidIsRing(host, c.onTopLid()) && lidIsRing(ch, c.childFlipped);
}

// The child's inner rotation that lines up with the host's, and the other way round. The same
// turns wrapJointVertexStep() applies to the outer corners; edge 0 faces -90.
float linkedChildRotation(Connection c, float hostRot) {
  float a = (c.onTopLid() ? hostRot - 90 : -hostRot - 90) + c.spinDeg;
  return c.childFlipped ? 90 - a : a + 90;
}
float linkedHostRotation(Connection c, float childRot) {
  float a = (c.childFlipped ? 90 - childRot : childRot - 90) - c.spinDeg;
  return c.onTopLid() ? a + 90 : -a - 90;
}

float turnWithin(float deg, int n) {
  float step = 360.0 / n;
  float r = ((deg % step) + step) % step;
  return step - r < 0.01 ? 0 : r;
}

boolean sameInner(InnerShape a, boolean own, int n, float rot, float wall) {
  if (a.own != own || abs(a.wallMM - wall) > 0.01) return false;
  if (!own) return true;
  float off = turnWithin(a.rot - rot, n);
  return a.n == n && min(off, 360.0 / n - off) < 0.05;
}

void setInnerShape(ShapeSpec s, boolean own, int n, float rot, float wall, boolean byDiameter) {
  s.enableInnerShape = own;
  if (own) {
    s.nSidesInner = n;
    s.innerShapeRotation = turnWithin(rot, n);
  }
  s.innerSizeByDiameter = false;
  s.wallThickness = wall;
  if (byDiameter) {
    s.innerDiameterMM = innerShapeOf(s).diameterMM;
    s.innerSizeByDiameter = true;
  }
}

// Gives every shape linked to src, directly or through others, src's inner shape with the
// given gap. Returns true when something changed.
boolean shareInnerShape(int src, float wall, java.util.HashSet<Integer> group) {
  InnerShape from = innerShapeOf(shapes.get(src));
  boolean byDiameter = shapes.get(src).innerSizeByDiameter;
  java.util.HashMap<Integer, Float> rot = new java.util.HashMap<Integer, Float>();
  ArrayList<Integer> todo = new ArrayList<Integer>();
  rot.put(src, from.rot);
  todo.add(src);
  boolean changed = false;
  while (!todo.isEmpty()) {
    int i = todo.remove(0);
    group.add(i);
    ShapeSpec s = shapes.get(i);
    if (!sameInner(innerShapeOf(s), from.own, from.n, rot.get(i), wall) || s.innerSizeByDiameter != byDiameter) {
      setInnerShape(s, from.own, from.n, rot.get(i), wall, byDiameter);
      changed = true;
    }
    for (Connection c : connections) {
      if ((c.parentShapeIdx != i && c.childShapeIdx != i) || !holesLinked(c)) continue;
      boolean down = c.parentShapeIdx == i;
      int other = down ? c.childShapeIdx : c.parentShapeIdx;
      if (rot.containsKey(other)) continue;
      rot.put(other, down ? linkedChildRotation(c, rot.get(i)) : linkedHostRotation(c, rot.get(i)));
      todo.add(other);
    }
  }
  return changed;
}

String innerSignature(ShapeSpec s) {
  InnerShape in = innerShapeOf(s);
  return in.own + "/" + in.n + "/" + in.rot + "/" + in.wallMM + "/" + s.innerSizeByDiameter;
}

// What each linked shape's inner shape was last frame, to see which one was edited.
java.util.HashMap<ShapeSpec, String> _linkedInner = new java.util.HashMap<ShapeSpec, String>();

// Call from draw(), before anything is drawn.
void syncLinkedHoles() {
  if (shapes == null || connections == null || connections.isEmpty()) {
    _linkedInner.clear();
    return;
  }
  java.util.HashMap<ShapeSpec, String> now = new java.util.HashMap<ShapeSpec, String>();
  java.util.HashSet<Integer> done = new java.util.HashSet<Integer>();
  boolean selectedChanged = false;

  for (Connection link : connections) {
    if (hollowOnMatchingRim(link)) wrapSnapJointSpin(link);   // corners on corners
    if (!holesLinked(link)) continue;
    if (done.contains(link.parentShapeIdx)) continue;

    // The host at the bottom of the stack leads, unless the selected shape was just edited
    int src = link.parentShapeIdx;
    for (int guard = 0; guard < CONNECTION_MAX_DEPTH; guard++) {
      Connection up = parentOf(src);
      if (up == null || !holesLinked(up)) break;
      src = up.parentShapeIdx;
    }
    ShapeSpec sel = shapes.get(selectedShapeIdx);
    String before = _linkedInner.get(sel);
    if (before != null && !before.equals(innerSignature(sel)) && inSameStack(src, selectedShapeIdx)) {
      src = selectedShapeIdx;
    }

    java.util.HashSet<Integer> group = new java.util.HashSet<Integer>();
    float wall = innerShapeOf(shapes.get(src)).wallMM;
    boolean changed = shareInnerShape(src, wall, group);
    // A tapered neighbour may not have room for that gap. Then all of them get what fits.
    float fits = wall;
    for (int i : group) fits = min(fits, innerShapeOf(shapes.get(i)).wallMM);
    if (fits < wall - 0.01) changed |= shareInnerShape(src, fits, group);

    done.addAll(group);
    for (int i : group) now.put(shapes.get(i), innerSignature(shapes.get(i)));
    if (changed && group.contains(selectedShapeIdx)) selectedChanged = true;
  }
  _linkedInner = now;
  if (selectedChanged) {
    syncUIToSelectedShape();   // loads the record into the globals too
    layoutSecondaryToggles();
  }
}

boolean inSameStack(int a, int b) {
  java.util.HashSet<Integer> seen = new java.util.HashSet<Integer>();
  seen.add(a);
  boolean grew = true;
  while (grew && !seen.contains(b)) {
    grew = false;
    for (Connection c : connections) {
      if (seen.contains(c.parentShapeIdx) == seen.contains(c.childShapeIdx) || !holesLinked(c)) continue;
      seen.add(c.parentShapeIdx);
      seen.add(c.childShapeIdx);
      grew = true;
    }
  }
  return seen.contains(b);
}

// ", same as Shape 2" for the size sliders' captions, or how many when that would not fit the
// sidebar. Empty when the selected shape is not linked to another.
String linkedHoleCaption() {
  if (shapes == null || connections == null) return "";
  String name = "";
  int count = 0;
  for (int i = 0; i < shapes.size(); i++) {
    if (i == selectedShapeIdx || !inSameStack(selectedShapeIdx, i)) continue;
    name = wrapShapeName(i);
    count++;
  }
  if (count == 0) return "";
  return ", same as " + (count == 1 && name.length() <= 10 ? name : count + (count == 1 ? " other" : " others"));
}
