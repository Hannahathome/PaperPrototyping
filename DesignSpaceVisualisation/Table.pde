// TABLE.PDE - Factors, values, cells, the figure layout and its labels
//
// A FACTOR is something that varies between shapes: the radius profile, the number of
// sides, or hollow/solid. Each has a list of values that are switched on in the sidebar.
// The row factor and the column factor each spread their values over the table; a factor
// on neither axis takes its default value (DesignSpaceVisualisation.pde) in every cell.
//
// Wrapping: with "Wrap columns after" > 0 the column values continue on the next line,
// so one row value becomes a BLOCK of rows. The paper's 2 x 4 matrix is: columns =
// profile, wrap after 4, rows = none. Add rows = hollow and the hollow shapes form a
// second 2 x 4 block below the solid ones.
//
// Headers: a row header (left of each block) and column headers (top) name the value of
// the row and column factor -- except the profile, which is always named under the shape
// itself, as in the paper's figure. A factor whose value cannot go in a header (a wrapped
// column factor, or with headers off) is named under the shape too.
//
// Everything is laid out in screen pixels at scale 1 (on screen). The export draws the
// same layout scaled by k (Export.pde).

final int F_NONE    = 0;
final int F_PROFILE = 1;
final int F_SIDES   = 2;
final int F_HOLLOW  = 3;
final String[] FACTOR_NAMES = { "None", "Profile", "Sides", "Hollow" };

int rowFactor = F_HOLLOW;
int colFactor = F_PROFILE;
int wrapCols  = 4;            // 0 = no wrapping
float cellAspect = 1.25;      // cell height / width, label included

// The 16 profiles. Each has four radii, each 0 = small or 1 = large:
//   [top, mid-upper, mid-lower, bottom]
// mid-upper is the bottom of the upper shape, mid-lower the top of the lower shape.
//   FLUSH (0..7)    mid-upper = mid-lower: the two shapes meet edge to edge. These are the
//                   paper's 8, in its order, written there as [top, middle, bottom].
//   STEPPED (8..15) mid-upper != mid-lower: shapes of different diameter. The smaller of
//                   the two middle faces is mounted centred on the larger one, as
//                   ScaffoldShellSnap's Connection.pde does it (tabs through slits in the
//                   larger lid), so the larger face shows a ledge. 8..11 step IN (a
//                   narrower shape on top), 12..15 step OUT (a wider shape on a narrower one).
// The stepped names are proposals; change them here.
final int[][] PROFILE_BITS = {
  {0,0,0,0}, {0,0,0,1}, {0,1,1,0}, {0,1,1,1}, {1,0,0,0}, {1,0,0,1}, {1,1,1,0}, {1,1,1,1},
  {0,0,1,0}, {0,0,1,1}, {1,0,1,0}, {1,0,1,1},
  {0,1,0,0}, {0,1,0,1}, {1,1,0,0}, {1,1,0,1}
};
final String[] PROFILE_NAMES = {
  "Slim Prism", "Flared Base", "Bifrustum", "Tapered Top",
  "Tapered Bot", "Hourglass", "Conical Bot", "Wide Prism",
  "Column on Cup", "Pedestal", "Stacked Cups", "Flared Pedestal",
  "Capped Stem", "Tiered Cone", "Mushroom", "Stepped Hourglass"
};
final int N_PROFILES = 16;
final int N_FLUSH    = 8;
boolean[] profileOn = new boolean[N_PROFILES];   // set in initValues(): the flush 8

// Which profiles the "Profiles" button switches on
final String[] PROFILE_SETS = { "Flush", "Stepped", "All 16" };
int profileSet = 0;

final int SIDES_MIN = 3, SIDES_MAX = 10;
boolean[] sidesOn = new boolean[SIDES_MAX - SIDES_MIN + 1];   // set in initValues()
boolean[] hollowOn = { true, true };                           // solid, hollow

void initValues() {
  applyProfileSet();
  for (int n = SIDES_MIN; n <= SIDES_MAX; n++) sidesOn[n - SIDES_MIN] = n == 4 || n == 6 || n == 8;
}

void applyProfileSet() {
  for (int p = 0; p < N_PROFILES; p++) {
    profileOn[p] = profileSet == 2 || (profileSet == 0) == !isStepped(p);
  }
}

boolean isStepped(int p) {
  return PROFILE_BITS[p][1] != PROFILE_BITS[p][2];
}

// level: 0 top, 1 mid-upper, 2 mid-lower, 3 bottom
float profileRatio(int p, int level) {
  return PROFILE_BITS[p][level] == 1 ? largeRatio : smallRatio;
}

String ratioText(float r) {
  String s = nf(r, 0, 2);
  if (s.endsWith("0")) s = s.substring(0, s.length() - 1);
  return s.replace(',', '.');
}

// Three values for a flush profile, as in the paper, unless four is set (then every cell
// of the table uses four, so the columns line up).
String profileVector(int p, boolean four) {
  String s = "[" + ratioText(profileRatio(p, 0)) + ", " + ratioText(profileRatio(p, 1)) + ", ";
  if (four || isStepped(p)) s += ratioText(profileRatio(p, 2)) + ", ";
  return s + ratioText(profileRatio(p, 3)) + "]";
}

// Whether the table shows a stepped profile, so every vector gets four values.
boolean tableHasStepped() {
  if (!onAxis(F_PROFILE)) return isStepped(defaultProfile);
  for (int p = 0; p < N_PROFILES; p++) if (profileOn[p] && isStepped(p)) return true;
  return false;
}

boolean onAxis(int f) {
  return rowFactor == f || colFactor == f;
}

// The values of a factor that are switched on, as ints: profile index, N, or 0/1 hollow.
// A factor on no axis has one value, its default.
IntList factorValues(int f) {
  IntList v = new IntList();
  if (f == F_PROFILE) {
    for (int p = 0; p < N_PROFILES; p++) if (profileOn[p]) v.append(p);
  } else if (f == F_SIDES) {
    for (int n = SIDES_MIN; n <= SIDES_MAX; n++) if (sidesOn[n - SIDES_MIN]) v.append(n);
  } else if (f == F_HOLLOW) {
    for (int h = 0; h < 2; h++) if (hollowOn[h]) v.append(h);
  } else {
    v.append(-1);
  }
  return v;
}

String valueText(int f, int v) {
  if (f == F_PROFILE) return PROFILE_NAMES[v];
  if (f == F_SIDES)   return "N = " + v;
  if (f == F_HOLLOW)  return v == 1 ? "Hollow" : "Solid";
  return "";
}

// ---------------------------------------------------------------------------
// Layout
// ---------------------------------------------------------------------------

class Cell {
  int profile, sides;
  boolean hollow;
  float x, y, w, h;          // the whole cell
  float shapeH;              // the shape's part of it, at the top; labels below
  ArrayList<String> lines = new ArrayList<String>();
  IntList styles = new IntList();   // 0 vector (muted), 1 name, 2 other value
}

class Header {
  String text;
  float x, y, w, h;
  Header(String t, float x, float y, float w, float h) { text = t; this.x = x; this.y = y; this.w = w; this.h = h; }
}

class TableLayout {
  float x, y, w, h;          // the figure
  int rows, cols, blockRows;
  float titleH, colHdrH, rowHdrW, labelH, cellW, cellH;
  ArrayList<Cell> cells = new ArrayList<Cell>();
  ArrayList<Header> rowHeaders = new ArrayList<Header>();
  ArrayList<Header> colHeaders = new ArrayList<Header>();
  String title = "", subtitle = "";
  float wallUsed;
  boolean wallLimited;
  boolean hollowStepped;     // a hollow shape with a stepped joint (see the screen warning)
}

final float PAD          = 14;   // figure margin
final float TITLE_SIZE   = 17;
final float SUB_SIZE     = 11.5;
final float HEADER_SIZE  = 12;
final float VECTOR_SIZE  = 9.5;
final float NAME_SIZE    = 11;
final float LINE_H       = 14;

TableLayout buildLayout(float ax, float ay, float aw, float ah) {
  TableLayout L = new TableLayout();
  if (rowFactor == colFactor) rowFactor = F_NONE;

  IntList rv = factorValues(rowFactor);
  IntList cv = factorValues(colFactor);
  int nc = cv.size();
  int wrap = (colFactor != F_NONE && wrapCols > 0) ? min(wrapCols, max(1, nc)) : max(1, nc);
  L.blockRows = nc == 0 ? 0 : (nc + wrap - 1) / wrap;
  L.cols = wrap;
  L.rows = rv.size() * L.blockRows;

  boolean rowHdr = showHeaders && rowFactor != F_NONE && rowFactor != F_PROFILE;
  boolean colHdr = showHeaders && colFactor != F_NONE && colFactor != F_PROFILE && L.blockRows == 1;
  // Named under the shape instead: the column factor when it wraps, or anything with
  // headers off. The profile always is.
  boolean colInCell = colFactor != F_NONE && colFactor != F_PROFILE && !colHdr;
  boolean rowInCell = rowFactor != F_NONE && rowFactor != F_PROFILE && !rowHdr;

  // Title
  L.title = titleText;
  if (!onAxis(F_SIDES)) L.title += " (N=" + defaultSides + ")";
  boolean four = tableHasStepped();
  if (onAxis(F_PROFILE)) {
    L.subtitle = four ? "[Radius Top, Radius Middle Upper, Radius Middle Lower, Radius Bottom]"
                      : "[Radius Top, Radius Middle, Radius Bottom]";
  }
  boolean sub = showSubtitle && L.subtitle.length() > 0;
  L.titleH = (showTitle ? TITLE_SIZE + 10 : 0) + (sub ? SUB_SIZE + 8 : 0);
  if (L.titleH > 0) L.titleH += 6;
  L.colHdrH = colHdr ? HEADER_SIZE + 12 : 0;
  L.rowHdrW = rowHdr ? 74 : 0;

  // Label lines under each shape: the same count in every cell
  int lines = 0;
  if (showCellLabels && onAxis(F_PROFILE)) lines += 1;
  if (showNames && onAxis(F_PROFILE)) lines += 1;
  if (showCellLabels && colInCell) lines += 1;
  if (showCellLabels && rowInCell) lines += 1;
  L.labelH = lines == 0 ? 0 : lines * LINE_H + 6;

  // Cell size: as big as fits, at the set aspect
  float availW = aw - 2 * PAD - L.rowHdrW;
  float availH = ah - 2 * PAD - L.titleH - L.colHdrH;
  int r = max(1, L.rows), c = max(1, L.cols);
  L.cellW = max(10, min(availW / c, availH / (r * cellAspect)));
  L.cellH = L.cellW * cellAspect;
  L.w = 2 * PAD + L.rowHdrW + c * L.cellW;
  L.h = 2 * PAD + L.titleH + L.colHdrH + r * L.cellH;
  L.x = ax + (aw - L.w) / 2;
  L.y = ay + (ah - L.h) / 2;

  float gx = L.x + PAD + L.rowHdrW;
  float gy = L.y + PAD + L.titleH + L.colHdrH;

  for (int b = 0; b < rv.size(); b++) {
    int rowVal = rv.get(b);
    if (rowHdr) L.rowHeaders.add(new Header(valueText(rowFactor, rowVal), L.x + PAD,
                                            gy + b * L.blockRows * L.cellH, L.rowHdrW, L.cellH - L.labelH));   // beside the block's first row
    for (int i = 0; i < nc; i++) {
      int colVal = cv.get(i);
      Cell cell = new Cell();
      cell.profile = defaultProfile;
      cell.sides   = defaultSides;
      cell.hollow  = defaultHollow;
      applyValue(cell, rowFactor, rowVal);
      applyValue(cell, colFactor, colVal);
      int row = b * L.blockRows + i / wrap;
      int col = i % wrap;
      cell.x = gx + col * L.cellW;
      cell.y = gy + row * L.cellH;
      cell.w = L.cellW;
      cell.h = L.cellH;
      cell.shapeH = L.cellH - L.labelH;
      if (showCellLabels && onAxis(F_PROFILE)) { cell.lines.add(profileVector(cell.profile, four)); cell.styles.append(0); }
      if (showNames && onAxis(F_PROFILE))      { cell.lines.add(PROFILE_NAMES[cell.profile]); cell.styles.append(1); }
      if (showCellLabels && colInCell)         { cell.lines.add(valueText(colFactor, colVal)); cell.styles.append(2); }
      if (showCellLabels && rowInCell)         { cell.lines.add(valueText(rowFactor, rowVal)); cell.styles.append(2); }
      L.cells.add(cell);
    }
  }
  if (colHdr) {
    for (int i = 0; i < nc; i++) {
      L.colHeaders.add(new Header(valueText(colFactor, cv.get(i)), gx + i * L.cellW, gy - L.colHdrH, L.cellW, L.colHdrH));
    }
  }

  // One wall thickness for the whole table, limited by the narrowest hollow shape
  float minR = Float.MAX_VALUE;
  for (Cell cell : L.cells) {
    if (!cell.hollow) continue;
    if (isStepped(cell.profile)) L.hollowStepped = true;
    for (int lv = 0; lv < 4; lv++) minR = min(minR, profileRatio(cell.profile, lv) * baseDiameter / 2);
  }
  L.wallUsed = wallThickness;
  if (minR < Float.MAX_VALUE && wallThickness > 0.8 * minR) {
    L.wallUsed = 0.8 * minR;
    L.wallLimited = true;
  }
  return L;
}

void applyValue(Cell cell, int f, int v) {
  if (f == F_PROFILE) cell.profile = v;
  else if (f == F_SIDES) cell.sides = v;
  else if (f == F_HOLLOW) cell.hollow = v == 1;
}

// ---------------------------------------------------------------------------
// Drawing the figure: background, shape images, text
// ---------------------------------------------------------------------------
//
// t is the screen (k = 1, export = false) or the export canvas (k = scale, export = true:
// the figure's top-left corner at 0, 0). imgs holds one image per cell.

void drawFigure(PGraphics t, TableLayout L, float k, boolean export) {
  drawFigureWith(t, L, k, export, cellBufs);
}

void drawFigureWith(PGraphics t, TableLayout L, float k, boolean export, ArrayList<? extends PImage> imgs) {
  float ox = export ? -L.x : 0, oy = export ? -L.y : 0;
  t.pushStyle();
  if (!(export && transparentBg)) {
    t.noStroke();
    t.fill(CLR_PANEL);
    t.rect((L.x + ox) * k, (L.y + oy) * k, L.w * k, L.h * k);
  }

  for (int i = 0; i < L.cells.size() && i < imgs.size(); i++) {
    Cell c = L.cells.get(i);
    t.image(imgs.get(i), round((c.x + ox) * k), round((c.y + oy) * k));
  }

  // Title
  float ty = L.y + PAD;
  t.textAlign(CENTER, TOP);
  if (showTitle) {
    t.fill(CLR_FIG_TEXT);
    t.textFont(fontFig);
    t.textSize(TITLE_SIZE * k);
    t.text(L.title, (L.x + L.w / 2 + ox) * k, (ty + oy) * k);
    ty += TITLE_SIZE + 10;
  }
  if (showSubtitle && L.subtitle.length() > 0) {
    t.fill(CLR_FIG_MUTED);
    t.textFont(fontFig);
    t.textSize(SUB_SIZE * k);
    t.text(L.subtitle, (L.x + L.w / 2 + ox) * k, (ty + oy) * k);
  }

  // Headers
  t.textFont(fontFigBold);
  t.textSize(HEADER_SIZE * k);
  t.fill(CLR_FIG_MUTED);
  t.textAlign(CENTER, CENTER);
  for (Header h : L.colHeaders) t.text(h.text, (h.x + h.w / 2 + ox) * k, (h.y + h.h / 2 + oy) * k);
  t.textAlign(LEFT, CENTER);
  for (Header h : L.rowHeaders) t.text(h.text, (h.x + ox) * k, (h.y + h.h / 2 + oy) * k);

  // Labels under the shapes
  t.textAlign(CENTER, TOP);
  for (Cell c : L.cells) {
    float ly = c.y + c.shapeH + 2;
    for (int j = 0; j < c.lines.size(); j++) {
      int st = c.styles.get(j);
      t.textFont(st == 0 ? fontFig : fontFigBold);
      t.textSize((st == 0 ? VECTOR_SIZE : NAME_SIZE) * k);
      t.fill(st == 0 ? CLR_FIG_MUTED : CLR_FIG_TEXT);
      t.text(c.lines.get(j), (c.x + c.w / 2 + ox) * k, (ly + oy) * k);
      ly += LINE_H;
    }
  }

  // Figure letter, circled, bottom right
  String letter = LETTERS[letterIndex];
  if (letter.length() > 0) {
    float d = 20;
    float cx = L.x + L.w - PAD / 2 - d / 2, cy = L.y + L.h - PAD / 2 - d / 2;
    t.noFill();
    t.stroke(CLR_FIG_TEXT);
    t.strokeWeight(1.2 * k);
    t.ellipse((cx + ox) * k, (cy + oy) * k, d * k, d * k);
    t.noStroke();
    t.fill(CLR_FIG_TEXT);
    t.textFont(fontFig);
    t.textSize(13 * k);
    t.textAlign(CENTER, CENTER);
    t.text(letter, (cx + ox) * k, (cy - 1.5 + oy) * k);
  }
  t.popStyle();
}
