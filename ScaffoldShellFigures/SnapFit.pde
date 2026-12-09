// SNAPFIT.PDE - Snap-fit rigs: the component is pushed in from above and clicks into place
//
// A rig is held either by POSTS (Geometry.pde, buildRigGeometry) or by a SNAP-FIT, chosen per
// rig with the Hold button. A snap-fit rig is:
//
//   - a rigid FLOOR BAR under the component, from one beam's root to the other's;
//   - two flat CANTILEVER BEAMS on the component's long sides, with HOOKS at the top that
//     spring back over its top edge (angled lead-in and return faces);
//   - four L-shaped CORNER WALLS standing on the bed, each with a 45 degree CORBEL ledge
//     the component rests on;
//   - a FLOOR RING of struts through the corners, with a sphere at each corner, and a link
//     to the cage's axis.
//
// Every solid is sheared off at the shell's inner wall, so a rig moved to the edge does not
// poke through the paper (the .scad does this with an intersection()).
//
// ---------------------------------------------------------------------------
// PORTED FROM ScaffoldShellSnap/SnapFit.pde -- KEEP IN STEP
// ---------------------------------------------------------------------------
// snapDimsFor(), buildSnapRigGeometry() and the shell clipping are copies of the functions
// of the same name there (and of rigSnapFit() in ScaffoldShellSnap/data/template_frame.txt),
// with the shell passed in as numbers instead of a ShapeSpec. Two differences, both to match
// the .scad rather than ScaffoldShellSnap's preview:
//   - the spheres at the floor ring's corners are drawn (rigSnapFit() has them);
//   - the frustum only: the figures tool has no cuboid shells.
// The SnapSpec defaults below are ScaffoldShellSnap's. If its beams, hooks, walls or ring
// change, change them here too.

final int RIG_HOLD_POSTS = 0;
final int RIG_HOLD_SNAP  = 1;
final String[] RIG_HOLD_NAMES = { "Posts", "Snap-fit" };

// Settings shared by every snap-fit rig: about the material and printer, not one component.
// Millimetres and degrees. ScaffoldShellSnap's defaults.
class SnapSpec {
  float beamTMin  = 1.2;   // thinnest beam the sizing may choose (bending direction)
  float beamTMax  = 3.0;   // thickest
  float beamW     = 6;     // beam width, along the component's side
  float overlap   = 1.0;   // how far the hook reaches over the component's top edge
  float leadInDeg = 30;    // lead-in face, from vertical
  float returnDeg = 45;    // return face, from vertical
  float fit       = 0.2;   // clearance between the component and beams, ledges and walls, per side
  float clamp     = 0.1;   // how far the return face meets the top edge below the top
  float strainPct = 1.2;   // allowed bending strain: PLA printed upright
  float ledgeArm  = 4;     // length of each arm of a corner wall
  float ledgeW    = 1.5;   // how far a ledge (corbel) reaches under the component
  float lipT      = 1.2;   // corner wall thickness
  float lipH      = 2;     // how far the corner wall rises past the component's bottom
}

SnapSpec snapSpec = new SnapSpec();

final float SNAP_TIP_FLAT      = 0.4;   // hook tip flat, so the tip is not a knife edge
final float SNAP_STRAIN_MARGIN = 0.8;   // the automatic thickness aims at this much of the allowed strain

// Everything about one snap-fit rig that is derived rather than chosen, in rig-local space:
// x along the component's LONG side, y across it, z unchanged (frame space).
class SnapDims {
  boolean turned;   // local x runs along frame y (the rig is deeper than it is wide)
  float A, B;       // half length, half depth
  float Ax, By;     // the same plus the fit clearance: where the beams and walls start
  float zF;         // floor bar centre plane (the cage's floor plane)
  float zB, zT;     // component bottom and top
  float zR0;        // return face, at the beam's inner face
  float clampEff;
  float zP1, zP2;   // hook tip, bottom and top of its flat
  float zHookTop;   // top of the beam and hook
  float tipDepth;   // how far the hook tip reaches in from the beam's inner face
  float flexL;      // flexing length of the beam
  float beamT;      // beam thickness, sized from flexL
  float strainPct;
  float minLength;
  float armX, armY; // corner wall arms, shortened to keep clear of the beams
  float lipH;
  float corbel;     // ledge depth; less if the rig sits low
  float fillet;     // root fillet size
  ArrayList<String> problems = new ArrayList<String>();
}

float snapCot(float deg) {
  if (deg >= 89.9) return 0;
  return 1.0 / tan(radians(max(deg, 1)));
}

// zBottom and zTop are the cage's floor and top planes.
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
  d.corbel = max(0, min(sp.ledgeW, d.zB - floorTop));

  if (d.corbel < sp.ledgeW * 0.5 - 0.001) {
    d.problems.add("sits too low for its ledges: raise Offset Z by "
                 + nf(sp.ledgeW - max(0, d.zB - floorTop), 0, 1) + " mm");
  }
  if (d.zHookTop > zTop + 0.01) {
    d.problems.add("hooks reach " + nf(d.zHookTop - zTop, 0, 1) + " mm above the scaffold top");
  }
  if (d.strainPct > sp.strainPct) {
    d.problems.add("beams too short: " + nf(d.strainPct, 0, 2) + "% strain, "
                 + nf(sp.strainPct, 0, 1) + "% allowed");
  }
  if (d.armX <= 0) {
    d.problems.add("too short for corner walls beside the beams");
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

// ---------------------------------------------------------------------------
// Geometry
// ---------------------------------------------------------------------------

void buildSnapRigGeometry(FrameGeometry g, Rig r, float eR, int rigIdx) {
  SnapSpec sp = snapSpec;
  SnapDims d = snapDimsFor(sp, r, eR, g.zBottom, g.zTop);
  g.highestRigTop = max(g.highestRigTop, max(d.zT, d.zHookTop));
  for (String p : d.problems) g.snapProblems.add("Rig " + (rigIdx + 1) + " " + p);

  float rad = radians(r.rot + (d.turned ? 90 : 0));
  SnapXf xf = new SnapXf(cos(rad), sin(rad), r.offX, r.offY);

  float floorTop = d.zF + eR;
  float yIn  = d.By;
  float yOut = d.By + d.beamT;
  float hw   = sp.beamW / 2;

  // Floor bar: rigid, under the component, one beam thickness past each beam's root.
  g.snapSolids.add(xf.prism(-hw, hw, snapRect(-(yOut + d.beamT), yOut + d.beamT, d.zF - eR, floorTop)));

  for (int sy = -1; sy <= 1; sy += 2) {
    // Beam, from the bottom of the floor bar to the top of the hook.
    g.snapSolids.add(xf.prism(-hw, hw, snapMirror(sy, snapRect(yIn, yOut, d.zF - eR, d.zHookTop))));
    // Hook, reaching in over the component's top edge.
    float yTip = yIn - d.tipDepth;
    g.snapSolids.add(xf.prism(-hw, hw, snapMirror(sy, new float[][]{
      {yIn, d.zR0}, {yTip, d.zP1}, {yTip, d.zP2}, {yIn, d.zHookTop}
    })));
    // Root fillets, inside and out.
    if (d.fillet > 0) {
      g.snapSolids.add(xf.prism(-hw, hw, snapMirror(sy, new float[][]{
        {yIn, floorTop}, {yIn, floorTop + d.fillet}, {yIn - d.fillet, floorTop}
      })));
    }
    g.snapSolids.add(xf.prism(-hw, hw, snapMirror(sy, new float[][]{
      {yOut, floorTop}, {yOut + d.beamT, floorTop}, {yOut, floorTop + d.beamT}
    })));
  }

  // Corner walls from the bed, with a 45 degree corbel ledge inside each arm.
  float zBed = d.zF - eR;
  float zWallTop = d.zB + d.lipH;
  float cb = d.corbel;
  for (int sx = -1; sx <= 1; sx += 2) {
    for (int sy = -1; sy <= 1; sy += 2) {
      g.snapSolids.add(xf.cuboid(sx, sy, d.Ax, d.Ax + sp.lipT, d.By - d.armY, d.By + sp.lipT, zBed, zWallTop));
      g.snapSolids.add(xf.cuboid(sx, sy, d.Ax - d.armX, d.Ax + sp.lipT, d.By, d.By + sp.lipT, zBed, zWallTop));
      if (cb > 0) {
        float xa = sx * (d.Ax - d.armX), xb = sx * d.Ax;
        g.snapSolids.add(xf.prism(min(xa, xb), max(xa, xb), snapMirror(sy, new float[][]{
          {d.By, d.zB}, {d.By - cb, d.zB}, {d.By, d.zB - cb}
        })));
        float ya = sy * (d.By - d.armY), yb = sy * d.By;
        g.snapSolids.add(xf.prismY(min(ya, yb), max(ya, yb), snapMirror(sx, new float[][]{
          {d.Ax, d.zB}, {d.Ax - cb, d.zB}, {d.Ax, d.zB - cb}
        })));
      }
      // rigSnapFit(): a sphere at each corner of the floor ring.
      g.snapCorners.add(xf.pt(sx * d.Ax, sy * d.By, d.zF));
    }
  }

  // Floor ring through the corner walls.
  float[][] ring = { {-1, -1}, {1, -1}, {1, 1}, {-1, 1} };
  for (int i = 0; i < 4; i++) {
    float[] a = ring[i], b = ring[(i + 1) % 4];
    g.snapStruts.add(new PVector[]{ xf.pt(a[0] * d.Ax, a[1] * d.By, d.zF), xf.pt(b[0] * d.Ax, b[1] * d.By, d.zF) });
  }

  // The rig to the cage's axis, as a post rig is.
  g.rigBaseLinks.add(new PVector[]{ new PVector(0, 0, g.zBottom), new PVector(r.offX, r.offY, g.zBottom) });

  // The component's envelope, unturned, at the same place as for a post rig.
  g.rigBoxes.add(new float[]{ r.offX, r.offY, d.zB + r.h / 2, r.w, r.d, r.h, r.rot });
}

// ---------------------------------------------------------------------------
// Shearing at the shell wall
// ---------------------------------------------------------------------------

// The shell's side walls as half-spaces {nx, ny, nz, d}: inside is nx*x + ny*y + nz*z <= d.
// Clearance applied (the line the cage struts touch). Frame space, mm.
ArrayList<float[]> frameShellPlanes(int n, float botR, float topR, float H) {
  ArrayList<float[]> planes = new ArrayList<float[]>();
  float ap = cos(PI / n);
  float k  = (topR - botR) / H;
  float rm = (topR + botR) / 2;
  for (int i = 0; i < n; i++) {
    float a = radians(i * 360.0 / n + framePhaseDeg(n) + 180.0 / n);
    planes.add(new float[]{ cos(a), sin(a), -ap * k, ap * rm });
  }
  return planes;
}

void snapClipToShell(FrameGeometry g, ArrayList<float[]> planes) {
  g.snapClipped.clear();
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
