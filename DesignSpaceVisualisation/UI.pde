// UI.PDE - The ControlP5 sidebar
//
// Most controllers are named after the sketch field they drive (baseDiameter, showTitle,
// ...), so ControlP5 writes the value straight into that field. The rest go through
// controlEvent():
//   - integer sliders, named int_*, rounded into their int field;
//   - buttons, named btn*, so ControlP5 never calls a method of the same name;
//   - the value toggles, named prof_<p>, sides_<n> and hollow_<0|1>, which fill the arrays
//     in Table.pde.
// Section headers are painted by drawSidebar() at the y positions setupUI() recorded.

final int UI_X        = 18;
final int UI_SLIDER_W = 150;
final int UI_ROW_H    = 14;
final int UI_ROW      = 20;

int uiY;
ArrayList<String> headerText = new ArrayList<String>();
ArrayList<Integer> headerY   = new ArrayList<Integer>();

Textfield tfTitle;

void setupUI() {
  initValues();
  resetView();

  cp5 = new ControlP5(this);
  cp5.setAutoDraw(false);
  cp5.setFont(new ControlFont(createFont("SansSerif", 11, true), 11));
  cp5.setColorBackground(color(233, 236, 239));
  cp5.setColorForeground(color(173, 181, 189));
  cp5.setColorActive(color(73, 80, 87));
  cp5.setColorCaptionLabel(CLR_TEXT);
  cp5.setColorValueLabel(CLR_TEXT);

  uiY = 44;

  header("Table");
  button("btnRows", "", UI_X, uiY, 130);
  button("btnCols", "", UI_X + 136, uiY, 130);
  uiY += UI_ROW + 4;
  intSlider("wrapCols", "Wrap columns after (0 = off)", 0, 10, wrapCols);
  slider("cellAspect", "Cell height / width", 0.6, 2.0, 2, cellAspect);

  header("Values in the table");
  button("btnProfileSet", "", UI_X, uiY, 266);
  uiY += UI_ROW + 4;
  for (int p = 0; p < N_PROFILES; p += 2) {
    valueToggle("prof_" + p, PROFILE_NAMES[p], UI_X, profileOn[p]);
    valueToggle("prof_" + (p + 1), PROFILE_NAMES[p + 1], UI_X + 150, profileOn[p + 1]);
    uiY += UI_ROW;
  }
  uiY += 2;
  for (int n = SIDES_MIN; n <= SIDES_MAX; n++) {
    valueToggle("sides_" + n, "" + n, UI_X + (n - SIDES_MIN) * 34, sidesOn[n - SIDES_MIN]);
  }
  uiY += UI_ROW + 2;
  valueToggle("hollow_0", "Solid", UI_X, hollowOn[0]);
  valueToggle("hollow_1", "Hollow", UI_X + 150, hollowOn[1]);
  uiY += UI_ROW + 2;

  header("Shape");
  slider("baseDiameter",  "Diameter at ratio 1 (mm)", 10, 200, 1, baseDiameter);
  slider("shapeHeight",   "Height (mm)",              10, 200, 1, shapeHeight);
  slider("smallRatio",    "Small ratio",              0.05, 1.5, 2, smallRatio);
  slider("largeRatio",    "Large ratio",              0.05, 1.5, 2, largeRatio);
  slider("wallThickness", "Wall thickness (mm)",      0.5, 40, 1, wallThickness);
  toggleRow("showMidFold", "Middle seam", "defaultHollow", "Hollow, if not in table");
  intSlider("defaultSides", "Sides, if not in table", 3, 12, defaultSides);
  button("btnDefProfile", "", UI_X, uiY, 266);
  uiY += UI_ROW + 4;

  header("Labels");
  toggleRow("showTitle", "Title", "showSubtitle", "Radius legend");
  tfTitle = cp5.addTextfield("tfTitle")
    .setPosition(UI_X, uiY)
    .setSize(266, UI_ROW_H + 6)
    .setAutoClear(false)
    .setText(titleText)
    .setCaptionLabel("");
  uiY += UI_ROW + 8;
  toggleRow("showHeaders", "Row / column headers", "showCellLabels", "Ratio vectors");
  button("btnLetter", "", UI_X + 150, uiY - 2, 116);
  toggleRow("showNames", "Shape names", null, null);

  header("View");
  slider("edgeWeight", "Edge weight", 0.25, 4, 2, edgeWeight);
  toggleRow("orthoView", "Orthographic", null, null);
  button("btnResetView", "Reset view (R)", UI_X + 150, uiY - UI_ROW - 4, 110);

  header("Export");
  intSlider("exportScale", "PNG scale (x)", 1, 6, exportScale);
  button("btnSavePng", "Save PNG (S)", UI_X + 170, uiY - 2, 100);
  toggleRow("transparentBg", "Transparent background", null, null);

  updateButtonLabels();
}

// ---------------------------------------------------------------------------
// Builders
// ---------------------------------------------------------------------------

void header(String label) {
  uiY += 6;
  headerText.add(label.toUpperCase());
  headerY.add(uiY);
  uiY += 14;
}

// value has to be passed in: ControlP5 reads the linked field before setRange() runs,
// clamping it to its default 0..100 range.
Slider slider(String name, String label, float lo, float hi, int decimals, float value) {
  Slider s = cp5.addSlider(name)
    .setPosition(UI_X, uiY)
    .setSize(UI_SLIDER_W, UI_ROW_H)
    .setRange(lo, hi)
    .setDecimalPrecision(decimals)
    .setValue(value)
    .setCaptionLabel(label);
  s.getCaptionLabel().toUpperCase(false).setPaddingX(6);
  uiY += UI_ROW;
  return s;
}

Slider intSlider(String field, String label, int lo, int hi, int value) {
  return slider("int_" + field, label, lo, hi, 0, value);
}

void toggleRow(String a, String aLabel, String b, String bLabel) {
  toggle(a, aLabel, UI_X);
  if (b != null) toggle(b, bLabel, UI_X + 150);
  uiY += UI_ROW + 2;
}

Toggle toggle(String name, String label, int x) {
  Toggle t = cp5.addToggle(name)
    .setPosition(x, uiY)
    .setSize(UI_ROW_H, UI_ROW_H)
    .setCaptionLabel(label);
  t.getCaptionLabel().toUpperCase(false).align(ControlP5.RIGHT_OUTSIDE, ControlP5.CENTER).setPaddingX(5);
  return t;
}

// A toggle for one value of a factor: not linked to a field, so its state is set here.
void valueToggle(String name, String label, int x, boolean on) {
  toggle(name, label, x).setValue(on);
}

void button(String name, String label, int x, int y, int w) {
  cp5.addButton(name)
    .setPosition(x, y)
    .setSize(w, UI_ROW_H + 4)
    .setCaptionLabel(label)
    .getCaptionLabel().toUpperCase(false);
}

void updateButtonLabels() {
  cp5.getController("btnProfileSet").setCaptionLabel("Profiles: " + PROFILE_SETS[profileSet] + "  >   (stepped = different diameters)");
  cp5.getController("btnRows").setCaptionLabel("Rows: " + FACTOR_NAMES[rowFactor] + "  >");
  cp5.getController("btnCols").setCaptionLabel("Columns: " + FACTOR_NAMES[colFactor] + "  >");
  cp5.getController("btnDefProfile").setCaptionLabel("Profile, if not in table: " + PROFILE_NAMES[defaultProfile] + "  >");
  String l = LETTERS[letterIndex];
  cp5.getController("btnLetter").setCaptionLabel("Letter: " + (l.length() == 0 ? "none" : l) + "  >");
}

// ---------------------------------------------------------------------------
// Events
// ---------------------------------------------------------------------------

void controlEvent(ControlEvent e) {
  if (!uiReady || !e.isController()) return;
  String name = e.getName();
  float v = e.getValue();

  if (name.equals("btnRows")) {
    rowFactor = nextFactor(rowFactor, colFactor);
  } else if (name.equals("btnCols")) {
    colFactor = nextFactor(colFactor, rowFactor);
  } else if (name.equals("btnProfileSet")) {
    profileSet = (profileSet + 1) % PROFILE_SETS.length;
    applyProfileSet();
    uiReady = false;   // moving the toggles below fires events; the array is already right
    for (int p = 0; p < N_PROFILES; p++) cp5.getController("prof_" + p).setValue(profileOn[p] ? 1 : 0);
    uiReady = true;
  } else if (name.equals("btnDefProfile")) {
    defaultProfile = (defaultProfile + 1) % N_PROFILES;
  } else if (name.equals("btnLetter")) {
    letterIndex = (letterIndex + 1) % LETTERS.length;
  } else if (name.equals("btnResetView")) {
    resetView();
  } else if (name.equals("btnSavePng")) {
    exportRequested = true;
  } else if (name.equals("int_wrapCols")) {
    wrapCols = round(v);
  } else if (name.equals("int_defaultSides")) {
    defaultSides = round(v);
  } else if (name.equals("int_exportScale")) {
    exportScale = round(v);
  } else if (name.startsWith("prof_")) {
    profileOn[int(name.substring(5))] = v > 0.5;
  } else if (name.startsWith("sides_")) {
    sidesOn[int(name.substring(6)) - SIDES_MIN] = v > 0.5;
  } else if (name.startsWith("hollow_")) {
    hollowOn[int(name.substring(7))] = v > 0.5;
  }
  updateButtonLabels();
}

// The next factor for one axis, skipping the one the other axis already shows.
int nextFactor(int current, int other) {
  int f = current;
  do { f = (f + 1) % FACTOR_NAMES.length; } while (f != F_NONE && f == other);
  return f;
}

void readTextFields() {
  if (tfTitle != null) titleText = tfTitle.getText();
}

boolean typingInTextField() {
  return tfTitle != null && tfTitle.isFocus();
}

// ---------------------------------------------------------------------------
// Sidebar painting (behind the controllers)
// ---------------------------------------------------------------------------

void drawSidebar() {
  pushStyle();
  noStroke();
  fill(CLR_PANEL);
  rect(0, 0, SIDEBAR_W, height);

  fill(CLR_TEXT);
  textFont(fontTitle);
  textAlign(LEFT, TOP);
  text("Design Space Visualisation", UI_X, 16);

  textFont(fontHeader);
  fill(CLR_TEXT_MUTED);
  for (int i = 0; i < headerText.size(); i++) text(headerText.get(i), UI_X, headerY.get(i));

  textFont(fontBody);
  textAlign(LEFT, BOTTOM);
  fill(CLR_TEXT_MUTED);
  text("Drag: orbit   Right/Shift-drag: pan   Wheel: zoom\nR reset  O ortho  H hide UI  S save", UI_X, height - 30);
  if (statusLine.length() > 0) {
    fill(CLR_TEXT);
    text(statusLine, UI_X, height - 12);
  }
  popStyle();
}
