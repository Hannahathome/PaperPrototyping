// RENDER.PDE - Drawing one cell's shape, and the primitives
//
// Each cell has its own off-screen P3D buffer the size of its shape area (cellBufs, on
// screen) and all of them use the same camera (Camera.pde), so every shape in the table is
// seen from the same side at the same scale.
//
// Frame space -> Processing: (x, y, z) -> (x, -z, -y), as in ScaffoldShellFigures, so the
// shape is the real one, not its mirror image. Faces go through quadP() / polygonP(), which
// order their corners to agree with the outward normal: the mapping is a reflection, so a
// face's corner order cannot be trusted to survive it, and Processing lights a face that
// it thinks is turned away with ambient light only.

ArrayList<PGraphics> cellBufs = new ArrayList<PGraphics>();

void renderCellsOnScreen(TableLayout L) {
  int w = max(4, round(L.cellW));
  int h = max(4, round(L.cellH - L.labelH));
  // Rebuild the buffers when their number or size changes
  if (cellBufs.size() != L.cells.size()
      || (!cellBufs.isEmpty() && (cellBufs.get(0).width != w || cellBufs.get(0).height != h))) {
    for (PGraphics b : cellBufs) b.dispose();
    cellBufs.clear();
    for (int i = 0; i < L.cells.size(); i++) {
      PGraphics b = createGraphics(w, h, P3D);
      b.smooth(4);
      cellBufs.add(b);
    }
  }
  for (int i = 0; i < L.cells.size(); i++) renderCell(cellBufs.get(i), L.cells.get(i), L, 1, false);
}

// transparent: a clear background instead of white (export only: on screen a clear
// buffer would give the edges a dark fringe).
void renderCell(PGraphics pg, Cell c, TableLayout L, float k, boolean transparent) {
  ShapeGeom s = buildShape(c, L.wallUsed);
  pg.beginDraw();
  pg.clear();
  if (!transparent) pg.background(CLR_PANEL);

  applyProjection(pg);
  pg.ambientLight(LIGHT_AMBIENT, LIGHT_AMBIENT, LIGHT_AMBIENT);
  pg.directionalLight(LIGHT_KEY, LIGHT_KEY, LIGHT_KEY, 0.45, -0.1, -1);
  pg.directionalLight(LIGHT_FILL, LIGHT_FILL, LIGHT_FILL, -0.7, 0.2, -0.3);
  applyModelView(pg, L, k);

  drawShapeFaces(pg, s);
  drawShapeEdges(pg, s, c);
  pg.endDraw();
}

void drawShapeFaces(PGraphics pg, ShapeGeom s) {
  int n = s.n;
  pg.pushStyle();
  pg.noStroke();

  // Outside walls
  pg.fill(CLR_SHELL);
  pg.beginShape(QUADS);
  for (int seg = 0; seg < 2; seg++) {
    PVector[] lo = s.outer[2 * seg], hi = s.outer[2 * seg + 1];   // rings 0-1, then 2-3
    for (int i = 0; i < n; i++) {
      int j = (i + 1) % n;
      PVector nw = toP(wallNormalFS(lo[i], lo[j], hi[i]));
      quadP(pg, toP(lo[i]), toP(lo[j]), toP(hi[j]), toP(hi[i]), nw, nw, nw, nw);
    }
  }
  pg.endShape();

  PVector up = new PVector(0, -1, 0), down = new PVector(0, 1, 0);
  // Top and bottom lids: whole polygons, or rings when hollow
  ringFace(pg, n, s.rIn[3], s.rOut[3],  shapeHeight / 2, up);
  ringFace(pg, n, s.rIn[0], s.rOut[0], -shapeHeight / 2, down);
  drawJointFaces(pg, s);

  if (s.inner != null) {

    // Inside walls, facing the axis
    pg.fill(CLR_INNER);
    pg.beginShape(QUADS);
    for (int seg = 0; seg < 2; seg++) {
      PVector[] lo = s.inner[2 * seg], hi = s.inner[2 * seg + 1];
      for (int i = 0; i < n; i++) {
        int j = (i + 1) % n;
        PVector nw = toP(wallNormalFS(lo[i], lo[j], hi[i])).mult(-1);
        quadP(pg, toP(lo[i]), toP(lo[j]), toP(hi[j]), toP(hi[i]), nw, nw, nw, nw);
      }
    }
    pg.endShape();
  }
  pg.popStyle();
}

void drawShapeEdges(PGraphics pg, ShapeGeom s, Cell c) {
  int n = s.n;
  boolean fold = midIsFold(c.profile);
  pg.pushStyle();
  pg.noFill();
  pg.strokeWeight(edgeWeight);
  PVector[][][] sets = s.inner == null ? new PVector[][][]{ s.outer } : new PVector[][][]{ s.outer, s.inner };
  for (PVector[][] rings : sets) {
    for (int i = 0; i < n; i++) {
      int j = (i + 1) % n;
      pg.stroke(CLR_EDGE);
      lineFS(pg, rings[0][i], rings[0][j]);
      lineFS(pg, rings[3][i], rings[3][j]);
      lineFS(pg, rings[0][i], rings[1][i]);
      lineFS(pg, rings[2][i], rings[3][i]);
      if (s.stepped) {
        lineFS(pg, rings[1][i], rings[1][j]);
        lineFS(pg, rings[2][i], rings[2][j]);
      } else if (fold || showMidFold) {
        pg.stroke(fold ? CLR_EDGE : CLR_FOLD);
        lineFS(pg, rings[1][i], rings[1][j]);
      }
    }
  }
  pg.popStyle();
}

// The joint, at z = 0. Two lids meet there: the lower shape's top lid (radii rIn[1]..rOut[1])
// and the upper shape's bottom lid (rIn[2]..rOut[2]). All rings are concentric polygons with
// the same corners, so everything is a band of radii. Paper is where either lid is. Seen
// from ABOVE is the part of it outside the upper shape's walls (r > rOut[2], or in its hole,
// r < rIn[2]); seen from BELOW, the part outside the lower shape's walls. Each visible band
// is drawn once, facing that way. A flush joint leaves no band at all; a stepped one gives
// the ledge, and when hollow the step of the hole too.
void drawJointFaces(PGraphics pg, ShapeGeom s) {
  float[][] paper = unionBands(new float[]{ s.rIn[1], s.rOut[1] }, new float[]{ s.rIn[2], s.rOut[2] });
  float big = 1e6;
  float[][] fromAbove = { { 0, s.rIn[2] }, { s.rOut[2], big } };
  float[][] fromBelow = { { 0, s.rIn[1] }, { s.rOut[1], big } };
  for (float[] p : paper) {
    for (float[] v : fromAbove) bandFace(pg, s.n, p, v, new PVector(0, -1, 0));
    for (float[] v : fromBelow) bandFace(pg, s.n, p, v, new PVector(0,  1, 0));
  }
}

void bandFace(PGraphics pg, int n, float[] a, float[] b, PVector normal) {
  float lo = max(a[0], b[0]), hi = min(a[1], b[1]);
  if (hi - lo > 1e-3) ringFace(pg, n, lo, hi, 0, normal);
}

float[][] unionBands(float[] a, float[] b) {
  if (a[0] > b[0]) { float[] t = a; a = b; b = t; }
  if (b[0] <= a[1]) return new float[][]{ { a[0], max(a[1], b[1]) } };
  return new float[][]{ a, b };
}

// A flat band between two concentric polygons of radius rIn and rOut at height z (FS), or
// the whole polygon when rIn is 0. normal is in Processing space.
void ringFace(PGraphics pg, int n, float rIn, float rOut, float z, PVector normal) {
  PVector[] o = polygonRing(n, rOut, z);
  if (rIn < 1e-3) {
    polygonP(pg, toP(o), normal);
    return;
  }
  PVector[] in = polygonRing(n, rIn, z);
  pg.beginShape(QUADS);
  for (int i = 0; i < n; i++) {
    int j = (i + 1) % n;
    quadP(pg, toP(o[i]), toP(o[j]), toP(in[j]), toP(in[i]), normal, normal, normal, normal);
  }
  pg.endShape();
}

// Outward normal of the wall face spanned by a -> b (along the ring) and a -> c (up the
// wall), pointing away from the axis. Frame space.
PVector wallNormalFS(PVector a, PVector b, PVector c) {
  PVector n = PVector.sub(b, a).cross(PVector.sub(c, a));
  PVector out = new PVector(a.x + b.x, a.y + b.y, 0);
  if (n.dot(out) < 0) n.mult(-1);
  return n.normalize();
}

// ---------------------------------------------------------------------------
// Primitives (from ScaffoldShellFigures/Render.pde)
// ---------------------------------------------------------------------------

PVector toP(PVector fs) {
  return new PVector(fs.x, -fs.z, -fs.y);
}

PVector[] toP(PVector[] fs) {
  PVector[] out = new PVector[fs.length];
  for (int i = 0; i < fs.length; i++) out[i] = toP(fs[i]);
  return out;
}

void lineFS(PGraphics pg, PVector a, PVector b) {
  pg.line(a.x, -a.z, -a.y, b.x, -b.z, -b.y);
}

// Newell normal: the winding normal of a polygon, robust to collapsed corners.
PVector windingNormal(PVector[] q) {
  PVector w = new PVector();
  for (int i = 0; i < q.length; i++) {
    PVector a = q[i], b = q[(i + 1) % q.length];
    w.x += (a.y - b.y) * (a.z + b.z);
    w.y += (a.z - b.z) * (a.x + b.x);
    w.z += (a.x - b.x) * (a.y + b.y);
  }
  return w;
}

void quadP(PGraphics pg, PVector a, PVector b, PVector c, PVector d,
           PVector na, PVector nb, PVector nc, PVector nd) {
  PVector nSum = PVector.add(PVector.add(na, nb), PVector.add(nc, nd));
  if (windingNormal(new PVector[]{ a, b, c, d }).dot(nSum) >= 0) {
    vertexN(pg, a, na); vertexN(pg, b, nb); vertexN(pg, c, nc); vertexN(pg, d, nd);
  } else {
    vertexN(pg, a, na); vertexN(pg, d, nd); vertexN(pg, c, nc); vertexN(pg, b, nb);
  }
}

void polygonP(PGraphics pg, PVector[] pts, PVector n) {
  boolean forward = windingNormal(pts).dot(n) >= 0;
  pg.beginShape();
  pg.normal(n.x, n.y, n.z);
  for (int i = 0; i < pts.length; i++) {
    PVector v = pts[forward ? i : pts.length - 1 - i];
    pg.vertex(v.x, v.y, v.z);
  }
  pg.endShape(CLOSE);
}

void vertexN(PGraphics pg, PVector v, PVector n) {
  pg.normal(n.x, n.y, n.z);
  pg.vertex(v.x, v.y, v.z);
}
