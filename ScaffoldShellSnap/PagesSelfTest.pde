//----------------------------------------------------------------------
// PagesSelfTest.pde - Regression checks for page assignment
//
// Enable with PAGES_SELFTEST = true and run the sketch: it prints a pass/fail table and
// exits. Same shape as AUDIT_MODE, FRAME_SELFTEST and TEXTURE_SELFTEST.
//----------------------------------------------------------------------

final boolean PAGES_SELFTEST = false;   // flip to true to run the checks

int _pgChecks = 0, _pgFails = 0;

void pagesSelfTestRun() {
  println("[PAGES SELFTEST]");
  pagesTestAssignment();
  pagesTestRemoval();
  pagesTestCutArea();
  pagesTestOverview();
  pagesTestOverviewDrag();
  pagesTestLidsApart();
  pagesTestRotation();
  pagesTestParts();
  println("[PAGES SELFTEST] " + (_pgChecks - _pgFails) + "/" + _pgChecks + " passed"
        + (_pgFails == 0 ? "" : "   <-- " + _pgFails + " FAILED"));
  exit();
}

void pgCheck(String what, boolean ok, String detail) {
  _pgChecks++;
  if (!ok) _pgFails++;
  println("  [" + (ok ? "PASS" : "FAIL") + "] " + what + (detail.isEmpty() ? "" : "   " + detail));
}

// Three shapes, the second with two copies: {0}, {0, 1}, {3}, with pages 2 and 4 empty.
void pgReset() {
  while (shapes.size() < 3) shapes.add(shapeFromCurrentGlobals());
  while (shapes.size() > 3) shapes.remove(shapes.size() - 1);
  shapes.get(0).nRep = 1; shapes.get(0).repPages = new int[]{ 0 };
  shapes.get(1).nRep = 2; shapes.get(1).repPages = new int[]{ 0, 1 };
  shapes.get(2).nRep = 1; shapes.get(2).repPages = new int[]{ 3 };
  for (ShapeSpec s : shapes) { s.repLidPages = null; s.repLidPositions = null; }
  selectedLidPart = false;
  pageCount = 5;
  currentPage = 0;
  selectedShapeIdx = 0;
  selectedRepIdx = 0;
}

void pagesTestAssignment() {
  println(" assignment");
  pgReset();

  ShapeSpec s = new ShapeSpec();
  pgCheck("a new shape starts on page 1", repPage(s, 0) == 0, "");
  s.repPages = null;
  pgCheck("no page list reads as page 1", repPage(s, 0) == 0, "");
  pgCheck("a copy past the list reads as page 1", repPage(shapes.get(0), 5) == 0, "");

  int[] pages = usedPages();
  pgCheck("empty pages are skipped",
          pages.length == 3 && pages[0] == 0 && pages[1] == 1 && pages[2] == 3, str(pages.length));

  currentPage = 2;
  int[] grown = resizedRepPages(new int[]{ 4, 1 }, 3);
  pgCheck("existing copies keep their page when the count grows",
          grown[0] == 4 && grown[1] == 1, "");
  pgCheck("a new copy lands on the page in view", grown[2] == 2, str(grown[2]));
  pgCheck("shrinking keeps the remaining copies", resizedRepPages(new int[]{ 4, 1 }, 1)[0] == 4, "");

  pgReset();
  pgCheck("the base follows the first copy of the first shape",
          basePlateOnPage(0) && !basePlateOnPage(1), "");

  selectedShapeIdx = 1;
  selectedRepIdx = 1;
  currentPage = 1;
  moveSelectedCopy(1);
  pgCheck("Move sends the clicked copy on", shapes.get(1).repPages[1] == 2, "");
  pgCheck("Move leaves the other copy", shapes.get(1).repPages[0] == 0, "");
  pgCheck("the view follows the moved copy", currentPage == 2, str(currentPage));

  currentPage = 4;
  pgCheck("no move target when the shape is not on this page", moveTargetRep() == -1, "");
  moveSelectedCopy(1);
  pgCheck("Move with no target does nothing", pageCount == 5 && currentPage == 4, "");

  // Off the sheet at the old position, so it should land at the corner of the new page.
  pgReset();
  ShapeSpec far = shapes.get(0);
  far.cachedBBox = new PVector(105 * MM_current, 55 * MM_current, 0);
  far.cachedBBoxTop = 0;
  far.repPositions = new PVector[]{ new PVector(0, VINYL_H) };
  moveSelectedCopy(1);
  pgCheck("Move brings an off-sheet copy to the corner", far.repPositions[0].y == 0, str(far.repPositions[0].y));
  far.repPositions[0].set(20, 30);
  moveSelectedCopy(1);
  pgCheck("Move keeps a position that fits", far.repPositions[0].x == 20 && far.repPositions[0].y == 30, "");

  pgReset();
  selectedShapeIdx = 1;
  selectedRepIdx = 1;
  currentPage = 4;
  shapes.get(2).repPages[0] = 4;
  selectedShapeIdx = 2;
  moveSelectedCopy(1);
  pgCheck("Move past the last page creates one", pageCount == 6 && currentPage == 5, str(pageCount));

  pgReset();
  selectedShapeIdx = 2;
  followSelectionToPage();
  pgCheck("selecting from 3D brings its page into view", currentPage == 3, str(currentPage));
}

void pagesTestRemoval() {
  println(" removing a page");
  pgReset();
  currentPage = 1;
  removeCurrentPage();
  pgCheck("a removed page's copies go to the page before",
          shapes.get(1).repPages[1] == 0, str(shapes.get(1).repPages[1]));
  pgCheck("later pages shift down", shapes.get(2).repPages[0] == 2, str(shapes.get(2).repPages[0]));
  pgCheck("the page count drops", pageCount == 4, str(pageCount));

  pgReset();
  currentPage = 0;
  removeCurrentPage();
  pgCheck("removing page 1 keeps its copies on page 1",
          shapes.get(0).repPages[0] == 0 && shapes.get(1).repPages[0] == 0, "");
  pgCheck("removing page 1 shifts the rest down", shapes.get(2).repPages[0] == 2, "");

  pageCount = 1;
  currentPage = 0;
  removeCurrentPage();
  pgCheck("the last page cannot be removed", pageCount == 1, str(pageCount));
}

void pagesTestCutArea() {
  println(" cut area");
  float oldX = patX_px, oldY = patY_px, oldRot = patRotation;
  patX_px = 10 * MM_current;
  patY_px = 20 * MM_current;
  patRotation = 0;
  float mm = MM_current;
  PVector bbox = new PVector(105 * mm, 55 * mm, 0);  // a 100 x 50 mm template plus its gap

  pgCheck("a template inside the area passes",
          !copyOutsideCutArea(new PVector(0, 0), bbox, 0), "");
  pgCheck("the padding gap does not count",
          !copyOutsideCutArea(new PVector((VINYL_W - 111) * mm, 0), bbox, 0), "");
  pgCheck("past the right edge is caught",
          copyOutsideCutArea(new PVector((VINYL_W - 105) * mm, 0), bbox, 0), "");
  pgCheck("past the bottom edge is caught",
          copyOutsideCutArea(new PVector(0, (VINYL_H - 65) * mm), bbox, 0), "");
  pgCheck("a tab above the page is caught",
          copyOutsideCutArea(new PVector(0, 0), bbox, -25 * mm), "");
  patRotation = 90;
  pgCheck("rotation is accounted for",
          copyOutsideCutArea(new PVector(0, 0), bbox, 0), "");

  patX_px = oldX;
  patY_px = oldY;
  patRotation = oldRot;
}

void pagesTestOverview() {
  println(" overview");
  float w = width - LEFT_SIDEBAR_WIDTH;
  float h = height - TOOLBAR_HEIGHT - PAGE_BAR_H - BOTTOM_EXPORT_HEIGHT;
  boolean fits = true, apart = true;
  for (int n = 1; n <= 12; n++) {
    float[] grid = overviewGrid(n, w, h);
    float[][] rects = new float[n][];
    for (int p = 0; p < n; p++) {
      float[] r = overviewPageRect(p, grid);
      rects[p] = r;
      if (r[0] < LEFT_SIDEBAR_WIDTH || r[0] + r[2] > width ||
          r[1] < TOOLBAR_HEIGHT + PAGE_BAR_H ||
          r[1] + r[3] > height - BOTTOM_EXPORT_HEIGHT) fits = false;
      for (int q = 0; q < p; q++) {
        float[] o = rects[q];
        if (r[0] < o[0] + o[2] && o[0] < r[0] + r[2] &&
            r[1] < o[1] + o[3] && o[1] < r[1] + r[3]) apart = false;
      }
    }
  }
  pgCheck("every sheet stays on the canvas, 1 to 12 pages", fits, "");
  pgCheck("no two sheets overlap, 1 to 12 pages", apart, "");
  pgCheck("one page is not enlarged", overviewGrid(1, w, h)[2] <= SCREEN_SCALE, "");
  pgCheck("two pages sit side by side", overviewGrid(2, w, h)[0] == 2, str(overviewGrid(2, w, h)[0]));

  pgReset();
  float[] r = overviewPageRect(3, overviewGridNow());
  pgCheck("a click finds the sheet under it", overviewPageAt(r[0] + 5, r[1] + 5) == 3, "");
  pgCheck("a click between sheets finds nothing", overviewPageAt(r[0] - 5, r[1] - 5) == -1, "");
  pgCheck("a page with templates is not empty", !pageIsEmpty(1), "");
  pgCheck("a page without templates is empty", pageIsEmpty(2), "");

  pageOverview = true;
  openPage(3);
  pgCheck("opening a sheet leaves the overview", !pageOverview && currentPage == 3, "");
}

void pagesTestOverviewDrag() {
  println(" dragging in the overview");
  pgReset();
  for (ShapeSpec s : shapes) {
    s.cachedBBox = new PVector(105 * MM_current, 55 * MM_current, 0);
    s.cachedBBoxTop = 0;
    s.repPositions = new PVector[s.nRep];
    for (int i = 0; i < s.nRep; i++) s.repPositions[i] = new PVector(0, 0);
  }

  float[] grid = overviewGridNow();
  PVector wanted = new PVector(40, 30);
  float[] on = pgScreenOn(3, 20, 10, grid);
  PVector back = screenToPatternMM(on[0], on[1], overviewPageRect(3, grid)[0],
                                   overviewPageRect(3, grid)[1], grid[2]);
  pgCheck("screen to sheet mm round-trips", abs(back.x - 20) < 0.01 && abs(back.y - 10) < 0.01,
          back.x + ", " + back.y);

  int[] hit = pickShapeAt(new PVector(20, 10), 3);
  pgCheck("a pick finds the template on that sheet", hit[0] == 2 && hit[1] == 0, hit[0] + "/" + hit[1]);
  pgCheck("a pick ignores the other sheets", pickShapeAt(new PVector(20, 10), 2)[0] == -1, "");
  pgCheck("a pick misses bare paper", pickShapeAt(new PVector(200, 150), 3)[0] == -1, "");

  // Press 20, 10 mm into the template on page 4, drop it with that point at 60, 40 on page 3.
  pageOverview = true;
  _pageBarDrawn = true;
  pgPointer(on);
  pgCheck("a press on a template is handled", handleOverviewClick() && ovDragging, "");
  pgCheck("the press selects the template", selectedShapeIdx == 2 && selectedRepIdx == 0, "");

  pgPointer(new float[]{ on[0] + 2, on[1] });
  dragCopyInOverview();
  pgCheck("a tiny movement is not a drag yet", !ovDragMoved, "");

  float[] gap = overviewPageRect(2, grid);
  pgPointer(new float[]{ gap[0] - OV_GAP / 2, gap[1] + 5 });
  dragCopyInOverview();
  pgCheck("the gap between sheets leaves the page alone", repPage(shapes.get(2), 0) == 3, "");

  pgPointer(pgScreenOn(2, 60, 40, grid));
  dragCopyInOverview();
  endOverviewDrag();
  mouseReleased();
  ShapeSpec moved = shapes.get(2);
  pgCheck("the drop moves the template to that sheet", repPage(moved, 0) == 2, str(repPage(moved, 0)));
  pgCheck("it lands where it was dropped", moved.repPositions[0].dist(wanted) < 0.5,
          moved.repPositions[0].toString());
  pgCheck("a drop keeps the overview open", pageOverview, "");
  pgCheck("the page in view follows the drop", currentPage == 2, str(currentPage));
  pgCheck("the drag state is cleared", !ovDragging && draggedShapeIdx == -1, "");

  pgPointer(pgScreenOn(1, 20, 10, overviewGridNow()));
  handleOverviewClick();
  mouseReleased();
  pgCheck("a click on a template opens its sheet", !pageOverview && currentPage == 1, str(currentPage));
  pgCheck("a click does not move the template", shapes.get(1).repPositions[1].mag() == 0, "");

  pageOverview = true;
  pgPointer(pgScreenOn(4, 200, 150, overviewGridNow()));
  handleOverviewClick();
  pgCheck("a click on bare paper opens the sheet", !pageOverview && currentPage == 4, str(currentPage));
  pgCheck("bare paper starts no drag", !ovDragging, "");
}

// Screen position of a point given in pattern mm on a sheet.
float[] pgScreenOn(int page, float xMM, float yMM, float[] grid) {
  float[] r = overviewPageRect(page, grid);
  return new float[]{ r[0] + (patX_px + xMM * MM_current) * grid[2],
                      r[1] + (patY_px + yMM * MM_current) * grid[2] };
}

void pgPointer(float[] p) {
  mouseX = round(p[0]);
  mouseY = round(p[1]);
}

// Lids printed on a page apart from their strip.
void pagesTestLidsApart() {
  println(" lids apart");
  pgReset();
  pageOverview = false;
  for (ShapeSpec s : shapes) {
    s.cachedBBox = new PVector(105 * MM_current, 155 * MM_current, 0);  // strip 0..80, lids 90..150
    s.cachedBBoxTop = 0;
    s.cachedLidTop = 90 * MM_current;
    s.cachedLidW = 105 * MM_current;
    s.cachedLidH = 65 * MM_current;
    s.cachedLidBox = null;     // fall back to the faked lid group above
    s.cachedStripBox = new float[]{ 0, 0, 105 * MM_current, 90 * MM_current };
    s.cachedParts = null;
    s.repPositions = new PVector[s.nRep];
    for (int i = 0; i < s.nRep; i++) s.repPositions[i] = new PVector(10, 20);
  }
  ShapeSpec s0 = shapes.get(0);
  pgCheck("lids start with their strip", !lidsApart(s0, 0) && repLidPage(s0, 0) == -1, "");
  pgCheck("a copy past the lid list keeps its lids", repLidPage(shapes.get(1), 1) == -1, "");

  currentPage = 0;
  selectedShapeIdx = 0;
  selectedRepIdx = 0;
  toggleLidsApart(s0, 0);
  pgCheck("the lids go to the page after the strip", repLidPage(s0, 0) == 1, str(repLidPage(s0, 0)));
  pgCheck("the strip stays", repPage(s0, 0) == 0, "");
  pgCheck("the view follows the lids", currentPage == 1, str(currentPage));
  pgCheck("the lids start where the copy starts", s0.repLidPositions[0].x == 10 && s0.repLidPositions[0].y == 20, "");
  PVector off = lidPassOffset(s0, 0, s0.cachedLidTop);
  pgCheck("the lid pass puts the lid group's top at its position",
          abs(off.y + s0.cachedLidTop - 20 * MM_current) < 0.01, str(off.y));
  pgCheck("the strip box stops above the lids",
          abs(stripPartBox(s0, 0)[3] - 90 * MM_current) < 0.01, str(stripPartBox(s0, 0)[3]));

  // Pages 0, 1 (lids), 3 have parts; 1 already had shape 1's second copy
  pgReset();
  ensureLidArrays(shapes.get(2));
  shapes.get(2).repLidPages[0] = 4;
  int[] pages = usedPages();
  pgCheck("a page holding only lids is used", pages.length == 4 && pages[3] == 4, str(pages.length));

  // Picking on the lids page finds the lids, not the strip
  pgReset();
  // The other shapes out of the way, or they are picked first as the topmost
  for (ShapeSpec s : shapes) for (int i = 0; i < s.nRep; i++) s.repPositions[i] = new PVector(400, 400);
  s0.repPositions[0].set(10, 20);
  currentPage = 0;
  toggleLidsApart(s0, 0);
  int[] hit = pickShapeAt(new PVector(30, 40), 1);
  pgCheck("a pick on the lids page finds the lids", hit[0] == 0 && hit[1] == 0 && hit[2] == 1,
          hit[0] + "/" + hit[1] + "/" + hit[2]);
  hit = pickShapeAt(new PVector(30, 140), 0);
  pgCheck("the strip page no longer picks where the lids were", hit[0] != 0, hit[0] + "/" + hit[2]);
  hit = pickShapeAt(new PVector(30, 40), 0);
  pgCheck("the strip is still picked on its page", hit[0] == 0 && hit[2] == 0, hit[0] + "/" + hit[2]);

  // Move on the lids page moves the lids only
  currentPage = 1;
  selectedShapeIdx = 0;
  selectedRepIdx = 0;
  selectedLidPart = true;
  moveSelectedCopy(1);
  pgCheck("Move on the lids page moves the lids", repLidPage(s0, 0) == 2 && repPage(s0, 0) == 0,
          repLidPage(s0, 0) + "/" + repPage(s0, 0));

  // Removing the strip's page keeps the lids apart, one page earlier
  currentPage = 1;
  removeCurrentPage();
  pgCheck("removing a page shifts lid pages too", repLidPage(s0, 0) == 1, str(repLidPage(s0, 0)));

  // Bringing them back
  currentPage = 1;
  toggleLidsApart(s0, 0);
  pgCheck("the lids come back to the strip", !lidsApart(s0, 0), "");
  pgCheck("the view goes back to the strip", currentPage == 0, str(currentPage));
  pgCheck("drawing defaults to the whole copy", drawPart == PART_ALL && partStrip() && partLids(), "");

  // Dragging the lids to another sheet in the overview
  pgReset();
  for (ShapeSpec s : shapes) for (int i = 0; i < s.nRep; i++) s.repPositions[i] = new PVector(400, 400);
  s0.repPositions[0].set(10, 20);
  currentPage = 0;
  toggleLidsApart(s0, 0);            // lids on page 2 (index 1) at 10, 20
  pageOverview = true;
  _pageBarDrawn = true;
  float[] grid = overviewGridNow();
  pgPointer(pgScreenOn(1, 30, 40, grid));
  pgCheck("a press on the lids in the overview is handled", handleOverviewClick() && ovDragging, "");
  pgCheck("the press grabs the lids", draggedLidPart && selectedLidPart, "");
  pgPointer(pgScreenOn(2, 70, 60, grid));
  dragCopyInOverview();
  endOverviewDrag();
  mouseReleased();
  pgCheck("the lids move to the sheet they were dropped on", repLidPage(s0, 0) == 2, str(repLidPage(s0, 0)));
  pgCheck("the strip stays on its sheet", repPage(s0, 0) == 0, str(repPage(s0, 0)));
  pgCheck("the lids land where they were dropped", s0.repLidPositions[0].dist(new PVector(50, 40)) < 1,   // a screen px is ~0.6 mm here
          s0.repLidPositions[0].toString());
  pgCheck("the strip did not move", s0.repPositions[0].x == 10 && s0.repPositions[0].y == 20, "");
  pgCheck("the lid drag state is cleared", !draggedLidPart, "");
  pageOverview = false;
}

// Template rotation belongs to one shape (Pages.pde)
void pagesTestRotation() {
  println(" template rotation");
  pgReset();
  pageOverview = false;
  selectedShapeIdx = 0;
  for (ShapeSpec s : shapes) {
    s.patRotation = 0;
    s.repPositions = new PVector[s.nRep];
    for (int i = 0; i < s.nRep; i++) s.repPositions[i] = new PVector(400, 400);
    loadGlobalsFrom(s);
    setParams(false);
    pgCacheParts(s);
  }
  ShapeSpec s = shapes.get(0), other = shapes.get(1);
  s.repPositions[0].set(60, 70);
  loadGlobalsFrom(s);
  setParams(false);

  float[] b = stripPartBox(s, 0);
  PVector mid = new PVector((b[0] + b[2] / 2) / MM_current, (b[1] + b[3] / 2) / MM_current);
  PVector onPage = PVector.add(s.repPositions[0], mid);
  setShapeRotation(s, 35);
  loadGlobalsFrom(s);
  pgCheck("the selected shape turns", s.patRotation == 35 && patRotation == 35, str(patRotation));
  pgCheck("the others do not", other.patRotation == 0 && other.repPositions[0].x == 400, str(other.patRotation));
  PVector back = toCopyMM(s, repOffset(s, 0, s.cachedBBox), onPage);
  pgCheck("it turns about its middle", back.dist(mid) < 0.01, back + " / " + mid);
  int[] hit = pickShapeAt(onPage, repPage(s, 0));
  pgCheck("a press on the turned template finds it", hit[0] == 0, str(hit[0]));
  loadGlobalsFrom(other);
  pgCheck("loading another shape brings its own rotation", patRotation == 0, str(patRotation));
  loadGlobalsFrom(s);

  // Dragging a lid follows the pointer along the page although the lid frame is turned
  float[] l0 = tpPartRect(s, TP_BOT_LID);
  PVector c0 = rotatedBy(l0[0] + l0[2] / 2, l0[1] + l0[3] / 2, 35);
  tpMovePart(TP_BOT_LID, 12, -7);
  pgCacheParts(s);
  float[] l1 = tpPartRect(s, TP_BOT_LID);
  PVector c1 = rotatedBy(l1[0] + l1[2] / 2, l1[1] + l1[3] / 2, 35);
  pgCheck("a lid on a turned template follows the pointer",
          PVector.sub(c1, c0).div(MM_current).dist(new PVector(12, -7)) < 0.01, PVector.sub(c1, c0).div(MM_current).toString());

  // Placed automatically, a turned template keeps its corner on the sheet
  PVector g = gridOffset(90, s.cachedBBox, s.cachedBBoxTop, 0);
  float[] r = tpRotatedBox(s.cachedBBox.z, s.cachedBBoxTop, s.cachedBBox.x, s.cachedBBox.y, 90, 0, 0);
  pgCheck("the grid keeps a turned template on the sheet",
          abs(g.x + r[0] - s.cachedBBox.z) < 0.01 && abs(g.y + r[1] - s.cachedBBoxTop) < 0.01, "");
  s.patRotation = 0;
  loadGlobalsFrom(s);
}

// Arranging the pieces of one template (TemplateParts.pde)
void pagesTestParts() {
  println(" arranging the parts");
  pgReset();
  pageOverview = false;
  selectedShapeIdx = 0;
  ShapeSpec s = shapes.get(0);
  s.nRep = 1;
  s.repPositions = new PVector[]{ new PVector(20, 30) };
  loadGlobalsFrom(s);
  uiLidOffsetX = uiLidOffsetY = 0;
  uiBotLidOffsetX = uiBotLidOffsetY = uiTopLidOffsetX = uiTopLidOffsetY = 0;
  saveGlobalsTo(s);
  setParams(false);
  pgCacheParts(s);

  float[] bot0 = tpPartRect(s, TP_BOT_LID), top0 = tpPartRect(s, TP_TOP_LID), strip0 = tpPartRect(s, TP_STRIP);
  pgCheck("a template has a strip and two lids", bot0 != null && top0 != null && strip0 != null, "");
  float w0 = s.cachedBBox.x;

  // The pointer on the top lid's middle picks the top lid
  PVector tc = new PVector(20 + (top0[0] + top0[2] / 2) / MM_current, 30 + (top0[1] + top0[3] / 2) / MM_current);
  int[] hit = pickShapeAt(tc, 0);
  pgCheck("a press on the top lid finds the template", hit[0] == 0, str(hit[0]));
  pgCheck("and the top lid in it", partUnderPointer(s, 0, false, tc) == TP_TOP_LID,
          str(partUnderPointer(s, 0, false, tc)));
  PVector sc = new PVector(20 + (strip0[0] + strip0[2] / 2) / MM_current, 30 + (strip0[1] + strip0[3] / 2) / MM_current);
  pgCheck("a press on the strip finds the strip", partUnderPointer(s, 0, false, sc) == TP_STRIP, "");

  // The drag frame: a press just outside any of the four sides takes the whole template
  float[] fb = stripPartBox(s, 0);
  float half = dragFramePx() / 2;
  float[][] bars = { { fb[0] + fb[2] / 2, fb[1] - half }, { fb[0] + fb[2] / 2, fb[1] + fb[3] + half },
                     { fb[0] - half, fb[1] + fb[3] / 2 }, { fb[0] + fb[2] + half, fb[1] + fb[3] / 2 } };
  String[] sides = { "top", "bottom", "left", "right" };
  for (int i = 0; i < 4; i++) {
    PVector bp = new PVector(20 + bars[i][0] / MM_current, 30 + bars[i][1] / MM_current);
    pgCheck("the " + sides[i] + " bar drags the whole template",
            pickShapeAt(bp, 0)[0] != 0 && pickTemplateAt(bp, 0)[0] == 0 && partUnderPointer(s, 0, false, bp) == TP_NONE, "");
  }

  // Moving the bottom lid moves only it
  tpMovePart(TP_BOT_LID, 0, 40);
  pgCacheParts(s);
  float[] bot1 = tpPartRect(s, TP_BOT_LID), top1 = tpPartRect(s, TP_TOP_LID);
  pgCheck("the bottom lid moves", abs(bot1[1] - bot0[1] - 40 * MM_current) < 0.01, str((bot1[1] - bot0[1]) / MM_current));
  pgCheck("the top lid stays", abs(top1[1] - top0[1]) < 0.01 && abs(top1[0] - top0[0]) < 0.01, "");
  pgCheck("the shape record keeps the move", abs(s.uiBotLidOffsetY - 40) < 0.01, str(s.uiBotLidOffsetY));

  // A lid dragged far out still counts as part of the template
  tpMovePart(TP_TOP_LID, 150, 0);
  pgCacheParts(s);
  pgCheck("the template box grows with a lid dragged away", s.cachedBBox.x > w0 + 100 * MM_current,
          str(s.cachedBBox.x / MM_current));

  // Moving the strip moves only the strip: the lids keep their place on the page
  float[] topBefore = tpPartRect(s, TP_TOP_LID);
  PVector rpBefore = s.repPositions[0].copy();
  tpMovePart(TP_STRIP, 10, -5);
  pgCacheParts(s);
  float[] topAfter = tpPartRect(s, TP_TOP_LID);
  pgCheck("the strip's copy moves", s.repPositions[0].dist(PVector.add(rpBefore, new PVector(10, -5))) < 0.01,
          s.repPositions[0].toString());
  float pageBefore = rpBefore.x * MM_current + topBefore[0];
  float pageAfter = s.repPositions[0].x * MM_current + topAfter[0];
  pgCheck("the lids stay put on the page when the strip moves", abs(pageAfter - pageBefore) < 0.01,
          str((pageAfter - pageBefore) / MM_current));

  // Hollow: the inner wall and the strip each move without taking the lids along
  hollowMode = true;
  uiInnerWallOffsetX = uiInnerWallOffsetY = 0;
  saveGlobalsTo(s);
  pgCacheParts(s);
  float[] in0 = tpPartRect(s, TP_INNER), hb0 = tpPartRect(s, TP_BOT_LID), ht0 = tpPartRect(s, TP_TOP_LID);
  pgCheck("a hollow shape has an inner wall", in0 != null, "");
  pgCheck("the lids start below the inner wall", hb0[1] > in0[1] + cylinderH_px, "");
  for (float dy : new float[]{ 60, -90 }) {
    tpMovePart(TP_INNER, 15, dy);
    pgCacheParts(s);
    float[] in1 = tpPartRect(s, TP_INNER), hb1 = tpPartRect(s, TP_BOT_LID), ht1 = tpPartRect(s, TP_TOP_LID);
    pgCheck("the inner wall moves", abs(in1[1] - in0[1] - dy * MM_current) < 0.01, str((in1[1] - in0[1]) / MM_current));
    pgCheck("the lids stay when the inner wall moves " + dy + " mm",
            abs(hb1[1] - hb0[1]) < 0.01 && abs(ht1[1] - ht0[1]) < 0.01 && abs(hb1[0] - hb0[0]) < 0.01,
            str((hb1[1] - hb0[1]) / MM_current));
    in0 = in1; hb0 = hb1; ht0 = ht1;
  }
  float hpBefore = s.repPositions[0].y * MM_current + hb0[1];
  float ipBefore = s.repPositions[0].y * MM_current + in0[1];
  tpMovePart(TP_STRIP, 0, 25);
  pgCacheParts(s);
  pgCheck("the lids stay when a hollow shape's strip moves",
          abs(s.repPositions[0].y * MM_current + tpPartRect(s, TP_BOT_LID)[1] - hpBefore) < 0.01,
          str((s.repPositions[0].y * MM_current + tpPartRect(s, TP_BOT_LID)[1] - hpBefore) / MM_current));
  pgCheck("and so does the inner wall",
          abs(s.repPositions[0].y * MM_current + tpPartRect(s, TP_INNER)[1] - ipBefore) < 0.01, "");

  // Split: both walls come in halves, next to each other, and each half moves alone
  uiInnerWallOffsetX = uiInnerWallOffsetY = 0;
  splitStrip = true;
  saveGlobalsTo(s);
  pgCacheParts(s);
  int[] kinds = { TP_HALF1, TP_HALF2, TP_INNER, TP_INNER2, TP_BOT_LID, TP_TOP_LID };
  boolean all = true;
  String hits = "";
  for (int a : kinds) all &= tpPartRect(s, a) != null;
  pgCheck("a split hollow shape keeps its inner wall, in two halves", all, "");
  for (int a = 0; all && a < kinds.length; a++) for (int b = a + 1; b < kinds.length; b++) {
    float[] p = tpPartRect(s, kinds[a]), q = tpPartRect(s, kinds[b]);
    if (tpIsLid(kinds[a]) && tpIsLid(kinds[b])) continue;   // the lids' own boxes touch
    if (p[0] < q[0] + q[2] && q[0] < p[0] + p[2] && p[1] < q[1] + q[3] && q[1] < p[1] + p[3])
      hits += tpName(kinds[a]) + " on " + tpName(kinds[b]) + "; ";
  }
  pgCheck("its pieces do not overlap", hits.isEmpty(), hits);
  for (int moved : new int[]{ TP_INNER, TP_INNER2 }) {
    float[][] was = new float[kinds.length][];
    for (int k = 0; k < kinds.length; k++) was[k] = tpPartRect(s, kinds[k]);
    tpMovePart(moved, 12, 7);
    pgCacheParts(s);
    boolean right = true;
    for (int k = 0; k < kinds.length; k++) {
      float[] r = tpPartRect(s, kinds[k]);
      float d = kinds[k] == moved ? MM_current : 0;
      right &= abs(r[0] - was[k][0] - 12 * d) < 0.01 && abs(r[1] - was[k][1] - 7 * d) < 0.01;
    }
    pgCheck("dragging the " + tpName(moved) + " moves nothing else", right, "");
  }
  splitStrip = false;
  uiInnerHalf2OffsetX = uiInnerHalf2OffsetY = 0;
  hollowMode = false;
  uiInnerWallOffsetX = uiInnerWallOffsetY = 0;
  saveGlobalsTo(s);
  setParams(false);

  // With several copies the strip moves the copy, as the copies share one arrangement
  s.nRep = 2;
  s.repPositions = new PVector[]{ new PVector(20, 30), new PVector(120, 30) };
  pgCacheParts(s);
  pgCheck("with two copies the strip drags the whole copy", partUnderPointer(s, 0, false,
          new PVector(20 + (strip0[0] + strip0[2] / 2) / MM_current, 30 + (strip0[1] + strip0[3] / 2) / MM_current)) == TP_NONE, "");
  s.nRep = 1;
  s.repPositions = new PVector[]{ new PVector(0, 0) };
  loadGlobalsFrom(s);
  uiLidOffsetX = uiLidOffsetY = 0;
  uiBotLidOffsetX = uiBotLidOffsetY = uiTopLidOffsetX = uiTopLidOffsetY = 0;
  saveGlobalsTo(s);
}

void pgCacheParts(ShapeSpec s) {
  loadGlobalsFrom(s);
  setParams(false);
  s.cachedBBox = getTemplateBBox();
  s.cachedBBoxTop = _bboxTopTemp;
  s.cachedLidTop = _bboxLidTopTemp;
  s.cachedLidW = _bboxLidWTemp;
  s.cachedLidH = _bboxLidHTemp;
  s.cachedLidBox = _bboxLidBoxTemp;
  s.cachedStripBox = _bboxStripBoxTemp;
  s.cachedParts = _bboxPartsTemp;
}
