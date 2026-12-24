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
// hollow shape), laid out as the outer wall's editor, and Edit opens the same crop editor.
// The controls are drawn and hit-tested here, from one set of rects.
//----------------------------------------------------------------------

class InnerTex {
  int mode = TEX_NONE;              // TEX_NONE, TEX_PER_PANEL or TEX_STRIP_BENT
  PImage strip;
  PImage[] panels = new PImage[0];
  boolean[] panelOn = new boolean[0];
  PImage[] origPanels = new PImage[0];   // as uploaded, before the crop editor: its Reset
  PImage origStrip;
  boolean fillOn = false;
  color fill = color(255);

  // Room for n panels, keeping what is there.
  void ensure(int n) {
    if (panels.length < n) panels = (PImage[]) expand(panels, n);
    if (panelOn.length < n) panelOn = expand(panelOn, n);
    if (origPanels.length < n) origPanels = (PImage[]) expand(origPanels, n);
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

// The Inside view is laid out as the Outside one: the same sub-tab row, the same grey upload
// area (SidebarPanel.textureAreaRect), the same action buttons and panel rows, so the two
// read as one editor. Only the tabs differ: the inner wall has Per Panel and Strip.
int innerTexTab = 0;          // 0 Per Panel, 1 Strip, when the inner wall has no mode yet
float innerScrollY = 0;       // the inner panel list's own scroll

// Sub-tab i (0 Per Panel, 1 Strip), in the outer tab row's first two slots.
float[] itxTabRect(int i) {
  float tw = (sidebar.w - 5 * SIDEBAR_PADDING) / 4;
  return new float[]{ sidebar.x + SIDEBAR_PADDING + i * (tw + SIDEBAR_PADDING / 2),
                      sidebar.contentY + SIDEBAR_PADDING + 44, tw, 31 };
}

int itxActiveTab(InnerTex t) {
  if (t.mode == TEX_PER_PANEL) return 0;
  if (t.mode == TEX_STRIP_BENT) return 1;
  return innerTexTab;
}

// Per panel: 0 = Restore All to Default, 1 = Apply to All (the outer panelActionRect)
float[] itxPanelActionRect(int i) { return sidebar.panelActionRect(i); }

float itxPanelScrollMax(int n) {
  float[] v = sidebar.panelListViewport();
  return max(0, n * SidebarPanel.PANEL_ROW_H - v[3]);
}

// Row k: { x, y, w, h }, scrolled, as panelRowRect
float[] itxPanelRowRect(int k) {
  float[] v = sidebar.panelListViewport();
  return new float[]{ v[0], v[1] + k * SidebarPanel.PANEL_ROW_H - innerScrollY, v[2], 24 };
}

final float ITX_LABEL_W = 72, ITX_TOGGLE_W = 50, ITX_ROW_GAP = 7;

float[] itxToggleRect(float[] r) { return new float[]{ r[0] + ITX_LABEL_W, r[1], ITX_TOGGLE_W, r[3] }; }

float[] itxUploadRect(float[] r, int n) {
  float lw = r[2] - (itxPanelScrollMax(n) > 0 ? 8 : 0);
  float ux = r[0] + ITX_LABEL_W + ITX_TOGGLE_W + ITX_ROW_GAP;
  return new float[]{ ux, r[1], lw - (ux - r[0]), r[3] };
}

// Strip: 0 = Restore to Default, 1 = Upload / Edit Strip (as drawStripUploadButton)
float[] itxStripRect(int i) {
  float[] a = sidebar.textureAreaRect();
  float bx = a[0] + SIDEBAR_PADDING, bw = a[2] - 2 * SIDEBAR_PADDING, by = a[1] + 30 + 20;
  return i == 0 ? new float[]{ bx, by, bw, 28 } : new float[]{ bx, by + 38, bw, 44 };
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

  int tab = itxActiveTab(t);
  String[] tabs = { "Per Panel", "Strip" };
  for (int i = 0; i < 2; i++) itxButton(itxTabRect(i), tabs[i], tab == i, true);

  // The grey upload area, as the outside's
  float[] a = sidebar.textureAreaRect();
  fill(245);
  stroke(200);
  strokeWeight(1);
  rect(a[0], a[1], a[2], a[3], 4);
  noStroke();
  fill(100);
  textAlign(CENTER, TOP);
  uiText(11);
  text(tab == 0 ? "Upload texture for each inner panel" : "Upload continuous inner strip texture",
       a[0] + a[2] / 2, a[1] + 10);

  if (n == 0) {
    fill(160, 60, 60);
    textAlign(CENTER, TOP);
    text("The wall is too thick to leave an inner wall.", a[0] + a[2] / 2, a[1] + 40);
  } else if (tab == 0) {
    drawInnerPanelRows(t, n);
  } else {
    itxColorButton(itxStripRect(0), "Restore to Default", color(160, 60, 60), color(180, 70, 70), true, 11);
    float[] up = itxStripRect(1);
    itxColorButton(up, t.strip == null ? "Upload Strip" : "Edit Strip", color(100, 100, 110), color(120, 120, 130), true, 13);
    if (t.strip != null) {
      fill(80);
      textAlign(CENTER, CENTER);
      uiText(10);
      text(t.strip.width + "x" + t.strip.height + " px", up[0] + up[2] / 2, up[1] + up[3] + 15);
    }
  }

  fill(110);
  textAlign(LEFT, TOP);
  uiText(10);
  text("The inner wall's printed side faces into the hole.", a[0], a[1] + a[3] + 8);
  popStyle();
}

// A filled button in the outside editor's colours.
void itxColorButton(float[] r, String label, color base, color hover, boolean enabled, int size) {
  boolean hov = enabled && itxOver(r);
  noStroke();
  fill(!enabled ? color(150, 150, 155) : hov ? hover : base);
  rect(r[0], r[1], r[2], r[3], 4);
  fill(enabled ? color(255) : color(205));
  textAlign(CENTER, CENTER);
  uiText(size);
  text(label, r[0] + r[2] / 2, r[1] + r[3] / 2);
}

// The first panel with an image switched on: what Apply to All copies.
int innerPanelSource(InnerTex t, int n) {
  for (int k = 0; k < n; k++) if (t.panels[k] != null && t.panelOn[k]) return k;
  return -1;
}

// "Panel k:  [ON/OFF]  [Upload / Edit]" rows, scrolling, as drawPerPanelUploadButtons.
void drawInnerPanelRows(InnerTex t, int n) {
  itxColorButton(itxPanelActionRect(0), "Restore All to Default", color(160, 60, 60), color(180, 70, 70), true, 10);
  itxColorButton(itxPanelActionRect(1), "Apply to All", color(45, 120, 75), color(55, 145, 90), innerPanelSource(t, n) >= 0, 10);

  float[] v = sidebar.panelListViewport();
  innerScrollY = constrain(innerScrollY, 0, itxPanelScrollMax(n));
  clip(v[0], v[1], v[2], v[3]);
  for (int k = 0; k < n; k++) {
    float[] r = itxPanelRowRect(k);
    if (r[1] + r[3] < v[1] || r[1] > v[1] + v[3]) continue;
    fill(80);
    textAlign(LEFT, CENTER);
    uiText(11);
    text("Panel " + (k + 1) + ":", r[0], r[1] + r[3] / 2);
    float[] tg = itxToggleRect(r);
    boolean on = t.panelOn[k];
    noStroke();
    fill(on ? color(50, 150, 50) : itxOver(tg) ? color(170, 170, 170) : color(150, 150, 150));
    rect(tg[0], tg[1], tg[2], tg[3], 4);
    fill(255);
    textAlign(CENTER, CENTER);
    uiText(10);
    text(on ? "ON" : "OFF", tg[0] + tg[2] / 2, tg[1] + tg[3] / 2);
    itxColorButton(itxUploadRect(r, n), t.panels[k] != null ? "Edit" : "Upload",
                   color(100, 100, 110), color(120, 120, 130), true, 10);
  }
  noClip();

  float max = itxPanelScrollMax(n);
  if (max > 0) {
    float trackX = v[0] + v[2] - 6;
    fill(225);
    rect(trackX, v[1], 5, v[3], 2);
    float thumbH = max(24, v[3] * v[3] / (n * SidebarPanel.PANEL_ROW_H));
    fill(150);
    rect(trackX, v[1] + (v[3] - thumbH) * (innerScrollY / max), 5, thumbH, 2);
  }
}

boolean handleInnerTexWheel(float count) {
  float[] v = sidebar.panelListViewport();
  if (mouseX < sidebar.x || mouseX > sidebar.x + sidebar.w || mouseY < v[1] || mouseY > v[1] + v[3]) return false;
  InnerTex t = selectedInnerTex();
  int n = innerPanelCount();
  if (itxActiveTab(t) != 0 || itxPanelScrollMax(n) <= 0) return false;
  innerScrollY = constrain(innerScrollY + count * SidebarPanel.PANEL_ROW_H * 0.6, 0, itxPanelScrollMax(n));
  return true;
}

// Clicks on the Inside view. Swallows every click in the content, so nothing of the
// Outside view underneath answers.
boolean handleInnerTexClick() {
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
  for (int i = 0; i < 2; i++) {
    if (itxOver(itxTabRect(i))) {
      innerTexTab = i;
      t.mode = i == 0 ? TEX_PER_PANEL : TEX_STRIP_BENT;
      redraw();
      return true;
    }
  }
  if (n == 0) return true;
  if (itxActiveTab(t) == 0) {
    if (itxOver(itxPanelActionRect(0))) {
      for (int k = 0; k < t.panels.length; k++) { t.panels[k] = null; t.panelOn[k] = false; t.origPanels[k] = null; }
      return true;
    }
    if (itxOver(itxPanelActionRect(1))) {
      int src = innerPanelSource(t, n);
      if (src >= 0) for (int k = 0; k < n; k++) {
        t.panels[k] = t.panels[src];
        t.origPanels[k] = t.origPanels[src];
        t.panelOn[k] = true;
      }
      return true;
    }
    float[] v = sidebar.panelListViewport();
    if (mouseY < v[1] || mouseY > v[1] + v[3]) return true;
    for (int k = 0; k < n; k++) {
      float[] r = itxPanelRowRect(k);
      if (itxOver(itxToggleRect(r))) { t.panelOn[k] = !t.panelOn[k]; return true; }
      if (itxOver(itxUploadRect(r, n))) {
        if (t.panels[k] != null) editInnerPanelTexture(selectedShapeIdx, k);
        else selectInnerPanelTexture(selectedShapeIdx, k);
        return true;
      }
    }
  } else {
    if (itxOver(itxStripRect(0))) { t.strip = null; t.origStrip = null; return true; }
    if (itxOver(itxStripRect(1))) {
      if (t.strip != null) editInnerStripTexture(selectedShapeIdx);
      else selectInnerStripTexture(selectedShapeIdx);
      return true;
    }
  }
  return true;
}

// ---------------------------------------------------------------------------
// Uploading and editing (the crop editor, as for the outer wall)
// ---------------------------------------------------------------------------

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
  InnerTex t = s.innerTex;
  int k = innerUploadPanel;
  t.ensure(k + 1);
  t.panels[k] = img;
  t.origPanels[k] = null;   // a new image: Reset in the editor goes back to this one
  t.panelOn[k] = true;
  t.mode = TEX_PER_PANEL;
  // Uploaded from inside the crop editor: reopen it on the new image
  if (cropperActive && imageCropper.innerShape == innerUploadShape &&
      imageCropper.cropperMode == CROP_MODE_PANEL && imageCropper.cropperPanelIndex == k) {
    editInnerPanelTexture(innerUploadShape, k);
  }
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
  s.innerTex.origStrip = null;
  s.innerTex.mode = TEX_STRIP_BENT;
  if (cropperActive && imageCropper.innerShape == innerUploadShape && imageCropper.cropperMode == CROP_MODE_STRIP) {
    editInnerStripTexture(innerUploadShape);
  }
  redraw();
}

void editInnerPanelTexture(int shapeIdx, int k) {
  InnerTex t = shapes.get(shapeIdx).innerTex;
  if (t == null || k >= t.panels.length || t.panels[k] == null) return;
  if (t.origPanels[k] == null) t.origPanels[k] = t.panels[k].get();
  imageCropper.openInner(CROP_MODE_PANEL, k, t.panels[k], shapeIdx);
}

void editInnerStripTexture(int shapeIdx) {
  InnerTex t = shapes.get(shapeIdx).innerTex;
  if (t == null || t.strip == null) return;
  if (t.origStrip == null) t.origStrip = t.strip.get();
  imageCropper.openInner(CROP_MODE_STRIP, -1, t.strip, shapeIdx);
}

// The crop box's shape for an inner panel / the whole inner strip: width over height, and
// the width in mm. Read from the loaded shape's inner wall (the cropper opens on it).
float[] innerCropAspect(int mode, int k) {
  InnerWall w = innerWallOf();
  if (w == null || w.h <= 0) return null;
  float wpx = 0;
  if (mode == CROP_MODE_PANEL) wpx = w.perEdge ? w.bot[constrain(k, 0, w.n - 1)] : w.bot[0];
  else for (int i = 0; i < w.n; i++) wpx += w.perEdge ? w.bot[i] : w.bot[0];
  return new float[]{ wpx / w.h, wpx / MM };
}

// The editor's Apply / Reset / Upload for an inner-wall image.
void innerCropApply(int shapeIdx, int mode, int k, PImage img) {
  if (shapeIdx < 0 || shapeIdx >= shapes.size()) return;
  InnerTex t = shapes.get(shapeIdx).innerTex;
  if (t == null) return;
  if (mode == CROP_MODE_PANEL) { t.ensure(k + 1); t.panels[k] = img; }
  else if (mode == CROP_MODE_STRIP) t.strip = img;
}

PImage innerCropOriginal(int shapeIdx, int mode, int k) {
  if (shapeIdx < 0 || shapeIdx >= shapes.size()) return null;
  InnerTex t = shapes.get(shapeIdx).innerTex;
  if (t == null) return null;
  if (mode == CROP_MODE_PANEL) return k >= 0 && k < t.origPanels.length ? t.origPanels[k] : null;
  return t.origStrip;
}

void innerCropUpload(int shapeIdx, int mode, int k) {
  if (mode == CROP_MODE_PANEL) selectInnerPanelTexture(shapeIdx, k);
  else selectInnerStripTexture(shapeIdx);
}
