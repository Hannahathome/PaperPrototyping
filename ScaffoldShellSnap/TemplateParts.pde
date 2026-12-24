//----------------------------------------------------------------------
// TEMPLATEPARTS.PDE - The separate pieces of one template, for arranging them on the page
//
// A template is several pieces of paper: the strip (or its two halves when split), the inner
// wall of a hollow shape (also in halves when split), and the two lids. Each can be dragged on the page on its own. A
// drag changes that piece's offset, which belongs to the SHAPE, so every copy of the shape
// keeps the same arrangement -- the same as the lid offset sliders always did.
//
// Dragging the strip moves the strip alone: the copy moves, and the lid, inner wall and base
// offsets move back by the same amount so those stay where they are. The whole template moves
// by the frame around it (drawTemplateHover), by a free spot inside it, or by any part with
// Shift held.
//
// Every rect here is an axis-aligned box { left, top, w, h } in the copy frame, in current px,
// the frame drawPlan() draws in. A rotated lid gets the box around its rotated outline.
// A lid left off the template (printBotLid / printTopLid) is not a part at all.
//----------------------------------------------------------------------

final int TP_NONE = -1, TP_STRIP = 0, TP_HALF1 = 1, TP_HALF2 = 2, TP_INNER = 3,
          TP_BOT_LID = 4, TP_TOP_LID = 5, TP_INNER2 = 6;   // the inner wall's second half when split

boolean tpIsLid(int kind) { return kind == TP_BOT_LID || kind == TP_TOP_LID; }

String tpName(int kind) {
  switch (kind) {
    case TP_STRIP:   return "strip";
    case TP_HALF1:   return "strip half 1";
    case TP_HALF2:   return "strip half 2";
    case TP_INNER:   return tpSplitActive() ? "inner wall half 1" : "inner wall";
    case TP_INNER2:  return "inner wall half 2";
    case TP_BOT_LID: return "bottom lid";
    case TP_TOP_LID: return "top lid";
  }
  return "";
}

// Box around a w x h rect at (x, y) turned by deg about (px, py).
float[] tpRotatedBox(float x, float y, float w, float h, float deg, float px, float py) {
  if (deg % 360 == 0) return new float[]{ x, y, w, h };
  float a = radians(deg), ca = cos(a), sa = sin(a);
  float[][] cs = { {x, y}, {x + w, y}, {x + w, y + h}, {x, y + h} };
  float minX = Float.MAX_VALUE, minY = Float.MAX_VALUE, maxX = -Float.MAX_VALUE, maxY = -Float.MAX_VALUE;
  for (float[] c : cs) {
    float dx = c[0] - px, dy = c[1] - py;
    float rx = px + dx * ca - dy * sa, ry = py + dx * sa + dy * ca;
    minX = min(minX, rx); maxX = max(maxX, rx);
    minY = min(minY, ry); maxY = max(maxY, ry);
  }
  return new float[]{ minX, minY, maxX - minX, maxY - minY };
}

float[] tpUnion(float[] a, float[] b) {
  if (a == null) return b == null ? null : b.clone();
  if (b == null) return a.clone();
  float l = min(a[0], b[0]), t = min(a[1], b[1]);
  float r = max(a[0] + a[2], b[0] + b[2]), btm = max(a[1] + a[3], b[1] + b[3]);
  return new float[]{ l, t, r - l, btm - t };
}

// Where the hollow inner wall's strip starts (copy frame px) when the strip is not split.
// Split, innerWallPieces() places its halves (InnerWall.pde).
PVector innerWallOriginPx() {
  boolean perEdge = (perEdgeMode || cuboidMode) && edgeTop_px != null && edgeBot_px != null;
  return new PVector(uiInnerWallOffsetX * MM_current,
                     innerWallTopPx(perEdge) + uiInnerWallOffsetY * MM_current);
}

boolean tpSplitActive() {
  boolean perEdge = (perEdgeMode || cuboidMode) && edgeTop_px != null && edgeBot_px != null;
  int n = perEdge ? min(edgeTop_px.length, edgeBot_px.length) : nSides;
  return splitStrip && n >= 4;
}

// The pieces of the loaded shape, as { kind, left, top, w, h } rows. Reads the globals, so
// loadGlobalsFrom() + setParams() first. Mirrors the transforms in drawPlan().
ArrayList<float[]> templatePartRects() {
  ArrayList<float[]> out = new ArrayList<float[]>();
  boolean perEdge = (perEdgeMode || cuboidMode) && edgeTop_px != null && edgeBot_px != null;
  int n = perEdge ? min(edgeTop_px.length, edgeBot_px.length) : nSides;

  // --- the strip ---
  float[] aabb = computeStripAABB();
  float stripBottom = max(aabb[3], computeStripHeightOuter() + tabDepth_px);
  float[] strip = { aabb[0], aabb[1], aabb[2] - aabb[0], stripBottom - aabb[1] };
  if (tpSplitActive()) {
    int splitAt = (int) ceil(n / 2.0);
    float splitSpacing = getStripHeight() + tabDepth_px * 2 + 10 * MM_current;
    // Each half as the share of the strip's width its panels take; good enough to grab
    float w1 = strip[2] * splitAt / (float) n + tabDepth_px;
    float w2 = strip[2] * (n - splitAt) / (float) n + tabDepth_px;
    float[] h1 = tpRotatedBox(strip[0], strip[1], w1, strip[3], uiSplitHalf1Rotation, 0, 0);
    float[] h2 = tpRotatedBox(strip[0], strip[1], w2, strip[3], uiSplitHalf2Rotation, 0, 0);
    out.add(new float[]{ TP_HALF1, h1[0] + uiSplitHalf1OffsetX * MM_current,
                         h1[1] + uiSplitHalf1OffsetY * MM_current, h1[2], h1[3] });
    out.add(new float[]{ TP_HALF2, h2[0] + uiSplitHalf2OffsetX * MM_current,
                         h2[1] + splitSpacing + uiSplitHalf2OffsetY * MM_current, h2[2], h2[3] });
    InnerWall w = innerWallOf();
    if (w != null) for (InnerPiece p : innerWallPieces(w)) {
      out.add(new float[]{ p.kind, p.x + p.box[0], p.y + p.box[1], p.box[2] - p.box[0], p.box[3] - p.box[1] });
    }
  } else {
    out.add(new float[]{ TP_STRIP, strip[0], strip[1], strip[2], strip[3] });
    if (hollowMode) {
      // The inner wall is narrower than the outer one; the outer box is a safe stand-in
      PVector o = innerWallOriginPx();
      out.add(new float[]{ TP_INNER, strip[0] + o.x, strip[1] + o.y, strip[2], strip[3] });
    }
  }

  // --- the lids ---
  float stripHeight = getStripHeight();
  if (tpSplitActive()) stripHeight += stripHeight + tabDepth_px * 2 + 10 * MM_current;
  PVector botDim, topDim, botOff = new PVector(), topOff = new PVector();
  if (perEdge && cuboidMode) {
    botDim = getRectangularLidDimensions(edgeBot_px[0], edgeBot_px[1], tabDepth_px);
    topDim = getRectangularLidDimensions(edgeTop_px[0], edgeTop_px[1], tabDepth_px);
  } else if (perEdge) {
    botDim = getPolygonLidVarDimensions(edgeBot_px, tabDepth_px);
    topDim = getPolygonLidVarDimensions(edgeTop_px, tabDepth_px);
    botOff = getPolygonLidVarOffset(edgeBot_px, tabDepth_px);
    topOff = getPolygonLidVarOffset(edgeTop_px, tabDepth_px);
  } else {
    botDim = getPolygonLidDimensions(nSides, cellBaseL_px, tabDepth_px);
    topDim = getPolygonLidDimensions(nSides, cellTopL_px, tabDepth_px);
  }
  float extra = max(0, topDim.y - botDim.y);
  float lidSpacing = max(stripHeight * LID_SPACING_MARGIN, stripHeight + tabDepth_px + extra + 2 * MM_current);

  float bx = (uiLidOffsetX + uiBotLidOffsetX) * MM_current + botOff.x;
  float by = lidSpacing + (uiLidOffsetY + uiBotLidOffsetY) * MM_current + botOff.y;
  float[] bot = tpRotatedBox(bx, by, botDim.x, botDim.y, uiBotLidRotation,
                             bx + botDim.x / 2, by + botDim.y / 2);
  if (printBotLid) out.add(new float[]{ TP_BOT_LID, bot[0], bot[1], bot[2], bot[3] });

  float tx = (uiLidOffsetX + uiTopLidOffsetX) * MM_current + botDim.x + topOff.x;
  float ty = lidSpacing + (uiLidOffsetY + uiTopLidOffsetY) * MM_current + (botDim.y - topDim.y) + topOff.y;
  float[] top = tpRotatedBox(tx, ty, topDim.x, topDim.y, uiTopLidRotation,
                             tx + topDim.x / 2, ty + topDim.y / 2);
  if (printTopLid) out.add(new float[]{ TP_TOP_LID, top[0], top[1], top[2], top[3] });
  return out;
}

// The outer strip's own height, without the inner wall getStripHeight() adds for a hollow
// shape.
float computeStripHeightOuter() {
  boolean perEdge = (perEdgeMode || cuboidMode) && edgeTop_px != null && edgeBot_px != null;
  return perEdge ? computeStripHeight_PerEdge() : computeStripHeight_Uniform();
}

// Union of the parts that are (or are not) lids. null when there are none.
float[] tpGroupBox(ArrayList<float[]> parts, boolean lids) {
  float[] u = null;
  for (float[] p : parts) {
    if (tpIsLid((int) p[0]) != lids) continue;
    u = tpUnion(u, new float[]{ p[1], p[2], p[3], p[4] });
  }
  return u;
}

// The part of a copy under a point given in the copy frame (px). lidPass: only the lids are
// on this page; stripPass: only the rest. Lids first, as they are the smaller targets.
int tpPartAt(ShapeSpec s, float x, float y, boolean lidsHere, boolean restHere) {
  if (s.cachedParts == null) return TP_NONE;
  for (int pass = 0; pass < 2; pass++) {
    for (float[] p : s.cachedParts) {
      boolean lid = tpIsLid((int) p[0]);
      if ((pass == 0) != lid) continue;
      if (lid ? !lidsHere : !restHere) continue;
      if (x >= p[1] && x <= p[1] + p[3] && y >= p[2] && y <= p[2] + p[4]) return (int) p[0];
    }
  }
  return TP_NONE;
}

float[] tpPartRect(ShapeSpec s, int kind) {
  if (s.cachedParts == null) return null;
  for (float[] p : s.cachedParts) if ((int) p[0] == kind) return new float[]{ p[1], p[2], p[3], p[4] };
  return null;
}

// Moves one part of the selected shape by (pageDx, pageDy) mm along the page. The globals are
// the selected shape's; the shape record is written straight after, as the draw loop reloads
// it every frame. Copy positions are along the page, a part's own offset is along the copy
// frame, which turns with the template.
void tpMovePart(int kind, float pageDx, float pageDy) {
  ShapeSpec s = shapes.get(selectedShapeIdx);
  PVector d = rotatedBy(pageDx, pageDy, -s.patRotation);
  float dx = d.x, dy = d.y;
  switch (kind) {
    case TP_BOT_LID: uiBotLidOffsetX += dx; uiBotLidOffsetY += dy; break;
    case TP_TOP_LID: uiTopLidOffsetX += dx; uiTopLidOffsetY += dy; break;
    case TP_INNER:
      uiInnerWallOffsetX += dx; uiInnerWallOffsetY += dy;
      // The second half's offset is on top of this one: take it back, so it stays put
      if (tpSplitActive()) { uiInnerHalf2OffsetX -= dx; uiInnerHalf2OffsetY -= dy; }
      break;
    case TP_INNER2:  uiInnerHalf2OffsetX += dx; uiInnerHalf2OffsetY += dy; break;
    case TP_HALF1:   uiSplitHalf1OffsetX += dx; uiSplitHalf1OffsetY += dy; break;
    case TP_HALF2:   uiSplitHalf2OffsetX += dx; uiSplitHalf2OffsetY += dy; break;
    case TP_STRIP:
      // The copy moves; everything drawn relative to it moves back, so only the strip moves.
      if (s.repPositions != null) for (PVector rp : s.repPositions) if (rp != null) rp.add(pageDx, pageDy);
      uiLidOffsetX -= dx; uiLidOffsetY -= dy;
      uiInnerWallOffsetX -= dx; uiInnerWallOffsetY -= dy;
      // Lids on a page of their own sit at repLidPositions; the shared offset just moved
      // them back, so their position takes it up again.
      if (s.repLidPositions != null) {
        for (int i = 0; i < s.repLidPositions.length; i++) {
          if (lidsApart(s, i) && s.repLidPositions[i] != null) s.repLidPositions[i].add(pageDx, pageDy);
        }
      }
      // The base plate hangs off the first copy of the first shape
      if (selectedShapeIdx == 0 && baseEnabled) { baseOffsetX -= dx; baseOffsetY -= dy; }
      repPositions = s.repPositions;
      break;
    default: return;
  }
  saveGlobalsTo(s);
  syncLidOffsetSliders();
}

// Keeps the lid offset sliders in step with a drag, without their callbacks firing.
void syncLidOffsetSliders() {
  boolean prev = _syncingUI;
  _syncingUI = true;
  if (sLidOffsetX != null) sLidOffsetX.setValue(uiLidOffsetX);
  if (sLidOffsetY != null) sLidOffsetY.setValue(uiLidOffsetY);
  if (sBaseOffsetX != null) sBaseOffsetX.setValue(baseOffsetX);
  if (sBaseOffsetY != null) sBaseOffsetY.setValue(baseOffsetY);
  _syncingUI = prev;
}

// ---------------------------------------------------------------------------
// Dragging a part
// ---------------------------------------------------------------------------

int draggedPartKind = TP_NONE;           // the piece being dragged, TP_NONE = whole template
PVector partDragLastMM = new PVector();  // pointer at the last drag event, pattern mm

// Where a copy's frame sits for the pass that holds the given part (px).
PVector tpCopyOffset(ShapeSpec s, int rep, boolean lidPass) {
  return lidPass ? lidPassOffset(s, rep, s.cachedLidTop) : repOffset(s, rep, s.cachedBBox);
}

// The part of a copy under a pattern-mm point, given which pass was hit. The strip of a shape
// with several copies is not a part on its own: the copies share one arrangement, so moving
// one strip alone would move them all. There the strip moves the whole copy instead.
int partUnderPointer(ShapeSpec s, int rep, boolean lidPass, PVector mMM) {
  if (s.cachedParts == null || s.cachedBBox == null) return TP_NONE;
  PVector off = tpCopyOffset(s, rep, lidPass);
  PVector p = toCopyMM(s, off, mMM);
  float lx = p.x * MM_current, ly = p.y * MM_current;
  boolean apart = lidsApart(s, rep);
  int kind = tpPartAt(s, lx, ly, lidPass || !apart, !lidPass);
  if (kind == TP_STRIP && s.nRep > 1) return TP_NONE;
  return kind;
}

// ---------------------------------------------------------------------------
// The drag frame: a bar along each of a template's four sides, shown while the pointer is on
// the template. Pressing on any of the bars moves the whole template.
// ---------------------------------------------------------------------------

final float DRAG_FRAME_SCREEN_PX = 16;

float dragFramePx() { return DRAG_FRAME_SCREEN_PX / SCREEN_SCALE; }

float[] grownBox(float[] b, float by) {
  return new float[]{ b[0] - by, b[1] - by, b[2] + 2 * by, b[3] + 2 * by };
}

// Drawn after every template, in the pattern frame, so no neighbour covers it. Stays up while
// a whole template is being dragged.
void drawTemplateHover(int page) {
  if (!freePlacementMode || pageOverview || page != currentPage) return;
  int si, rep, kind = TP_NONE;
  boolean lidPass, dragging = draggedShapeIdx >= 0;
  if (dragging) {
    if (draggedPartKind != TP_NONE) return;
    si = draggedShapeIdx; rep = draggedRepIdx; lidPass = draggedLidPart;
  } else {
    if (mousePressed || !mouseInCanvasArea()) return;
    PVector mMM = screenToPatternMM(mouseX, mouseY);
    int[] hit = pickTemplateAt(mMM, page);
    if (hit[0] < 0) return;
    si = hit[0]; rep = hit[1]; lidPass = hit[2] == 1;
    if (!(keyPressed && keyCode == SHIFT)) kind = partUnderPointer(shapes.get(si), rep, lidPass, mMM);
  }
  ShapeSpec s = shapes.get(si);
  if (s.cachedBBox == null) return;
  PVector off = tpCopyOffset(s, rep, lidPass);
  pushMatrix();
  pushStyle();
  rectMode(CORNER);
  translate(off.x, off.y);
  rotate(radians(s.patRotation));
  drawDragFrame(lidPass ? lidPartBox(s) : stripPartBox(s, rep), kind == TP_NONE);
  float[] hb = kind != TP_NONE ? tpPartRect(s, kind) : null;
  if (hb != null) {
    float m = 1 / SCREEN_SCALE;
    noFill();
    stroke(120, 180, 255);
    strokeWeight(1.5 * m);
    rect(hb[0] - m, hb[1] - m, hb[2] + 2 * m, hb[3] + 2 * m);
    fill(60, 120, 200);
    noStroke();
    textAlign(LEFT, TOP);
    pageText(10 / SCREEN_SCALE);
    text("drag: " + tpName(kind), hb[0] + 2 * m, hb[1] + hb[3] + 2 * m);
  }
  popStyle();
  popMatrix();
}

// Four bars just outside box, each with the sign along it. active: a press here moves the
// whole template, so the bars are solid; otherwise they are faint.
void drawDragFrame(float[] box, boolean active) {
  float t = dragFramePx();
  float x = box[0], y = box[1], w = box[2], h = box[3];
  noStroke();
  fill(active ? color(50, 150, 255, 230) : color(120, 180, 255, 90));
  rect(x - t, y - t, w + 2 * t, t);   // top
  rect(x - t, y + h, w + 2 * t, t);   // bottom
  rect(x - t, y, t, h);               // left
  rect(x + w, y, t, h);               // right
  fill(active ? color(255) : color(40, 95, 170));
  pageText(10 / SCREEN_SCALE);
  textAlign(CENTER, CENTER);
  dragFrameSign(x + w / 2, y - t / 2, 0, w);
  dragFrameSign(x + w / 2, y + h + t / 2, 0, w);
  dragFrameSign(x - t / 2, y + h / 2, -HALF_PI, h);
  dragFrameSign(x + w + t / 2, y + h / 2, HALF_PI, h);
}

// The sign centred on a bar; shorter when the side is short.
void dragFrameSign(float cx, float cy, float angle, float room) {
  String sign = "drag whole template";
  if (textWidth(sign) > room) sign = "drag all";
  if (textWidth(sign) > room) return;
  pushMatrix();
  translate(cx, cy);
  rotate(angle);
  text(sign, 0, -1 / SCREEN_SCALE);
  popMatrix();
}
