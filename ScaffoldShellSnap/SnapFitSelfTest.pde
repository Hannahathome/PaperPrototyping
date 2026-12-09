//----------------------------------------------------------------------
// SnapFitSelfTest.pde - Regression checks for snap-fit rigs (SnapFit.pde)
//
// Run as part of FRAME_SELFTEST (FrameSelfTest.pde). It checks:
//   1. The beams land on the long sides, centred, for a rig either way round.
//   2. The hook reaches over the component by the overlap, and its return face meets the
//      component's top edge `clamp` below the top, so it presses down rather than rattles.
//   3. The automatic beam thickness keeps within the allowed strain, and clamps.
//   4. The problems are reported: too short to flex, hooks into the lid, too low.
//   5. The .scad calls rigSnapFit() with the sized thickness, and the export key changes
//      with a snap setting, so two different snap-fits never share a file.
//   6. The dimensions file brings the hold mode and the snap settings back.
//   7. The test coupon: three rigs, one per fit, and numbers OpenSCAD can parse.
//   8. It prints without support: no face of any snap solid faces down more than 45
//      degrees unless it lies on the bed or on the floor bar.
//   9. A rig pushed to the edge is sheared off at the shell wall, in the preview and the .scad.
//----------------------------------------------------------------------

void frameTestSnapFit() {
  println(" snap-fit rigs");

  // A tall regular shell, so the hooks fit under its top.
  int n = 8;
  ShapeSpec s = new ShapeSpec();
  s.label    = "snaptest";
  s.nSides   = n;
  s.cylinder = new PVector(2 * n * 45.0 * sin(PI / n), 2 * n * 45.0 * sin(PI / n), 80);
  s.frame.enabled = true;
  FrameSpec f = s.frame;
  SnapSpec sp = f.snap;
  float eR = f.strutRadius;

  // --- 1. long sides, both ways round --------------------------------------
  // Wide rig: long side along x, beams on +-y.
  Rig wide = new Rig(54, 17, 30, 5, -3, 8.5, 0);
  wide.holdMode = RIG_HOLD_SNAP;
  f.rigs.add(wide);
  FrameGeometry g = buildFrameGeometry(s);
  ftCheck("a snap-fit rig builds", g.valid && g.snapSolids.size() > 0, g.problem);
  ftCheck("a snap-fit rig has no posts", g.rigPosts.size() == 0, "got " + g.rigPosts.size());
  ftCheck("four ring struts, no columns", g.snapStruts.size() == 4, "got " + g.snapStruts.size());
  ftCheck("it still has its envelope box", g.rigBoxes.size() == 1, "");

  SnapDims d = snapDimsFor(sp, wide, eR, g.zBottom, g.zTop);
  ftCheck("a wide rig is not turned", !d.turned, "");
  // snapSolids: [0] floor bar, then per side (-y first): beam, hook, inner fillet, outer fillet.
  PVector cBeam = ftCentroid(g.snapSolids.get(1));
  ftNear("beam centred along the long side (x)", cBeam.x, wide.offX, 1e-3);
  ftNear("beam on the -y side, its thickness outside the fit", cBeam.y,
         wide.offY - (wide.d / 2 + sp.fit + d.beamT / 2), 1e-3);

  // Deep rig: long side along y, so the beams go on +-x.
  f.rigs.clear();
  Rig deep = new Rig(17, 54, 30, 5, -3, 8.5, 0);
  deep.holdMode = RIG_HOLD_SNAP;
  f.rigs.add(deep);
  g = buildFrameGeometry(s);
  d = snapDimsFor(sp, deep, eR, g.zBottom, g.zTop);
  ftCheck("a deep rig is turned", d.turned, "");
  cBeam = ftCentroid(g.snapSolids.get(1));
  ftNear("turned: beam centred along the long side (y)", cBeam.y, deep.offY, 1e-3);
  ftNear("turned: beam on an x side", abs(cBeam.x - deep.offX),
         deep.w / 2 + sp.fit + d.beamT / 2, 1e-3);

  // Yaw carries the beams round with the rig.
  deep.rot = 90;
  g = buildFrameGeometry(s);
  cBeam = ftCentroid(g.snapSolids.get(1));
  ftNear("yawed 90: the beams swing onto the y sides", abs(cBeam.y - deep.offY),
         deep.w / 2 + sp.fit + d.beamT / 2, 1e-3);
  deep.rot = 0;

  // --- 2. the hook -----------------------------------------------------------
  ftNear("hook tip reaches overlap + fit in from the beam", d.tipDepth, sp.overlap + sp.fit, 1e-5);
  // The return face, at the component's edge (fit in from the beam), sits clamp BELOW its
  // top: no gap to rattle in, and the beams stay bent by that much.
  float zAtEdge = d.zR0 + sp.fit * snapCot(sp.returnDeg);
  ftNear("return face meets the top edge clamp below the top", zAtEdge, d.zT - sp.clamp, 1e-4);
  ftCheck("so there is no gap above the component", zAtEdge < d.zT, "");
  sp.returnDeg = 90;
  SnapDims flat = snapDimsFor(sp, deep, eR, g.zBottom, g.zTop);
  ftNear("a flat return face sits flush, without a clamp", flat.zR0, flat.zT, 1e-4);
  sp.returnDeg = 45;
  sp.clamp = 0.3;
  ftCheck("a different clamp is a different file",
          !frameScadKey(s, frameScadParamsFor(s)).equals(ftKeyWithClamp(s, 0.1)), "");
  sp.clamp = 0.1;
  ftCheck("the hook top is above its tip", d.zHookTop > d.zP2 && d.zP2 > d.zP1, "");
  ftNear("component sits where a post rig puts it", d.zB, g.zBottom + deep.offZ - 2 * eR, 1e-4);

  // --- 3. automatic thickness ------------------------------------------------
  ftCheck("the sized beam stays within the allowed strain", d.strainPct <= sp.strainPct + 1e-4,
          nf(d.strainPct, 0, 3) + "%");
  ftCheck("a long beam is clamped to the thickest", d.beamT == sp.beamTMax, "got " + d.beamT);
  float mid = snapBeamThickness(sp, 18);
  ftCheck("a medium beam is sized between the limits", mid > sp.beamTMin && mid < sp.beamTMax,
          "got " + nf(mid, 0, 3));
  ftNear("and at the margin of the allowed strain", snapStrainPct(mid, sp.overlap, 18),
         SNAP_STRAIN_MARGIN * sp.strainPct, 1e-3);
  ftCheck("a very short beam is clamped to the thinnest",
          snapBeamThickness(sp, 4) == sp.beamTMin, "");

  // --- 4. problems -------------------------------------------------------------
  ftCheck("a well-placed rig has no problems", d.problems.isEmpty(),
          d.problems.isEmpty() ? "" : d.problems.get(0));
  Rig shortRig = new Rig(24, 24, 3, 0, 0, 3.5, 0);
  ftCheck("a beam too short to flex is flagged",
          ftHasProblem(snapDimsFor(sp, shortRig, eR, g.zBottom, g.zTop), "strain"), "");
  Rig tallRig = new Rig(24, 24, 74, 0, 0, 8.5, 0);
  ftCheck("hooks reaching into the lid are flagged",
          ftHasProblem(snapDimsFor(sp, tallRig, eR, g.zBottom, g.zTop), "lid"), "");
  Rig lowRig = new Rig(24, 24, 20, 0, 0, 2.5, 0);
  ftCheck("a rig too low for its ledges is flagged",
          ftHasProblem(snapDimsFor(sp, lowRig, eR, g.zBottom, g.zTop), "ledges"), "");

  // --- 5. the .scad -----------------------------------------------------------
  FrameScadParams p = frameScadParamsFor(s);
  String key = frameScadKey(s, p);
  ftCheck("calls rigSnapFit()", key.contains("rigSnapFit("), "");
  ftCheck("does not call rigSupport() for it", !key.contains("rigSupport("), "");
  ftCheck("writes the sized beam thickness", key.contains("beam_t = " + scadNum(d.beamT)), "");
  ftCheck("no locale decimal commas", !key.matches("(?s).*[0-9],[0-9].*"), "");
  ftNear("the writer and the preview agree on the cage planes",
         snapDimsForScad(p, sp, deep).zHookTop, d.zHookTop, 1e-4);
  sp.fit += 0.05;
  ftCheck("a different fit is a different file", !frameScadKey(s, p).equals(key), "");
  sp.fit -= 0.05;
  String[] mainLines = loadStrings(FRAME_TEMPLATE_MAIN);
  ftCheck("data/ defines rigSnapFit()",
          mainLines != null && join(mainLines, "\n").contains("module rigSnapFit("), "");

  // --- 8. printable without support ------------------------------------------
  // A rig high enough for full corbels, one that sits low, a turned one, a yawed one.
  Rig[] printRigs = {
    new Rig(54, 17, 30, 5, -3, 8.5, 0), new Rig(24, 24, 10, 0, 0, 4.5, 0),
    new Rig(17, 54, 30, -4, 2, 8.5, 0), new Rig(24, 31.5, 20, 6, 6, 10, 33)
  };
  for (Rig pr : printRigs) {
    pr.holdMode = RIG_HOLD_SNAP;
    f.rigs.clear();
    f.rigs.add(pr);
    FrameGeometry pg = buildFrameGeometry(s);
    String bad = ftOverhang(pg, pg.zBottom - eR, pg.zBottom + eR);
    ftCheck("prints without support: " + nf(pr.w, 0, 1) + " x " + nf(pr.d, 0, 1)
            + " at z " + nf(pr.offZ, 0, 1) + ", yaw " + nf(pr.rot, 0, 0), bad.isEmpty(), bad);
  }
  sp.returnDeg = 90;
  FrameGeometry locked = buildFrameGeometry(s);
  ftCheck("a 90 degree return overhangs, and the check sees it",
          !ftOverhang(locked, locked.zBottom - eR, locked.zBottom + eR).isEmpty(), "");
  ftCheck("and the tab is told", ftHasProblem(snapDimsFor(sp, f.rigs.get(0), eR, locked.zBottom, locked.zTop), "support"), "");
  sp.returnDeg = 45;

  // --- 9. sheared off at the shell wall ---------------------------------------
  // A rig pushed out to the edge: nothing of it may poke out through the paper.
  Rig edge = new Rig(24, 24, 20, 0, 0, 8.5, 0);
  edge.holdMode = RIG_HOLD_SNAP;
  edge.offX = (p.box ? p.botL / 2 : p.botR * cos(PI / p.n)) - 4;
  f.rigs.clear();
  f.rigs.add(edge);
  FrameGeometry eg = buildFrameGeometry(s);
  float worst = -1e9;
  for (ArrayList<PVector[]> solid : eg.snapClipped)
    for (PVector[] fc : solid)
      for (PVector v : fc)
        for (float[] pl : frameShellPlanes(p))
          worst = max(worst, pl[0] * v.x + pl[1] * v.y + pl[2] * v.z - pl[3]);
  ftCheck("a rig at the edge is sheared off inside the shell", worst < 1e-3,
          "pokes out by " + nf(worst, 0, 3) + " mm");
  float reach = -1e9;
  for (PVector[] solid : eg.snapSolids)
    for (PVector v : solid)
      for (float[] pl : frameShellPlanes(p))
        reach = max(reach, pl[0] * v.x + pl[1] * v.y + pl[2] * v.z - pl[3]);
  ftCheck("(and unsheared it would have poked out)", reach > 0.5, "reach " + nf(reach, 0, 3));
  ftCheck("the .scad shears it too", frameScadKey(s, p).contains("shellClip"), "");
  String lib = mainLines == null ? "" : join(mainLines, " ");
  ftCheck("data/ defines the shell clip", lib.contains("module shellClipFrustum(")
          && lib.contains("module shellClipBox("), "");

  f.rigs.clear();
  f.rigs.add(deep);

  // --- 6. the dimensions file ---------------------------------------------------
  sp.fit = 0.15;
  sp.returnDeg = 60;
  deep.cutoutFace = RIG_CUT_TOP;
  FrameExportEntry e = new FrameExportEntry();
  e.wanted = true;
  e.writes = true;
  JSONObject rec = JSONObject.parse(scaffoldRecord(s, e).toString());
  FrameSpec back = new FrameSpec();
  applyScaffoldJSON(back, rec);
  ftCheck("the hold mode comes back", back.rigs.size() == 1
          && back.rigs.get(0).holdMode == RIG_HOLD_SNAP, "");
  ftCheck("the snap settings come back", back.snap.fit == 0.15f && back.snap.returnDeg == 60
          && back.snap.clamp == f.snap.clamp, "");
  JSONObject old = JSONObject.parse(rec.toString());
  old.remove("snap_fit");
  old.getJSONArray("rigs").getJSONObject(0).remove("hold");
  FrameSpec older = new FrameSpec();
  applyScaffoldJSON(older, old);
  ftCheck("a file from before snap-fits loads its rigs as posts",
          older.rigs.get(0).holdMode == RIG_HOLD_POSTS, "");
  sp.fit = 0.2;
  sp.returnDeg = 45;

  // --- 7. the coupon -------------------------------------------------------------
  ArrayList<ShapeSpec> realShapes = shapes;
  int realSelected = selectedShapeIdx;
  ftSetShapes(s);
  selectedShapeIdx = 0;
  String path = exportSnapCoupon(s);
  ftCheck("the coupon is written", path != null, "");
  if (path != null) {
    String[] out = loadStrings(path);
    int calls = 0;
    boolean bad = false;
    for (String line : out) {
      String code = line.contains("//") ? line.substring(0, line.indexOf("//")) : line;
      if (code.contains("rigSnapFit(") && !code.contains("module")) calls++;
      if (code.matches(".*[0-9],[0-9].*")) bad = true;
    }
    ftCheck("one rig per fit", calls == SNAP_COUPON_FITS.length, "got " + calls);
    ftCheck("coupon has no locale decimal commas", !bad, "");
    ftCheck("coupon braces balance", frameCountChar(out, '{') == frameCountChar(out, '}'), "");
    new java.io.File(sketchPath(path)).delete();
  }
  wide.holdMode = RIG_HOLD_POSTS;
  f.rigs.clear();
  f.rigs.add(wide);
  ftCheck("no coupon for a post rig", exportSnapCoupon(s) == null, "");
  shapes = realShapes;
  selectedShapeIdx = realSelected;
}

PVector ftCentroid(PVector[] pts) {
  PVector c = new PVector();
  for (PVector p : pts) c.add(p);
  return c.div(pts.length);
}

boolean ftHasProblem(SnapDims d, String word) {
  for (String p : d.problems) if (p.contains(word)) return true;
  return false;
}

// The Scaffold tab's snap-fit controls, through real clicks. Called from the tab test.
void frameTestSnapTab(FrameSpec f) {
  Rig r = f.selectedRig();
  if (r == null) { ftCheck("a rig to test the snap-fit controls on", false, ""); return; }
  r.holdMode = RIG_HOLD_POSTS;
  ftCheck("Hold switches a rig to snap-fit", ftClickRow("rig_hold", +1) && r.holdMode == RIG_HOLD_SNAP, "");
  float before = f.snap.fit;
  ftCheck("Fit clearance [+] increases it", ftClickRow("snap_fit", +1) && f.snap.fit > before,
          "now " + nf(f.snap.fit, 0, 2));
  f.snap.fit = before;
  ftCheck("the post controls hide for a snap-fit rig", !ftRowShown("dual_struts"), "");
  ftCheck("Hold switches it back", ftClickRow("rig_hold", -1) && r.holdMode == RIG_HOLD_POSTS, "");
  ftCheck("the snap controls hide for a post rig", !ftRowShown("snap_fit"), "");
}

boolean ftRowShown(String id) {
  for (FrameRow row : frameRows()) if (row.id.equals(id)) return true;
  return false;
}

// The first face of any snap solid that faces down more than 45 degrees from vertical and
// is not resting on the bed (zBed) or the floor bar's top (zBar), or "" if there is none.
// Solids are convex prisms, so a face's outward side is the one away from the centroid.
String ftOverhang(FrameGeometry g, float zBed, float zBar) {
  float limit = -cos(radians(45)) - 1e-3;
  for (int si = 0; si < g.snapSolids.size(); si++) {
    PVector[] pts = g.snapSolids.get(si);
    int k = pts.length / 2;
    PVector c = ftCentroid(pts);
    ArrayList<PVector[]> faces = new ArrayList<PVector[]>();
    for (int i = 0; i < k; i++) {
      int j = (i + 1) % k;
      faces.add(new PVector[]{ pts[i], pts[j], pts[j + k], pts[i + k] });
    }
    for (PVector[] fc : faces) {
      PVector nrm = PVector.sub(fc[1], fc[0]).cross(PVector.sub(fc[3], fc[0]));
      if (nrm.mag() < 1e-9) continue;
      nrm.normalize();
      PVector mid = ftCentroid(fc);
      if (nrm.dot(PVector.sub(mid, c)) < 0) nrm.mult(-1);
      if (nrm.z >= limit) continue;
      float zTop = max(max(fc[0].z, fc[1].z), max(fc[2].z, fc[3].z));
      float zLow = min(min(fc[0].z, fc[1].z), min(fc[2].z, fc[3].z));
      boolean flat = zTop - zLow < 1e-3;
      if (flat && (abs(zLow - zBed) < 1e-3 || abs(zLow - zBar) < 1e-3)) continue;
      return "solid " + si + " has a face pointing down at z " + nf(zLow, 0, 2);
    }
  }
  return "";
}

// The export key for s with its clamp set to c, leaving the clamp as it was.
String ftKeyWithClamp(ShapeSpec s, float c) {
  float was = s.frame.snap.clamp;
  s.frame.snap.clamp = c;
  String key = frameScadKey(s, frameScadParamsFor(s));
  s.frame.snap.clamp = was;
  return key;
}
