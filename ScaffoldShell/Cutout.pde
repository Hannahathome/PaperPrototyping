// CUTOUT.PDE - Cutout shapes for design patterns
// A cutout is a rounded rectangle or an ellipse, w_mm x h_mm. The size buttons give 16 and
// 50 mm squares, or a custom width and height; with the same width and height a circle is a
// circle and the rectangle a rounded square.
// Position (x_mm, y_mm) is the top-left of its bounding box, in mm relative to the pattern
// origin (patX, patY). Cutouts turn with the top lid (see drawPlan()).
//
// The 3D view shows them on both lids and the wall panels -- see cutoutTabHoles3D().

class Cutout {
  float x_mm;          // X position in mm (relative to pattern origin)
  float y_mm;          // Y position in mm (relative to pattern origin)
  float w_mm, h_mm;    // width and height in mm
  boolean circle;      // ellipse, else rounded rectangle
  float cornerRadius_mm; // Corner radius in mm (rounded rectangle only)
  boolean selected;    // Whether this cutout is currently selected

  Cutout(float _x_mm, float _y_mm, float _w_mm, float _h_mm, boolean _circle, float _cornerRadius_mm) {
    x_mm = _x_mm;
    y_mm = _y_mm;
    w_mm = _w_mm;
    h_mm = _h_mm;
    circle = _circle;
    cornerRadius_mm = _cornerRadius_mm;
    selected = false;
  }

  // The outline at the current matrix, in px.
  void drawShape(float mmScale) {
    float px = x_mm * mmScale, py = y_mm * mmScale;
    float pw = w_mm * mmScale, ph = h_mm * mmScale;
    if (circle) {
      ellipseMode(CORNER);
      ellipse(px, py, pw, ph);
    } else {
      rectMode(CORNER);
      rect(px, py, pw, ph, min(cornerRadius_mm * mmScale, min(pw, ph) / 2));
    }
  }

  // "16x16mm", "40x30mm", "Ø20mm", "40x30mm oval"
  String sizeLabel() {
    boolean even = abs(w_mm - h_mm) < 0.05;
    if (circle && even) return "Ø" + cutoutMM(w_mm) + "mm";
    return cutoutMM(w_mm) + "x" + cutoutMM(h_mm) + "mm" + (circle ? " oval" : "");
  }

  // Draw the cutout outline on screen (inside pattern translate context)
  void drawPreview(float mmScale) {
    pushStyle();
    noFill();

    if (selected) {
      stroke(255, 0, 0);
      strokeWeight(2.0 / SCREEN_SCALE);
    } else {
      stroke(0, 120, 255);
      strokeWeight(1.5 / SCREEN_SCALE);
    }

    drawShape(mmScale);

    // Draw center crosshair
    float cx = (x_mm + w_mm / 2) * mmScale;
    float cy = (y_mm + h_mm / 2) * mmScale;
    float crossSize = 3 * mmScale;
    stroke(selected ? color(255, 0, 0) : color(0, 120, 255, 150));
    strokeWeight(0.5 / SCREEN_SCALE);
    line(cx - crossSize, cy, cx + crossSize, cy);
    line(cx, cy - crossSize, cx, cy + crossSize);

    // Draw size label
    fill(selected ? color(255, 0, 0) : color(0, 120, 255));
    noStroke();
    textAlign(CENTER, BOTTOM);
    pageText(10 / SCREEN_SCALE);
    text(sizeLabel(), cx, y_mm * mmScale - 2 / SCREEN_SCALE);

    popStyle();
  }

  // Draw the cutout as a cut line for export (PDF/SVG)
  void drawExport(float mmScale) {
    pushStyle();
    noFill();
    stroke(0);
    strokeWeight(0.5);
    drawShape(mmScale);
    popStyle();
  }

  // Check if a point (in mm) is inside this cutout
  boolean containsPoint(float mx_mm, float my_mm) {
    if (circle) {
      float dx = (mx_mm - (x_mm + w_mm / 2)) / max(0.001, w_mm / 2);
      float dy = (my_mm - (y_mm + h_mm / 2)) / max(0.001, h_mm / 2);
      return dx * dx + dy * dy <= 1;
    }
    return mx_mm >= x_mm && mx_mm <= x_mm + w_mm &&
           my_mm >= y_mm && my_mm <= y_mm + h_mm;
  }

  // Get center position in mm
  PVector getCenter() {
    return new PVector(x_mm + w_mm / 2, y_mm + h_mm / 2);
  }

  // Set position by center (in mm)
  void setCenterPosition(float cx_mm, float cy_mm) {
    x_mm = cx_mm - w_mm / 2;
    y_mm = cy_mm - h_mm / 2;
  }

  // The outline as points in pattern mm, before the top lid's rotation, going round the
  // same way as a rig cutout's quad (see CutoutHole3D). The rounded corners are sampled.
  PVector[] outlineMM() {
    ArrayList<PVector> pts = new ArrayList<PVector>();
    float cx = x_mm + w_mm / 2, cy = y_mm + h_mm / 2;
    if (circle) {
      int n = 48;
      for (int i = 0; i < n; i++) {
        float a = PI + TWO_PI * i / n;   // starts at the left, like the rectangle below
        pts.add(new PVector(cx + w_mm / 2 * cos(a), cy + h_mm / 2 * sin(a)));
      }
    } else {
      float r = constrain(cornerRadius_mm, 0, min(w_mm, h_mm) / 2);
      float hx = w_mm / 2 - r, hy = h_mm / 2 - r;
      // Corner centres from top-left round, each arc a quarter turn on from the last.
      float[][] cs = { {-hx, -hy}, {hx, -hy}, {hx, hy}, {-hx, hy} };
      int seg = r > 0 ? 6 : 0;
      for (int k = 0; k < 4; k++) {
        float a0 = PI + k * HALF_PI;
        for (int i = 0; i <= seg; i++) {
          float a = a0 + HALF_PI * i / max(1, seg);
          pts.add(new PVector(cx + cs[k][0] + r * cos(a), cy + cs[k][1] + r * sin(a)));
        }
      }
    }
    return pts.toArray(new PVector[0]);
  }
}

// Whole millimetres as "40", anything finer as "40.5" (with a point, whatever the locale).
String cutoutMM(float v) {
  if (abs(v - round(v)) < 0.05) return str(round(v));
  return String.format(java.util.Locale.US, "%.1f", v);
}

// ==================== CUTOUT MANAGER ====================
// Manages the list of cutouts and provides UI interaction

ArrayList<Cutout> cutouts = new ArrayList<Cutout>();
int selectedCutoutIndex = -1;  // -1 = none selected
float cutoutCornerRadius = 2.0; // Default corner radius in mm

// The Cutouts tab's size and shape. They set the next cutout added, and the selected one.
final int CUTOUT_OPT_SMALL  = 0;   // 16 x 16
final int CUTOUT_OPT_LARGE  = 1;   // 50 x 50
final int CUTOUT_OPT_CUSTOM = 2;   // cutoutCustomW x cutoutCustomH
int cutoutSizeOption = CUTOUT_OPT_SMALL;
boolean cutoutCircle = false;
float cutoutCustomW = 30, cutoutCustomH = 30;   // mm

// Predefined sizes
final float CUTOUT_SIZE_SMALL = 16.0;  // mm
final float CUTOUT_SIZE_LARGE = 50.0;  // mm

// Get the currently active cutout size based on selection
float getActiveCutoutW() {
  if (cutoutSizeOption == CUTOUT_OPT_CUSTOM) return max(1, cutoutCustomW);
  return (cutoutSizeOption == CUTOUT_OPT_SMALL) ? CUTOUT_SIZE_SMALL : CUTOUT_SIZE_LARGE;
}
float getActiveCutoutH() {
  if (cutoutSizeOption == CUTOUT_OPT_CUSTOM) return max(1, cutoutCustomH);
  return (cutoutSizeOption == CUTOUT_OPT_SMALL) ? CUTOUT_SIZE_SMALL : CUTOUT_SIZE_LARGE;
}

// The tab's size and shape onto the selected cutout, keeping its centre where it is.
void applyCutoutSettingsToSelected() {
  if (selectedCutoutIndex < 0 || selectedCutoutIndex >= cutouts.size()) return;
  Cutout c = cutouts.get(selectedCutoutIndex);
  PVector ctr = c.getCenter();
  c.w_mm = getActiveCutoutW();
  c.h_mm = getActiveCutoutH();
  c.circle = cutoutCircle;
  c.setCenterPosition(ctr.x, ctr.y);
  syncCutoutPosControls(c.x_mm, c.y_mm);
}

// The other way: the tab shows the size and shape of the cutout just selected.
void loadCutoutSettingsFrom(Cutout c) {
  if (c == null) return;
  cutoutCircle = c.circle;
  if (c.w_mm == CUTOUT_SIZE_SMALL && c.h_mm == CUTOUT_SIZE_SMALL)      cutoutSizeOption = CUTOUT_OPT_SMALL;
  else if (c.w_mm == CUTOUT_SIZE_LARGE && c.h_mm == CUTOUT_SIZE_LARGE) cutoutSizeOption = CUTOUT_OPT_LARGE;
  else {
    cutoutSizeOption = CUTOUT_OPT_CUSTOM;
    cutoutCustomW = c.w_mm;
    cutoutCustomH = c.h_mm;
  }
}

// Keep the Cutouts-tab position controls (Move sliders + hidden numberboxes) in sync
// with a cutout's mm position, without re-triggering controlEvent.
void syncCutoutPosControls(float xmm, float ymm) {
  _syncingUI = true;
  if (nbCutoutX != null) nbCutoutX.setValue(xmm);
  if (nbCutoutY != null) nbCutoutY.setValue(ymm);
  if (sCutoutX != null) sCutoutX.setValue(xmm);
  if (sCutoutY != null) sCutoutY.setValue(ymm);
  _syncingUI = false;
}

// Add a new cutout at specified position (mm, relative to pattern origin)
void addCutout(float x_mm, float y_mm) {
  float cw = getActiveCutoutW(), ch = getActiveCutoutH();
  Cutout c = new Cutout(x_mm, y_mm, cw, ch, cutoutCircle, cutoutCornerRadius);
  cutouts.add(c);
  selectedCutoutIndex = cutouts.size() - 1;
  c.selected = true;
  deselectAllCutoutsExcept(selectedCutoutIndex);
  println("[Cutout] Added " + c.sizeLabel() + " cutout at (" + nf(x_mm, 0, 1) + ", " + nf(y_mm, 0, 1) + ") mm");
}

// Add a cutout centered at specified position (mm)
void addCutoutCentered(float cx_mm, float cy_mm) {
  float x = cx_mm - getActiveCutoutW() / 2;
  float y = cy_mm - getActiveCutoutH() / 2;
  addCutout(x, y);
}

// Remove selected cutout
void removeSelectedCutout() {
  if (selectedCutoutIndex >= 0 && selectedCutoutIndex < cutouts.size()) {
    println("[Cutout] Removed cutout " + selectedCutoutIndex);
    cutouts.remove(selectedCutoutIndex);
    selectedCutoutIndex = -1;
  }
}

// Remove cutout at specific index
void removeCutout(int index) {
  if (index >= 0 && index < cutouts.size()) {
    cutouts.remove(index);
    if (selectedCutoutIndex == index) selectedCutoutIndex = -1;
    else if (selectedCutoutIndex > index) selectedCutoutIndex--;
  }
}

// Deselect all cutouts except the specified index
void deselectAllCutoutsExcept(int exceptIdx) {
  for (int i = 0; i < cutouts.size(); i++) {
    cutouts.get(i).selected = (i == exceptIdx);
  }
}

// Select cutout at point (in mm relative to pattern origin)
// How far outside a cutout a press still grabs it, in screen pixels.
final float CUTOUT_GRAB_MARGIN_PX = 12;

// The cutout a press at (mx_mm, my_mm) grabs, or -1. Anywhere inside the bounding box
// counts -- for a circle too, so its corners are not dead -- the selected cutout first, then
// the topmost. Failing that, the nearest one whose box is within marginMM.
int pickCutoutAt(float mx_mm, float my_mm, float marginMM) {
  if (cutouts == null) return -1;
  int best = -1;
  float bestD = Float.MAX_VALUE;
  for (int i = cutouts.size() - 1; i >= 0; i--) {
    Cutout c = cutouts.get(i);
    // Distance from the point to the box; 0 inside it.
    float dx = max(0, max(c.x_mm - mx_mm, mx_mm - (c.x_mm + c.w_mm)));
    float dy = max(0, max(c.y_mm - my_mm, my_mm - (c.y_mm + c.h_mm)));
    float d = sqrt(dx * dx + dy * dy);
    if (d == 0 && i == selectedCutoutIndex) return i;
    if (d <= marginMM && d < bestD) { best = i; bestD = d; }
  }
  return best;
}

int selectCutoutAt(float mx_mm, float my_mm) {
  float marginMM = CUTOUT_GRAB_MARGIN_PX / (SCREEN_SCALE * MM_current);
  int i = pickCutoutAt(mx_mm, my_mm, marginMM);
  selectedCutoutIndex = i;
  deselectAllCutoutsExcept(i);
  if (i >= 0) loadCutoutSettingsFrom(cutouts.get(i));
  return i;
}

// Draw all cutouts (call inside pattern translate context)
void drawAllCutouts(float mmScale) {
  for (Cutout c : cutouts) {
    c.drawPreview(mmScale);
  }
}

// Draw all cutouts for export (call inside pattern translate context)
void drawAllCutoutsExport(float mmScale) {
  for (Cutout c : cutouts) {
    c.drawExport(mmScale);
  }
}

// Update selected cutout position from UI numberboxes
void updateSelectedCutoutPosition(float newX_mm, float newY_mm) {
  if (selectedCutoutIndex >= 0 && selectedCutoutIndex < cutouts.size()) {
    Cutout c = cutouts.get(selectedCutoutIndex);
    c.x_mm = newX_mm;
    c.y_mm = newY_mm;
  }
}


// The strip height drawPlan() puts the lids under: a split strip's two halves stacked.
float lidStripHeightPx() {
  float stripHeight = getStripHeight();
  boolean edges = (perEdgeMode || cuboidMode) && edgeTop_px != null && edgeBot_px != null;
  int n = edges ? min(edgeTop_px.length, edgeBot_px.length) : nSides;
  if (splitStrip && n >= 4) stripHeight += stripHeight + tabDepth_px * 2 + 10 * MM_current;
  return stripHeight;
}

// Get the center of the top lid in mm (relative to pattern origin)
// Returns a PVector with x_mm, y_mm
PVector getTopLidCenterMM() {
  float mm = MM_current;

  float stripHeight = lidStripHeightPx();

  if (cuboidMode && edgeTop_px != null && edgeBot_px != null) {
    // Cuboid mode
    float botLidW = edgeBot_px[0];
    float botLidD = edgeBot_px[1];
    float topLidW = edgeTop_px[0];
    float topLidD = edgeTop_px[1];
    
    PVector botDim = getRectangularLidDimensions(botLidW, botLidD, tabDepth_px);
    PVector topDim = getRectangularLidDimensions(topLidW, topLidD, tabDepth_px);
    
    // Match exact lidSpacing from drawPlan()
    float extraLidSpace = max(0, topDim.y - botDim.y);
    float lidSpacing = max(stripHeight * LID_SPACING_MARGIN, stripHeight + tabDepth_px + extraLidSpace + 2 * mm);
    
    float topLidOriginX_px = (uiLidOffsetX + uiTopLidOffsetX) * mm + botDim.x;
    float topLidOriginY_px = lidSpacing + (uiLidOffsetY + uiTopLidOffsetY) * mm + (botDim.y - topDim.y);
    
    // Center of the inner rectangle (inside tabs)
    float centerX_px = topLidOriginX_px + tabDepth_px + topLidW / 2.0;
    float centerY_px = topLidOriginY_px + tabDepth_px + topLidD / 2.0;
    
    return new PVector(centerX_px / mm, centerY_px / mm);
    
  } else if (perEdgeMode && edgeTop_px != null && edgeBot_px != null) {
    // Variable polygon per-edge mode
    PVector botDim = getPolygonLidVarDimensions(edgeBot_px, tabDepth_px);
    PVector topDim = getPolygonLidVarDimensions(edgeTop_px, tabDepth_px);
    
    // Match exact lidSpacing from drawPlan()
    float extraLidSpace = max(0, topDim.y - botDim.y);
    float lidSpacing = max(stripHeight * LID_SPACING_MARGIN, stripHeight + tabDepth_px + extraLidSpace + 2 * mm);
    
    float topLidOriginX_px = (uiLidOffsetX + uiTopLidOffsetX) * mm + botDim.x;
    float topLidOriginY_px = lidSpacing + (uiLidOffsetY + uiTopLidOffsetY) * mm + (botDim.y - topDim.y);
    
    float centerX_px = topLidOriginX_px + topDim.x / 2.0;
    float centerY_px = topLidOriginY_px + topDim.y / 2.0;
    
    return new PVector(centerX_px / mm, centerY_px / mm);
    
  } else {
    // Uniform polygon mode
    PVector lidBaseSize = getPolygonLidDimensions(nSides, cellBaseL_px, tabDepth_px);
    PVector lidTopSize  = getPolygonLidDimensions(nSides, cellTopL_px, tabDepth_px);
    
    // Match exact lidSpacing from drawPlan()
    float extraLidSpace = max(0, lidTopSize.y - lidBaseSize.y);
    float lidSpacing = max(stripHeight * LID_SPACING_MARGIN, stripHeight + tabDepth_px + extraLidSpace + 2 * mm);
    
    float topLidOriginX_px = (uiLidOffsetX + uiTopLidOffsetX) * mm + lidBaseSize.x;
    float topLidOriginY_px = lidSpacing + (uiLidOffsetY + uiTopLidOffsetY) * mm + (lidBaseSize.y - lidTopSize.y);
    
    float centerX_px = topLidOriginX_px + lidTopSize.x / 2.0;
    float centerY_px = topLidOriginY_px + lidTopSize.y / 2.0;
    
    return new PVector(centerX_px / mm, centerY_px / mm);
  }
}

// ---------------------------------------------------------------------------
// In the 3D view
// ---------------------------------------------------------------------------
//
// A cutout lives in pattern mm, so to show it on the shell it is first found on a piece of
// paper, then carried through that piece's own frame, the same as a rig cutout:
//   TOP LID: the cutouts turn with the lid, about the same centre (drawPlan()), so the
//     lid's rotation cancels and the cutout's unturned position is its place on the lid.
//   WALL PANEL: the strip does not turn with the lid, so the turned position is used and
//     put onto the panel by its pose (SidePanelFrame.pde).
//   BOTTOM LID: like a wall, the turned position, put onto the lid through its own place
//     and rotation on the page (drawPlan()'s bottom-lid matrix, undone).
// Which piece is decided by the cutout's centre. A cutout running off its piece is still
// drawn, in red, as in the flat pattern a cut across a fold is a mistake to see.

// The lid piece's size (px), tabs included, as drawPlan() lays it out. Uniform and cuboid
// lids only, the ones LidFrame can address.
PVector lidPieceSizePx(boolean isTop) {
  if (lidIsRect()) {
    float[] e = isTop ? edgeTop_px : edgeBot_px;
    return getRectangularLidDimensions(e[0], e[1], tabDepth_px);
  }
  return getPolygonLidDimensions(nSides, isTop ? cellTopL_px : cellBaseL_px, tabDepth_px);
}

// Pattern mm -> LF mm on the bottom lid.
PVector botLidPatternToLocalMM(float xMM, float yMM) {
  float mm = MM_current;
  PVector bot = lidPieceSizePx(false), top = lidPieceSizePx(true);
  float stripHeight = lidStripHeightPx();
  float lidSpacing = max(stripHeight * LID_SPACING_MARGIN,
                         stripHeight + tabDepth_px + max(0, top.y - bot.y) + 2 * mm);
  // Relative to the piece centre, which the lid turns about.
  float dx = xMM * mm - (uiLidOffsetX + uiBotLidOffsetX) * mm - bot.x / 2;
  float dy = yMM * mm - lidSpacing - (uiLidOffsetY + uiBotLidOffsetY) * mm - bot.y / 2;
  float a = -radians(uiBotLidRotation), cs = cos(a), sn = sin(a);
  PVector cen = lidCentroidInPiecePx(false);
  return new PVector((dx * cs - dy * sn + bot.x / 2 - cen.x) / mm,
                     (dx * sn + dy * cs + bot.y / 2 - cen.y) / mm);
}

// Pattern mm (unturned) -> LF mm on the top lid.
PVector topLidPatternToLocalMM(float xMM, float yMM) {
  PVector c = getTopLidCenterMM();
  if (lidIsRect()) return new PVector(xMM - c.x, yMM - c.y);
  // getTopLidCenterMM() is the piece's bbox centre; the polygon sits on its centroid.
  PVector size = getPolygonLidDimensions(nSides, cellTopL_px, tabDepth_px);
  PVector centroid = lidCentroidInPiecePx(true);
  return new PVector(xMM - c.x + (size.x / 2 - centroid.x) / MM_current,
                     yMM - c.y + (size.y / 2 - centroid.y) / MM_current);
}

// The other way: LF mm on the top lid -> pattern mm (unturned).
PVector topLidLocalToPatternMM(PVector localMM) {
  PVector zero = topLidPatternToLocalMM(0, 0);
  return new PVector(localMM.x - zero.x, localMM.y - zero.y);
}

// Pattern mm turned with the top lid, as drawPlan() draws the cutouts.
PVector cutoutTurnedMM(PVector p) {
  PVector c = getTopLidCenterMM();
  float a = radians(uiTopLidRotation), cs = cos(a), sn = sin(a);
  float dx = p.x - c.x, dy = p.y - c.y;
  return new PVector(c.x + dx * cs - dy * sn, c.y + dx * sn + dy * cs);
}

ArrayList<CutoutHole3D> cutoutTabHoles3D(PVector[] botVerts, PVector[] topVerts) {
  ArrayList<CutoutHole3D> out = new ArrayList<CutoutHole3D>();
  if (cutouts == null || cutouts.isEmpty() || botVerts == null || topVerts == null) return out;
  boolean box = cuboidMode && nSides == 4 && edgeTop_px != null && edgeSlantH_px != null;
  boolean lidOk   = lidFrameAvailable() || box;
  boolean wallsOk = sidePanelFrameAvailable() || box;
  int n = min(topVerts.length, botVerts.length);
  PVector[] lidPoly = lidOk ? lidPolygonLocalMM(true) : null;
  PVector[] botPoly = lidOk ? lidPolygonLocalMM(false) : null;
  SidePanelPose[] poses = wallsOk ? sidePanelPosesPx() : null;

  for (Cutout c : cutouts) {
    PVector[] outline = c.outlineMM();
    PVector ctr = c.getCenter();
    CutoutHole3D h = null;

    if (lidPoly != null) {
      PVector lc = topLidPatternToLocalMM(ctr.x, ctr.y);
      if (pointInPoly(lidPoly, lc.x, lc.y)) {
        h = new CutoutHole3D();
        h.face = -1;
        h.fits = true;
        h.quad = new PVector[outline.length];
        for (int k = 0; k < outline.length; k++) {
          PVector l = topLidPatternToLocalMM(outline[k].x, outline[k].y);
          if (!pointInPoly(lidPoly, l.x, l.y)) h.fits = false;
          h.quad[k] = lidLocalTo3D(l, true);
        }
      }
    }

    if (h == null && botPoly != null) {
      PVector tc = cutoutTurnedMM(ctr);
      PVector lc = botLidPatternToLocalMM(tc.x, tc.y);
      if (pointInPoly(botPoly, lc.x, lc.y)) {
        h = new CutoutHole3D();
        h.face = CUTOUT_FACE_BOTTOM;
        h.fits = true;
        h.quad = new PVector[outline.length];
        for (int k = 0; k < outline.length; k++) {
          PVector t = cutoutTurnedMM(outline[k]);
          PVector l = botLidPatternToLocalMM(t.x, t.y);
          if (!pointInPoly(botPoly, l.x, l.y)) h.fits = false;
          h.quad[k] = lidLocalTo3D(l, false);
        }
      }
    }

    if (h == null && poses != null) {
      PVector tc = cutoutTurnedMM(ctr);
      for (int i = 0; i < min(n, poses.length) && h == null; i++) {
        if (poses[i] == null) continue;
        PVector[] panel = sidePanelPolygonLocalMM(i);
        PVector lc = sidePanelPatternToLocalMM(poses[i], tc.x, tc.y);
        if (!pointInPoly(panel, lc.x, lc.y)) continue;
        SidePanelBasis b = sidePanelBasis3D(botVerts, topVerts, i);
        if (b == null) continue;
        h = new CutoutHole3D();
        h.face = i;
        h.fits = true;
        h.quad = new PVector[outline.length];
        for (int k = 0; k < outline.length; k++) {
          PVector t = cutoutTurnedMM(outline[k]);
          PVector l = sidePanelPatternToLocalMM(poses[i], t.x, t.y);
          if (!pointInPoly(panel, l.x, l.y)) h.fits = false;
          h.quad[k] = sidePanelLocalTo3D(b, l);
        }
      }
    }
    if (h != null) out.add(h);
  }
  return out;
}
