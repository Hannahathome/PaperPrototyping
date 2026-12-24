// GEOMETRY.PDE - The shell and its scaffold, in frame space
//
// Everything here is in ScaffoldShell's FRAME SPACE ("FS"): millimetres, Z-UP, origin at the
// centre of the shell's height. Bottom plane at z = -h/2, top at +h/2, vertex i of a ring at
// angle (i * 360/n + phase). Render.pde converts to Processing's y-down space when drawing.
//
// ---------------------------------------------------------------------------
// PORTED FROM ScaffoldShell/Frame.pde -- KEEP IN STEP
// ---------------------------------------------------------------------------
// buildFrameGeometry() and buildRigGeometry() are copies of the functions of the same name in
// ScaffoldShell/Frame.pde (and the clearance step of frameScadParamsFor()), so a figure shows
// the scaffold ScaffoldShell would export for the same numbers. The shell is given as
// circumscribed diameters directly, instead of being derived from a ShapeSpec's perimeters
// (R = perimeter / (2 n sin(PI/n)) there).
//
// Frame.pde only produces strut CENTRELINES; the solid shape of each strut is decided by the
// OpenSCAD modules (ScaffoldShell/data/template_frame.txt) and FrameSCAD.pde's assembly. The
// parts of that which show in a figure are ported too:
//   - every strut is a plain cylinder() -- flat ends, no rounding;
//   - spheres only at the bottom cage corners and at each rig post's base;
//   - WALL STRUTS: _local_draw_half_edge() extends each by one radius and shaves a wedge flap
//     over its top flap_length (buildWallStrutMesh());
//   - THE TOP TRIM: the whole assembly is differenced with a disc from zTop to zTop + 2r
//     (writeTopTrimSlice()), which cuts every wall strut -- and any rig post reaching that
//     high -- off along ONE HORIZONTAL PLANE. The flat, level tops are what the lid sits on.
// If the strut layout changes in Frame.pde, or the shapes in template_frame.txt or the trim
// in FrameSCAD.pde, change it here too.

// ---------------------------------------------------------------------------
// Rigs: a cuboid mount for a component, standing on posts off the shell floor
// ---------------------------------------------------------------------------

// Offsets are mm in FS: x/y from the axis, z up from the bottom plane. rot is yaw in degrees.
class Rig {
  float w, d, h, offX, offY, offZ, rot;
  String preset = "Custom";
  int holdMode = RIG_HOLD_POSTS;   // posts, or a snap-fit (SnapFit.pde)

  Rig(float w, float d, float h, float ox, float oy, float oz, float rot) {
    this.w = w; this.d = d; this.h = h;
    this.offX = ox; this.offY = oy; this.offZ = oz; this.rot = rot;
  }

  float get(int j) {
    switch (j) {
      case 0: return w;    case 1: return d;    case 2: return h;
      case 3: return offX; case 4: return offY; case 5: return offZ;
      default: return rot;
    }
  }

  void set(int j, float v) {
    switch (j) {
      case 0: w = v; break;    case 1: d = v; break;    case 2: h = v; break;
      case 3: offX = v; break; case 4: offY = v; break; case 5: offZ = v; break;
      default: rot = v; break;
    }
  }
}

final int RIG_NPARAM = 7;
final String[] RIG_PARAM_LABELS = { "Width", "Depth", "Height", "Offset X", "Offset Y", "Offset Z", "Rotation" };
final String[] RIG_PARAM_KEYS   = { "rig_w", "rig_d", "rig_h", "rig_offX", "rig_offY", "rig_offZ", "rig_rot" };
final float[][] RIG_PARAM_RANGE = {
  {5, 120}, {5, 120}, {2, 120}, {-100, 100}, {-100, 100}, {0, 150}, {-180, 180}
};

// Same presets as ScaffoldShell. RIG_PRESET_WDH[k] pairs with RIG_PRESET_NAMES[k + 1];
// "Custom" applies nothing.
final String[] RIG_PRESET_NAMES = {
  "Custom", "M5Atom", "M5Atom lying", "M5Core", "M5Core lying", "M5Core+Ext", "M5Core+Ext lying"
};
final float[][] RIG_PRESET_WDH = {
  {24, 24, 31.5},   // M5Atom standing
  {24, 31.5, 24},   // M5Atom lying
  {54, 17, 54},     // M5Core standing
  {54, 54, 17},     // M5Core lying
  {54, 21, 54},     // M5Core+Ext standing
  {54, 54, 21}      // M5Core+Ext lying
};

// ScaffoldShell's phase: puts edge 0's midpoint at -90 degrees, as its shell does, so the
// wall struts sit in the shell's corners.
float framePhaseDeg(int n) {
  return -90.0 - 180.0 / (float)max(3, n);
}

// ---------------------------------------------------------------------------
// The shell
// ---------------------------------------------------------------------------

class ShellGeometry {
  int n;
  PVector[] bot, top;
  // Inner flaps (FS). Strip flaps: on the wall strip, folded flat under the lids.
  // Lid flaps: on the lids, folded down against the inside of the walls.
  ArrayList<PVector[]> botTabs     = new ArrayList<PVector[]>();
  ArrayList<PVector[]> topTabs     = new ArrayList<PVector[]>();
  ArrayList<PVector[]> botLidFlaps = new ArrayList<PVector[]>();
  ArrayList<PVector[]> topLidFlaps = new ArrayList<PVector[]>();
  ArrayList<PVector>   lidFlapNormals = new ArrayList<PVector>();   // per wall, toward the axis
  float tabDepthUsed;                                               // after the clamps below
}

ShellGeometry buildShellGeometry() {
  ShellGeometry s = new ShellGeometry();
  s.n = max(3, sides);
  s.bot = polygonRing(s.n, bottomDiameter / 2, -shellHeight / 2);
  s.top = polygonRing(s.n, topDiameter / 2,     shellHeight / 2);
  buildInnerTabs(s);
  return s;
}

// ---------------------------------------------------------------------------
// Inner flaps: two sets, one from the wall strip and one from the lids
// ---------------------------------------------------------------------------
//
// PORTED FROM ScaffoldShell's templates -- KEEP IN STEP:
//   STRIP FLAPS  api.pde drawBottomTabContour() / drawTopTabContour(): one on each wall
//                panel's bottom and top edge, folded 90 degrees inward, flat under the lid.
//   LID FLAPS    api.pde drawPolygonLid(): one on each lid edge, folded 90 degrees down
//                (top lid) or up (bottom lid), flat against the inside of the wall.
// Both have the same shape (sizes from Param.pde):
//   - a flap spans HALF its edge (inset = side / 4, flap = 2 x inset), at one end of it;
//   - a straight neck, then angled sides that come in by arrowheadFlare = inset / 3 at the
//     tip. The neck differs: 0.8 of the depth on the strip (tab_neck_ratio), so only its
//     corners are cut off, but 0.2 on the lids (TAB_DEPTH_FRACTION), so those are clearly
//     angled. Checked against exported template PDFs;
//   - depth = tabDepth, clamped to half of either edge and half the panel's slant height.
// On every edge the strip's flap and the lid's flap take the two different halves. Seen
// upright from outside, with "right" the direction of increasing angle (vertex i -> i + 1):
//   bottom edge: strip flap on the LEFT half, lid flap on the RIGHT half;
//   top edge:    strip flap on the RIGHT half, lid flap on the LEFT half.
// (The net draws the strip upside down; the lid template is drawn from outside the lid.)

final float STRIP_NECK_RATIO = 0.8;   // tab_neck_ratio
final float LID_NECK_RATIO   = 0.2;   // TAB_DEPTH_FRACTION
final float TAB_LIFT       = 0.15;   // mm inside the lid / wall, so the paper does not hide it

void buildInnerTabs(ShellGeometry s) {
  int n = s.n;
  float sideBot = PVector.dist(s.bot[0], s.bot[1]);
  float sideTop = PVector.dist(s.top[0], s.top[1]);
  float ap = cos(PI / n);
  float slant = dist(0, 0, shellHeight, ap * (bottomDiameter - topDiameter) / 2);

  float depth = tabDepth;
  depth = min(depth, min(sideBot, sideTop) * 0.5);
  depth = min(depth, slant * 0.5);
  depth = max(0, depth);
  s.tabDepthUsed = depth;
  if (depth <= 0) return;

  for (int i = 0; i < n; i++) {
    int j = (i + 1) % n;
    PVector botMid = PVector.lerp(s.bot[i], s.bot[j], 0.5);
    PVector topMid = PVector.lerp(s.top[i], s.top[j], 0.5);
    PVector toAxis = new PVector(-botMid.x, -botMid.y, 0).normalize();   // square to the edges
    PVector up   = PVector.sub(topMid, botMid).normalize();              // up the wall, square to the edges
    PVector wallIn = PVector.sub(s.bot[j], s.bot[i]).cross(up).normalize();
    if (wallIn.dot(toAxis) < 0) wallIn.mult(-1);                          // inward normal of the wall
    s.lidFlapNormals.add(wallIn);

    // Strip flaps: flat under the lids, pointing at the axis.
    s.botTabs.add(innerTab(s.bot[i], s.bot[j], 0, 0.5, depth, STRIP_NECK_RATIO, sideBot / 4, toAxis, new PVector(0, 0,  TAB_LIFT)));
    s.topTabs.add(innerTab(s.top[i], s.top[j], 0.5, 1, depth, STRIP_NECK_RATIO, sideTop / 4, toAxis, new PVector(0, 0, -TAB_LIFT)));
    // Lid flaps: against the inside of the wall, the other half of each edge.
    PVector lift = PVector.mult(wallIn, TAB_LIFT);
    s.botLidFlaps.add(innerTab(s.bot[i], s.bot[j], 0.5, 1, depth, LID_NECK_RATIO, sideBot / 4, up, lift));
    s.topLidFlaps.add(innerTab(s.top[i], s.top[j], 0, 0.5, depth, LID_NECK_RATIO, sideTop / 4, PVector.mult(up, -1), lift));
  }
}

// One flap on edge a -> b, from fraction u0 to u1 of it, folded so it points along dir
// (a unit vector square to the edge), then moved by shift.
PVector[] innerTab(PVector a, PVector b, float u0, float u1, float depth, float neckRatio, float inset, PVector in, PVector shift) {
  PVector along = PVector.sub(b, a).normalize();
  PVector pL = PVector.lerp(a, b, u0);
  PVector pR = PVector.lerp(a, b, u1);
  float neck = depth * neckRatio;
  float flare = inset / 3;
  PVector[] q = {
    pL.copy(),
    PVector.add(pL, PVector.mult(in, neck)),
    PVector.add(PVector.add(pL, PVector.mult(in, depth)), PVector.mult(along,  flare)),
    PVector.add(PVector.add(pR, PVector.mult(in, depth)), PVector.mult(along, -flare)),
    PVector.add(pR, PVector.mult(in, neck)),
    pR.copy()
  };
  for (PVector v : q) v.add(shift);
  return q;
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

// ---------------------------------------------------------------------------
// The scaffold
// ---------------------------------------------------------------------------

// Every segment is a strut centreline {from, to}. Boxes are {cx, cy, cz, w, d, h, rotDeg}.
class FrameGeometry {
  ArrayList<PVector>   cageVertices        = new ArrayList<PVector>();
  ArrayList<PVector[]> cageRing            = new ArrayList<PVector[]>();  // bottom perimeter
  ArrayList<PVector[]> cageWallStruts      = new ArrayList<PVector[]>();  // bottom -> top
  ArrayList<PVector[]> floorSpokes         = new ArrayList<PVector[]>();  // rim -> axis
  ArrayList<PVector[]> rigPosts            = new ArrayList<PVector[]>();
  ArrayList<PVector[]> rigBottomConnectors = new ArrayList<PVector[]>();
  ArrayList<PVector[]> rigSpines           = new ArrayList<PVector[]>();
  ArrayList<PVector[]> rigBaseLinks        = new ArrayList<PVector[]>();
  ArrayList<float[]>   rigBoxes            = new ArrayList<float[]>();
  ArrayList<PVector>   rigPostBases        = new ArrayList<PVector>();    // sphere at each
  ArrayList<StrutMesh> wallStrutMeshes     = new ArrayList<StrutMesh>();  // solid, trimmed

  // Snap-fit rigs (SnapFit.pde): convex solids as prisms, then the same cut at the shell wall.
  ArrayList<PVector[]> snapSolids          = new ArrayList<PVector[]>();
  ArrayList<ArrayList<PVector[]>> snapClipped = new ArrayList<ArrayList<PVector[]>>();
  ArrayList<PVector[]> snapStruts          = new ArrayList<PVector[]>();  // floor ring
  ArrayList<PVector>   snapCorners         = new ArrayList<PVector>();    // sphere at each
  ArrayList<String>    snapProblems        = new ArrayList<String>();

  float strutRadius;
  float trimZ0, trimZ1, trimR;   // the top trimming slice: z in [trimZ0, trimZ1], radius trimR
  float zBottom, zTop;       // strut-centreline planes
  float highestRigTop;
  boolean valid;
  String problem = "";
}

FrameGeometry buildFrameGeometry() {
  FrameGeometry g = new FrameGeometry();
  int n = max(3, sides);

  // frameScadParamsFor(): the shell pulled in by the clearance.
  float pBotR = bottomDiameter / 2 - clearance;
  float pTopR = topDiameter / 2    - clearance;
  float pH    = shellHeight        - 2 * clearance;

  g.strutRadius = strutRadius;
  g.valid = true;
  if (pH - 2 * strutRadius <= 0) {
    g.valid = false;
    g.problem = "strut radius and clearance exceed the shell height";
  } else if (min(pBotR, pTopR) - strutRadius <= 0) {
    g.valid = false;
    g.problem = "strut radius and clearance exceed the shell radius";
  }
  if (!g.valid) return g;

  // buildFrameGeometry(): strut centrelines, inset by one radius so the strut surface touches
  // the clearance line.
  float eR   = strutRadius;
  float botR = pBotR - eR;
  float topR = pTopR - eR;
  float h    = pH - 2 * eR;

  g.zBottom = -h / 2;
  g.zTop    =  h / 2;

  float phase = framePhaseDeg(n);
  PVector[] bot = new PVector[n];
  PVector[] top = new PVector[n];
  for (int i = 0; i < n; i++) {
    float a = radians(i * 360.0 / n + phase);
    bot[i] = new PVector(botR * cos(a), botR * sin(a), g.zBottom);
    top[i] = new PVector(topR * cos(a), topR * sin(a), g.zTop);
    g.cageVertices.add(bot[i]);
  }
  for (int i = 0; i < n; i++) {
    g.cageRing.add(new PVector[]{ bot[i], bot[(i + 1) % n] });
    g.cageWallStruts.add(new PVector[]{ bot[i], top[i] });
  }

  // writeTopTrimSlice(): translate z = p.height/2 - eR (= zTop), height 2 eR, radius topR + eR.
  g.trimZ0 = g.zTop;
  g.trimZ1 = g.zTop + 2 * eR;
  g.trimR  = pTopR + eR;
  for (PVector[] e : g.cageWallStruts) {
    g.wallStrutMeshes.add(buildWallStrutMesh(e[0], e[1], eR, wallFlapLength, g.trimZ0));
  }

  g.highestRigTop = g.zTop;
  if (rigs.isEmpty()) return g;

  // Floor spokes exist only to carry rigs, so an empty frame does without them.
  PVector axis = new PVector(0, 0, g.zBottom);
  for (int i = 0; i < n; i++) {
    PVector mid = PVector.add(bot[i], bot[(i + 1) % n]).mult(0.5);
    g.floorSpokes.add(new PVector[]{ mid, axis.copy() });
  }

  for (int i = 0; i < rigs.size(); i++) {
    Rig r = rigs.get(i);
    if (r.holdMode == RIG_HOLD_SNAP) buildSnapRigGeometry(g, r, eR, i);
    else buildRigGeometry(g, r, eR, dualStruts, strutSpacing);
  }
  // Snap solids sheared off at the shell wall (the clearance line the cage struts touch).
  if (!g.snapSolids.isEmpty()) snapClipToShell(g, frameShellPlanes(n, pBotR, pTopR, pH));

  // The trim slice cuts the rigs too: a post or spine reaching above zTop loses the part
  // inside the slice (and keeps any part above it, as OpenSCAD would).
  g.rigPosts  = trimVertical(g.rigPosts, g);
  g.rigSpines = trimVertical(g.rigSpines, g);
  return g;
}

// Vertical segments with the trim slice removed. Non-vertical ones pass through untouched;
// the only ones in a frame (ring, spokes, connectors, base links) lie on the floor anyway.
ArrayList<PVector[]> trimVertical(ArrayList<PVector[]> segs, FrameGeometry g) {
  ArrayList<PVector[]> out = new ArrayList<PVector[]>();
  for (PVector[] e : segs) {
    PVector lo = e[0].z <= e[1].z ? e[0] : e[1];
    PVector hi = e[0].z <= e[1].z ? e[1] : e[0];
    boolean vertical = abs(lo.x - hi.x) < 1e-4 && abs(lo.y - hi.y) < 1e-4;
    boolean inside   = dist(0, 0, lo.x, lo.y) <= g.trimR;
    if (!vertical || !inside || hi.z <= g.trimZ0 || lo.z >= g.trimZ1) {
      out.add(e);
      continue;
    }
    if (lo.z < g.trimZ0) out.add(new PVector[]{ lo.copy(), new PVector(lo.x, lo.y, g.trimZ0) });
    if (hi.z > g.trimZ1) out.add(new PVector[]{ new PVector(hi.x, hi.y, g.trimZ1), hi.copy() });
  }
  return out;
}

// ---------------------------------------------------------------------------
// Wall struts as solids: _local_draw_half_edge() + the top trim
// ---------------------------------------------------------------------------
//
// In the strut's own frame (z along it, y sideways along the shell's perimeter):
//   - a cylinder of radius r from t = 0 to t = d + r (one radius past the top corner);
//   - a wedge cutter removes local y > yCut(t) over the top flap_length, where yCut runs
//     linearly from r (no cut) at t = d + r - flap to 0 (the centre line) at the tip;
//   - then the trim slice removes everything above the global plane z = zTop.
// So each cross-section is a circle clipped by the line y = yCut: an arc plus a chord. The
// mesh samples it at fixed counts, so slices join up into quads, and every surface line is
// cut where it crosses z = zTop. The cap left there is flat and horizontal.
//
// WHICH SIDE IS TAPERED -- DIFFERS FROM THE .SCAD ON PURPOSE. The taper makes room for the top
// lid's flap, which folds down beside the strut. That flap starts at top[i] and runs toward
// top[i + 1] (buildInnerTabs()), so the cut faces increasing angle on every strut.
// _local_draw_half_edge() instead takes its y from the strut's lean, atan2(v.y, v.x), which
// only lands on the flap's side when the shell widens upward: when it narrows upward the cut
// is on the opposite side, and on a straight prism every cut faces +y.

final int FLAP_ARC_N   = 25;   // samples on the round part, both ends included
final int FLAP_CHORD_N = 6;    // samples on the flat cut, both ends included
final int FLAP_SLICES  = 24;   // slices over the tapered part

class StrutMesh {
  PVector[][] pts;     // [line][slice], frame space. Lines run along the strut.
  PVector[][] nrm;
  int arcLines;        // lines [0, arcLines) are the round surface, the rest the flat cut
  PVector bottomNormal;
}

StrutMesh buildWallStrutMesh(PVector p1, PVector p2, float r, float flap, float zTrim) {
  PVector v = PVector.sub(p2, p1);
  float d = v.mag();
  float a = atan2(p1.y, p1.x);                 // the corner's angle around the axis

  PVector zl = PVector.div(v, d);
  PVector yl = new PVector(-sin(a), cos(a), 0); // increasing angle: the lid flap's side
  PVector xl = yl.cross(zl);                    // unit: the strut leans radially, square to yl

  float ext = d + r;
  float h80 = ext - flap;                    // where the taper begins

  // Slice positions along the axis: dense only where the cross-section changes.
  FloatList ts = new FloatList();
  ts.append(0);
  float tStart = flap > 0 ? max(0, h80) : ext;
  if (tStart > 0) ts.append(tStart);
  if (flap > 0) for (int i = 1; i <= FLAP_SLICES; i++) ts.append(lerp(tStart, ext, i / (float)FLAP_SLICES));

  int nS = ts.size();
  int nL = FLAP_ARC_N + FLAP_CHORD_N;
  StrutMesh m = new StrutMesh();
  m.pts = new PVector[nL][nS];
  m.nrm = new PVector[nL][nS];
  m.arcLines = FLAP_ARC_N;
  m.bottomNormal = PVector.mult(zl, -1);

  // The wedge's cut face, outward: local (0, 1, r/flap).
  PVector cutN = flap > 0 ? PVector.add(yl, PVector.mult(zl, r / flap)).normalize() : yl.copy();

  for (int s = 0; s < nS; s++) {
    float t = ts.get(s);
    float c = (flap > 0 && t > h80) ? r * (1 - (t - h80) / flap) : r;
    c = constrain(c, 0, r);
    float alpha = asin(c / r);
    PVector axisPt = PVector.add(p1, PVector.mult(zl, t));

    for (int j = 0; j < FLAP_ARC_N; j++) {
      float th = lerp(PI - alpha, TWO_PI + alpha, j / (float)(FLAP_ARC_N - 1));
      PVector radial = PVector.add(PVector.mult(xl, cos(th)), PVector.mult(yl, sin(th)));
      m.pts[j][s] = PVector.add(axisPt, PVector.mult(radial, r));
      m.nrm[j][s] = radial;
    }
    float half = r * cos(alpha);
    for (int k = 0; k < FLAP_CHORD_N; k++) {
      float x = lerp(half, -half, k / (float)(FLAP_CHORD_N - 1));   // arc end -> arc start
      m.pts[FLAP_ARC_N + k][s] = PVector.add(axisPt, PVector.add(PVector.mult(xl, x), PVector.mult(yl, c)));
      m.nrm[FLAP_ARC_N + k][s] = cutN;
    }
  }

  // The trim: cut every line where it crosses z = zTrim; the rest of it collapses onto that
  // point, so the strut ends in a flat horizontal cap made of each line's last point.
  for (int j = 0; j < nL; j++) {
    for (int s = 1; s < nS; s++) {
      PVector prev = m.pts[j][s - 1], cur = m.pts[j][s];
      if (cur.z <= zTrim) continue;
      PVector cut = prev.z >= zTrim ? prev.copy()
                  : PVector.lerp(prev, cur, (zTrim - prev.z) / (cur.z - prev.z));
      for (int q = s; q < nS; q++) m.pts[j][q] = cut;
      break;
    }
  }
  return m;
}

// One rig's posts, spine, connectors, base link and reference box.
void buildRigGeometry(FrameGeometry g, Rig r, float eR, boolean dual, float spacing) {
  float hx = r.w / 2;
  float hy = r.d / 2;
  float zCuboidBot = g.zBottom + r.offZ - eR * 2;
  float zCuboidTop = zCuboidBot + r.h;
  g.highestRigTop = max(g.highestRigTop, zCuboidTop);

  PVector centerStart = new PVector(r.offX, r.offY, g.zBottom);
  PVector centerEnd   = new PVector(r.offX, r.offY, zCuboidBot);
  g.rigSpines.add(new PVector[]{ centerStart, centerEnd });
  g.rigBaseLinks.add(new PVector[]{ new PVector(0, 0, g.zBottom), centerStart.copy() });

  // Post positions relative to the rig centre, before yaw. Dual mode puts two posts on each
  // face, spread along that face by the strut spacing.
  float halfSp = spacing / 2;
  float[][] locals = dual ? new float[][]{
    {-halfSp,      hy + eR}, { halfSp,      hy + eR},
    {-halfSp,   -(hy + eR)}, { halfSp,   -(hy + eR)},
    { hx + eR,     -halfSp}, { hx + eR,      halfSp},
    {-(hx + eR),   -halfSp}, {-(hx + eR),    halfSp}
  } : new float[][]{
    {0,  hy + eR},
    {0, -(hy + eR)},
    { hx + eR, 0},
    {-(hx + eR), 0}
  };

  float rad = radians(r.rot);
  float c = cos(rad), sn = sin(rad);
  for (float[] loc : locals) {
    float rx = loc[0] * c - loc[1] * sn;
    float ry = loc[0] * sn + loc[1] * c;
    PVector base = new PVector(r.offX + rx, r.offY + ry, g.zBottom);
    PVector tip  = new PVector(r.offX + rx, r.offY + ry, zCuboidTop);
    g.rigPosts.add(new PVector[]{ base, tip });
    g.rigPostBases.add(base.copy());
    g.rigBottomConnectors.add(new PVector[]{ centerStart.copy(), base.copy() });
  }

  g.rigBoxes.add(new float[]{ r.offX, r.offY, zCuboidBot + r.h / 2, r.w, r.d, r.h, r.rot });
}
