//----------------------------------------------------------------------
// PAGES.PDE - Spreading templates over several sheets
//
// Every copy of a shape sits on one page, and the whole copy (strip + lids) moves together.
// The page belongs to the COPY rather than the shape, so two repeats of a shape can sit on
// different sheets. ShapeSpec.repPages runs parallel to repPositions.
//
// The 2D view shows currentPage. Export walks usedPages() instead of pageCount, so a page
// left empty produces no sheet. Pages are stored 0-based and shown 1-based.
//
// The overview shows every page side by side, including empty ones. Dragging a template
// there moves it to the sheet under the pointer; clicking opens the sheet. Finer work on a
// template (cutouts, markers, connections) still needs the single page in view.
//
// A copy's lids can go to a page of their own ("Lids apart" in the page bar), so a large strip
// gets a whole sheet. The lids then draw in a second pass of drawPlan() with drawPart =
// PART_LIDS, placed by repLidPositions, while the strip pass uses PART_STRIP. Both passes
// share the copy's marker IDs. The page bar's Move acts on whichever part was clicked last.
//
// Marker IDs are handed out in draw order. Every loop that skips a copy for being on another
// page must do so AFTER advancing the ID counter, or a template's markers renumber
// depending on which page is being drawn.
//----------------------------------------------------------------------

int currentPage = 0;     // page shown in the 2D view
int pageCount = 1;       // pages that exist, including empty ones
int selectedRepIdx = 0;  // last copy clicked; the one "Move" acts on
boolean pageOverview = false;  // show all pages side by side instead of currentPage

final int PAGE_BAR_H = 34;  // strip reserved above the page, see fitPageToCanvas()
final float CUT_GAP_MM = 5; // the padding getTemplateBBox() adds around a template

boolean _pageBarDrawn = false;     // set only by frames that actually show the bar
boolean _pageHasOverflow = false;  // a copy on this page leaves the cut area

// ---------------------------------------------------------------------------
// Where a copy sits
// ---------------------------------------------------------------------------

int repPage(ShapeSpec s, int rep) {
  if (s.repPages == null || rep >= s.repPages.length) return 0;
  return s.repPages[rep];
}

// Which part of a copy drawPlan() draws. Set around each call, and always put back to
// PART_ALL afterwards: everything else that draws a template expects the whole of it.
final int PART_ALL = 0, PART_STRIP = 1, PART_LIDS = 2;
int drawPart = PART_ALL;
boolean partStrip() { return drawPart != PART_LIDS; }
boolean partLids()  { return drawPart != PART_STRIP; }

boolean selectedLidPart = false;  // the last click on the page landed on a copy's lids

// The page a copy's lids sit on, or -1 when they stay with the strip.
int repLidPage(ShapeSpec s, int rep) {
  if (s.repLidPages == null || rep >= s.repLidPages.length) return -1;
  return s.repLidPages[rep];
}

boolean lidsApart(ShapeSpec s, int rep) { return repLidPage(s, rep) >= 0; }

boolean copyOnPage(ShapeSpec s, int rep, int page) {
  return repPage(s, rep) == page || repLidPage(s, rep) == page;
}

// Grows (or trims) the lid arrays to the copy count. New entries keep their lids home.
void ensureLidArrays(ShapeSpec s) {
  int n = s.nRep;
  if (s.repLidPages != null && s.repLidPages.length == n &&
      s.repLidPositions != null && s.repLidPositions.length == n) return;
  int[] pages = new int[n];
  PVector[] pos = new PVector[n];
  for (int i = 0; i < n; i++) {
    boolean had = s.repLidPages != null && i < s.repLidPages.length;
    pages[i] = had ? s.repLidPages[i] : -1;
    pos[i] = (s.repLidPositions != null && i < s.repLidPositions.length && s.repLidPositions[i] != null)
             ? s.repLidPositions[i] : new PVector(0, 0);
  }
  s.repLidPages = pages;
  s.repLidPositions = pos;
}

// Where the copy frame goes for the lids pass, in current px: puts the top-left of the lid
// group at repLidPositions. lidTopPx is the lid group's top in the copy frame, from
// getTemplateBBox() (_bboxLidTopTemp) at the scale being drawn. The shape's rotation is applied
// after this offset, so the point that has to land on the position is turned first.
PVector lidPassOffset(ShapeSpec s, int rep, float lidTopPx) {
  PVector p = (s.repLidPositions != null && rep < s.repLidPositions.length) ? s.repLidPositions[rep] : null;
  if (p == null) p = new PVector(0, 0);
  PVector top = rotatedBy(0, lidTopPx, s.patRotation);
  return new PVector(p.x * MM_current - top.x, p.y * MM_current - top.y);
}

// Where the copy frame sits for the part that carries the lids, in current px: the lids pass
// when they are apart and on this page, otherwise the copy itself. For pointer work on a lid
// (markers, cutouts), which happens in the copy frame.
PVector lidsCopyOffset(ShapeSpec s, int rep) {
  if (lidsApart(s, rep) && repLidPage(s, rep) == currentPage) return lidPassOffset(s, rep, s.cachedLidTop);
  return repOffset(s, rep, s.cachedBBox);
}

// ---------------------------------------------------------------------------
// Template rotation
//
// Each shape has its own (ShapeSpec.patRotation). A copy is drawn as translate(offset) then
// rotate(), so it turns about its own origin and no other template is affected. Offsets and
// positions are always along the page; everything inside the copy frame turns with it.
// ---------------------------------------------------------------------------

PVector rotatedBy(float x, float y, float deg) {
  if (deg == 0) return new PVector(x, y);
  float a = radians(deg), ca = cos(a), sa = sin(a);
  return new PVector(x * ca - y * sa, x * sa + y * ca);
}

// A pattern-mm point in the frame of a copy placed at off (px, from repOffset() or
// lidPassOffset()). Also mm.
PVector toCopyMM(ShapeSpec s, PVector off, PVector mMM) {
  return rotatedBy(mMM.x - off.x / MM_current, mMM.y - off.y / MM_current, -s.patRotation);
}

// How far a box has to move, once turned about the origin, to put its top-left corner back
// where it was. Keeps a turned template on the sheet when it is placed automatically.
PVector uprightShift(float left, float top, float w, float h, float deg) {
  float[] r = tpRotatedBox(left, top, w, h, deg, 0, 0);
  return new PVector(left - r[0], top - r[1]);
}

// Offset of copy i in the automatic grid, for a template turned by deg. Same unit as bbox.
PVector gridOffset(float deg, PVector bbox, float top, int i) {
  float[] r = tpRotatedBox(bbox.z, top, bbox.x, bbox.y, deg, 0, 0);
  PVector shift = uprightShift(bbox.z, top, bbox.x, bbox.y, deg);
  return new PVector((i % 2) * r[2] + shift.x, (i / 2) * r[3] + shift.y);
}

// Turns a shape to deg. Its copies (and lids printed apart) move so that each one turns about
// its middle and stays where it is on the page, instead of swinging round its corner.
void setShapeRotation(ShapeSpec s, float deg) {
  float old = s.patRotation;
  if (s.cachedBBox != null) {
    for (int rep = 0; rep < s.nRep; rep++) {
      if (s.repPositions != null && rep < s.repPositions.length && s.repPositions[rep] != null) {
        float[] b = stripPartBox(s, rep);
        turnInPlace(s.repPositions[rep], b[0] + b[2] / 2, b[1] + b[3] / 2, old, deg);
      }
      if (lidsApart(s, rep) && s.repLidPositions != null && rep < s.repLidPositions.length) {
        float[] b = lidPartBox(s);
        turnInPlace(s.repLidPositions[rep], b[0] + b[2] / 2, b[1] + b[3] / 2 - s.cachedLidTop, old, deg);
      }
    }
  }
  s.patRotation = deg;
}

// Moves pos (mm) so that the point (cx, cy), px from it, stays put from one angle to another.
void turnInPlace(PVector pos, float cx, float cy, float fromDeg, float toDeg) {
  PVector a = rotatedBy(cx, cy, fromDeg), b = rotatedBy(cx, cy, toDeg);
  pos.add((a.x - b.x) / MM_current, (a.y - b.y) / MM_current);
}

// Bounding boxes of the two parts, as { left, top, w, h } in the copy frame (px). A copy
// drawn whole uses the full template box; a strip without its lids stops above them.
float[] stripPartBox(ShapeSpec s, int rep) {
  if (lidsApart(s, rep) && s.cachedStripBox != null) return s.cachedStripBox.clone();
  return new float[]{ s.cachedBBox.z, s.cachedBBoxTop, s.cachedBBox.x, s.cachedBBox.y };
}
float[] lidPartBox(ShapeSpec s) {
  if (s.cachedLidBox != null) return s.cachedLidBox.clone();
  return new float[]{ 0, s.cachedLidTop, s.cachedLidW, s.cachedLidH };
}

// Sends a copy's lids to their own page (the one after the strip's), or brings them back.
// Away, the lid group starts where the copy starts, so it lands at the same spot on its sheet.
void toggleLidsApart(ShapeSpec s, int rep) {
  ensureLidArrays(s);
  if (s.repLidPages[rep] >= 0) {
    s.repLidPages[rep] = -1;
    currentPage = constrain(repPage(s, rep), 0, pageCount - 1);
    selectedLidPart = false;
    return;
  }
  int target = repPage(s, rep) + 1;
  s.repLidPages[rep] = target;
  PVector rp = (s.repPositions != null && rep < s.repPositions.length) ? s.repPositions[rep] : null;
  s.repLidPositions[rep] = rp != null ? new PVector(max(0, rp.x), max(0, rp.y)) : new PVector(0, 0);
  if (s.patRotation != 0) {
    float[] b = lidPartBox(s);
    s.repLidPositions[rep].add(uprightShift(b[0], b[1] - s.cachedLidTop, b[2], b[3], s.patRotation));
  }
  pageCount = max(pageCount, target + 1);
  currentPage = target;
  selectedLidPart = true;
}

// A copy's offset from the pattern origin, in current px.
PVector repOffset(ShapeSpec s, int rep, PVector bbox) {
  if (freePlacementMode && s.repPositions != null && rep < s.repPositions.length) {
    return new PVector(s.repPositions[rep].x * MM_current, s.repPositions[rep].y * MM_current);
  }
  return gridOffset(s.patRotation, bbox, 0, rep);
}

// Resizes a page list when the copy count changes. Existing copies stay put; new ones land
// on the page being looked at.
int[] resizedRepPages(int[] old, int n) {
  int[] out = new int[n];
  for (int i = 0; i < n; i++) out[i] = (old != null && i < old.length) ? old[i] : currentPage;
  return out;
}

// The pages that hold at least one copy, ascending.
int[] usedPages() {
  boolean[] used = new boolean[pageCount];
  int n = 0;
  for (ShapeSpec s : shapes) {
    for (int rep = 0; rep < s.nRep; rep++) {
      int p = constrain(repPage(s, rep), 0, pageCount - 1);
      if (!used[p]) { used[p] = true; n++; }
      int lp = repLidPage(s, rep);
      if (lp >= 0 && (lidPrinted(s, false) || lidPrinted(s, true))) {   // no lids left: no sheet for them
        lp = constrain(lp, 0, pageCount - 1);
        if (!used[lp]) { used[lp] = true; n++; }
      }
    }
  }
  int[] pages = new int[n];
  int w = 0;
  for (int p = 0; p < pageCount; p++) if (used[p]) pages[w++] = p;
  return pages;
}

// The base plate draws during the first drawPlan() call, which is always the first copy of
// the first shape. It lives on that copy's page, not on every page.
boolean basePlateOnPage(int page) {
  return shapes != null && shapes.size() > 0 && repPage(shapes.get(0), 0) == page;
}

// True when a copy's outline runs past the area the cutter can reach. off comes from
// repOffset(); bbox and top come from getTemplateBBox(). Measured on the page, so it accounts
// for patX/patY and the rotation, which is the loaded shape's unless given.
boolean copyOutsideCutArea(PVector off, PVector bbox, float top) {
  return copyOutsideCutArea(off, bbox, top, patRotation);
}
boolean copyOutsideCutArea(PVector off, PVector bbox, float top, float deg) {
  float left = bbox.z;
  float upper = top;
  float right = left + bbox.x - CUT_GAP_MM * MM_current;
  float lower = upper + bbox.y - CUT_GAP_MM * MM_current;
  float[] xs = { left, right, right, left };
  float[] ys = { upper, upper, lower, lower };
  for (int i = 0; i < 4; i++) {
    PVector c = rotatedBy(xs[i], ys[i], deg);
    float px = patX_px + off.x + c.x;
    float py = patY_px + off.y + c.y;
    if (px < 0 || py < 0 || px > VINYL_W * MM_current || py > VINYL_H * MM_current) return true;
  }
  return false;
}

// ---------------------------------------------------------------------------
// Page actions
// ---------------------------------------------------------------------------

// The copy of the selected shape that Move acts on: the one last clicked if it is on this
// page, otherwise the first copy that is. -1 when the shape has nothing on this page.
int moveTargetRep() {
  ShapeSpec s = shapes.get(selectedShapeIdx);
  if (selectedRepIdx < s.nRep && copyOnPage(s, selectedRepIdx, currentPage)) return selectedRepIdx;
  for (int rep = 0; rep < s.nRep; rep++) if (copyOnPage(s, rep, currentPage)) return rep;
  return -1;
}

// Selecting from the 3D view can land on a shape that is not on the page in view. Without
// this the sidebar would edit a shape nothing on screen shows.
void followSelectionToPage() {
  ShapeSpec s = shapes.get(selectedShapeIdx);
  for (int rep = 0; rep < s.nRep; rep++) if (copyOnPage(s, rep, currentPage)) return;
  currentPage = constrain(repPage(s, 0), 0, pageCount - 1);
}

// True when Move should act on the target copy's lids rather than its strip: they are apart,
// on this page, and either the strip is not or the lids were what was clicked last.
boolean moveActsOnLids(ShapeSpec s, int rep) {
  if (!lidsApart(s, rep) || repLidPage(s, rep) != currentPage) return false;
  return selectedLidPart || repPage(s, rep) != currentPage;
}

// Moving past the last page creates the next one. The view follows the copy. A copy usually
// moves because it did not fit, so if its position is off the sheet it starts at the corner.
void moveSelectedCopy(int dir) {
  int rep = moveTargetRep();
  if (rep < 0) return;
  ShapeSpec s = shapes.get(selectedShapeIdx);
  int target = currentPage + dir;
  if (target < 0) return;
  if (moveActsOnLids(s, rep)) {
    s.repLidPages[rep] = target;
    selectedRepIdx = rep;
    selectedLidPart = true;
    pageCount = max(pageCount, target + 1);
    currentPage = target;
    return;
  }
  s.repPages = resizedRepPages(s.repPages, s.nRep);
  s.repPages[rep] = target;
  if (s.cachedBBox != null && s.repPositions != null && rep < s.repPositions.length &&
      copyOutsideCutArea(repOffset(s, rep, s.cachedBBox), s.cachedBBox, s.cachedBBoxTop)) {
    s.repPositions[rep].set(gridOffset(s.patRotation, s.cachedBBox, s.cachedBBoxTop, 0).div(MM_current));
  }
  selectedRepIdx = rep;
  pageCount = max(pageCount, target + 1);
  currentPage = target;
}

void addPage() {
  pageCount++;
  currentPage = pageCount - 1;
}

// Templates on the removed page move to the page before it, so nothing is lost. Page 1 has
// no page before it, so its templates stay on what becomes the new page 1.
void removeCurrentPage() {
  if (pageCount <= 1) return;
  for (ShapeSpec s : shapes) {
    if (s.repPages != null) {
      for (int i = 0; i < s.repPages.length; i++) {
        if (s.repPages[i] >= currentPage && s.repPages[i] > 0) s.repPages[i]--;
      }
    }
    if (s.repLidPages != null) {
      for (int i = 0; i < s.repLidPages.length; i++) {
        if (s.repLidPages[i] >= currentPage && s.repLidPages[i] > 0) s.repLidPages[i]--;
      }
    }
  }
  pageCount--;
  currentPage = max(0, currentPage - 1);
}

// ---------------------------------------------------------------------------
// Page bar
// ---------------------------------------------------------------------------

final int PB_PREV = 0, PB_NEXT = 1, PB_ADD = 2, PB_REMOVE = 3, PB_MOVE_PREV = 4, PB_MOVE_NEXT = 5;
final int PB_OVERVIEW = 6, PB_LIDS = 7, PB_COUNT = 8;
final float PB_BTN = 26, PB_LABEL_W = 92, PB_GAP = 6, PB_MOVE_LABEL_W = 46, PB_OVERVIEW_W = 76;
final float PB_LIDS_W = 112;

float pageBarWidth() {
  return 6 * PB_BTN + PB_LABEL_W + PB_MOVE_LABEL_W + PB_OVERVIEW_W + PB_LIDS_W + 9 * PB_GAP;
}

// The Lids button shows whether the copy Move acts on has its lids on a page of their own.
boolean lidsButtonActive() {
  int rep = moveTargetRep();
  return rep >= 0 && lidsApart(shapes.get(selectedShapeIdx), rep);
}

// Screen rect [x, y, w, h] of a page-bar button. The bar is centred on the canvas.
float[] pageBarBtnRect(int btn) {
  float x = LEFT_SIDEBAR_WIDTH + (width - LEFT_SIDEBAR_WIDTH - pageBarWidth()) / 2;
  float y = TOOLBAR_HEIGHT + (PAGE_BAR_H - PB_BTN) / 2;
  float step = PB_BTN + PB_GAP;
  float[] xs = {
    x,                                              // prev page
    x + step + PB_LABEL_W + PB_GAP,                 // next page
    x + 2 * step + PB_LABEL_W + PB_GAP,             // add
    x + 3 * step + PB_LABEL_W + PB_GAP,             // remove
    x + 4 * step + PB_LABEL_W + PB_MOVE_LABEL_W + 2 * PB_GAP,  // move back
    x + 5 * step + PB_LABEL_W + PB_MOVE_LABEL_W + 2 * PB_GAP,  // move on
    x + 6 * step + PB_LABEL_W + PB_MOVE_LABEL_W + 3 * PB_GAP,  // overview
    x + 6 * step + PB_LABEL_W + PB_MOVE_LABEL_W + PB_OVERVIEW_W + 4 * PB_GAP  // lids apart
  };
  float w = btn == PB_OVERVIEW ? PB_OVERVIEW_W : btn == PB_LIDS ? PB_LIDS_W : PB_BTN;
  return new float[]{ xs[btn], y, w, PB_BTN };
}

boolean pageBtnEnabled(int btn) {
  if (btn == PB_PREV)      return currentPage > 0;
  if (btn == PB_NEXT)      return currentPage < pageCount - 1;
  if (btn == PB_REMOVE)    return pageCount > 1;
  if (btn == PB_MOVE_PREV) return currentPage > 0 && moveTargetRep() >= 0;
  if (btn == PB_MOVE_NEXT) return moveTargetRep() >= 0;
  if (btn == PB_LIDS)      return moveTargetRep() >= 0 && !pageOverview;
  return true;
}

void drawPageBar() {
  _pageBarDrawn = true;
  String[] labels = { "<", ">", "+", "-", "<", ">", "Overview",
                      lidsButtonActive() ? "Lids: own page" : "Lids: with strip" };
  float[] prev = pageBarBtnRect(PB_PREV);
  float[] moveFirst = pageBarBtnRect(PB_MOVE_PREV);

  pushStyle();
  rectMode(CORNER);
  textAlign(CENTER, CENTER);
  uiText(13);
  for (int i = 0; i < labels.length; i++) {
    float[] r = pageBarBtnRect(i);
    boolean on = pageBtnEnabled(i);
    boolean hov = mouseX >= r[0] && mouseX <= r[0]+r[2] && mouseY >= r[1] && mouseY <= r[1]+r[3];
    boolean active = (i == PB_OVERVIEW && pageOverview) || (i == PB_LIDS && on && lidsButtonActive());
    fill(active ? color(50, 150, 255)
                : !on ? color(170, 170, 178) : (hov ? color(120, 120, 130) : color(100, 100, 110)));
    noStroke();
    rect(r[0], r[1], r[2], r[3], 4);
    fill(255);
    text(labels[i], r[0] + r[2]/2, r[1] + r[3]/2 - 1);
  }
  fill(40);
  text("Page " + (currentPage + 1) + " / " + pageCount,
       prev[0] + PB_BTN + PB_GAP + PB_LABEL_W/2, prev[1] + PB_BTN/2);
  uiText(12);
  fill(70);
  textAlign(RIGHT, CENTER);
  text("Move", moveFirst[0] - PB_GAP, moveFirst[1] + PB_BTN/2);
  if (_pageHasOverflow) {
    float[] last = pageBarBtnRect(PB_LIDS);
    fill(200, 40, 40);
    textAlign(LEFT, CENTER);
    text("Outside cut area", last[0] + last[2] + 12, last[1] + PB_BTN/2);
  }
  popStyle();
}

boolean handlePageBarClick() {
  if (!_pageBarDrawn) return false;
  for (int i = 0; i < PB_COUNT; i++) {
    float[] r = pageBarBtnRect(i);
    if (mouseX < r[0] || mouseX > r[0]+r[2] || mouseY < r[1] || mouseY > r[1]+r[3]) continue;
    if (pageBtnEnabled(i)) {
      if (i == PB_PREV)      currentPage--;
      if (i == PB_NEXT)      currentPage++;
      if (i == PB_ADD)       addPage();
      if (i == PB_REMOVE)    removeCurrentPage();
      if (i == PB_MOVE_PREV) moveSelectedCopy(-1);
      if (i == PB_MOVE_NEXT) moveSelectedCopy(1);
      if (i == PB_OVERVIEW)  pageOverview = !pageOverview;
      if (i == PB_LIDS) {
        int rep = moveTargetRep();
        toggleLidsApart(shapes.get(selectedShapeIdx), rep);
        selectedRepIdx = rep;
      }
      redraw();
    }
    return true;
  }
  return false;
}

// ---------------------------------------------------------------------------
// Overview
// ---------------------------------------------------------------------------

final float OV_GAP = 16, OV_LABEL_H = 18;
final float OV_DRAG_SLOP = 4;  // px of travel before a press counts as a drag, not a click

boolean ovDragging = false;    // a press landed on a template in the overview
boolean ovDragMoved = false;   // and has travelled far enough to be a drag
float ovPressX, ovPressY;

// Fits n pages into w x h as the grid with the largest pages. Returns { cols, rows, scale }.
// Never larger than the single-page view, so one page does not jump in size.
float[] overviewGrid(int n, float w, float h) {
  float[] best = { 1, n, 0 };
  for (int cols = 1; cols <= n; cols++) {
    int rows = ceil(n / (float) cols);
    float s = min((w - (cols + 1) * OV_GAP) / (cols * widthA4),
                  (h - (rows + 1) * OV_GAP - rows * OV_LABEL_H) / (rows * heightA4));
    if (s > best[2]) best = new float[]{ cols, rows, s };
  }
  best[2] = min(best[2], SCREEN_SCALE);
  return best;
}

// Screen rect [x, y, w, h] of one sheet, for p in 0..pageCount-1. The grid is centred on the
// canvas, and each sheet has its label above it.
float[] overviewPageRect(int p, float[] grid) {
  float cols = grid[0], rows = grid[1];
  float pw = widthA4 * grid[2], ph = heightA4 * grid[2];
  float availW = width - LEFT_SIDEBAR_WIDTH;
  float availH = height - TOOLBAR_HEIGHT - PAGE_BAR_H - BOTTOM_EXPORT_HEIGHT;
  float gridW = cols * pw + (cols - 1) * OV_GAP;
  float gridH = rows * (ph + OV_LABEL_H) + (rows - 1) * OV_GAP;
  float x0 = LEFT_SIDEBAR_WIDTH + (availW - gridW) / 2;
  float y0 = TOOLBAR_HEIGHT + PAGE_BAR_H + (availH - gridH) / 2;
  int col = p % (int) cols, row = p / (int) cols;
  return new float[]{ x0 + col * (pw + OV_GAP),
                      y0 + row * (ph + OV_LABEL_H + OV_GAP) + OV_LABEL_H, pw, ph };
}

float[] overviewGridNow() {
  return overviewGrid(pageCount, width - LEFT_SIDEBAR_WIDTH,
                      height - TOOLBAR_HEIGHT - PAGE_BAR_H - BOTTOM_EXPORT_HEIGHT);
}

boolean pageIsEmpty(int page) {
  for (int p : usedPages()) if (p == page) return false;
  return true;
}

// The sheet under the pointer, or -1.
int overviewPageAt(float mx, float my) {
  float[] grid = overviewGridNow();
  for (int p = 0; p < pageCount; p++) {
    float[] r = overviewPageRect(p, grid);
    if (mx >= r[0] && mx <= r[0]+r[2] && my >= r[1] && my <= r[1]+r[3]) return p;
  }
  return -1;
}

void drawPageOverview() {
  background(200);
  float[] grid = overviewGridNow();
  int hovered = mouseInCanvasArea() ? overviewPageAt(mouseX, mouseY) : -1;

  // Everything drawPlan() sizes for the screen divides by SCREEN_SCALE, so it has to match the
  // thumbnails while they draw. Mouse handling never runs mid-frame, so it never sees this.
  float fullScale = SCREEN_SCALE;
  SCREEN_SCALE = grid[2];
  for (int p = 0; p < pageCount; p++) {
    float[] r = overviewPageRect(p, grid);
    // Clipped, or a template hanging off one sheet would draw across its neighbour.
    clip(r[0], r[1], r[2], r[3]);
    pushMatrix();
    translate(r[0], r[1]);
    scale(SCREEN_SCALE);
    drawPaperSheet();
    drawPageView(p);
    popMatrix();
    noClip();

    pushStyle();
    rectMode(CORNER);
    noFill();
    if (p == currentPage || p == hovered) {
      stroke(p == currentPage ? color(50, 150, 255) : color(120, 120, 130));
      strokeWeight(2);
      rect(r[0], r[1], r[2], r[3]);
    }
    fill(p == currentPage ? color(30, 100, 200) : color(60));
    noStroke();
    textAlign(LEFT, BOTTOM);
    uiText(12);
    text("Page " + (p + 1) + (pageIsEmpty(p) ? "  (empty)" : ""), r[0], r[1] - 3);
    popStyle();
  }
  if (ovDragging && ovDragMoved) drawOverviewDragOutline();
  SCREEN_SCALE = fullScale;
}

// The dragged template is clipped to its sheet like any other, so it vanishes crossing the
// gap between two sheets. This outline stays with the pointer the whole way. It is the same
// transform as drawPageView(), anchored at the pointer rather than the sheet.
void drawOverviewDragOutline() {
  ShapeSpec s = shapes.get(draggedShapeIdx);
  if (s.cachedBBox == null) return;
  float[] box = draggedLidPart ? lidPartBox(s) : stripPartBox(s, draggedRepIdx);
  // The lids pass shifts the copy frame up by the lid group's reference top; undo it
  float shiftY = draggedLidPart ? -s.cachedLidTop : 0;
  pushMatrix();
  pushStyle();
  translate(mouseX, mouseY);
  scale(SCREEN_SCALE);
  translate(-dragOffset.x * MM_current, -dragOffset.y * MM_current);
  rotate(radians(s.patRotation));
  rectMode(CORNER);
  noFill();
  stroke(50, 150, 255);
  strokeWeight(1.5 / SCREEN_SCALE);
  rect(box[0], box[1] + shiftY, box[2], box[3]);
  popStyle();
  popMatrix();
}

void openPage(int page) {
  currentPage = page;
  pageOverview = false;
  redraw();
}

// Pattern mm of the pointer on a sheet, as if that sheet were the one in view.
PVector overviewPointerMM(int page) {
  float[] grid = overviewGridNow();
  float[] r = overviewPageRect(page, grid);
  return screenToPatternMM(mouseX, mouseY, r[0], r[1], grid[2]);
}

// A press on a template selects it and starts a drag; a press on bare paper opens the sheet.
// Swallows every other click on the canvas too: the overview has no single page position, so
// nothing below may treat the pointer as one.
boolean handleOverviewClick() {
  if (!_pageBarDrawn || !pageOverview) return false;
  int p = overviewPageAt(mouseX, mouseY);
  if (p < 0) return true;
  PVector mMM = overviewPointerMM(p);
  int[] hit = pickShapeAt(mMM, p);
  if (hit[0] < 0) {
    openPage(p);
    return true;
  }
  if (hit[0] != selectedShapeIdx) {
    saveGlobalsTo(shapes.get(selectedShapeIdx));
    selectedShapeIdx = hit[0];
    loadGlobalsFrom(shapes.get(selectedShapeIdx));
    setParams(false);
    syncUIToSelectedShape();
  }
  selectedRepIdx = hit[1];
  selectedLidPart = hit[2] == 1;
  draggedLidPart = selectedLidPart;
  currentPage = p;
  draggedShapeIdx = hit[0];
  draggedRepIdx = hit[1];
  PVector rp = draggedRepPosition();
  dragOffset.set(mMM.x - rp.x, mMM.y - rp.y);
  ovDragging = true;
  ovDragMoved = false;
  ovPressX = mouseX;
  ovPressY = mouseY;
  redraw();
  return true;
}

// Moves the copy to the sheet under the pointer, at the spot under the pointer. Between
// sheets it stays where it last was, so a drop in a gap cannot lose it.
void dragCopyInOverview() {
  if (!ovDragMoved && dist(mouseX, mouseY, ovPressX, ovPressY) < OV_DRAG_SLOP) return;
  ovDragMoved = true;
  int p = overviewPageAt(mouseX, mouseY);
  if (p < 0) {
    redraw();
    return;
  }
  ShapeSpec s = shapes.get(draggedShapeIdx);
  PVector mMM = overviewPointerMM(p);
  draggedRepPosition().set(mMM.x - dragOffset.x, mMM.y - dragOffset.y);
  if (draggedLidPart) {
    s.repLidPages[draggedRepIdx] = p;
  } else {
    s.repPages = resizedRepPages(s.repPages, s.nRep);
    s.repPages[draggedRepIdx] = p;
  }
  currentPage = p;
  // Keep global repPositions in sync for the selected shape
  if (draggedShapeIdx == selectedShapeIdx) repPositions = s.repPositions;
  redraw();
}

// A press that never became a drag was a click, which opens the sheet.
void endOverviewDrag() {
  if (!ovDragging) return;
  ovDragging = false;
  if (!ovDragMoved) openPage(currentPage);
}

// Scrolling is zooming: down leaves the single page, up opens the sheet under the pointer.
boolean handlePageWheel(float count) {
  if (!_pageBarDrawn || !mouseInCanvasArea()) return false;
  if (count > 0 && !pageOverview) {
    pageOverview = true;
    redraw();
  } else if (count < 0 && pageOverview) {
    int p = overviewPageAt(mouseX, mouseY);
    if (p >= 0) openPage(p);
  }
  return true;
}

// The position (mm) the current drag moves: the copy's, or its lid group's when the press
// landed on lids printed apart.
boolean draggedLidPart = false;
PVector draggedRepPosition() {
  ShapeSpec s = shapes.get(draggedShapeIdx);
  if (draggedLidPart) {
    ensureLidArrays(s);
    return s.repLidPositions[draggedRepIdx];
  }
  return s.repPositions[draggedRepIdx];
}

// The pointer in the frame cutouts live in: the copy frame of the part that carries the
// selected copy's lids, mm.
PVector cutoutPointerMM() {
  PVector mMM = screenToPatternMM(mouseX, mouseY);
  if (shapes == null) return mMM;
  ShapeSpec s = shapes.get(selectedShapeIdx);
  int rep = moveTargetRep();
  if (rep < 0 || s.cachedBBox == null) return mMM;
  return toCopyMM(s, lidsCopyOffset(s, rep), mMM);
}

// The pointer in the copy frame (mm) of the selected copy's strip, for the connections on its
// walls. null when that strip is not on the page in view.
PVector stripPointerMM() {
  if (shapes == null) return null;
  ShapeSpec s = shapes.get(selectedShapeIdx);
  int rep = moveTargetRep();
  if (rep < 0 || s.cachedBBox == null || repPage(s, rep) != currentPage) return null;
  return toCopyMM(s, repOffset(s, rep, s.cachedBBox), screenToPatternMM(mouseX, mouseY));
}

// The same for the base plate, which hangs off the first copy of the first shape.
PVector basePointerMM() {
  PVector mMM = screenToPatternMM(mouseX, mouseY);
  if (shapes == null || shapes.size() == 0 || shapes.get(0).cachedBBox == null) return mMM;
  ShapeSpec s = shapes.get(0);
  return toCopyMM(s, repOffset(s, 0, s.cachedBBox), mMM);
}
