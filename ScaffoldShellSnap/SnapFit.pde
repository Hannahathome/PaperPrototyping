// SNAPFIT.PDE - Snap-fit rigs: a component is pushed in from above and clicks into place
//
// A post rig (buildRigGeometry in Frame.pde) only stops a component sliding sideways;
// nothing holds it down. A snap-fit rig clamps it:
//
//   - four CORNER WALLS: an L-shaped wall around each corner, standing on the bed and
//     rising a little past the component's bottom so it cannot slide. On its inside a 45
//     degree CORBEL is the ledge the component rests on;
//   - two flat CANTILEVER BEAMS, centred on the component's two long sides, rising from a
//     rigid floor bar. Pushing the component in spreads them outward; at the top their HOOKS
//     spring back over its top edge.
//
// The return face of the hook is angled (45 degrees by default), so a firm pull takes the
// component out again. At 90 degrees it would be permanent.
//
// CLAMP. The angled return face meets the component's top edge a little BELOW the top
// (SnapSpec.clamp), so a seated component keeps both beams bent outward by about that much.
// They press it down onto its ledges and centre it between them, instead of leaving a gap
// it can rattle in. A flat (90 degree) return face cannot do that and sits flush instead.
//
// ---------------------------------------------------------------------------
// PRINTED WITHOUT SUPPORT
// ---------------------------------------------------------------------------
// The scaffold prints upright, floor on the bed, and nothing in a snap-fit rig may overhang
// more than 45 degrees from vertical: the floor bar, beams and corner walls stand on the
// bed, the ledges are 45 degree corbels grown out of the walls, the root fillets are 45
// degrees, and so is the hook's underside at the default return angle. A steeper return
// angle is allowed but flagged. SnapFitSelfTest.pde checks every solid's faces.
//
// ---------------------------------------------------------------------------
// SIZING
// ---------------------------------------------------------------------------
// A straight rectangular cantilever, fixed at its root, deflected by y at its tip:
//
//     strain = 1.5 * t * y / L^2
//
// t is the beam thickness in the bending direction, L the flexing length, y the hook's
// overlap over the component (the fit clearance is free play, not deflection). The beams
// are printed upright, so the bending stress runs ACROSS the layer lines -- the weak
// direction. The allowed strain therefore defaults to 1.2%, not PLA's nominal 2%.
//
// The beams root on the floor bar, not on the ledges, so even a short component gets a
// long beam.
//
// The THICKNESS is not a setting: it is sized per rig, as thick as the strain allows with
// a margin (SNAP_STRAIN_MARGIN), between beamTMin and beamTMax. A long beam is otherwise
// floppy and fragile to print; a short one would otherwise break. Only when even beamTMin
// strains too much is the rig flagged.
//
// ---------------------------------------------------------------------------
// RIG-LOCAL SPACE
// ---------------------------------------------------------------------------
// Built in a rig-local space and then placed in frame space: x along the component's LONG
// side, y across it, z unchanged (frame space). If the rig is deeper than it is wide, the
// local frame is turned 90 degrees, so the beams always land on the long sides. Equal sides
// put them on +-y. The OpenSCAD module rigSnapFit() in data/template_frame.txt does the same
// arithmetic; keep the two in step.

final int RIG_HOLD_POSTS = 0;
final int RIG_HOLD_SNAP  = 1;
String[] RIG_HOLD_NAMES = { "Posts", "Snap-fit" };

// Snap-fit settings for one shape's scaffold, shared by all its snap-fit rigs: they are
// about the material and the printer, not about one component. Millimetres and degrees.
class SnapSpec {
  float beamTMin  = 1.2;   // thinnest beam the sizing may choose (bending direction)
  float beamTMax  = 3.0;   // thickest
  float beamW     = 6;     // beam width, along the component's side
  float overlap   = 1.0;   // how far the hook reaches over the component's top edge
  float leadInDeg = 30;    // lead-in face, from vertical: lower is an easier push
  float returnDeg = 45;    // return face, from vertical: 90 is permanent, lower pulls out easier
  float fit       = 0.2;   // clearance between the component and beams, ledges and lips, per side
  float clamp     = 0.1;   // how far the return face meets the top edge below the top: preload
  float strainPct = 1.2;   // allowed bending strain: PLA printed upright
  float ledgeArm  = 4;     // length of each arm of a corner wall
  float ledgeW    = 1.5;   // how far a ledge (corbel) reaches under the component
  float lipT      = 1.2;   // corner wall thickness: three lines of a 0.4 mm nozzle
  float lipH      = 2;     // how far the corner wall rises past the component's bottom
}

// Hook tip flat, between the return and lead-in faces. Not a setting: it only exists so the
// tip is not a knife edge the printer cannot make.
final float SNAP_TIP_FLAT = 0.4;

// The automatic thickness aims at this fraction of the allowed strain, not all of it.
final float SNAP_STRAIN_MARGIN = 0.8;

// Everything about one snap-fit rig that is derived rather than chosen, in rig-local space.
class SnapDims {
  boolean turned;   // local x runs along frame y (the rig is deeper than it is wide)
  float A, B;       // half length (along the beams' faces), half depth (across)
  float Ax, By;     // the same, plus the fit clearance: where the beams and lips start
  float zF;         // floor bar centre plane (the cage's floor plane)
  float zB, zT;     // component bottom and top
  float zR0;        // return face, at the beam's inner face
  float clampEff;   // the clamp actually applied: none with a flat return face
  float zP1, zP2;   // hook tip, bottom and top of its flat
  float zHookTop;   // top of the beam and hook
  float tipDepth;   // how far the hook tip reaches in from the beam's inner face
  float flexL;      // flexing length of the beam
  float beamT;      // beam thickness, sized from flexL
  float strainPct;  // bending strain while the component goes in
  float minLength;  // shortest flexing length that keeps within the allowed strain
  float armX, armY; // cup arms, along x and y, shortened to keep clear of the beams
  float lipH;
  float corbel;     // ledge depth = height of its 45 degree slope; less if the rig sits low
  float fillet;     // root fillet size, inside and out
  boolean column;   // corner columns carry the ledges (false if the ledge rests on the floor)
  ArrayList<String> problems = new ArrayList<String>();
}

float snapCot(float deg) {
  if (deg >= 89.9) return 0;
  return 1.0 / tan(radians(max(deg, 1)));
}

// zBottom and zTop are the cage's floor and top planes (FrameGeometry.zBottom / zTop).
SnapDims snapDimsFor(SnapSpec sp, Rig r, float eR, float zBottom, float zTop) {
  SnapDims d = new SnapDims();
  d.turned = r.d > r.w;
  d.A  = (d.turned ? r.d : r.w) / 2;
  d.B  = (d.turned ? r.w : r.d) / 2;
  d.Ax = d.A + sp.fit;
  d.By = d.B + sp.fit;

  d.zF = zBottom;
  // Same component placement as a post rig, so switching hold mode does not move it.
  d.zB = zBottom + r.offZ - eR * 2;
  d.zT = d.zB + r.h;

  // The return face passes through the component's top edge, `clamp` below the top (see
  // CLAMP above). It starts at the beam's inner face, a fit clearance outside the edge, so
  // it starts lower than that by the face's slope. A flat face sits flush with the top.
  d.tipDepth = sp.fit + sp.overlap;
  float cotR = snapCot(sp.returnDeg);
  d.clampEff = cotR > 0 ? sp.clamp : 0;
  d.zR0      = d.zT - d.clampEff - sp.fit * cotR;
  d.zP1      = d.zR0 + d.tipDepth * cotR;
  d.zP2      = d.zP1 + SNAP_TIP_FLAT;
  d.zHookTop = d.zP2 + d.tipDepth * snapCot(sp.leadInDeg);

  float floorTop = d.zF + eR;
  d.flexL     = d.zR0 - floorTop;
  d.beamT     = snapBeamThickness(sp, d.flexL);
  d.strainPct = snapStrainPct(d.beamT, sp.overlap, d.flexL);
  d.minLength = sqrt(1.5 * sp.beamTMin * sp.overlap / (sp.strainPct / 100));

  d.armX = max(0, min(sp.ledgeArm, d.A - sp.beamW / 2 - 1));
  d.armY = max(0, min(sp.ledgeArm, d.B));
  d.lipH = min(sp.lipH, r.h);
  d.fillet = max(0, min(d.beamT, d.zB - floorTop));
  // A 45 degree corbel needs as much height under it as it reaches in. It grows from the
  // wall above the floor bar's top, so a rig sitting low gets a shallower ledge.
  d.corbel = max(0, min(sp.ledgeW, d.zB - floorTop));

  if (d.corbel < sp.ledgeW * 0.5 - 0.001) {
    d.problems.add("sits too low for its ledges: raise Offset Z by "
                 + nf(sp.ledgeW - max(0, d.zB - floorTop), 0, 1) + " mm");
  }
  if (sp.returnDeg > 45.01) {
    d.problems.add("has hook undersides flatter than 45 degrees (return angle "
                 + nf(sp.returnDeg, 0, 0) + "), which will droop without support");
  }
  if (d.zHookTop > zTop + 0.01) {
    d.problems.add("hooks reach " + nf(d.zHookTop - zTop, 0, 1)
                 + " mm above the scaffold top and would touch the lid");
  }
  if (d.strainPct > sp.strainPct) {
    d.problems.add("beams too short: " + nf(d.strainPct, 0, 2) + "% strain, "
                 + nf(sp.strainPct, 0, 1) + "% allowed; they need " + nf(d.minLength, 0, 1)
                 + " mm and have " + nf(max(0, d.flexL), 0, 1) + ". Raise the rig or lower the hook overlap");
  }
  if (d.armX <= 0) {
    d.problems.add("too short along its long side for corner cups beside the beams");
  }
  return d;
}

// strain = 1.5 * t * y / L^2, in percent.
float snapStrainPct(float t, float y, float L) {
  return L > 0 ? 100 * 1.5 * t * y / sq(L) : 999;
}

// The thickest beam that stays within the allowed strain, less a margin, clamped.
float snapBeamThickness(SnapSpec sp, float L) {
  if (L <= 0 || sp.overlap <= 0) return sp.beamTMin;
  float t = SNAP_STRAIN_MARGIN * (sp.strainPct / 100) * sq(L) / (1.5 * sp.overlap);
  return constrain(t, sp.beamTMin, sp.beamTMax);
}

// Snap dims for a rig as the .scad writer sees it: the cage planes from the params.
SnapDims snapDimsForScad(FrameScadParams p, SnapSpec sp, Rig r) {
  float h = p.height - 2 * p.strutRadius;
  return snapDimsFor(sp, r, p.strutRadius, -h / 2, h / 2);
}

// Whether a snap-fit rig's beam stands in front of the face its paper cutout looks
// through. The beams are on the long sides, centred, so a cutout there shows a beam.
boolean snapBeamBlocksCutout(Rig r) {
  if (r == null || r.holdMode != RIG_HOLD_SNAP) return false;
  boolean turned = r.d > r.w;
  if (turned) return r.cutoutFace == RIG_CUT_POS_X || r.cutoutFace == RIG_CUT_NEG_X;
  return r.cutoutFace == RIG_CUT_POS_Y || r.cutoutFace == RIG_CUT_NEG_Y;
}

// Snap dims for one rig of a shape, or null if it is not a snap-fit rig or the frame is
// not buildable. For the Scaffold tab's report.
SnapDims snapDimsForRig(ShapeSpec s, Rig r) {
  if (r == null || r.holdMode != RIG_HOLD_SNAP) return null;
  FrameGeometry g = buildFrameGeometry(s);
  if (!g.valid) return null;
  return snapDimsFor(s.frame.snap, r, s.frame.strutRadius, g.zBottom, g.zTop);
}

// ---------------------------------------------------------------------------
// Geometry
// ---------------------------------------------------------------------------

void buildSnapRigGeometry(FrameGeometry g, Rig r, FrameSpec f) {
  SnapSpec sp = f.snap;
  float eR = f.strutRadius;
  SnapDims d = snapDimsFor(sp, r, eR, g.zBottom, g.zTop);
  g.highestRigTop = max(g.highestRigTop, max(d.zT, d.zHookTop));

  // Rig-local -> frame space: turn (90 degrees more if turned), then move to the offset.
  float rad = radians(r.rot + (d.turned ? 90 : 0));
  float c = cos(rad), sn = sin(rad);
  SnapXf xf = new SnapXf(c, sn, r.offX, r.offY);

  float floorTop = d.zF + eR;
  float yIn  = d.By;
  float yOut = d.By + d.beamT;
  float hw   = sp.beamW / 2;

  // Floor bar: rigid, runs under the component from one beam's root to the other's,
  // one beam thickness past each so the outer fillets have something to sit on.
  g.snapSolids.add(xf.prism(-hw, hw, snapRect(-(yOut + d.beamT), yOut + d.beamT, d.zF - eR, floorTop)));

  for (int sy = -1; sy <= 1; sy += 2) {
    // Beam, from the bottom of the floor bar to the top of the hook.
    g.snapSolids.add(xf.prism(-hw, hw, snapMirror(sy, snapRect(yIn, yOut, d.zF - eR, d.zHookTop))));

    // Hook, reaching in over the component's top edge.
    float yTip = yIn - d.tipDepth;
    g.snapSolids.add(xf.prism(-hw, hw, snapMirror(sy, new float[][]{
      {yIn, d.zR0}, {yTip, d.zP1}, {yTip, d.zP2}, {yIn, d.zHookTop}
    })));

    // Root fillets: inside (where the beam's tension peaks) and outside.
    if (d.fillet > 0) {
      g.snapSolids.add(xf.prism(-hw, hw, snapMirror(sy, new float[][]{
        {yIn, floorTop}, {yIn, floorTop + d.fillet}, {yIn - d.fillet, floorTop}
      })));
    }
    g.snapSolids.add(xf.prism(-hw, hw, snapMirror(sy, new float[][]{
      {yOut, floorTop}, {yOut + d.beamT, floorTop}, {yOut, floorTop + d.beamT}
    })));
  }

  // Corner walls, standing on the bed, with a 45 degree corbel ledge inside each arm.
  float zBed = d.zF - eR;
  float zWallTop = d.zB + d.lipH;
  float cb = d.corbel;
  for (int sx = -1; sx <= 1; sx += 2) {
    for (int sy = -1; sy <= 1; sy += 2) {
      // End wall (stops sliding along x) and side wall (along y).
      g.snapSolids.add(xf.cuboid(sx, sy, d.Ax, d.Ax + sp.lipT, d.By - d.armY, d.By + sp.lipT, zBed, zWallTop));
      g.snapSolids.add(xf.cuboid(sx, sy, d.Ax - d.armX, d.Ax + sp.lipT, d.By, d.By + sp.lipT, zBed, zWallTop));
      if (cb > 0) {
        // Corbel on the side wall: a (y, z) triangle, run along x.
        float xa = sx * (d.Ax - d.armX), xb = sx * d.Ax;
        g.snapSolids.add(xf.prism(min(xa, xb), max(xa, xb), snapMirror(sy, new float[][]{
          {d.By, d.zB}, {d.By - cb, d.zB}, {d.By, d.zB - cb}
        })));
        // Corbel on the end wall: an (x, z) triangle, run along y.
        float ya = sy * (d.By - d.armY), yb = sy * d.By;
        g.snapSolids.add(xf.prismY(min(ya, yb), max(ya, yb), snapMirror(sx, new float[][]{
          {d.Ax, d.zB}, {d.Ax - cb, d.zB}, {d.Ax, d.zB - cb}
        })));
      }
    }
  }
  // Floor ring through the corners, tying the walls together.
  // Ring, in order around the footprint.
  float[][] ring = { {-1, -1}, {1, -1}, {1, 1}, {-1, 1} };
  for (int i = 0; i < 4; i++) {
    float[] a = ring[i], b = ring[(i + 1) % 4];
    g.snapStruts.add(new PVector[]{ xf.pt(a[0] * d.Ax, a[1] * d.By, d.zF), xf.pt(b[0] * d.Ax, b[1] * d.By, d.zF) });
  }

  // The rig to the cage's axis, as a post rig is.
  g.rigBaseLinks.add(new PVector[]{ new PVector(0, 0, g.zBottom), new PVector(r.offX, r.offY, g.zBottom) });

  // The component's envelope, as for a post rig: unturned, at the same place.
  g.rigBoxes.add(new float[]{ r.offX, r.offY, d.zB + r.h / 2, r.w, r.d, r.h, r.rot });
}

// ---------------------------------------------------------------------------
// Shearing at the shell wall
// ---------------------------------------------------------------------------
// A rig moved up to the edge of the scaffold would poke its corner walls, beams or floor
// bar out through the paper. Every snap solid is cut off at the shell's inner wall (the
// clearance line the cage struts touch), so what sticks out is sheared off flat. The
// .scad does the same with an intersection() against shellClipFrustum() / shellClipBox()
// in data/template_frame.txt -- keep the two in step.

// The shell's side walls as half-spaces {nx, ny, nz, d}: inside is nx*x + ny*y + nz*z <= d.
// Frame space, mm. The walls taper linearly from the bottom outline to the top outline.
ArrayList<float[]> frameShellPlanes(FrameScadParams p) {
  ArrayList<float[]> planes = new ArrayList<float[]>();
  float H = p.height;
  if (p.box) {
    // x <= L(z)/2 with L(z) = mid + k z, and the same along y.
    float kL = (p.topL - p.botL) / H / 2, mL = (p.topL + p.botL) / 4;
    float kW = (p.topW - p.botW) / H / 2, mW = (p.topW + p.botW) / 4;
    planes.add(new float[]{  1, 0, -kL, mL });
    planes.add(new float[]{ -1, 0, -kL, mL });
    planes.add(new float[]{ 0,  1, -kW, mW });
    planes.add(new float[]{ 0, -1, -kW, mW });
    return planes;
  }
  // Regular polygon, vertex i at i*360/n + phase: face i's normal points between vertices
  // i and i+1, and its distance is the apothem of the circumradius at that height.
  float ap = cos(PI / p.n);
  float k  = (p.topR - p.botR) / H;
  float rm = (p.topR + p.botR) / 2;
  for (int i = 0; i < p.n; i++) {
    float a = radians(i * 360.0 / p.n + p.phaseDeg + 180.0 / p.n);
    planes.add(new float[]{ cos(a), sin(a), -ap * k, ap * rm });
  }
  return planes;
}

void snapClipToShell(FrameGeometry g, FrameScadParams p) {
  g.snapClipped.clear();
  if (g.snapSolids.isEmpty()) return;
  ArrayList<float[]> planes = frameShellPlanes(p);
  for (PVector[] solid : g.snapSolids) {
    ArrayList<PVector[]> faces = snapPrismFaces(solid);
    for (float[] pl : planes) {
      faces = snapClipConvex(faces, pl);
      if (faces.isEmpty()) break;
    }
    if (!faces.isEmpty()) g.snapClipped.add(faces);
  }
}

// A prism (front profile, then back) as polygon faces: the sides, then both caps.
ArrayList<PVector[]> snapPrismFaces(PVector[] fs) {
  ArrayList<PVector[]> faces = new ArrayList<PVector[]>();
  int k = fs.length / 2;
  for (int i = 0; i < k; i++) {
    int j = (i + 1) % k;
    faces.add(new PVector[]{ fs[i].copy(), fs[j].copy(), fs[j + k].copy(), fs[i + k].copy() });
  }
  PVector[] front = new PVector[k], back = new PVector[k];
  for (int i = 0; i < k; i++) { front[i] = fs[i].copy(); back[i] = fs[i + k].copy(); }
  faces.add(front);
  faces.add(back);
  return faces;
}

// Cuts a convex solid, given as faces, by one half-space and closes the cut with a cap.
ArrayList<PVector[]> snapClipConvex(ArrayList<PVector[]> faces, float[] pl) {
  final float EPS = 1e-4;
  ArrayList<PVector[]> out = new ArrayList<PVector[]>();
  ArrayList<PVector> cut = new ArrayList<PVector>();
  boolean clipped = false;
  for (PVector[] f : faces) {
    ArrayList<PVector> poly = new ArrayList<PVector>();
    for (int i = 0; i < f.length; i++) {
      PVector a = f[i], b = f[(i + 1) % f.length];
      float da = pl[0] * a.x + pl[1] * a.y + pl[2] * a.z - pl[3];
      float db = pl[0] * b.x + pl[1] * b.y + pl[2] * b.z - pl[3];
      if (da <= EPS) poly.add(a);
      else clipped = true;
      if ((da < -EPS && db > EPS) || (da > EPS && db < -EPS)) {
        PVector x = PVector.lerp(a, b, da / (da - db));
        poly.add(x);
        cut.add(x);
      } else if (abs(da) <= EPS) {
        cut.add(a);
      }
    }
    if (poly.size() >= 3) out.add(poly.toArray(new PVector[0]));
  }
  if (!clipped) return faces;
  if (cut.size() >= 3) out.add(snapOrderOnPlane(cut, pl));
  return out;
}

// Points on one plane, ordered around their centroid so they make a convex polygon.
PVector[] snapOrderOnPlane(ArrayList<PVector> pts, float[] pl) {
  PVector n = new PVector(pl[0], pl[1], pl[2]).normalize();
  PVector c = new PVector();
  for (PVector q : pts) c.add(q);
  c.div(pts.size());
  PVector u = abs(n.z) < 0.9 ? new PVector(0, 0, 1).cross(n) : new PVector(1, 0, 0).cross(n);
  u.normalize();
  PVector v = n.cross(u);
  final PVector cc = c, uu = u, vv = v;
  java.util.Collections.sort(pts, new java.util.Comparator<PVector>() {
    public int compare(PVector a, PVector b) {
      PVector da = PVector.sub(a, cc), db = PVector.sub(b, cc);
      return Float.compare(atan2(da.dot(vv), da.dot(uu)), atan2(db.dot(vv), db.dot(uu)));
    }
  });
  return pts.toArray(new PVector[0]);
}

// An axis-aligned (y, z) rectangle, as a profile.
float[][] snapRect(float y0, float y1, float z0, float z1) {
  return new float[][]{ {y0, z0}, {y1, z0}, {y1, z1}, {y0, z1} };
}

// A profile drawn for the +y side, moved to the side sy names.
float[][] snapMirror(int sy, float[][] yz) {
  float[][] out = new float[yz.length][2];
  for (int i = 0; i < yz.length; i++) out[i] = new float[]{ sy * yz[i][0], yz[i][1] };
  return out;
}

// Rig-local -> frame space.
class SnapXf {
  float c, s, ox, oy;
  SnapXf(float c, float s, float ox, float oy) { this.c = c; this.s = s; this.ox = ox; this.oy = oy; }

  PVector pt(float x, float y, float z) {
    return new PVector(ox + x * c - y * s, oy + x * s + y * c, z);
  }

  // A (y, z) profile extruded along x from x0 to x1: front profile, then back.
  PVector[] prism(float x0, float x1, float[][] yz) {
    PVector[] out = new PVector[yz.length * 2];
    for (int i = 0; i < yz.length; i++) {
      out[i]             = pt(x0, yz[i][0], yz[i][1]);
      out[i + yz.length] = pt(x1, yz[i][0], yz[i][1]);
    }
    return out;
  }

  // An (x, z) profile extruded along y from y0 to y1: front profile, then back.
  PVector[] prismY(float y0, float y1, float[][] xz) {
    PVector[] out = new PVector[xz.length * 2];
    for (int i = 0; i < xz.length; i++) {
      out[i]             = pt(xz[i][0], y0, xz[i][1]);
      out[i + xz.length] = pt(xz[i][0], y1, xz[i][1]);
    }
    return out;
  }

  // A box drawn for the (+x, +y) corner, moved to the corner (sx, sy) names.
  PVector[] cuboid(int sx, int sy, float x0, float x1, float y0, float y1, float z0, float z1) {
    float a = sx * x0, b = sx * x1;
    return prism(min(a, b), max(a, b), snapMirror(sy, snapRect(y0, y1, z0, z1)));
  }
}

// ---------------------------------------------------------------------------
// Test coupon
// ---------------------------------------------------------------------------
// The selected rig alone, without the cage, three times side by side at different fit
// clearances: print it, push the component into each, keep the fit that clicks without
// rattling. Same beams, hooks and cups as the real scaffold, so what is learnt carries over.
final float[] SNAP_COUPON_FITS = { 0.1, 0.2, 0.3 };

String exportSnapCoupon(ShapeSpec s) {
  if (s == null || s.frame == null || !frameAvailable(s)) return null;
  FrameSpec f = s.frame;
  Rig r = f.selectedRig();
  if (r == null || r.holdMode != RIG_HOLD_SNAP) return null;
  FrameScadParams p = frameScadParamsFor(s);
  if (!p.valid) return null;

  String[] mainLines   = loadStrings(FRAME_TEMPLATE_MAIN);
  String[] helperLines = loadStrings(FRAME_TEMPLATE_HELPER);
  if (mainLines == null || helperLines == null) {
    println("[Scaffold] ERROR: missing OpenSCAD module library in data/. No coupon written.");
    return null;
  }

  String stamp = month()+"_"+day()+"_"+hour()+"_"+minute()+"_"+second();
  int idx = shapes.indexOf(s);
  String path = "output/" + frameExportBaseName() + "_" + stamp + "_snapcoupon_"
              + frameShapeSlug(max(0, idx)) + "_rig" + (f.selectedRigIdx + 1) + ".scad";
  PrintWriter out = createWriter(path);
  writeSnapCoupon(out, p, r, f.snap);
  for (String line : mainLines) out.println(line);
  out.println();
  for (String line : helperLines) out.println(line);
  out.flush();
  out.close();
  println("[Scaffold] wrote " + path);
  return path;
}

void writeSnapCoupon(PrintWriter out, FrameScadParams p, Rig r, SnapSpec sp) {
  float eR = p.strutRadius;
  // The beam thickness the real scaffold gets; it does not depend on the cage.
  SnapDims d = snapDimsForScad(p, sp, r);
  float pitch = max(r.w, r.d) + 2 * (d.beamT * 2 + sp.lipT) + 10;

  out.println("// Snap-fit test coupon, exported from ScaffoldShell.");
  out.println("// Rig: " + r.preset + ", " + scadNum(r.w) + " x " + scadNum(r.d) + " x " + scadNum(r.h) + " mm.");
  out.print("// Left to right, fit clearance:");
  for (float fit : SNAP_COUPON_FITS) out.print(" " + scadNum(fit));
  out.println(" mm. Keep the one that clicks in without rattling");
  out.println("// and set it as Fit clearance on the Scaffold tab.");
  out.println();
  out.println("flap_length = " + scadNum(0) + ";");
  out.println();
  for (int i = 0; i < SNAP_COUPON_FITS.length; i++) {
    float x = (i - (SNAP_COUPON_FITS.length - 1) / 2.0) * pitch;
    out.println("// fit " + scadNum(SNAP_COUPON_FITS[i]));
    // frustum_height = 2 * edge_radius puts the floor at z = 0.
    out.println("translate([" + scadNum(x) + ", 0, " + scadNum(eR) + "])");
    out.println("  rigSnapFit(" + scadNum(2 * eR) + ", " + scadNum(eR) + ", "
              + scadNum(r.w) + ", " + scadNum(r.d) + ", " + scadNum(r.h) + ", 0, 0, "
              + scadNum(r.offZ) + ", 0,");
    out.println("    beam_t = " + scadNum(d.beamT) + ", beam_w = " + scadNum(sp.beamW)
              + ", overlap = " + scadNum(sp.overlap) + ",");
    out.println("    lead_in = " + scadNum(sp.leadInDeg) + ", return_angle = " + scadNum(sp.returnDeg)
              + ", fit = " + scadNum(SNAP_COUPON_FITS[i]) + ", clamp = " + scadNum(sp.clamp) + ",");
    out.println("    ledge_arm = " + scadNum(sp.ledgeArm) + ", ledge_w = " + scadNum(sp.ledgeW) + ",");
    out.println("    lip_t = " + scadNum(sp.lipT) + ", lip_h = " + scadNum(sp.lipH) + ");");
  }
  out.println();
}
