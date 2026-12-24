//----------------------------------------------------------------------
// INNERWALL.PDE - Drawing a hollow shape's inner wall on the template
//
// The inner wall is one strip below the outer wall, or two halves when the strip is split.
// Split, each inner half sits to the right of its outer half, so the lids keep the place a
// split strip always gave them. An inner shape with three sides is too short to split and
// stays in one piece.
//
// innerWallPieces() decides where each piece goes. The drawing and the draggable parts
// (TemplateParts.pde) both read it, so what is picked up is what was drawn.
//----------------------------------------------------------------------

// Where the second inner half sits from its default place, on top of uiInnerWallOffset,
// which moves the whole inner wall (mm). Per shape, like the other offsets.
float uiInnerHalf2OffsetX = 0;
float uiInnerHalf2OffsetY = 0;

final float INNER_PIECE_GAP_MM = 8;   // room between the outer halves and the inner ones

// The inner wall of the loaded shape, in current px.
class InnerWall {
  boolean perEdge;
  int n;
  float[] top, bot;      // panel widths
  float h;
  float tabDepth;
  float insetTop, insetBot;
}

// null when the shape is not hollow, or its wall is too thick to leave an inner one.
InnerWall innerWallOf() {
  if (!hollowMode) return null;
  InnerWall w = new InnerWall();
  w.perEdge = (perEdgeMode || cuboidMode) && edgeTop_px != null && edgeBot_px != null;
  w.h = cylinderH_px;
  if (w.perEdge) {
    w.top = calculateInsetEdges(edgeTop_px, wallThickness_px);
    w.bot = calculateInsetEdges(edgeBot_px, wallThickness_px);
    if (w.top == null || w.bot == null) return null;
    w.n = min(w.top.length, w.bot.length);
    if (cuboidMode && edgeSlantH_px != null) {
      w.h = 0;
      for (float slant : edgeSlantH_px) w.h += slant / edgeSlantH_px.length;
    }
    // Deep as the lid's, and no deeper than fits (innerTabDepthPx in api.pde)
    w.tabDepth = innerTabDepthPx(min(minApothemForChords(w.top), minApothemForChords(w.bot)));
  } else {
    w.n = innerSideCount();   // by wall thickness or inner diameter (HollowSize.pde)
    w.top = new float[w.n];
    w.bot = new float[w.n];
    java.util.Arrays.fill(w.top, innerEdgePx(true));
    java.util.Arrays.fill(w.bot, innerEdgePx(false));
    w.tabDepth = innerTabDepthPx(regularApothem(min(w.top[0], w.bot[0]), w.n));
  }
  // Tab inset = 1/4 of the panel width, which gives a tab half the panel wide, as on the lid
  for (float v : w.top) w.insetTop += v / w.top.length / 4.0;
  for (float v : w.bot) w.insetBot += v / w.bot.length / 4.0;
  return w;
}

class InnerPiece {
  int kind;          // TP_INNER or TP_INNER2
  int from, to;      // panels [from, to)
  float x, y;        // where the piece's strip starts in the copy frame, offsets included
  float[] box;       // { minX, minY, maxX, maxY } from there; null for a whole strip
}

ArrayList<InnerPiece> innerWallPieces(InnerWall w) {
  ArrayList<InnerPiece> out = new ArrayList<InnerPiece>();
  if (!tpSplitActive()) {
    InnerPiece p = new InnerPiece();
    p.kind = TP_INNER;
    p.to = w.n;
    PVector o = innerWallOriginPx();
    p.x = o.x;
    p.y = o.y;
    out.add(p);
    return out;
  }

  // The right-hand end of the outer halves, at their default place
  float outerRight = 0;
  int nOuter = w.perEdge ? min(edgeTop_px.length, edgeBot_px.length) : nSides;
  float[] oTop = w.perEdge ? edgeTop_px : repeatedPx(cellTopL_px, nOuter);
  float[] oBot = w.perEdge ? edgeBot_px : repeatedPx(cellBaseL_px, nOuter);
  int outerAt = (int) ceil(nOuter / 2.0);
  outerRight = max(panelRangeAABB(oTop, oBot, w.h, 0, outerAt)[2],
                   panelRangeAABB(oTop, oBot, w.h, outerAt, nOuter)[2]);

  boolean halves = w.n >= 4;
  int at = halves ? (int) ceil(w.n / 2.0) : w.n;
  float[] saved = innerWallParamsBegin(w);
  for (int k = 0; k < (halves ? 2 : 1); k++) {
    InnerPiece p = new InnerPiece();
    p.kind = k == 0 ? TP_INNER : TP_INNER2;
    p.from = k == 0 ? 0 : at;
    p.to   = k == 0 ? at : w.n;
    p.box  = panelRangeAABB(w.top, w.bot, w.h, p.from, p.to);
    out.add(p);
  }
  innerWallParamsEnd(saved);

  float left = 0;
  for (InnerPiece p : out) left = max(left, -p.box[0]);
  float x = outerRight + INNER_PIECE_GAP_MM * MM_current + left;
  // Rows as far apart as the outer halves, unless the inner ones need more
  float rowH = splitHalfSpacingPx();
  if (halves) rowH = max(rowH, out.get(0).box[3] - out.get(1).box[1] + 2 * MM_current);
  for (InnerPiece p : out) {
    boolean second = p.kind == TP_INNER2;
    p.x = x + (uiInnerWallOffsetX + (second ? uiInnerHalf2OffsetX : 0)) * MM_current;
    p.y = (second ? rowH : 0) + (uiInnerWallOffsetY + (second ? uiInnerHalf2OffsetY : 0)) * MM_current;
  }
  return out;
}

// How far below the first half of a split strip the second one starts.
float splitHalfSpacingPx() { return getStripHeight() + tabDepth_px * 2 + 10 * MM_current; }

float[] repeatedPx(float v, int n) {
  float[] out = new float[n];
  java.util.Arrays.fill(out, v);
  return out;
}

// { minX, minY, maxX, maxY } of panels [from, to) drawn as a strip of their own, tabs and
// side flaps included, at the tab sizes now in force.
float[] panelRangeAABB(float[] top, float[] bot, float h, int from, int to) {
  return computeStripAABB_PerEdge(subset(top, from, to - from), subset(bot, from, to - from), h, 1);
}

// The strip functions read their tab sizes from globals. These put the inner wall's there and
// take them away again.
float[] innerWallParamsBegin(InnerWall w) {
  float[] saved = { flapDepth_px, tabInset_bot_px, tabInset_top_px, arrowheadFlare_bot_px,
                    arrowheadFlare_top_px, tabDepth_px, neckDepth_px };
  neckDepth_px = neckDepth_px * (w.tabDepth / tabDepth_px);
  tabDepth_px = w.tabDepth;
  flapDepth_px = w.insetBot;   // the width beside the tab that the lid's tab leaves free
  tabInset_bot_px = w.insetBot;
  tabInset_top_px = w.insetTop;
  arrowheadFlare_bot_px = w.insetBot / 3.0;
  arrowheadFlare_top_px = w.insetTop / 3.0;
  innerWallTabsOffset = true;
  return saved;
}

void innerWallParamsEnd(float[] saved) {
  innerWallTabsOffset = false;
  flapDepth_px = saved[0];
  tabInset_bot_px = saved[1];
  tabInset_top_px = saved[2];
  arrowheadFlare_bot_px = saved[3];
  arrowheadFlare_top_px = saved[4];
  tabDepth_px = saved[5];
  neckDepth_px = saved[6];
}

// Draws every piece of the inner wall in the copy frame: outline, tabs and folds.
void drawInnerWall(boolean showMesh) {
  InnerWall w = innerWallOf();
  if (w == null) return;
  int m = cols - 1;
  ArrayList<InnerPiece> pieces = innerWallPieces(w);
  for (InnerPiece p : pieces) {
    pushStyle();
    fill(0);
    textAlign(LEFT, TOP);
    textSize(14);
    text(pieces.size() == 1 ? "INNER WALL" : "INNER WALL " + (p.kind == TP_INNER ? 1 : 2), p.x, p.y - 20);
    popStyle();

    boolean whole = p.to - p.from == w.n;
    float[] saved = innerWallParamsBegin(w);
    // How to roll it, past its right-hand end: printed side towards the hole, so its tabs fall
    // between the donut lid's hole tabs and its texture shows (drawBottomTabContour, api.pde)
    float[] box = p.box != null ? p.box : panelRangeAABB(w.top, w.bot, w.h, 0, w.n);
    pushStyle();
    fill(0);
    textAlign(LEFT, CENTER);
    textSize(11);
    text("printed side\nfaces the hole", p.x + box[2] + 3 * MM_current, p.y + w.h / 2);
    popStyle();
    pushMatrix();
    if (w.perEdge) {
      if (whole) {
        drawTrapezoidsPerEdge(p.x, p.y, w.top, w.bot, w.h, m, true);   // draws its own folds
      } else {
        drawTrapezoidsPerEdge_Range(p.x, p.y, w.top, w.bot, w.h, m, true, p.from, p.to, true, true);
      }
    } else if (whole) {
      drawTrapezoids(p.x, p.y, w.top[0], w.bot[0], w.h, m, w.n, showMesh);
      drawTzFoldlines(p.x, p.y, w.top[0], w.bot[0], w.h, m, w.n);
      drawTzTopFolds(p.x, p.y, w.top[0], w.bot[0], w.h, m, w.n);
    } else {
      drawTrapezoids_Range(p.x, p.y, w.top[0], w.bot[0], w.h, m, p.from, p.to, showMesh);
      drawTzFoldlines_Range(p.x, p.y, w.top[0], w.bot[0], w.h, m, p.from, p.to);
      drawTzTopFolds_Range(p.x, p.y, w.top[0], w.bot[0], w.h, m, p.from, p.to, true, true);
    }
    popMatrix();
    innerWallParamsEnd(saved);
  }
}
