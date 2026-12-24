//----------------------------------------------------------------------
// PAIRMARKS.PDE - Where the pairing marks of a connection are printed
//
// Each connection has its own coloured symbol (Connection.pde draws it). It is printed small,
// on the paper that does the joining:
//
//   - the child: on every tab of the lid that mates with the host, outer and, for a hollow
//     child, inner;
//   - the host: beside every slit those tabs go through, on the side that stays paper;
//   - a rim joint (two lids of the same size, no slits): on every tab of both lids.
//   - a tube that goes into its host without its donut lid: on the mating tabs of its outer
//     and inner walls instead (drawChildWallTabMarks).
//
// So whichever tab or slit you are holding, it says where it goes. The marks beside the
// slits go on the side the child covers, so the finished model does not show them.
//
// The symbol in the middle of the joint is still drawn on screen, where it shows the joint at
// a glance, but it is not printed (drawCentrePairMark).
//
// Everything here is in lid-local mm (LidFrame.pde): edge 0's middle at (0, -apothem), a tab
// on the second half of its edge, as drawPolygonLid(), drawPolygonLidHollow() and
// drawRectangularLid() cut them.
//----------------------------------------------------------------------

final float PAIR_MARK_MAX_MM = 2.5;   // "little": never larger than this
final float PAIR_MARK_SLIT_GAP_MM = 1.0;

// The joint's own mark, at the current origin: on screen only.
void drawCentrePairMark(Connection c) {
  if (bSavePDF || bExportingCutFile) return;
  drawConnectionPairMark(c);
}

// A tab's middle and size, lid-local mm, with the angle its edge is turned by.
class TabSpot {
  PVector at;
  float r, deg;
  TabSpot(PVector at, float r, float deg) { this.at = at; this.r = r; this.deg = deg; }
}

// The outer tabs of one of the loaded shape's lids.
ArrayList<TabSpot> lidOuterTabSpots(Connection c, boolean isTop) {
  ArrayList<TabSpot> out = new ArrayList<TabSpot>();
  LidRim rim = lidRim(isTop);
  boolean rect = rim.isRect();
  float ap = rimInradiusMM(rim);
  for (int i = 0; i < rim.n; i++) {
    float edge = rect && i % 2 == 1 ? rim.b : rim.a;
    float dist = rect ? (i % 2 == 0 ? rim.b : rim.a) / 2 : ap;
    float t = sideTabPx(edge * MM_current, rect ? panelWallPx(i) : cylinderH_px) / MM_current;
    float deg = i * 360.0 / rim.n;
    float r = pairMarkRadiusMM(c, min(t * 0.3, edge * 0.12));
    out.add(new TabSpot(rotatedBy(edge / 4, -(dist + t / 2), deg), r, deg));
  }
  return out;
}

// The inner tabs round the hole of the loaded shape's lid: the first half of each inner edge,
// pointing into the hole (drawPolygonLidHollow).
ArrayList<TabSpot> lidInnerTabSpots(Connection c, boolean isTop) {
  ArrayList<TabSpot> out = new ArrayList<TabSpot>();
  if (!lidIsRing(isTop)) return out;   // a closed end has no hole
  int n = innerSideCount();
  float edge = innerEdgePx(isTop) / MM_current;
  float ap = (edge / 2) / tan(PI / n);
  float t = innerTabDepthPx(ap * MM_current) / MM_current;
  float rot = innerShapeOn() ? holePageRotation(innerShapeRotation, isTop) : 0;
  for (int i = 0; i < n; i++) {
    float deg = rot + i * 360.0 / n;
    float r = pairMarkRadiusMM(c, min(t * 0.3, edge * 0.12));
    out.add(new TabSpot(rotatedBy(-edge / 4, -ap + t / 2, deg), r, deg));
  }
  return out;
}

float pairMarkRadiusMM(Connection c, float room) {
  return max(0, min(min(connectionMarkRadiusMM(c), PAIR_MARK_MAX_MM), room));
}

// Draws the mark on each spot. origin: lid-local mm of the current origin.
void drawPairMarksAt(Connection c, ArrayList<TabSpot> spots, PVector origin) {
  for (TabSpot s : spots) {
    if (s.r <= 0) continue;
    pushMatrix();
    translate((s.at.x - origin.x) * MM_current, (s.at.y - origin.y) * MM_current);
    rotate(radians(s.deg));
    drawConnectionPairMark(c, s.r * MM_current);
    popMatrix();
  }
}

// The child's end: every tab of its mating lid. Call inside that lid's matrix with the origin
// at the lid's centre. The child's globals are loaded.
void drawChildTabMarks(Connection c, boolean isTop) {
  drawPairMarksAt(c, lidOuterTabSpots(c, isTop), new PVector());
  if (hollowConnectable(shapes.get(c.childShapeIdx))) drawPairMarksAt(c, lidInnerTabSpots(c, isTop), new PVector());
}

// The host's end on a lid, with the origin at the joint (c.posLocal). The host's globals are
// loaded. A rim joint marks the host's own tabs; slits get a mark beside each.
void drawHostLidMarks(Connection c, boolean isTop) {
  if (connectionNeedsNoCut(c)) {
    drawPairMarksAt(c, lidOuterTabSpots(c, isTop), c.posLocal);
    if (holesLinked(c)) drawPairMarksAt(c, lidInnerTabSpots(c, isTop), c.posLocal);
  }
  ShapeSpec host = shapes.get(c.parentShapeIdx);
  PVector[] rim = rimPolygonMM(lidRim(host, isTop));
  PVector[] hole = hollowConnectable(host) && lidIsRing(host, isTop) ? lidHolePolygonMM(host, isTop) : null;
  drawSlitMarks(c, outerSlitsMM(c), true, rim, hole);
  drawSlitMarks(c, innerSlitsMM(c), false, rim, hole);
}

// The host's end on a wall, with the origin at the joint.
void drawHostWallMarks(Connection c) {
  drawSlitMarks(c, outerSlitsMM(c), true, null, null);
  drawSlitMarks(c, innerSlitsMM(c), false, null, null);
}

// A mark beside each slit (segments relative to the joint, mm). Outer slits: on the side
// towards the joint's middle; inner ones: away from it. Both are under the child once it is
// on. If that side is not paper (off the lid, or in its hole), the other side; if neither,
// none. rim / hole: the host lid's outline and hole about its centre, null on a wall.
void drawSlitMarks(Connection c, ArrayList<PVector[]> slits, boolean inward, PVector[] rim, PVector[] hole) {
  for (PVector[] s : slits) {
    PVector mid = PVector.add(s[0], s[1]).mult(0.5);
    PVector along = PVector.sub(s[1], s[0]);
    float len = along.mag();
    if (len < 1e-4) continue;
    float r = pairMarkRadiusMM(c, len * 0.3);
    if (r <= 0) continue;
    PVector nrm = new PVector(-along.y / len, along.x / len);
    if ((PVector.dot(nrm, mid) > 0) == inward) nrm.mult(-1);   // towards the middle when inward
    float off = r + PAIR_MARK_SLIT_GAP_MM;
    PVector chosen = null;
    for (int side = 0; side < 2 && chosen == null; side++) {
      PVector p = PVector.add(mid, PVector.mult(nrm, side == 0 ? off : -off));
      if (rim == null || onLidPaper(PVector.add(p, c.posLocal), r, rim, hole)) chosen = p;
    }
    if (chosen == null) continue;
    pushMatrix();
    translate(chosen.x * MM_current, chosen.y * MM_current);
    rotate(atan2(along.y, along.x));
    drawConnectionPairMark(c, r * MM_current);
    popMatrix();
  }
}

// Is a disc of radius r (mm) at p all on the lid's paper: inside its outline, outside its
// hole, and clear of both edges?
boolean onLidPaper(PVector p, float r, PVector[] rim, PVector[] hole) {
  if (!pointInPoly(rim, p.x, p.y)) return false;
  if (hole != null && pointInPoly(hole, p.x, p.y)) return false;
  for (PVector[] poly : hole == null ? new PVector[][]{ rim } : new PVector[][]{ rim, hole }) {
    for (int i = 0; i < poly.length; i++) {
      if (pointSegment(p, poly[i], poly[(i + 1) % poly.length]) < r) return false;
    }
  }
  return true;
}

// ---------------------------------------------------------------------------
// A tube without its donut lid
// ---------------------------------------------------------------------------

// A tube standing in a joint without its donut lid (jointDropsChildLid, HollowJoint.pde)
// mates by its walls' tabs, so the marks go there: on every bottom tab (or top tab, when it
// stands on its top end) of the outer wall and of the inner wall. Call at the strip origin,
// where drawConnectionSlitsOnPanels() is called.
void drawChildWallTabMarks() {
  if (bExportingCutFile || connections == null || connections.isEmpty() || _drawingShapeIdx < 0) return;
  if (!sidePanelFrameAvailable()) return;
  for (Connection c : connections) {
    if (c.childShapeIdx != _drawingShapeIdx || !jointDropsChildLid(c)) continue;
    boolean top = c.childFlipped;
    SidePanelPose[] poses = sidePanelPosesPx();
    if (poses != null) {
      for (SidePanelPose p : poses) {
        if (p == null) continue;
        float edge = top ? sidePanelTopEdgePx(p.index) : sidePanelBottomEdgePx(p.index);
        float t = sideTabPx(edge, panelWallPx(p.index));
        drawWallTabMark(c, p, sidePanelHeightPx(p.index), edge, t, top, false);
      }
    }
    InnerWall w = innerWallOf();
    if (w == null) continue;
    for (InnerPiece piece : innerWallPieces(w)) {
      SidePanelPose[] ip = new SidePanelPose[w.n];
      _fillSidePanelPoses(ip, piece.from, piece.to, w.top[0], w.bot[0], w.h, piece.x, piece.y, 0);
      float edge = top ? w.top[0] : w.bot[0];
      float t = min(w.tabDepth, 0.5 * min(w.top[0], w.bot[0]));
      for (int k = piece.from; k < piece.to; k++) {
        if (ip[k] != null) drawWallTabMark(c, ip[k], w.h, edge, t, top, true);
      }
    }
  }
}

// The mark on one panel's mating tab. The panel's frame has its middle at the origin and
// the bottom rim at -h/2 (SidePanelFrame.pde). Outer wall: bottom tab on the right half, top
// tab on the left; the inner wall the other way round (drawBottomTabContour, api.pde).
void drawWallTabMark(Connection c, SidePanelPose p, float hPx, float edgePx, float tabPx, boolean top, boolean inner) {
  float r = pairMarkRadiusMM(c, min(tabPx * 0.3, edgePx * 0.12) / MM_current);
  if (r <= 0) return;
  float side = (top ? -1 : 1) * (inner ? -1 : 1);
  pushMatrix();
  translate(p.originPx.x, p.originPx.y);
  rotate(p.rotRad);
  translate(side * edgePx / 4, top ? hPx / 2 + tabPx / 2 : -hPx / 2 - tabPx / 2);
  drawConnectionPairMark(c, r * MM_current);
  popMatrix();
}
