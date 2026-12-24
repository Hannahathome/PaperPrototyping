// GEOMETRY.PDE - One shape of the table: two stacked frustums, solid or hollow
//
// Frame space as in ScaffoldShellFigures: mm, z-up, the shape's centre at the origin.
// Four rings of n corners each, corner radii from the profile's ratios x baseDiameter / 2:
//   0  bottom of the lower shape   z = -H/2
//   1  top of the lower shape      z = 0
//   2  bottom of the upper shape   z = 0
//   3  top of the upper shape      z = H/2
// Rings 1 and 2 are the same when the profile is flush. When it is stepped, the smaller of
// the two sits centred on the larger, and the ring between them is the larger lid's ledge.
// Hollow: each shape keeps its own hole (r - wall), so at a step the hole changes size too,
// with a ledge of its own inside (ScaffoldShellSnap's HollowJoint.pde: a ring lid stays a
// ring, the host is never opened up further).
//
// Hollow follows ScaffoldShellSnap's hollow mode with the same polygon inside: the inner
// rings have the same corners, at radius r - wall. That is the wall measured corner to
// corner, as the cut patterns do (the perpendicular gap between the walls is a bit
// smaller: wall x cos(180/n)). One wall thickness serves the whole table, limited to
// 0.8 of the narrowest hollow radius (Table.pde), as ScaffoldShellSnap limits it.
//
// The corner phase is ScaffoldShell's: edge 0's midpoint at -90 degrees, so with the
// default view a flat face, not a corner, looks at the viewer.

class ShapeGeom {
  int n;
  PVector[][] outer = new PVector[4][];   // rings 0..3, see above
  boolean stepped;
  PVector[][] inner;                      // null when solid
  float[] rOut = new float[4];            // corner radius of each ring
  float[] rIn  = new float[4];            // of the hole; 0 when solid
}

ShapeGeom buildShape(Cell c, float wall) {
  ShapeGeom s = new ShapeGeom();
  s.n = max(3, c.sides);
  s.stepped = isStepped(c.profile);
  float[] z = { -shapeHeight / 2, 0, 0, shapeHeight / 2 };
  int[] level = { 3, 2, 1, 0 };   // ring -> profile level (the profile lists the top first)
  for (int i = 0; i < 4; i++) {
    float r = profileRatio(c.profile, level[i]) * baseDiameter / 2;
    s.outer[i] = polygonRing(s.n, r, z[i]);
    s.rOut[i] = r;
  }
  if (c.hollow) {
    s.inner = new PVector[4][];
    for (int i = 0; i < 4; i++) {
      float r = profileRatio(c.profile, level[i]) * baseDiameter / 2;
      s.rIn[i] = max(0.5, r - wall);
      s.inner[i] = polygonRing(s.n, s.rIn[i], z[i]);
    }
  }
  return s;
}

float framePhaseDeg(int n) {
  return -90.0 - 180.0 / (float)max(3, n);
}

PVector[] polygonRing(int n, float r, float z) {
  PVector[] ring = new PVector[n];
  float phase = framePhaseDeg(n);
  for (int i = 0; i < n; i++) {
    float a = radians(i * 360.0 / n + phase);
    ring[i] = new PVector(r * cos(a), r * sin(a), z);
  }
  return ring;
}

// Whether the middle is a real corner of the silhouette (the walls above and below meet at
// an angle, or there is a step) rather than a straight wall passing through it.
boolean midIsFold(int profile) {
  if (isStepped(profile)) return true;
  float t = profileRatio(profile, 0), m = profileRatio(profile, 1), b = profileRatio(profile, 3);
  return abs((t + b) / 2 - m) > 1e-4;
}

// Largest size of any shape in the table, for one zoom that fits them all.
float tableExtentMM() {
  float d = max(smallRatio, largeRatio) * baseDiameter;
  return sqrt(d * d + shapeHeight * shapeHeight);
}
