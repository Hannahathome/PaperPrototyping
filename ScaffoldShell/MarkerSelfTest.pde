//----------------------------------------------------------------------
// MarkerSelfTest.pde - Regression checks for per-shape marker lids
//
// Enable with MARKER_SELFTEST = true and run the sketch: it prints a pass/fail table and
// exits. Same shape as PAGES_SELFTEST.
//----------------------------------------------------------------------

final boolean MARKER_SELFTEST = false;   // flip to true to run the checks

int _mkChecks = 0, _mkFails = 0;

void markerSelfTestRun() {
  println("[MARKER SELFTEST]");
  markerTestSettings();
  markerTestToggles();
  markerTestFrames();
  println("[MARKER SELFTEST] " + (_mkChecks - _mkFails) + "/" + _mkChecks + " passed"
        + (_mkFails == 0 ? "" : "   <-- " + _mkFails + " FAILED"));
  exit();
}

void mkCheck(String what, boolean ok, String detail) {
  _mkChecks++;
  if (!ok) _mkFails++;
  println("  [" + (ok ? "PASS" : "FAIL") + "] " + what + (detail.isEmpty() ? "" : "   " + detail));
}

void markerTestSettings() {
  println(" settings and IDs");
  ShapeSpec s = new ShapeSpec();
  mkCheck("a new shape has no markers", s.markerLids == 0, str(s.markerLids));

  int oldGrid = markerGrid;
  markerGrid = 1;
  mkCheck("an untracked shape uses no IDs", markerIdsPerCopy(s) == 0, str(markerIdsPerCopy(s)));
  s.markerLids = MARKER_LID_TOP;
  mkCheck("one lid uses one ID", markerIdsPerCopy(s) == 1, str(markerIdsPerCopy(s)));
  s.markerLids = MARKER_LID_TOP | MARKER_LID_BOT;
  mkCheck("both lids use two IDs", markerIdsPerCopy(s) == 2, str(markerIdsPerCopy(s)));
  markerGrid = 2;
  mkCheck("both lids of a 2 x 2 grid use eight", markerIdsPerCopy(s) == 8, str(markerIdsPerCopy(s)));
  s.markerLids = MARKER_LID_BOT;
  markerGrid = 3;
  mkCheck("the bottom lid alone of a 3 x 3 grid uses nine", markerIdsPerCopy(s) == 9, str(markerIdsPerCopy(s)));
  markerGrid = oldGrid;

  boolean roundTrip = true;
  for (int lids = 0; lids <= 3; lids++) roundTrip &= markerLidsFromName(markerLidsName(lids)) == lids;
  mkCheck("JSON names round-trip", roundTrip, "");
  mkCheck("JSON names ignore case and spaces", markerLidsFromName(" Both ") == 3, "");
  mkCheck("an unknown JSON name reads as none", markerLidsFromName("sideways") == 0, "");
}

// The toggles go through controlEvent(), exactly as a click does.
void markerTestToggles() {
  println(" Tracking toggles");
  while (shapes.size() < 2) shapes.add(shapeFromCurrentGlobals());
  shapes.get(0).markerLids = 0;
  shapes.get(1).markerLids = 0;
  selectedShapeIdx = 1;
  syncUIToSelectedShape();

  tMarkerBot.setState(true);
  mkCheck("the bottom toggle sets the selected shape",
          shapes.get(1).markerLids == MARKER_LID_BOT, str(shapes.get(1).markerLids));
  mkCheck("other shapes are left alone", shapes.get(0).markerLids == 0, str(shapes.get(0).markerLids));
  mkCheck("turning markers on loads the marker atlas", m != null, "");

  // A frame swaps every shape's globals through; an edit kept only in the global would be lost.
  for (ShapeSpec sh : shapes) {
    loadGlobalsFrom(sh);
    setParams(false);
  }
  loadGlobalsFrom(shapes.get(selectedShapeIdx));
  setParams(false);
  mkCheck("the setting survives a frame",
          markerLids == MARKER_LID_BOT && shapes.get(1).markerLids == MARKER_LID_BOT, str(markerLids));

  tMarkerTop.setState(true);
  mkCheck("both toggles give both lids", shapes.get(1).markerLids == 3, str(shapes.get(1).markerLids));

  selectedShapeIdx = 0;
  syncUIToSelectedShape();
  mkCheck("selecting an untracked shape clears the toggles",
          !tMarkerTop.getState() && !tMarkerBot.getState(), "");
  mkCheck("selecting changes no shape",
          shapes.get(1).markerLids == 3 && shapes.get(0).markerLids == 0, "");
}

// The marker frame against the older top-lid helper the cutouts use. They agree wherever the
// centroid and the bounding-box centre coincide: even polygons and cuboids.
void markerTestFrames() {
  println(" lid frames");
  loadGlobalsFrom(shapes.get(0));
  float oldTop = uiTopLidRotation;
  uiTopLidRotation = 0;
  setParams(false);
  if (nSides % 2 == 0 && !perEdgeMode && !cuboidMode) {
    PVector a = markerLidCentreMM(true), b = getTopLidCenterMM();
    mkCheck("top lid centre matches the cutout helper", a.dist(b) < 0.01, a + " vs " + b);
    uiTopLidRotation = 30;
    PVector r = markerLidCentreMM(true);
    mkCheck("an even lid turns about its own centre", r.dist(a) < 0.01, r + " vs " + a);
  } else {
    mkCheck("default shape is an even polygon", false, nSides + " sides");
  }
  PVector bot = markerLidCentreMM(false), top = markerLidCentreMM(true);
  mkCheck("the bottom lid sits left of the top lid", bot.x < top.x, bot + " / " + top);
  uiTopLidRotation = oldTop;
  setParams(false);
}
