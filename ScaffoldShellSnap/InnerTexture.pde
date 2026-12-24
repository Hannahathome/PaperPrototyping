//----------------------------------------------------------------------
// INNERTEXTURE.PDE - Fill and texture on the inner wall of a hollow shape
//
// The inner wall is a strip of its own (InnerWall.pde). Its printed side faces into the
// hole, so whatever is printed on it is what you see when you look through the shape. It
// gets the same choices as the outer wall, set apart from it: a solid fill, one image per
// panel, or one strip bent round the whole wall. (Wrap is for the outer surface only.)
//
// The settings live in ShapeSpec.innerTex. The global innerTex is the loaded shape's, the
// same object, so a change through either is a change to the shape.
//
// DRAWING. The outer wall's fill and texture functions read the shape from globals: the
// panel sizes, the side count, the texture mode and images. drawInnerWallArt() puts the
// inner wall's in their place, draws each piece of the inner wall with those same functions
// at the piece's position, and puts everything back (innerArtBegin / innerArtEnd). So the
// inner wall's textures land exactly where InnerWall.pde cuts it, split or not.
//
// IN 3D the inner wall is seen from inside. Its panels run round the shape the other way,
// and each one reads left to right from inside (drawInnerWall3D).
//
// The sidebar shows these settings when Texture is switched to "Inside" (only offered for a
// hollow shape). The controls are drawn and hit-tested here, from one set of rects.
//----------------------------------------------------------------------

class InnerTex {
  int mode = TEX_NONE;              // TEX_NONE, TEX_PER_PANEL or TEX_STRIP_BENT
  PImage strip;
  PImage[] panels = new PImage[0];
  boolean[] panelOn = new boolean[0];
  boolean fillOn = false;
  color fill = color(255);

  // Room for n panels, keeping what is there.
  void ensure(int n) {
    if (panels.length < n) panels = (PImage[]) expand(panels, n);
    if (panelOn.length < n) panelOn = expand(panelOn, n);
  }

  boolean hasTexture() {
    if (mode == TEX_STRIP_BENT) return strip != null;
    if (mode == TEX_PER_PANEL) {
      for (int i = 0; i < min(panels.length, panelOn.length); i++) if (panels[i] != null && panelOn[i]) return true;
    }
    return false;
  }
}

InnerTex innerTex = new InnerTex();   // the loaded shape's (loadGlobalsFrom)
boolean uiTexInside = false;          // the Texture tab shows the inner wall

boolean innerTexShown() { return uiTexInside && hollowMode; }

InnerTex selectedInnerTex() {
  ShapeSpec s = shapes.get(selectedShapeIdx);
  if (s.innerTex == null) s.innerTex = new InnerTex();
  return s.innerTex;
}

// Panels the loaded shape's inner wall has, 0 when it has none.
int innerPanelCount() {
  InnerWall w = innerWallOf();
  return w == null ? 0 : w.n;
}

// ---------------------------------------------------------------------------
// Drawing on the flat pattern
// ---------------------------------------------------------------------------

class SavedArt {
  float topL, baseL, h;
  int rows, mode;
  float[] eTop, eBot;
  PImage strip;
  PImage[] panels;
  boolean[] panelOn;
}

SavedArt innerArtBegin(InnerWall w, InnerTex t) {
  SavedArt sv = new SavedArt();
  sv.topL = cellTopL_px; sv.baseL = cellBaseL_px; sv.h = cylinderH_px; sv.rows = rows;
  sv.eTop = edgeTop_px; sv.eBot = edgeBot_px;
  sv.mode = sideTextureMode; sv.strip = stripImg; sv.panels = panelTextures;
  sv.panelOn = sidebar != null ? sidebar.perPanelEnabled : null;
  cylinderH_px = w.h;
  if (w.perEdge) {
    edgeTop_px = w.top;
    edgeBot_px = w.bot;
  } else {
    cellTopL_px = w.top[0];
    cellBaseL_px = w.bot[0];
    rows = w.n + 1;
  }
  t.ensure(w.n);
  sideTextureMode = t.mode;
  stripImg = t.strip;
  panelTextures = t.panels;
  if (sidebar != null) sidebar.perPanelEnabled = t.panelOn;
  return sv;
}

void innerArtEnd(SavedArt sv) {
  cellTopL_px = sv.topL; cellBaseL_px = sv.baseL; cylinderH_px = sv.h; rows = sv.rows;
  edgeTop_px = sv.eTop; edgeBot_px = sv.eBot;
  sideTextureMode = sv.mode; stripImg = sv.strip; panelTextures = sv.panels;
  if (sidebar != null) sidebar.perPanelEnabled = sv.panelOn;
}

// The loaded shape's inner wall fill (onto the screen / PDF, as the outer fill is) and
// texture (onto pg), in the copy frame, where drawInnerWall() cuts it.
void drawInnerWallArt(PGraphics pg, boolean doFill, boolean doTex) {
  InnerTex t = innerTex;
  if (t == null || !hollowMode) return;
  doFill = doFill && t.fillOn;
  doTex = doTex && t.hasTexture();
  if (!doFill && !doTex) return;
  InnerWall w = innerWallOf();
  if (w == null) return;
  ArrayList<InnerPiece> pieces = innerWallPieces(w);   // reads the outer globals: before the swap
  SavedArt sv = innerArtBegin(w, t);
  for (InnerPiece p : pieces) {
    if (doFill) {
      pushMatrix();
      translate(p.x, p.y);
      if (w.perEdge) drawSolidColorPanelsPerEdge_Range(t.fill, p.from, p.to);
      else           drawSolidColorPanels_Range(t.fill, p.from, p.to);
      popMatrix();
    }
    if (doTex) {
      pg.pushMatrix();
      pg.translate(p.x, p.y);
      if (t.mode == TEX_PER_PANEL) {
        if (w.perEdge) drawPerPanelTexturesPerEdge_Range(pg, p.from, p.to);
        else           drawPerPanelTexturesUniform_Range(pg, p.from, p.to);
      } else {
        if (w.perEdge) drawTriangleStripTexture_PerEdge_Range(pg, t.strip, p.from, p.to);
        else           drawTriangleStripTexture_Uniform_Range(pg, t.strip, p.from, p.to);
      }
      pg.popMatrix();
    }
  }
  innerArtEnd(sv);
}

// ---------------------------------------------------------------------------
// 3D
// ---------------------------------------------------------------------------

// The inner wall's faces between the inner top and bottom polygons. Print panel k sits on
// face n-1-k: rolled with its printed side in, the strip runs round the other way. Each face
// reads from vertex f+1 to f, which is left to right seen from inside.
void drawInnerWall3D(PGraphics pg, PVector[] top, PVector[] bot) {
  InnerTex t = innerTex != null ? innerTex : new InnerTex();
  int n = min(top.length, bot.length);
  t.ensure(n);
  boolean strip = t.mode == TEX_STRIP_BENT && t.strip != null;
  boolean per = t.mode == TEX_PER_PANEL;
  float[] len = new float[n];
  float total = 0;
  for (int f = 0; f < n; f++) {
    int nx = (f + 1) % n;
    len[f] = dist(bot[f].x, bot[f].z, bot[nx].x, bot[nx].z);
    total += len[f];
  }
  pg.pushStyle();
  pg.noStroke();
  pg.textureMode(NORMAL);
  pg.noTint();
  float uAcc = 0;
  for (int k = 0; k < n; k++) {
    int f = n - 1 - k, a = (f + 1) % n, b = f;
    PImage img = strip ? t.strip : (per && t.panelOn[k] ? t.panels[k] : null);
    float u0 = 0, u1 = 1;
    if (strip && total > 0) {
      u0 = uAcc / total;
      u1 = (uAcc + len[f]) / total;
      uAcc += len[f];
    }
    pg.beginShape();
    if (img != null) {
      pg.texture(img);
      // Half turn, as on the sheet (SIDE_TEXTURE_HALF_TURN in textures_triangles.pde)
      pg.vertex(bot[a].x, bot[a].y, bot[a].z, 1 - u0, 1);
      pg.vertex(top[a].x, top[a].y, top[a].z, 1 - u0, 0);
      pg.vertex(top[b].x, top[b].y, top[b].z, 1 - u1, 0);
      pg.vertex(bot[b].x, bot[b].y, bot[b].z, 1 - u1, 1);
    } else {
      pg.fill(t.fillOn ? t.fill : color(120));
      pg.vertex(bot[a].x, bot[a].y, bot[a].z);
      pg.vertex(top[a].x, top[a].y, top[a].z);
      pg.vertex(top[b].x, top[b].y, top[b].z);
      pg.vertex(bot[b].x, bot[b].y, bot[b].z);
    }
    pg.endShape(CLOSE);
  }
  pg.popStyle();
}

// ---------------------------------------------------------------------------
// Sidebar: the Outside / Inside switch and the Inside controls
// ---------------------------------------------------------------------------

final int ITX_SW = 22, ITX_SW_GAP = 4;   // swatch size and gap, as on the outside row

float itxSwatchRowY() { return sidebar.contentY + SIDEBAR_PADDING + 16; }

// { x, y, w, h } of the switch half i (0 = Outside, 1 = Inside), right of the swatches.
float[] itxSwitchRect(int i) {
  float sw = 140;
  float x0 = sidebar.x + sidebar.w - SIDEBAR_PADDING - sw;
  return new float[]{ x0 + i * sw / 2, itxSwatchRowY(), sw / 2, ITX_SW };
}

float[] itxSwatchRect(int i) {
  return new float[]{ sidebar.x + SIDEBAR_PADDING + i * (ITX_SW + ITX_SW_GAP), itxSwatchRowY(), ITX_SW, ITX_SW };
}

// Mode buttons: 0 None, 1 Per Panel, 2 Strip
float[] itxModeRect(int i) {
  float y = sidebar.contentY + SIDEBAR_PADDING + 44;
  float bw = (sidebar.w - 2 * SIDEBAR_PADDING - 2 * 6) / 3.0;
  return new float[]{ sidebar.x + SIDEBAR_PADDING + i * (bw + 6), y, bw, 31 };
}

float itxAreaTop() { return sidebar.contentY + SIDEBAR_PADDING + 44 + 31 + SIDEBAR_PADDING; }

// Per panel: 0 = Apply first to all, 1 = Clear all
float[] itxPanelActionRect(int i) {
  float bw = (sidebar.w - 2 * SIDEBAR_PADDING - 6) / 2.0;
  return new float[]{ sidebar.x + SIDEBAR_PADDING + i * (bw + 6), itxAreaTop(), bw, 26 };
}

final int ITX_COLS = 3;
// A panel's cell: { x, y, w, h }; its small clear box is the last 22 px.
float[] itxPanelCellRect(int k) {
  float gap = 6;
  float cw = (sidebar.w - 2 * SIDEBAR_PADDING - (ITX_COLS - 1) * gap) / ITX_COLS;
  float y0 = itxAreaTop() + 26 + 10;
  return new float[]{ sidebar.x + SIDEBAR_PADDING + (k % ITX_COLS) * (cw + gap), y0 + (k / ITX_COLS) * (26 + gap), cw, 26 };
}

// Strip: 0 = Upload / Replace, 1 = Remove
float[] itxStripRect(int i) {
  float bw = sidebar.w - 2 * SIDEBAR_PADDING;
  return new float[]{ sidebar.x + SIDEBAR_PADDING, itxAreaTop() + i * (44 + 8), bw, i == 0 ? 44 : 28 };
}

boolean itxOver(float[] r) {
  return mouseX >= r[0] && mouseX <= r[0] + r[2] && mouseY >= r[1] && mouseY <= r[1] + r[3];
}

void itxButton(float[] r, String label, boolean active, boolean enabled) {
  boolean hov = enabled && itxOver(r);
  noStroke();
  fill(!enabled ? color(170, 170, 178) : active ? color(50, 150, 255) : hov ? color(120, 120, 130) : color(100, 100, 110));
  rect(r[0], r[1], r[2], r[3], 4);
  fill(255);
  textAlign(CENTER, CENTER);
  uiText(11);
  text(label, r[0] + r[2] / 2, r[1] + r[3] / 2 - 1);
}

// The Outside / Inside switch. Drawn on both sides, for a hollow shape only.
void drawTexSideSwitch() {
  if (!hollowMode) return;
  pushStyle();
  fill(60);
  noStroke();
  textAlign(RIGHT, TOP);
  uiText(11);
  float[] r0 = itxSwitchRect(0);
  text("WALL", r0[0] + 2 * r0[2], sidebar.contentY + SIDEBAR_PADDING);
  itxButton(r0, "Outside", !uiTexInside, true);
  itxButton(itxSwitchRect(1), "Inside", uiTexInside, true);
  popStyle();
}

boolean handleTexSideSwitchClick() {
  if (!hollowMode) return false;
  for (int i = 0; i < 2; i++) {
    if (itxOver(itxSwitchRect(i))) {
      uiTexInside = i == 1;
      updateSidebarControlsVisibility();   // the Tracking widgets are not on the Inside view
      redraw();
      return true;
    }
  }
  return false;
}

void drawInnerTexContent() {
  InnerTex t = selectedInnerTex();
  int n = innerPanelCount();
  t.ensure(n);
  pushStyle();

  // Fill swatches, the same palette as outside
  fill(60);
  noStroke();
  textAlign(LEFT, TOP);
  uiText(11);
  text("INNER WALL FILL", sidebar.x + SIDEBAR_PADDING, sidebar.contentY + SIDEBAR_PADDING);
  for (int i = 0; i < 9; i++) {
    float[] r = itxSwatchRect(i);
    stroke(160);
    strokeWeight(1);
    fill(i < 8 ? SWATCH_PALETTE[i] : color(245));
    rect(r[0], r[1], r[2], r[3], 3);
    if (i == 8) {
      stroke(180);
      strokeWeight(1.5);
      line(r[0] + 3, r[1] + 3, r[0] + r[2] - 3, r[1] + r[3] - 3);
      line(r[0] + r[2] - 3, r[1] + 3, r[0] + 3, r[1] + r[3] - 3);
    }
    boolean active = i == 8 ? !t.fillOn : t.fillOn && t.fill == SWATCH_PALETTE[i];
    if (active) {
      noFill();
      stroke(255); strokeWeight(2.5);
      rect(r[0] + 1, r[1] + 1, r[2] - 2, r[3] - 2, 2);
      stroke(80); strokeWeight(1);
      rect(r[0], r[1], r[2], r[3], 3);
    }
  }
  drawTexSideSwitch();

  String[] modes = { "None", "Per Panel", "Strip" };
  int[] modeOf = { TEX_NONE, TEX_PER_PANEL, TEX_STRIP_BENT };
  for (int i = 0; i < 3; i++) itxButton(itxModeRect(i), modes[i], t.mode == modeOf[i], true);

  float sx = sidebar.x + SIDEBAR_PADDING, aw = sidebar.w - 2 * SIDEBAR_PADDING;
  if (n == 0) {
    fill(160, 60, 60);
    textAlign(LEFT, TOP);
    uiText(11);
    text("The wall is too thick to leave an inner wall.", sx, itxAreaTop());
  } else if (t.mode == TEX_PER_PANEL) {
    boolean any = false;
    for (int k = 0; k < n; k++) any |= t.panels[k] != null;
    itxButton(itxPanelActionRect(0), "Apply first to all", false, any);
    itxButton(itxPanelActionRect(1), "Clear all", false, any);
    for (int k = 0; k < n; k++) {
      float[] r = itxPanelCellRect(k);
      boolean has = t.panels[k] != null;
      float[] main = { r[0], r[1], r[2] - (has ? 24 : 0), r[3] };
      itxButton(main, "Panel " + (k + 1) + (has ? (t.panelOn[k] ? "  ✓" : "  off") : "  +"), has && t.panelOn[k], true);
      if (has) itxButton(new float[]{ r[0] + r[2] - 22, r[1], 22, r[3] }, "×", false, true);
    }
    float[] last = itxPanelCellRect(n - 1);
    fill(110);
    textAlign(LEFT, TOP);
    uiText(10);
    text("Click a panel to upload; click again to switch it on or off.\n× removes its image. Panel 1 is the left one on the sheet.",
         sx, last[1] + last[3] + 10);
  } else if (t.mode == TEX_STRIP_BENT) {
    itxButton(itxStripRect(0), t.strip == null ? "Upload Strip" : "Replace Strip", false, true);
    itxButton(itxStripRect(1), "Remove Strip", false, t.strip != null);
    float[] r1 = itxStripRect(1);
    fill(110);
    textAlign(LEFT, TOP);
    uiText(10);
    String info = t.strip == null ? "One image bent round the whole inner wall."
                                  : t.strip.width + " x " + t.strip.height + " px, bent round the whole inner wall.";
    text(info, sx, r1[1] + r1[3] + 10);
  } else {
    fill(110);
    textAlign(LEFT, TOP);
    uiText(10);
    text("No image on the inner wall. Pick Per Panel or Strip,\nor a fill colour above.", sx, itxAreaTop());
  }
  fill(110);
  textAlign(LEFT, BOTTOM);
  uiText(10);
  text("The inner wall's printed side faces into the hole.", sx, sidebar.contentY + sidebar.contentHeight - 160);
  popStyle();
}

// Clicks on the Inside view. Swallows every click in the content, so nothing of the
// Outside view underneath answers.
boolean handleInnerTexClick() {
  ShapeSpec s = shapes.get(selectedShapeIdx);
  InnerTex t = selectedInnerTex();
  int n = innerPanelCount();
  t.ensure(n);
  for (int i = 0; i < 9; i++) {
    if (itxOver(itxSwatchRect(i))) {
      if (i == 8) t.fillOn = false;
      else { t.fill = SWATCH_PALETTE[i]; t.fillOn = true; }
      redraw();
      return true;
    }
  }
  int[] modeOf = { TEX_NONE, TEX_PER_PANEL, TEX_STRIP_BENT };
  for (int i = 0; i < 3; i++) {
    if (itxOver(itxModeRect(i))) { t.mode = modeOf[i]; redraw(); return true; }
  }
  if (n > 0 && t.mode == TEX_PER_PANEL) {
    if (itxOver(itxPanelActionRect(0))) {
      PImage first = null;
      for (int k = 0; k < n && first == null; k++) if (t.panels[k] != null) first = t.panels[k];
      if (first != null) for (int k = 0; k < n; k++) { t.panels[k] = first; t.panelOn[k] = true; }
      return true;
    }
    if (itxOver(itxPanelActionRect(1))) {
      for (int k = 0; k < t.panels.length; k++) { t.panels[k] = null; t.panelOn[k] = false; }
      return true;
    }
    for (int k = 0; k < n; k++) {
      float[] r = itxPanelCellRect(k);
      if (!itxOver(r)) continue;
      boolean has = t.panels[k] != null;
      if (has && mouseX >= r[0] + r[2] - 22) { t.panels[k] = null; t.panelOn[k] = false; }
      else if (has) t.panelOn[k] = !t.panelOn[k];
      else selectInnerPanelTexture(selectedShapeIdx, k);
      return true;
    }
  }
  if (n > 0 && t.mode == TEX_STRIP_BENT) {
    if (itxOver(itxStripRect(0))) { selectInnerStripTexture(selectedShapeIdx); return true; }
    if (itxOver(itxStripRect(1))) { t.strip = null; return true; }
  }
  return true;
}

// The file dialogs answer on another thread, after the selection may have changed: the
// shape and panel are kept from when the dialog was opened.
int innerUploadShape = -1, innerUploadPanel = -1;

void selectInnerPanelTexture(int shapeIdx, int panel) {
  innerUploadShape = shapeIdx;
  innerUploadPanel = panel;
  selectInput("Select texture for inner wall panel " + (panel + 1), "innerPanelTextureSelected");
}

void innerPanelTextureSelected(File f) {
  if (f == null || innerUploadShape < 0 || innerUploadShape >= shapes.size()) return;
  PImage img = loadImage(f.getAbsolutePath());
  if (img == null || img.width <= 0) return;
  ShapeSpec s = shapes.get(innerUploadShape);
  if (s.innerTex == null) s.innerTex = new InnerTex();
  s.innerTex.ensure(innerUploadPanel + 1);
  s.innerTex.panels[innerUploadPanel] = img;
  s.innerTex.panelOn[innerUploadPanel] = true;
  s.innerTex.mode = TEX_PER_PANEL;
  redraw();
}

void selectInnerStripTexture(int shapeIdx) {
  innerUploadShape = shapeIdx;
  selectInput("Select strip texture for the inner wall", "innerStripTextureSelected");
}

void innerStripTextureSelected(File f) {
  if (f == null || innerUploadShape < 0 || innerUploadShape >= shapes.size()) return;
  PImage img = loadImage(f.getAbsolutePath());
  if (img == null || img.width <= 0) return;
  ShapeSpec s = shapes.get(innerUploadShape);
  if (s.innerTex == null) s.innerTex = new InnerTex();
  s.innerTex.strip = img;
  s.innerTex.mode = TEX_STRIP_BENT;
  redraw();
}
