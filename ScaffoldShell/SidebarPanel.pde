// SIDEBARPANEL.PDE - LEFT SIDEBAR UI
// Manages the left sidebar with tabs for Shape, Texture, and View controls
// Created: 2025-12-04
//
// FILE ORGANIZATION:
// Section 1: Global Variables - Upload tracking
// Section 2: SidebarButton Class - Reusable button component
// Section 3: SidebarPanel Class - Main sidebar container
//            - Constructor & Setup
//            - Drawing Functions (draw(), drawShapeControlContent(), etc.)
//            - Texture Upload Area (drawTextureUploadArea(), drawPerPanelUploadButtons())
//            - Mouse Event Handling (mousePressed(), mouseMoved())
//            - Tab Click Handlers (handleMainTabClick(), handleTextureTabClick())
// Section 4: Texture File Selection Callbacks - File picker callbacks
// Section 5: Texture Editing Functions - Image cropper integration


// GLOBAL VARIABLES
int currentPanelUploadIndex = 0;


//SIDEBAR BUTTON CLASS
class SidebarButton {
  float x, y, w, h;
  String label;
  String id;
  boolean active, hover, enabled;
  color colorNormal, colorActive, colorHover, colorDisabled, colorText;
  
  SidebarButton(String _id, float _x, float _y, float _w, float _h, String _label) {
    id = _id;
    x = _x;
    y = _y;
    w = _w;
    h = _h;
    label = _label;
    active = false;
    hover = false;
    enabled = true;
    
    // Default colors
    colorNormal = color(100, 100, 110);
    colorActive = color(50, 150, 255);
    colorHover = color(120, 120, 130);
    colorDisabled = color(80, 80, 80);
    colorText = color(255);
  }
  
  void draw() {
    pushStyle();
    
    // Determine button color
    color btnColor = colorNormal;
    if (!enabled) {
      btnColor = colorDisabled;
    } else if (active) {
      btnColor = colorActive;
    } else if (hover) {
      btnColor = colorHover;
    }
    
    // Draw button background
    fill(btnColor);
    noStroke();
    rect(x, y, w, h, 4);
    
    // Draw label
    fill(enabled ? colorText : color(150));
    textAlign(CENTER, CENTER);
    uiText(12);
    text(label, x + w/2, y + h/2);
    
    popStyle();
  }
  
  boolean isMouseOver() {
    return mouseX >= x && mouseX <= x + w && 
           mouseY >= y && mouseY <= y + h;
  }
  
  void setActive(boolean state) {
    active = state;
  }
  
  void setEnabled(boolean state) {
    enabled = state;
  }
  
  void setTabColor(color tabColor) {
    colorNormal = tabColor;
    colorActive = tabColor;
    // Make hover slightly brighter
    colorHover = lerpColor(tabColor, color(255), 0.2);
  }
}


//SIDEBARPANEL CLASS
// the main sidebar container with tab management is done here
class SidebarPanel {
  ArrayList<SidebarButton> buttons;
  ArrayList<SidebarButton> mainTabs;
  float x, y, w, h;
  color bgColor, sectionColor;
  
  //  tab state: 0=Shape, 1=Texture, 2=View
  int activeMainTab = 0;
  
  // texture sub-tab state (when in texture tab)
  int activeTextureTab = 0; // 0=Per-Panel, 1=Strip, 2=Tracking
  
  // print sub-tab state (when in print tab)
  int activePrintTab = 0; // 0=Placement, 1=Cutouts
  
  // Texture toggle states
  boolean[] perPanelEnabled; // Array for each panel
  boolean topLidEnabled = false;
  boolean bottomLidEnabled = false;
  
  // Tab dimensions
  float tabAreaHeight = 50;
  float contentY;
  float contentHeight;
   
  SidebarPanel() {
    buttons = new ArrayList<SidebarButton>();
    mainTabs = new ArrayList<SidebarButton>();
    x = 0;
    y = TOOLBAR_HEIGHT;
    w = LEFT_SIDEBAR_WIDTH;
    h = height - TOOLBAR_HEIGHT;  // Extend to bottom of window (removed BOTTOM_EXPORT_HEIGHT)
    bgColor = color(240, 240, 245);
    sectionColor = color(255, 255, 255);
    
    contentY = y + tabAreaHeight;
    contentHeight = h - tabAreaHeight;
    
    // Initialize per-panel enabled states - all OFF by default
    int numPanels = max(3, nSides);
    perPanelEnabled = new boolean[numPanels];
    for (int i = 0; i < numPanels; i++) {
      perPanelEnabled[i] = false;
    }
  }
  
  void setup() {
    buttons.clear();
    mainTabs.clear();
    setupMainTabs();
  }

  // Recomputes the panel rectangle from the current window size, then rebuilds the tabs.
  // The constructor used to be the only place these were set, so the panel kept its startup
  // geometry for the life of the sketch.
  void relayout() {
    x = 0;
    y = TOOLBAR_HEIGHT;
    w = LEFT_SIDEBAR_WIDTH;
    h = height - TOOLBAR_HEIGHT;
    contentY      = y + tabAreaHeight;
    contentHeight = h - tabAreaHeight;
    setup();
  }
  
  void setupMainTabs() {
    // Tab count derives from the label array rather than a literal, so adding a tab is one
    // edit. It used to be `assemblyMode ? 4 : 3` against a 4-entry array, which meant the
    // count and the labels had to be kept in agreement by hand.
    int nTabs = mainTabCount();
    float tabWidth = (w - (nTabs + 1) * SIDEBAR_PADDING) / nTabs;
    float tabHeight = 36;
    float sx = x + SIDEBAR_PADDING;
    float sy = y + SIDEBAR_PADDING;

    String[] tabLabels = MAIN_TAB_LABELS;
    color[] tabColors = {
      color(100, 180, 220),  // Blue for Shape
      color(190, 80, 140),   // Pink/Magenta for Texture
      color(130, 190, 100),  // Green for Print
      color(225, 145, 60),   // Orange for Frame
      color(130, 80, 190)    // Purple for Assemblyyy
    };
    for (int i = 0; i < nTabs; i++) {
      SidebarButton tab = new SidebarButton(
        "main_tab_" + i,
        sx + i * (tabWidth + SIDEBAR_PADDING / 2),
        sy,
        tabWidth,
        tabHeight,
        tabLabels[i]
      );
      tab.setTabColor(tabColors[i]);
      tab.setActive(i == activeMainTab);
      mainTabs.add(tab);
    }
  }

  // Call this whenever assemblyMode is toggled to rebuild tabs.
  void refreshTabsForAssemblyMode() {
    if (!assemblyMode && activeMainTab == MAIN_TAB_ASSEM) activeMainTab = MAIN_TAB_SHAPE;
    if (assemblyMode) activeMainTab = MAIN_TAB_ASSEM;  // jump straight to Assem tab
    mainTabs.clear();
    setupMainTabs();
    updateSidebarControlsVisibility();  // immediately hide/show ControlP5 elements
  }
  
  // Main Draw Function 
    void draw() {
    // Skip drawing when cropper is active
    if (cropperActive) return;
    
    pushStyle();
    
    // Draw sidebar background - ensure it extends to the bottom of the window
    fill(bgColor);
    noStroke();
    rect(x, y, w, height - y);  // Use height - y to ensure it reaches the bottom
    
    // Draw main tabs
    for (SidebarButton tab : mainTabs) {
      tab.draw();
    }
    
    // Draw divider line below tabs
    stroke(200);
    strokeWeight(2);
    line(x, contentY, x + w, contentY);
    
    // Draw content based on active main tab
    if (activeMainTab == MAIN_TAB_SHAPE) {
      drawShapeControlContent();
    } else if (activeMainTab == MAIN_TAB_TEXTURE) {
      drawTextureContent();
    } else if (activeMainTab == MAIN_TAB_PRINT) {
      drawViewControlContent();
    } else if (activeMainTab == MAIN_TAB_FRAME) {
      drawFrameContent();
    } else if (activeMainTab == MAIN_TAB_ASSEM) {
      drawAssemblyContent();
    }
    
    popStyle();
  }
  
  // tab Content Drawing Functions 
  // --- Shape tab: geometry shared by the drawing and the hit-testing, so the two cannot
  // drift apart. Each returns {x, y, w, h}.
  // Print sub-tabs, laid out across the column: 3 wide as before, 2 in workshop mode.
  float printSubTabWidth() {
    int n = printTabCount();
    return (w - (n + 1) * SIDEBAR_PADDING) / n;
  }

  float[] shapeActionBtnRect(int i) {          // 0 = Reset, 1 = Load JSON
    float bw = 100, bh = 22, gap = 6;
    // Workshop mode has no Load JSON, so Reset moves into its place at the right.
    int n = shapeActionCount();
    float bx = x + w - SIDEBAR_PADDING - (n * bw + (n - 1) * gap) + i * (bw + gap);
    return new float[] { bx, contentY + SIDEBAR_PADDING - 3, bw, bh };
  }

  int shapeActionCount() { return workshopMode ? 1 : 2; }
  float shapeCounterY() { return contentY + SIDEBAR_PADDING + 26; }
  float[] shapeCounterBtnRect(int i) {         // 0 = Add, 1 = Remove
    float bs = 26, gap = 6, bw = bs + gap + 10;
    return new float[] { x + SIDEBAR_PADDING + i * (bw + 4), shapeCounterY(), bw, bs };
  }

  void drawShapeControlContent() {
    // Shape controls content area
    // ControlP5 elements are positioned in UI.pde
    // This just provides the background area

    pushStyle();
    fill(0);
    textAlign(LEFT, TOP);
    uiText(15);
    text("SHAPE PARAMETERS", round(x + SIDEBAR_PADDING), round(contentY + SIDEBAR_PADDING));

    // --- Reset / Load JSON, compact and on the header row ---
    // They used to be two full-width 28px bars stacked below the counter, which cost ~90px
    // of the column that the sliders needed.
    String[] actLabels = { "Reset 30mm", "Load JSON" };
    color[]  actBase   = { color(160, 60, 60), color(25, 110, 140) };
    color[]  actHover  = { color(185, 80, 80), color(35, 135, 170) };
    for (int i = 0; i < shapeActionCount(); i++) {
      float[] r = shapeActionBtnRect(i);
      boolean hov = mouseX >= r[0] && mouseX <= r[0] + r[2] && mouseY >= r[1] && mouseY <= r[1] + r[3];
      fill(hov ? actHover[i] : actBase[i]);
      noStroke();
      rect(r[0], r[1], r[2], r[3], 3);
      fill(255);
      textAlign(CENTER, CENTER);
      uiText(10);
      text(actLabels[i], r[0] + r[2] / 2, r[1] + r[3] / 2);
    }

    // --- Multi-shape counter + Add/Remove buttons ---
    int shapeCount = (shapes != null) ? shapes.size() : 1;
    int selIdx     = (shapes != null) ? selectedShapeIdx + 1 : 1;
    String shapeLabel = (shapes != null && shapes.size() > 0) ? shapes.get(selectedShapeIdx).label : "";
    String shapeLine  = "Shape " + selIdx + (shapeLabel != null && !shapeLabel.isEmpty() ? ": " + shapeLabel : "") + " of " + shapeCount;

    float[] addR = shapeCounterBtnRect(0);
    boolean addHover = mouseX >= addR[0] && mouseX <= addR[0] + addR[2] &&
                       mouseY >= addR[1] && mouseY <= addR[1] + addR[3];
    fill(addHover ? color(50, 170, 70) : color(40, 140, 55));
    noStroke();
    rect(addR[0], addR[1], addR[2], addR[3], 4);
    fill(255); textAlign(CENTER, CENTER); uiText(13);
    text("+", addR[0] + addR[2] / 2, addR[1] + addR[3] / 2);

    float[] remR = shapeCounterBtnRect(1);
    boolean canRemove = shapeCount > 1;
    boolean remHover  = canRemove && mouseX >= remR[0] && mouseX <= remR[0] + remR[2] &&
                        mouseY >= remR[1] && mouseY <= remR[1] + remR[3];
    fill(canRemove ? (remHover ? color(200, 60, 60) : color(160, 50, 50)) : color(100, 80, 80));
    noStroke();
    rect(remR[0], remR[1], remR[2], remR[3], 4);
    fill(canRemove ? color(255) : color(150)); textAlign(CENTER, CENTER); uiText(13);
    text("−", remR[0] + remR[2] / 2, remR[1] + remR[3] / 2);

    fill(60);
    textAlign(LEFT, CENTER);
    uiText(12);
    text(shapeLine, round(remR[0] + remR[2] + 6), round(remR[1] + remR[3] / 2));

    popStyle();

    // Tab length preset buttons (sit just above the advanced group)
    drawTabLengthButtons();

    // "Advanced shapes" disclosure
    drawAdvancedHeader();
    drawRoundShapeHint();

    // Kresling haptic-behavior selector (only in Kresling mode, inside the advanced group)
    if (kreslingMode && advancedOpen) drawKreslingHapticUI();

    // Draw mini 3D view at the bottom of shape control when in 2D mode
    // (hidden in Kresling mode — the 3D preview doesn't reflect the flat pattern)
    if (!view3DMode && !kreslingMode) {
      drawMini3DViewInSidebar();
    }
  }

  // The advanced-options disclosure row. Returns {x, y, w, h}; shared with mousePressed().
  float[] advancedHeaderRect() {
    return new float[] { x + SIDEBAR_PADDING, advancedHeaderY(),
                         w - 2 * SIDEBAR_PADDING, ADV_HEADER_H };
  }

  void drawAdvancedHeader() {
    float[] r = advancedHeaderRect();
    boolean hov = mouseX >= r[0] && mouseX <= r[0] + r[2] && mouseY >= r[1] && mouseY <= r[1] + r[3];
    pushStyle();
    noStroke();
    fill(hov ? color(214, 216, 226) : color(226, 228, 236));
    rect(r[0], r[1], r[2], r[3], 4);
    // Disclosure triangle, pointing right when collapsed and down when open
    fill(90);
    float cx = r[0] + 12, cy = r[1] + r[3] / 2;
    beginShape();
    if (advancedOpen) { vertex(cx - 5, cy - 3); vertex(cx + 5, cy - 3); vertex(cx, cy + 4); }
    else              { vertex(cx - 3, cy - 5); vertex(cx + 4, cy);     vertex(cx - 3, cy + 5); }
    endShape(CLOSE);
    fill(70);
    textAlign(LEFT, CENTER);
    uiText(12);
    text("ADVANCED SHAPES", r[0] + 26, cy);
    popStyle();
  }

  // "Round shape" is the old Hide panel folds; say so beside it, in the caption's row.
  void drawRoundShapeHint() {
    if (tHidePanelFolds == null || !tHidePanelFolds.isVisible()) return;
    float[] p = tHidePanelFolds.getPosition();
    pushStyle();
    uiText(13);
    float capW = textWidth(tHidePanelFolds.getCaptionLabel().getText().toUpperCase());   // ControlP5 shows captions upper case
    fill(130);
    uiText(11);
    textAlign(LEFT, CENTER);
    text("removes the folds between panels", p[0] + 28 + capW + 10, p[1] + 11);
    popStyle();
  }

  // Draws the Kresling haptic selector: "Feel" + 3 type buttons, Generate / Check,
  // and a readout. Positioned via kreslingHapticUIY() so it sits between the Kresling
  // toggle and the manual override sliders (which layoutSecondaryToggles places below it).
  void drawKreslingHapticUI() {
    pushStyle();
    float x0 = x + SIDEBAR_PADDING;
    float fullW = w - 2 * SIDEBAR_PADDING;
    float uiY = kreslingHapticUIY();
    float btnH = 24, gap = 5;

    // "Feel" label + 3 type buttons
    fill(0); textAlign(LEFT, TOP); uiText(12);
    text("Feel", round(x0), round(uiY));
    float btnY = uiY + 16;
    float bW = (fullW - 2 * gap) / 3;
    String[] labels = {"Springy", "Boundary", "Bi-Stable"};
    for (int i = 0; i < 3; i++) {
      float bx = x0 + i * (bW + gap);
      boolean active = (kreslingTargetType == i);
      boolean hov = mouseX >= bx && mouseX <= bx + bW && mouseY >= btnY && mouseY <= btnY + btnH;
      fill(active ? color(50, 150, 255) : (hov ? color(120, 120, 130) : color(100, 100, 110)));
      noStroke(); rect(bx, btnY, bW, btnH, 4);
      fill(255); textAlign(CENTER, CENTER); uiText(10);
      text(labels[i], bx + bW / 2, btnY + btnH / 2);
    }

    // Generate (search + apply) / Check (classify current, no change)
    float genY = btnY + btnH + 8;
    float gW = (fullW - gap) / 2;
    boolean gHov = mouseX >= x0 && mouseX <= x0 + gW && mouseY >= genY && mouseY <= genY + btnH;
    fill(gHov ? color(60, 180, 60) : color(50, 150, 50));
    noStroke(); rect(x0, genY, gW, btnH, 4);
    fill(255); textAlign(CENTER, CENTER); uiText(11);
    text("Generate", x0 + gW / 2, genY + btnH / 2);
    float rx = x0 + gW + gap;
    boolean rHov = mouseX >= rx && mouseX <= rx + gW && mouseY >= genY && mouseY <= genY + btnH;
    fill(rHov ? color(90, 90, 180) : color(75, 75, 150));
    noStroke(); rect(rx, genY, gW, btnH, 4);
    fill(255); textAlign(CENTER, CENTER); uiText(11);
    text("Check", rx + gW / 2, genY + btnH / 2);

    // Live bistability readout — reflects the CURRENT fold height, updates as you drag
    float liveY = genY + btnH + 6;
    fill(kreslingCurrentIsBistable() ? color(30, 150, 60) : color(90));
    textAlign(LEFT, TOP); uiText(10);
    text(kreslingLiveText(), round(x0), round(liveY), fullW, 16);

    // Last Generate/Check result: red when "not possible", amber when may buckle, else neutral
    float roY = liveY + 16;
    boolean fail = (kreslingLastResult != null && !kreslingLastResultOk());
    boolean warn = kreslingLastResultOk() && kreslingLastResult.bucklingRisk;
    fill(fail ? color(190, 40, 40) : (warn ? color(200, 120, 20) : color(60)));
    textAlign(LEFT, TOP); uiText(10);
    text(kreslingReadoutText(), round(x0), round(roY), fullW, 34);

    popStyle();
  }

  // Y of the TAB LENGTH row — shared by drawing and click handling so they stay aligned.
  float tabLengthRowY() {
    return cuboidMode ? togglesYWhenCuboidOn : togglesYWhenCuboidOff;
  }

  // Draws the "TAB LENGTH" label + preset buttons (5 / 10 / 15 mm) on the Shape tab.
  void drawTabLengthButtons() {
    pushStyle();
    float rowY = tabLengthRowY();

    fill(0);
    textAlign(LEFT, TOP);
    uiText(13);
    text("TAB LENGTH", round(x + SIDEBAR_PADDING), round(rowY));

    float btnY = rowY + 18;
    float btnH = 26;
    float gap  = 6;
    float btnW = (w - 2 * SIDEBAR_PADDING - 2 * gap) / 3;
    for (int i = 0; i < TAB_LEN_PRESETS.length; i++) {
      float bx = x + SIDEBAR_PADDING + i * (btnW + gap);
      boolean active = abs(tabDepth - TAB_LEN_PRESETS[i]) < 0.01;
      boolean hov = mouseX >= bx && mouseX <= bx + btnW && mouseY >= btnY && mouseY <= btnY + btnH;
      color bg = active ? color(50, 150, 255) : (hov ? color(120, 120, 130) : color(100, 100, 110));
      fill(bg);
      noStroke();
      rect(bx, btnY, btnW, btnH, 4);
      fill(255);
      textAlign(CENTER, CENTER);
      uiText(12);
      text(TAB_LEN_PRESETS[i] + "mm", bx + btnW / 2, btnY + btnH / 2);
    }
    popStyle();
  }
  
  void drawTextureContent() {
    pushStyle();
    
    // --- SOLID FILL swatch row ---
    final int SW_SIZE = 22;
    final int SW_GAP  = 4;
    final int SW_SECTION_H = 44; // 14 (label) + 22 (swatch row) + 8 (gap)
    float sx = x + SIDEBAR_PADDING;
    float swLabelY = contentY + SIDEBAR_PADDING;
    float swRowY   = swLabelY + 16;

    if (activeTextureTab != TEX_TAB_TRACKING) {
      fill(60);
      noStroke();
      textAlign(LEFT, TOP);
      uiText(11);
      text("SOLID FILL", sx, swLabelY);
    }

    ShapeSpec _swSel = (shapes != null && shapes.size() > 0) ? shapes.get(selectedShapeIdx) : null;
    for (int _i = 0; _i < 9 && activeTextureTab != TEX_TAB_TRACKING; _i++) {
      float swX = sx + _i * (SW_SIZE + SW_GAP);
      if (_i < 8) {
        stroke(160); strokeWeight(1);
        fill(SWATCH_PALETTE[_i]);
        rect(swX, swRowY, SW_SIZE, SW_SIZE, 3);
      } else {
        // "none" swatch: white with diagonal X
        stroke(160); strokeWeight(1);
        fill(245);
        rect(swX, swRowY, SW_SIZE, SW_SIZE, 3);
        stroke(180); strokeWeight(1.5);
        line(swX + 3, swRowY + 3, swX + SW_SIZE - 3, swRowY + SW_SIZE - 3);
        line(swX + SW_SIZE - 3, swRowY + 3, swX + 3, swRowY + SW_SIZE - 3);
      }
      // Active ring
      if (_swSel != null) {
        boolean active;
        if (_i == 8) {
          active = !_swSel.fillColorEnabled;
        } else {
          active = _swSel.fillColorEnabled && (_swSel.shapeColor == SWATCH_PALETTE[_i]);
        }
        if (active) {
          noFill();
          stroke(255); strokeWeight(2.5);
          rect(swX + 1, swRowY + 1, SW_SIZE - 2, SW_SIZE - 2, 2);
          stroke(80); strokeWeight(1);
          rect(swX, swRowY, SW_SIZE, SW_SIZE, 3);
        }
      }
    }
    
    // Draw texture sub-tabs (shifted down by SW_SECTION_H)
    float sy = contentY + SIDEBAR_PADDING + SW_SECTION_H;
    float tabWidth = (w - 5 * SIDEBAR_PADDING) / 4;
    float tabHeight = 31;

    // Clear and recreate texture sub-tabs. Tracking sits alongside the three texture modes,
    // the same way the Print tab groups Placement / Cutouts / Base.
    buttons.clear();
    String[] tabLabels = {"Per Panel", "Strip", "Wrap", "Tracking"};
    for (int i = 0; i < 4; i++) {
      SidebarButton tabBtn = new SidebarButton(
        "texture_tab_" + i,
        sx + i * (tabWidth + SIDEBAR_PADDING/2),
        sy,
        tabWidth,
        tabHeight,
        tabLabels[i]
      );
      tabBtn.setActive(i == activeTextureTab);
      buttons.add(tabBtn);
    }
    
    // Draw sub-tabs
    for (SidebarButton btn : buttons) {
      btn.draw();
    }
    
    if (activeTextureTab == TEX_TAB_TRACKING) {
      drawTrackingContent(sx, sy + tabHeight + SIDEBAR_PADDING);
      popStyle();
      return;
    }

    // Draw texture upload area based on active sub-tab
    drawTextureUploadArea();

    // Draw texture bleed toggle
    drawTextureBleedToggle();

    // Draw lid texture controls at bottom
    drawLidTextureControls();

    popStyle();
  }

  // Texture > Tracking. A shortcut for the three marker settings that get changed most; the
  // full set (enable, grid, free placement) stays in the bottom bar.
  // The ControlP5 widgets on this tab are positioned by updateSidebarControlsVisibility();
  // this draws the headings and the left-hand label column that go with them. Both sides
  // read the TRACK_* geometry in UI.pde, so the labels cannot drift off their controls.
  void drawTrackingContent(float sx, float sy) {
    pushStyle();
    fill(60);
    textAlign(LEFT, TOP);
    uiText(11);
    text("ARUCO MARKERS", sx, sy);

    fill(120);
    uiText(10);
    text("The print size for ArUco markers needs to be exact.", sx, sy + 15);

    // Labels for the numeric rows, vertically centred on their 22px-high controls.
    float ty = trackBaseY();
    fill(0);
    textAlign(LEFT, TOP);
    uiText(12);
    text("ADD MARKERS TO LID", sx, ty + TRACK_ROW_ENABLE);

    fill(60);
    textAlign(LEFT, CENTER);
    uiText(12);
    text("Start ID",         sx, ty + TRACK_ROW_ID   + 11);
    text("Marker size (mm)", sx, ty + TRACK_ROW_SIZE + 11);
    text("Markers per side", sx, ty + TRACK_ROW_GRID + 11);

    fill(140);
    uiText(10);
    textAlign(LEFT, TOP);
    text("first ID of the selected shape", sx, ty + TRACK_ROW_ID   + 25);
    text("printed exactly at this size", sx, ty + TRACK_ROW_SIZE + 25);
    text("N x N markers tiled onto each lid", sx, ty + TRACK_ROW_GRID + 25);
    text("numbers every shape and copy in sequence", sx + 30, ty + TRACK_ROW_AUTO + 24);
    text("drag markers on the pattern instead of auto-placing", sx + 30, ty + TRACK_ROW_FREE + 24);

    popStyle();
  }
  
  void drawViewControlContent() {
    // View control content - positioning controls for 2D view
    pushStyle();
    
    float sx = x + SIDEBAR_PADDING;
    float sy = contentY + SIDEBAR_PADDING;

    // --- Draw Print sub-tabs (Placement / Cutouts / Base; no Base in workshop mode) ---
    int nTabs = printTabCount();
    float tabWidth = printSubTabWidth();
    float tabHeight = 31;
    String[] printTabLabels = {"Placement", "Cutouts", "Base"};
    for (int i = 0; i < nTabs; i++) {
      float tx = sx + i * (tabWidth + SIDEBAR_PADDING/2);
      boolean active = (activePrintTab == i);
      boolean hov = mouseX >= tx && mouseX <= tx + tabWidth && mouseY >= sy && mouseY <= sy + tabHeight;
      color bg = active ? color(130, 190, 100) : (hov ? color(200, 210, 200) : color(220, 220, 225));
      fill(bg);
      noStroke();
      rect(tx, sy, tabWidth, tabHeight, 4);
      fill(active ? 255 : 60);
      textAlign(CENTER, CENTER);
      uiText(13);
      text(printTabLabels[i], tx + tabWidth/2, sy + tabHeight/2);
    }
    sy += tabHeight + 12;

    if (activePrintTab == 0) {
      // ========== PLACEMENT TAB ==========
      drawPlacementContent(sx, sy);
    } else if (activePrintTab == 1) {
      // ========== CUTOUTS TAB ==========
      drawCutoutControls();
    } else {
      // ========== BASE TAB ==========
      drawBaseContent(sx, sy);
    }

    popStyle();
  }

  // Header + hint for the Base tab; its controls are cp5 sliders positioned in
  // updateSidebarControlsVisibility() when this sub-tab is active.
  void drawBaseContent(float sx, float sy) {
    pushStyle();
    fill(0);
    textAlign(LEFT, TOP);
    uiText(15);
    text("BASE PLATE", round(sx), round(sy));
    fill(90);
    uiText(11);
    text("A plate with a slit at each bottom-lid tab base. Enable it to add to the cut page.",
         round(sx), round(sy + 22), w - 2 * SIDEBAR_PADDING, 40);
    popStyle();
  }

  void drawPlacementContent(float sx, float sy) {
    // --- PAGE SIZE section (hidden in workshop mode) ---
    if (!workshopMode) {
      fill(0);
      textAlign(LEFT, TOP);
      uiText(15);
      text("PAGE SIZE", round(sx), round(sy));
      sy += 22;

      float btnW = (w - 2 * SIDEBAR_PADDING - 3 * 6) / 4;  // 4 buttons, 6px gaps
      float btnH = 30;
      for (int i = 0; i < PAGE_SIZE_NAMES.length; i++) {
        float bx = sx + i * (btnW + 6);
        boolean active = (pageSizeIdx == i);
        boolean hov = mouseX >= bx && mouseX <= bx + btnW && mouseY >= sy && mouseY <= sy + btnH;
        color bg = active ? color(50, 150, 255) : (hov ? color(120, 120, 130) : color(100, 100, 110));
        fill(bg);
        noStroke();
        rect(bx, sy, btnW, btnH, 4);
        fill(255);
        textAlign(CENTER, CENTER);
        uiText(13);
        text(PAGE_SIZE_NAMES[i], bx + btnW/2, sy + btnH/2);
      }
      sy += btnH + 14;  // = PAGE_SIZE_BLOCK_H total advance
    }

    // --- 2D VIEW POSITIONING section ---
    fill(0);
    textAlign(LEFT, TOP);
    uiText(15);
    //text("2D VIEW POSITIONING", round(sx), round(sy));
    
    // REPEAT / FREE PLACEMENT section header — positioned below the lid d-pads
    int btnSz = 26, btnGp = 4, sY = placementBaseY(), rw = 29;  // clears PAGE SIZE (hidden in workshop mode)
    float baseYP = sY + 0.5*rw + 5*(rw + 20) + 10;
    float freePlaceY = baseYP + 3*(btnSz + btnGp) + 25;
    // Below the inner wall's and the split halves' d-pads when they show, as the repeats
    // box itself is (updateSidebarControlsVisibility()).
    if (hollowMode) freePlaceY += 2*(btnSz + btnGp) + 20;
    if (splitStrip) freePlaceY += 3*(btnSz + btnGp) + 20;
    fill(60);
    uiText(12);
    text("REPEATS", round(sx), round(freePlaceY - 18));
    
    // Note: ControlP5 sliders (sPatX, sPatY, sLidOffsetX, sLidOffsetY) have their own labels
    
    // Draw labels for independent lid movement buttons
    // These buttons are positioned below the lid offset sliders
    int startY = placementBaseY();  // clears PAGE SIZE (hidden in workshop mode)
    int row = 29;
    int btnSize = 26;
    int btnGap = 4;
    float baseY = startY + 0.5*row + 5*(row + 20) + 10;
    
    fill(80);
    textAlign(CENTER, TOP);
    uiText(11);
    
    // Top lid label - centered above the D-pad
    float topCenterX = sx + btnSize + btnGap + btnSize/2;
    text("Top Lid", topCenterX, baseY - 15);
    
    // Bottom lid label - centered above the second D-pad
    float botBaseX = sx + 3*(btnSize + btnGap) + 30;
    float botCenterX = botBaseX + btnSize + btnGap + btnSize/2;
    text("Bottom Lid", botCenterX, baseY - 15);
    
    // Inner wall label - only in hollow mode
    if (hollowMode) {
      float innerWallBaseY = baseY + 3*(btnSize + btnGap) + 20;
      float innerWallCenterX = sx + btnSize + btnGap + btnSize/2;
      fill(100, 100, 150);
      text("Inner Wall", innerWallCenterX, innerWallBaseY - 15);
    }
    
    // Split strip half labels - only in split mode
    if (splitStrip) {
      float splitBaseY = baseY + 3*(btnSize + btnGap) + 20;
      if (hollowMode) splitBaseY += 2*(btnSize + btnGap) + 20;
      
      float h1CenterX = sx + btnSize + btnGap + btnSize/2;
      fill(120, 100, 80);
      text("Half 1", h1CenterX, splitBaseY - 15);
      
      float h2BaseX = sx + 3*(btnSize + btnGap) + 30;
      float h2CenterX = h2BaseX + btnSize + btnGap + btnSize/2;
      fill(80, 100, 120);
      text("Half 2", h2CenterX, splitBaseY - 15);
    }
  }

  // ---------------------------------------------------------------------------
  // Assembly Tab (tab index 3)
  // ---------------------------------------------------------------------------
  // Layout constants (shared with mousePressed for hit detection):
  //   ASM_SY0  = contentY + SIDEBAR_PADDING          (top of content)
  //   ASM_SX   = x + SIDEBAR_PADDING
  //   ASM_CTRL_BTN = 24   (size of +/- buttons)
  //   ASM_CTRL_VAL = 130  (x offset to controls from ASM_SX)
  //   ASM_ROW  = 36       (height of each control row)
  //   ASM_GRID_START_Y = ASM_SY0 + 24 + 2*ASM_ROW + 46   (top of grid)
  //   ASM_CELL_PX      = computed per draw call

  void drawAssemblyContent() {
    if (activeAssembly == null) return;

    pushStyle();
    float sx    = x + SIDEBAR_PADDING;
    float sy    = contentY + SIDEBAR_PADDING;
    float availW = w - 2 * SIDEBAR_PADDING;
    final int ROW_H = 28;
    final int SQ = 20;  // color-square side
    final int BTN = 22;

    // =====================================================================
    // Section 1 — SHAPE PALETTE
    // =====================================================================
    fill(0); noStroke(); textAlign(LEFT, TOP); uiText(12);
    text("SHAPE PALETTE", round(sx), round(sy));
    sy += 18;

    int shapeCount = (shapes != null) ? shapes.size() : 0;
    if (shapeCount == 0) {
      fill(140); uiText(10); textAlign(LEFT, TOP);
      text("No shapes loaded.\nImport a JSON file first.", sx, sy);
      sy += 36;
    } else {
      int maxVisible = min(shapeCount, 5);
      float listY = sy;
      for (int i = 0; i < maxVisible; i++) {
        ShapeSpec s = shapes.get(i);
        float rowY = listY + i * ROW_H;
        boolean isSel = (i == activeAssembly.paintShapeIdx);
        boolean hov   = mouseX >= sx && mouseX <= sx + availW &&
                        mouseY >= rowY && mouseY <= rowY + ROW_H;
        if (isSel)     fill(50, 50, 60);
        else if (hov)  fill(210, 215, 220);
        else           fill(230, 232, 235);
        noStroke(); rect(sx, rowY, availW, ROW_H - 2, 3);
        fill(getAsmShapeColor(i));
        rect(sx + 4, rowY + (ROW_H - SQ) / 2, SQ, SQ, 3);
        String lbl = (s.label != null && s.label.length() > 0) ? s.label : ("Shape " + (i + 1));
        fill(isSel ? color(255) : color(30));
        textAlign(LEFT, CENTER); uiText(11);
        text(lbl, sx + 4 + SQ + 6, rowY + ROW_H / 2);
        fill(isSel ? color(200) : color(100));
        textAlign(RIGHT, CENTER); uiText(10);
        text(nf(s.uiTopW, 1, 0) + "x" + nf(s.uiHeight, 1, 0) + "mm", sx + availW - 4, rowY + ROW_H / 2);
      }
      sy = listY + maxVisible * ROW_H + 4;
      // Erase row
      boolean eraseSel = (activeAssembly.paintShapeIdx < 0);
      boolean eraseHov = mouseX >= sx && mouseX <= sx + availW &&
                         mouseY >= sy && mouseY <= sy + ROW_H - 2;
      fill(eraseSel ? color(100, 30, 30) : (eraseHov ? color(210, 195, 195) : color(220, 210, 210)));
      noStroke(); rect(sx, sy, availW, ROW_H - 2, 3);
      fill(eraseSel ? color(255) : color(80));
      textAlign(CENTER, CENTER); uiText(11);
      text("Erase", sx + availW / 2, sy + (ROW_H - 2) / 2);
      sy += ROW_H + 4;
    }

    // ---- Divider ----
    stroke(200); strokeWeight(1); line(sx, sy + 4, sx + availW, sy + 4); noStroke(); sy += 12;

    // =====================================================================
    // Section 2 — GRID
    // =====================================================================
    fill(0); textAlign(LEFT, TOP); uiText(12);
    text("GRID", round(sx), round(sy));
    sy += 18;

    // W and H controls on one row
    fill(80); textAlign(LEFT, CENTER); uiText(11); text("W:", sx, sy + BTN / 2);
    float bxW = sx + 18;
    fill((mouseX >= bxW && mouseX <= bxW + BTN && mouseY >= sy && mouseY <= sy + BTN) ? color(180) : color(150));
    noStroke(); rect(bxW, sy, BTN, BTN, 3);
    fill(255); textAlign(CENTER, CENTER); uiText(14); text("-", bxW + BTN/2, sy + BTN/2);
    fill(30); textAlign(CENTER, CENTER); uiText(12); text("" + activeAssembly.gridW, bxW + BTN + 14, sy + BTN/2);
    float pxW = bxW + BTN + 28;
    fill((mouseX >= pxW && mouseX <= pxW + BTN && mouseY >= sy && mouseY <= sy + BTN) ? color(180) : color(150));
    noStroke(); rect(pxW, sy, BTN, BTN, 3);
    fill(255); textAlign(CENTER, CENTER); uiText(14); text("+", pxW + BTN/2, sy + BTN/2);

    float hStart = sx + 110;
    fill(80); textAlign(LEFT, CENTER); uiText(11); text("H:", hStart, sy + BTN / 2);
    float bxH = hStart + 18;
    fill((mouseX >= bxH && mouseX <= bxH + BTN && mouseY >= sy && mouseY <= sy + BTN) ? color(180) : color(150));
    noStroke(); rect(bxH, sy, BTN, BTN, 3);
    fill(255); textAlign(CENTER, CENTER); uiText(14); text("-", bxH + BTN/2, sy + BTN/2);
    fill(30); textAlign(CENTER, CENTER); uiText(12); text("" + activeAssembly.gridH, bxH + BTN + 14, sy + BTN/2);
    float pxH = bxH + BTN + 28;
    fill((mouseX >= pxH && mouseX <= pxH + BTN && mouseY >= sy && mouseY <= sy + BTN) ? color(180) : color(150));
    noStroke(); rect(pxH, sy, BTN, BTN, 3);
    fill(255); textAlign(CENTER, CENTER); uiText(14); text("+", pxH + BTN/2, sy + BTN/2);
    sy += 30;

    // 2D grid
    int dispCols = min(activeAssembly.gridW, 12);
    int dispRows = min(activeAssembly.gridH, 8);
    float cellPx = min(30.0, (availW - (dispCols - 1) * 2.0) / dispCols);
    for (int r = 0; r < dispRows; r++) {
      for (int c = 0; c < dispCols; c++) {
        float cellX = sx + c * (cellPx + 2);
        float cellY = sy + r * (cellPx + 2);
        int si = activeAssembly.shapeGrid[r][c];
        boolean hov = mouseX >= cellX && mouseX <= cellX + cellPx &&
                      mouseY >= cellY && mouseY <= cellY + cellPx;
        color baseCol = (si >= 0) ? getAsmShapeColor(si) : color(160, 160, 175);
        fill(hov ? lerpColor(baseCol, color(255), 0.3) : baseCol);
        noStroke(); rect(cellX, cellY, cellPx, cellPx, 3);
      }
    }
    sy += dispRows * (cellPx + 2) + 6;

    // Clear / Fill buttons
    float btnW = (availW - 6) / 2;
    float btnH = 26;
    fill((mouseX >= sx && mouseX <= sx + btnW && mouseY >= sy && mouseY <= sy + btnH)
         ? color(190, 65, 65) : color(155, 50, 50)); noStroke(); rect(sx, sy, btnW, btnH, 4);
    fill(255); textAlign(CENTER, CENTER); uiText(11); text("Clear All", sx + btnW / 2, sy + btnH / 2);
    float fillBtnX = sx + btnW + 6;
    fill((mouseX >= fillBtnX && mouseX <= fillBtnX + btnW && mouseY >= sy && mouseY <= sy + btnH)
         ? color(50, 160, 55) : color(40, 125, 45)); noStroke(); rect(fillBtnX, sy, btnW, btnH, 4);
    fill(255); textAlign(CENTER, CENTER); uiText(11); text("Fill All", fillBtnX + btnW / 2, sy + btnH / 2);
    sy += btnH + 8;

    // ---- Divider ----
    stroke(200); strokeWeight(1); line(sx, sy + 4, sx + availW, sy + 4); noStroke(); sy += 12;

    // =====================================================================
    // Section 3 — VIEW
    // =====================================================================
    fill(0); textAlign(LEFT, TOP); uiText(12);
    text("VIEW", round(sx), round(sy));
    sy += 18;

    float viewBtnW = (availW - 6) / 2;
    float viewBtnH = 30;
    boolean is3D = !assemblyShowTemplate;
    fill(is3D ? color(40, 120, 200)
              : ((mouseX >= sx && mouseX <= sx + viewBtnW && mouseY >= sy && mouseY <= sy + viewBtnH)
                 ? color(160, 180, 210) : color(120, 140, 170)));
    noStroke(); rect(sx, sy, viewBtnW, viewBtnH, 4);
    fill(255); textAlign(CENTER, CENTER); uiText(11);
    text(is3D ? "3D View \u2713" : "3D View", sx + viewBtnW / 2, sy + viewBtnH / 2);

    float tplBtnX = sx + viewBtnW + 6;
    boolean isTpl = assemblyShowTemplate;
    fill(isTpl ? color(40, 150, 80)
               : ((mouseX >= tplBtnX && mouseX <= tplBtnX + viewBtnW && mouseY >= sy && mouseY <= sy + viewBtnH)
                  ? color(160, 210, 170) : color(120, 160, 130)));
    noStroke(); rect(tplBtnX, sy, viewBtnW, viewBtnH, 4);
    fill(255); textAlign(CENTER, CENTER); uiText(11);
    text(isTpl ? "Template \u2713" : "Template", tplBtnX + viewBtnW / 2, sy + viewBtnH / 2);
    sy += viewBtnH + 6;

    // True Colour toggle (full-width)
    float tcBtnH = 26;
    fill(assemblyTrueColor ? color(180, 100, 20)
                           : ((mouseX >= sx && mouseX <= sx + availW && mouseY >= sy && mouseY <= sy + tcBtnH)
                              ? color(190, 145, 80) : color(140, 100, 50)));
    noStroke(); rect(sx, sy, availW, tcBtnH, 4);
    fill(255); textAlign(CENTER, CENTER); uiText(11);
    text(assemblyTrueColor ? "True Colours \u2713" : "True Colours", sx + availW / 2, sy + tcBtnH / 2);

    popStyle();
  }

  // One layout for drawing and clicking, so the two cannot drift apart. Rects are
  // {x, y, w, h}. Recomputed on every call: the custom rows come and go with the size choice.
  float[][] cutSizeBtns = new float[3][], cutShapeBtns = new float[2][];
  float[] cutWMinus, cutWPlus, cutHMinus, cutHPlus, cutAddBtn;
  float cutWRowY = -1, cutHRowY = -1, cutRadiusY, cutListY;
  final String[] CUT_SIZE_LABELS  = { "16 x 16", "50 x 50", "Custom" };
  final String[] CUT_SHAPE_LABELS = { "Rounded square", "Circle" };

  void layoutCutoutControls() {
    float sx = x + SIDEBAR_PADDING;
    float sy = contentY + SIDEBAR_PADDING + 31 + 12 + 25; // below sub-tabs + header
    float areaWidth = w - 2 * SIDEBAR_PADDING;
    float btnH = 28;

    float bw3 = (areaWidth - 2 * 6) / 3;
    for (int i = 0; i < 3; i++) cutSizeBtns[i] = new float[]{ sx + i * (bw3 + 6), sy, bw3, btnH };
    sy += btnH + 8;
    float bw2 = (areaWidth - 6) / 2;
    for (int i = 0; i < 2; i++) cutShapeBtns[i] = new float[]{ sx + i * (bw2 + 6), sy, bw2, btnH };
    sy += btnH + 10;

    cutWRowY = cutHRowY = -1;
    if (cutoutSizeOption == CUTOUT_OPT_CUSTOM) {
      float stepW = 26, stepH = 24;
      float plusX = sx + areaWidth - stepW;
      float minusX = plusX - 70 - stepW;
      cutWRowY = sy;
      cutWMinus = new float[]{ minusX, sy, stepW, stepH };
      cutWPlus  = new float[]{ plusX,  sy, stepW, stepH };
      sy += stepH + 6;
      cutHRowY = sy;
      cutHMinus = new float[]{ minusX, sy, stepW, stepH };
      cutHPlus  = new float[]{ plusX,  sy, stepW, stepH };
      sy += stepH + 10;
    }
    cutRadiusY = sy;
    sy += 25;
    cutAddBtn = new float[]{ sx, sy, areaWidth, 30 };
    sy += 30 + 15;
    cutListY = sy;
  }

  boolean overRect(float[] r) {
    return r != null && mouseX >= r[0] && mouseX <= r[0] + r[2] && mouseY >= r[1] && mouseY <= r[1] + r[3];
  }

  void drawCutoutButton(float[] r, String label, boolean active) {
    fill(active ? color(50, 150, 50) : (overRect(r) ? color(120, 120, 130) : color(100, 100, 110)));
    noStroke();
    rect(r[0], r[1], r[2], r[3], 4);
    fill(255);
    textAlign(CENTER, CENTER);
    uiText(11);
    text(label, r[0] + r[2] / 2, r[1] + r[3] / 2);
  }

  void drawCutoutStepRow(float rowY, float[] minus, float[] plus, String label, float v) {
    float sx = x + SIDEBAR_PADDING;
    fill(40);
    textAlign(LEFT, CENTER);
    uiText(12);
    text(label, sx, rowY + minus[3] / 2);
    drawCutoutButton(minus, "-", false);
    drawCutoutButton(plus, "+", false);
    fill(0);
    textAlign(CENTER, CENTER);
    uiText(12);
    text(cutoutMM(v) + " mm", (minus[0] + minus[2] + plus[0]) / 2, rowY + minus[3] / 2);
  }

  // ---------------------------------------------------------------------------
  // Cutout Controls (drawn in Print/View tab)
  // ---------------------------------------------------------------------------

  void drawCutoutControls() {
    pushStyle();
    layoutCutoutControls();

    float sx = x + SIDEBAR_PADDING;
    float areaWidth = w - 2 * SIDEBAR_PADDING;

    // Section header
    fill(0);
    textAlign(LEFT, TOP);
    uiText(15);
    text("CUTOUTS", round(sx), round(contentY + SIDEBAR_PADDING + 31 + 12));

    for (int i = 0; i < 3; i++) drawCutoutButton(cutSizeBtns[i], CUT_SIZE_LABELS[i], cutoutSizeOption == i);
    drawCutoutButton(cutShapeBtns[0], CUT_SHAPE_LABELS[0], !cutoutCircle);
    drawCutoutButton(cutShapeBtns[1], CUT_SHAPE_LABELS[1], cutoutCircle);

    if (cutWRowY >= 0) {
      drawCutoutStepRow(cutWRowY, cutWMinus, cutWPlus, "Width", cutoutCustomW);
      drawCutoutStepRow(cutHRowY, cutHMinus, cutHPlus, "Height", cutoutCustomH);
    }

    // Corner radius display
    fill(80);
    textAlign(LEFT, CENTER);
    uiText(11);
    text(cutoutCircle ? "Circle: no corner radius"
                      : "Corner radius: " + nf(cutoutCornerRadius, 0, 1) + " mm", sx, cutRadiusY + 8);

    // Add cutout button
    float[] a = cutAddBtn;
    fill(overRect(a) ? color(60, 180, 60) : color(50, 150, 50));
    noStroke();
    rect(a[0], a[1], a[2], a[3], 4);
    fill(255);
    textAlign(CENTER, CENTER);
    uiText(12);
    text("+ ADD CUTOUT", a[0] + a[2]/2, a[1] + a[3]/2);

    // List of existing cutouts
    float sy = cutListY;
    fill(0);
    textAlign(LEFT, TOP);
    uiText(12);
    text("Placed cutouts: " + cutouts.size()
         + (selectedCutoutIndex >= 0 ? "   (the buttons above change #" + (selectedCutoutIndex + 1) + ")" : ""),
         sx, sy);
    sy += 20;

    // Draw each cutout entry with position info and delete button
    for (int i = 0; i < cutouts.size(); i++) {
      Cutout c = cutouts.get(i);
      float rowH = 26;
      float rowY = sy + i * (rowH + 4);

      // Highlight selected
      if (i == selectedCutoutIndex) {
        fill(220, 230, 255);
        noStroke();
        rect(sx, rowY, areaWidth, rowH, 3);
      }

      // Cutout info
      fill(i == selectedCutoutIndex ? color(0, 60, 180) : color(60));
      textAlign(LEFT, CENTER);
      uiText(10);
      String info = "#" + (i+1) + "  " + c.sizeLabel() + "  X:" + nf(c.x_mm, 0, 1) + "  Y:" + nf(c.y_mm, 0, 1);
      text(info, sx + 4, rowY + rowH/2);

      // Delete button
      float delX = sx + areaWidth - 24;
      float delH = 20;
      float delY = rowY + (rowH - delH) / 2;
      boolean delHover = mouseX >= delX && mouseX <= delX + 24 &&
                         mouseY >= delY && mouseY <= delY + delH;
      fill(delHover ? color(220, 50, 50) : color(180, 60, 60));
      noStroke();
      rect(delX, delY, 24, delH, 3);
      fill(255);
      textAlign(CENTER, CENTER);
      uiText(10);
      text("X", delX + 12, delY + delH/2);
    }

    popStyle();
  }

  // Handle cutout control clicks (called from mousePressed)
  boolean handleCutoutControlClick() {
    if (activeMainTab != MAIN_TAB_PRINT) return false;
    layoutCutoutControls();

    float sx = x + SIDEBAR_PADDING;
    float areaWidth = w - 2 * SIDEBAR_PADDING;

    for (int i = 0; i < 3; i++) {
      if (overRect(cutSizeBtns[i])) {
        cutoutSizeOption = i;
        applyCutoutSettingsToSelected();
        return true;
      }
    }
    for (int i = 0; i < 2; i++) {
      if (overRect(cutShapeBtns[i])) {
        cutoutCircle = (i == 1);
        applyCutoutSettingsToSelected();
        return true;
      }
    }
    if (cutWRowY >= 0) {
      // Half a millimetre a click, 5 with Shift.
      float step = (mouseEvent != null && mouseEvent.isShiftDown()) ? 5 : 0.5;
      boolean hit = true;
      if (overRect(cutWMinus))      cutoutCustomW = max(1, cutoutCustomW - step);
      else if (overRect(cutWPlus))  cutoutCustomW = min(500, cutoutCustomW + step);
      else if (overRect(cutHMinus)) cutoutCustomH = max(1, cutoutCustomH - step);
      else if (overRect(cutHPlus))  cutoutCustomH = min(500, cutoutCustomH + step);
      else hit = false;
      if (hit) {
        applyCutoutSettingsToSelected();
        return true;
      }
    }

    // Check Add button
    if (overRect(cutAddBtn)) {
      // Add cutout centered on the top lid -- on the polygon's own centre, which for an
      // odd or pointy-sided lid is not the middle of its bounding box (getTopLidCenterMM()).
      PVector lidCenter = topLidLocalToPatternMM(new PVector(0, 0));
      float defaultX = lidCenter.x - getActiveCutoutW() / 2.0;
      float defaultY = lidCenter.y - getActiveCutoutH() / 2.0;
      addCutout(defaultX, defaultY);
      syncCutoutPosControls(defaultX, defaultY);
      return true;
    }
    float sy = cutListY + 20; // Skip header

    // Check cutout list entries (select or delete)
    for (int i = 0; i < cutouts.size(); i++) {
      float rowH = 26;
      float rowY = sy + i * (rowH + 4);

      // Check delete button
      float delX = sx + areaWidth - 24;
      float delH = 20;
      float delY2 = rowY + (rowH - delH) / 2;
      if (mouseX >= delX && mouseX <= delX + 24 &&
          mouseY >= delY2 && mouseY <= delY2 + delH) {
        removeCutout(i);
        // Sync position controls to the newly-selected cutout (if any)
        if (selectedCutoutIndex >= 0 && selectedCutoutIndex < cutouts.size()) {
          Cutout sel = cutouts.get(selectedCutoutIndex);
          syncCutoutPosControls(sel.x_mm, sel.y_mm);
        }
        return true;
      }

      // Check row click (select)
      if (mouseX >= sx && mouseX <= sx + areaWidth - 28 &&
          mouseY >= rowY && mouseY <= rowY + rowH) {
        selectedCutoutIndex = i;
        deselectAllCutoutsExcept(i);
        // Sync position controls with the selected cutout
        Cutout sel = cutouts.get(i);
        loadCutoutSettingsFrom(sel);
        syncCutoutPosControls(sel.x_mm, sel.y_mm);
        return true;
      }
    }

    return false;
  }

  // texture upload area functions
  
  // --- Per-panel texture list: one source of geometry for drawing, hit-testing and scrolling.
  float panelScrollY = 0;                 // pixels scrolled, 0 = top
  static final float PANEL_ROW_H   = 35;
  static final float PANEL_ACTION_H = 28;

  // The bordered upload area, as {x, y, w, h}.
  float[] textureAreaRect() {
    float sx = x + SIDEBAR_PADDING;
    float sy = contentY + SIDEBAR_PADDING + 116;   // below solid-fill row (44) + sub-tabs (72)
    float areaW = w - 2 * SIDEBAR_PADDING;
    // Stop above the texture-bleed toggle (contentY + contentHeight - 145), which the old
    // bound of -110 ran underneath.
    float areaH = min(contentHeight - 200, (contentY + contentHeight - 153) - sy - 10);
    return new float[] { sx, sy, areaW, areaH };
  }

  // The Restore / Apply row, as {x, y, w, h} for button i (0 = Restore All, 1 = Apply to All).
  float[] panelActionRect(int i) {
    float[] a = textureAreaRect();
    float gap = 6;
    float bw = (a[2] - 10 - gap) / 2;
    return new float[] { a[0] + 5 + i * (bw + gap), a[1] + 30, bw, PANEL_ACTION_H };
  }

  // The clipped viewport the panel rows scroll inside, as {x, y, w, h}.
  float[] panelListViewport() {
    float[] a = textureAreaRect();
    float top = a[1] + 30 + PANEL_ACTION_H + 10;
    return new float[] { a[0], top, a[2], max(0, (a[1] + a[3] - 10) - top) };
  }

  float panelListContentH() { return max(3, nSides) * PANEL_ROW_H; }

  float panelScrollMax() {
    float[] v = panelListViewport();
    return max(0, panelListContentH() - v[3]);
  }

  // Row i's rectangle in screen space, with the scroll offset applied.
  float[] panelRowRect(int i) {
    float[] v = panelListViewport();
    return new float[] { v[0], v[1] + i * PANEL_ROW_H - panelScrollY, v[2], 24 };
  }

  void drawTextureUploadArea() {
    float[] a = textureAreaRect();
    float sx = a[0], sy = a[1], areaWidth = a[2], areaHeight = a[3];

    pushStyle();

    fill(245);
    stroke(200);
    strokeWeight(1);
    rect(sx, sy, areaWidth, areaHeight, 4);

    fill(100);
    textAlign(CENTER, TOP);
    uiText(11);

    if (activeTextureTab == TEX_TAB_PER_PANEL) {
      text("Upload texture for each panel", sx + areaWidth/2, sy + 10);
      drawPerPanelUploadButtons(sx, sy + 30, areaWidth, areaHeight - 40);
    } else if (activeTextureTab == TEX_TAB_STRIP) {
      text("Upload continuous strip texture", sx + areaWidth/2, sy + 10);
      drawStripUploadButton(sx, sy + 30, areaWidth, areaHeight - 40);
    } else if (activeTextureTab == TEX_TAB_WRAP) {
      text("One image over lids and walls", sx + areaWidth/2, sy + 10);
      drawWrapUploadButton(sx, sy + 30, areaWidth, areaHeight - 40);
    }

    popStyle();
  }

  void drawPerPanelUploadButtons(float sxIgnored, float syIgnored, float awIgnored, float ahIgnored) {
    pushStyle();

    int numPanels = max(3, nSides);

    // Ensure arrays are sized correctly
    if (perPanelEnabled == null || perPanelEnabled.length != numPanels) {
      boolean[] newEnabled = new boolean[numPanels];
      if (perPanelEnabled != null) {
        for (int i = 0; i < min(perPanelEnabled.length, numPanels); i++) {
          newEnabled[i] = perPanelEnabled[i];
        }
      }
      perPanelEnabled = newEnabled;
    }

    // --- Restore All / Apply to All ---
    String[] actLabels = { "Restore All to Default", "Apply to All" };
    color[]  actBase   = { color(160, 60, 60), color(45, 120, 75) };
    color[]  actHover  = { color(180, 70, 70), color(55, 145, 90) };
    boolean canApply = (panelTextureSourceIndex() >= 0);
    for (int i = 0; i < 2; i++) {
      float[] r = panelActionRect(i);
      boolean enabled = (i == 0) || canApply;
      boolean hov = enabled && mouseX >= r[0] && mouseX <= r[0] + r[2] &&
                    mouseY >= r[1] && mouseY <= r[1] + r[3];
      fill(enabled ? (hov ? actHover[i] : actBase[i]) : color(150, 150, 155));
      noStroke();
      rect(r[0], r[1], r[2], r[3], 4);
      fill(enabled ? color(255) : color(205));
      textAlign(CENTER, CENTER);
      uiText(10);
      text(actLabels[i], r[0] + r[2]/2, r[1] + r[3]/2);
    }

    // --- Scrollable panel rows ---
    float[] v = panelListViewport();
    panelScrollY = constrain(panelScrollY, 0, panelScrollMax());
    boolean scrollable = panelScrollMax() > 0;
    float listW = v[2] - (scrollable ? 8 : 0);   // leave a lane for the scrollbar

    clip(v[0], v[1], v[2], v[3]);

    float labelWidth = 72, toggleW = 50, toggleH = 24, spacing = 7;
    for (int i = 0; i < numPanels; i++) {
      float[] r = panelRowRect(i);
      if (r[1] + toggleH < v[1] || r[1] > v[1] + v[3]) continue;   // fully scrolled out

      fill(80);
      textAlign(LEFT, CENTER);
      uiText(11);
      text("Panel " + (i + 1) + ":", r[0], r[1] + toggleH/2);

      float toggleX = r[0] + labelWidth;
      boolean toggleHover = mouseX >= toggleX && mouseX <= toggleX + toggleW &&
                            mouseY >= r[1] && mouseY <= r[1] + toggleH;
      fill(perPanelEnabled[i] ? color(50, 150, 50) : color(150, 150, 150));
      if (toggleHover && !perPanelEnabled[i]) fill(color(170, 170, 170));
      noStroke();
      rect(toggleX, r[1], toggleW, toggleH, 4);
      fill(255);
      textAlign(CENTER, CENTER);
      uiText(10);
      text(perPanelEnabled[i] ? "ON" : "OFF", toggleX + toggleW/2, r[1] + toggleH/2);

      boolean hasTexture = panelTextures != null && i < panelTextures.length && panelTextures[i] != null;
      float uploadX = toggleX + toggleW + spacing;
      float buttonW = listW - (uploadX - r[0]);
      boolean uploadHover = mouseX >= uploadX && mouseX <= uploadX + buttonW &&
                            mouseY >= r[1] && mouseY <= r[1] + toggleH;
      fill(uploadHover ? color(120, 120, 130) : color(100, 100, 110));
      rect(uploadX, r[1], buttonW, toggleH, 4);
      fill(255);
      textAlign(CENTER, CENTER);
      uiText(10);
      text(hasTexture ? "Edit" : "Upload", uploadX + buttonW/2, r[1] + toggleH/2);
    }

    noClip();

    // Scrollbar: only when the list is taller than its viewport, which is roughly 8+ sides.
    if (scrollable) {
      float trackX = v[0] + v[2] - 6;
      fill(225);
      noStroke();
      rect(trackX, v[1], 5, v[3], 2);
      float frac  = v[3] / panelListContentH();
      float thumbH = max(24, v[3] * frac);
      float thumbY = v[1] + (v[3] - thumbH) * (panelScrollY / panelScrollMax());
      fill(150);
      rect(trackX, thumbY, 5, thumbH, 2);
    }

    popStyle();
  }

  void drawStripUploadButton(float sx, float sy, float areaWidth, float areaHeight) {
    float btnWidth = (areaWidth - 2 * SIDEBAR_PADDING - 7) / 2;  // Split into two buttons
    float btnHeight = 44;
    float bx = sx + SIDEBAR_PADDING;
    float by = sy + 20;
    float spacing = 7;
    
    pushStyle();
    
    // Draw Restore to Default button at the top
    float restoreBtnWidth = areaWidth - 2 * SIDEBAR_PADDING;
    float restoreBtnHeight = 28;
    float restoreBtnX = bx;
    float restoreBtnY = by;
    boolean restoreHover = mouseX >= restoreBtnX && mouseX <= restoreBtnX + restoreBtnWidth &&
                           mouseY >= restoreBtnY && mouseY <= restoreBtnY + restoreBtnHeight;
    
    fill(restoreHover ? color(180, 70, 70) : color(160, 60, 60));
    noStroke();
    rect(restoreBtnX, restoreBtnY, restoreBtnWidth, restoreBtnHeight, 4);
    
    fill(255);
    textAlign(CENTER, CENTER);
    uiText(11);
    text("Restore to Default", restoreBtnX + restoreBtnWidth/2, restoreBtnY + restoreBtnHeight/2);
    
    // Adjust Y position for upload/edit button
    by += restoreBtnHeight + 10;
    
    // Combined Upload/Edit button
    boolean hasStripTexture = stripImg != null;
    float fullBtnWidth = areaWidth - 2 * SIDEBAR_PADDING;
    boolean uploadHover = mouseX >= bx && mouseX <= bx + fullBtnWidth &&
                          mouseY >= by && mouseY <= by + btnHeight;
    fill(uploadHover ? color(120, 120, 130) : color(100, 100, 110));
    noStroke();
    rect(bx, by, fullBtnWidth, btnHeight, 4);
    
    fill(255);
    textAlign(CENTER, CENTER);
    uiText(13);
    text(hasStripTexture ? "Edit Strip" : "Upload Strip", bx + fullBtnWidth/2, by + btnHeight/2);
    
    // Show current texture info if loaded
    if (stripImg != null) {
      fill(80);
      uiText(10);
      text(stripImg.width + "x" + stripImg.height + " px", bx + (areaWidth - 2 * SIDEBAR_PADDING)/2, by + btnHeight + 15);
    }
    
    // Click detection moved to mousePressed() method
    
    popStyle();
  }
  
  // Wrap tab. Same two-button layout as the strip tab — mousePressed() below reads the
  // identical geometry, so the two must be kept in step.
  void drawWrapUploadButton(float sx, float sy, float areaWidth, float areaHeight) {
    float btnHeight = 44;
    float bx = sx + SIDEBAR_PADDING;
    float by = sy + 20;

    pushStyle();

    // Restore to Default
    float fullBtnWidth = areaWidth - 2 * SIDEBAR_PADDING;
    float restoreBtnHeight = 28;
    boolean restoreHover = mouseX >= bx && mouseX <= bx + fullBtnWidth &&
                           mouseY >= by && mouseY <= by + restoreBtnHeight;
    fill(restoreHover ? color(180, 70, 70) : color(160, 60, 60));
    noStroke();
    rect(bx, by, fullBtnWidth, restoreBtnHeight, 4);
    fill(255);
    textAlign(CENTER, CENTER);
    uiText(11);
    text("Restore to Default", bx + fullBtnWidth/2, by + restoreBtnHeight/2);

    by += restoreBtnHeight + 10;

    // Combined Upload/Edit
    boolean hasWrap = wrapImg != null;
    boolean uploadHover = mouseX >= bx && mouseX <= bx + fullBtnWidth &&
                          mouseY >= by && mouseY <= by + btnHeight;
    fill(uploadHover ? color(120, 120, 130) : color(100, 100, 110));
    noStroke();
    rect(bx, by, fullBtnWidth, btnHeight, 4);
    fill(255);
    textAlign(CENTER, CENTER);
    uiText(13);
    text(hasWrap ? "Edit Wrap" : "Upload Wrap", bx + fullBtnWidth/2, by + btnHeight/2);

    by += btnHeight + 6;

    // The ideal source aspect, so artwork can be prepared at the right shape rather than
    // discovered to be stretched after printing.
    String reason = wrapUnavailableReason();
    textAlign(CENTER, TOP);
    if (reason.length() > 0) {
      fill(170, 60, 60);
      uiText(10);
      text(reason + " cannot be wrapped", bx + fullBtnWidth/2, by + 4);
      fill(120);
      text("Use Strip or Per Panel instead", bx + fullBtnWidth/2, by + 18);
    } else {
      fill(80);
      uiText(10);
      if (hasWrap) {
        text(wrapImg.width + "x" + wrapImg.height + " px", bx + fullBtnWidth/2, by + 4);
      }
      fill(120);
      text("Best fit " + nf(wrapIdealAspect(), 0, 2) + " : 1  (around : over)",
           bx + fullBtnWidth/2, by + (hasWrap ? 18 : 4));
      drawWrapStackToggle();
    }

    popStyle();
  }

  // Below the Best fit lines. Null when the selected shape has no matching neighbour, which
  // keeps the tab exactly as it was for a shape on its own.
  float[] wrapStackToggleRect() {
    if (wrapStackJoints(selectedShapeIdx).isEmpty()) return null;
    float[] a = textureAreaRect();
    return new float[] { a[0] + SIDEBAR_PADDING, a[1] + 172, a[2] - 2 * SIDEBAR_PADDING, 26 };
  }

  void drawWrapStackToggle() {
    float[] r = wrapStackToggleRect();
    if (r == null) return;
    boolean on = wrapStackOn(selectedShapeIdx);
    boolean hover = mouseX >= r[0] && mouseX <= r[0] + r[2] && mouseY >= r[1] && mouseY <= r[1] + r[3];
    fill(on ? color(50, 150, 50) : (hover ? color(170, 170, 170) : color(150, 150, 150)));
    noStroke();
    rect(r[0], r[1], r[2], r[3], 4);
    fill(255);
    textAlign(CENTER, CENTER);
    uiText(10);
    text("Wrap across connected shapes: " + (on ? "ON" : "OFF"), r[0] + r[2]/2, r[1] + r[3]/2);

    String problem = wrapStackProblem(selectedShapeIdx);
    if (problem.length() > 0) {
      fill(170, 60, 60);
      textAlign(CENTER, TOP);
      text(problem, r[0] + r[2]/2, r[1] + r[3] + 4);
    }
  }

  void drawTextureBleedToggle() {
    float sx = x + SIDEBAR_PADDING;
    float sy = contentY + contentHeight - 145; // Position above lid controls
    float areaWidth = w - 2 * SIDEBAR_PADDING;
    float toggleW = 55;
    float toggleH = 24;
    
    pushStyle();
    
    // Toggle button
    float toggleX = sx;
    boolean hov = mouseX >= toggleX && mouseX <= toggleX + toggleW &&
                  mouseY >= sy && mouseY <= sy + toggleH;
    fill(textureBleed ? color(100, 180, 100) : (hov ? color(180) : color(200)));
    stroke(160);
    strokeWeight(1);
    rect(toggleX, sy, toggleW, toggleH, 4);
    fill(textureBleed ? 255 : 60);
    textAlign(CENTER, CENTER);
    uiText(11);
    text(textureBleed ? "ON" : "OFF", toggleX + toggleW/2, sy + toggleH/2);
    
    // Label
    fill(80);
    textAlign(LEFT, CENTER);
    uiText(12);
    text("Texture bleed (" + nf(textureBleedMM, 0, 0) + "mm)", toggleX + toggleW + 8, sy + toggleH/2);

    // Light gray cut lines, on the same row: how the lines are printed, so it sits with the
    // printed look. Flips tLightGrayCutLines, whose handler stores it on the shape.
    float[] lg = lightGrayToggleRect();
    boolean lgOn = uiLightGrayCutLines;
    boolean lgHov = mouseX >= lg[0] && mouseX <= lg[0] + lg[2] && mouseY >= lg[1] && mouseY <= lg[1] + lg[3];
    fill(lgOn ? color(100, 180, 100) : (lgHov ? color(180) : color(200)));
    stroke(160);
    strokeWeight(1);
    rect(lg[0], lg[1], lg[2], lg[3], 4);
    fill(lgOn ? 255 : 60);
    textAlign(CENTER, CENTER);
    uiText(11);
    text(lgOn ? "ON" : "OFF", lg[0] + lg[2]/2, lg[1] + lg[3]/2);
    fill(80);
    textAlign(LEFT, CENTER);
    uiText(12);
    text("Light gray cut lines", lg[0] + lg[2] + 8, lg[1] + lg[3]/2);

    popStyle();
  }

  // The Light gray cut lines switch: right half of the Texture bleed row.
  float[] lightGrayToggleRect() {
    return new float[] { x + SIDEBAR_PADDING + (w - 2 * SIDEBAR_PADDING) / 2,
                         contentY + contentHeight - 145, 55, 24 };
  }
  
  void drawLidTextureControls() {
    float sx = x + SIDEBAR_PADDING;
    float sy = contentY + contentHeight - 110; // Position at bottom of content area
    float areaWidth = w - 2 * SIDEBAR_PADDING;
    float areaHeight = 100; // Height to contain both lid rows + padding
    
    pushStyle();
    
    // Draw background box for lid section
    fill(245);
    stroke(200);
    strokeWeight(1);
    rect(sx, sy, areaWidth, areaHeight, 4);
    
    // Section header with spacing
    fill(80);
    textAlign(LEFT, TOP);
    uiText(15);
    text("LID TEXTURES", round(sx + 5), round(sy + 5));
    
    sy += 25;
    
    // Top lid row
    drawLidRow("Top Lid", sx + 5, sy, areaWidth - 10, true);
    
    sy += 35;
    
    // Bottom lid row
    drawLidRow("Bottom Lid", sx + 5, sy, areaWidth - 10, false);
    
    popStyle();
  }
  
  void drawLidRow(String label, float sx, float sy, float areaWidth, boolean isTop) {
    pushStyle();
    
    // Label
    fill(60);
    textAlign(LEFT, CENTER);
    uiText(11);
    text(label, sx, sy + 15);
    
    // Toggle button
    float toggleX = sx + 77;
    float toggleW = 55;
    float toggleH = 26;
    boolean toggleState = isTop ? topLidEnabled : bottomLidEnabled;
    boolean toggleHover = mouseX >= toggleX && mouseX <= toggleX + toggleW &&
                          mouseY >= sy && mouseY <= sy + toggleH;
    
    fill(toggleState ? color(50, 150, 50) : color(150, 150, 150));
    if (toggleHover && !toggleState) fill(color(170, 170, 170));
    noStroke();
    rect(toggleX, sy, toggleW, toggleH, 4);
    
    fill(255);
    textAlign(CENTER, CENTER);
    uiText(11);
    text(toggleState ? "ON" : "OFF", toggleX + toggleW/2, sy + toggleH/2);
    
    // Handle toggle click (stored for mousePressed event handler)
    // Click detection moved to mousePressed() to avoid continuous triggering
    
    // Check if texture is loaded
    PImage lidImg = isTop ? lidImgTop : lidImgBot;
    boolean hasTexture = lidImg != null;
    
    // Combined Upload/Edit button (full width)
    float uploadX = toggleX + toggleW + 11;
    float buttonW = areaWidth - (uploadX - sx);
    float uploadH = 26;
    boolean uploadHover = mouseX >= uploadX && mouseX <= uploadX + buttonW &&
                          mouseY >= sy && mouseY <= sy + uploadH;
    
    fill(uploadHover ? color(120, 120, 130) : color(100, 100, 110));
    rect(uploadX, sy, buttonW, uploadH, 4);
    
    fill(255);
    textAlign(CENTER, CENTER);
    uiText(10);
    text(hasTexture ? "Edit" : "Upload", uploadX + buttonW/2, sy + uploadH/2);
    
    // Show image info if loaded
    if (lidImg != null) {
      fill(80);
      uiText(9);
      text(lidImg.width + "x" + lidImg.height, uploadX + (areaWidth - (uploadX - sx))/2, sy + uploadH + 10);
    }
    
    // Handle upload/edit click (stored for mousePressed event handler)
    // Click detection moved to mousePressed() to avoid continuous triggering
    
    popStyle();
  }
  
  // Helper function to draw a custom toggle
  void drawCustomToggle(float sx, float sy, String label, boolean state, String id) {
    pushStyle();
    
    // Label
    fill(60);
    textAlign(LEFT, CENTER);
    uiText(11);
    text(label, sx, sy + 15);
    
    // Toggle button
    float toggleX = sx + w - SIDEBAR_PADDING - 65; // Right-aligned
    float toggleW = 55;
    float toggleH = 26;
    boolean toggleHover = mouseX >= toggleX && mouseX <= toggleX + toggleW &&
                          mouseY >= sy && mouseY <= sy + toggleH;
    
    fill(state ? color(50, 150, 50) : color(150, 150, 150));
    if (toggleHover && !state) fill(color(170, 170, 170));
    noStroke();
    rect(toggleX, sy, toggleW, toggleH, 4);
    
    fill(255);
    textAlign(CENTER, CENTER);
    uiText(11);
    text(state ? "ON" : "OFF", toggleX + toggleW/2, sy + toggleH/2);
    
    popStyle();
  }
  
  // Mouse event handling
  
  boolean mousePressed() {
    // Check if click is within sidebar area
    if (mouseX < x || mouseX > x + w || mouseY < y || mouseY > y + h) {
      return false;
    }
    
    // Check main tab buttons
    for (SidebarButton tab : mainTabs) {
      if (tab.isMouseOver()) {
        handleMainTabClick(tab.id);
        return true;
      }
    }

    // Frame tab: every control on it is hand-drawn, so it does its own hit-testing against
    // the same row list it drew from. See FrameSidebar.pde.
    if (activeMainTab == MAIN_TAB_FRAME) {
      return handleFrameTabClick();
    }

    // Check Add / Remove shape buttons and the header actions on the Shape tab
    if (activeMainTab == MAIN_TAB_SHAPE) {
      float[] addR = shapeCounterBtnRect(0);
      if (mouseX >= addR[0] && mouseX <= addR[0] + addR[2] &&
          mouseY >= addR[1] && mouseY <= addR[1] + addR[3]) {
        addShape();
        return true;
      }
      float[] remR = shapeCounterBtnRect(1);
      if (shapes != null && shapes.size() > 1 &&
          mouseX >= remR[0] && mouseX <= remR[0] + remR[2] &&
          mouseY >= remR[1] && mouseY <= remR[1] + remR[3]) {
        removeShape();
        return true;
      }
      float[] resetR = shapeActionBtnRect(0);
      if (mouseX >= resetR[0] && mouseX <= resetR[0] + resetR[2] &&
          mouseY >= resetR[1] && mouseY <= resetR[1] + resetR[3]) {
        resetShapeToDefault();
        return true;
      }
      float[] jsonR = shapeActionBtnRect(1);
      if (!workshopMode && mouseX >= jsonR[0] && mouseX <= jsonR[0] + jsonR[2] &&
          mouseY >= jsonR[1] && mouseY <= jsonR[1] + jsonR[3]) {
        loadJSONShapes();
        return true;
      }
      // "Advanced options" disclosure header
      float[] advR = advancedHeaderRect();
      if (mouseX >= advR[0] && mouseX <= advR[0] + advR[2] &&
          mouseY >= advR[1] && mouseY <= advR[1] + advR[3]) {
        advancedOpen = !advancedOpen;
        updateSidebarControlsVisibility();
        layoutSecondaryToggles();
        return true;
      }
      // TAB LENGTH preset buttons (5 / 10 / 15 mm) — must match drawTabLengthButtons()
      float tlBtnY = tabLengthRowY() + 18;
      float tlBtnH = 26;
      float tlGap  = 6;
      float tlBtnW = (w - 2 * SIDEBAR_PADDING - 2 * tlGap) / 3;
      for (int i = 0; i < TAB_LEN_PRESETS.length; i++) {
        float bx = x + SIDEBAR_PADDING + i * (tlBtnW + tlGap);
        if (mouseX >= bx && mouseX <= bx + tlBtnW &&
            mouseY >= tlBtnY && mouseY <= tlBtnY + tlBtnH) {
          tabDepth = TAB_LEN_PRESETS[i];
          if (sTabDepth != null) sTabDepth.setValue(tabDepth);  // keep hidden slider in sync
          setParams(false);
          if (shapes != null && selectedShapeIdx < shapes.size()) saveGlobalsTo(shapes.get(selectedShapeIdx));
          redraw();
          return true;
        }
      }

      // Kresling haptic selector buttons — must match drawKreslingHapticUI()
      if (kreslingMode) {
        float khX0 = x + SIDEBAR_PADDING;
        float khFullW = w - 2 * SIDEBAR_PADDING;
        float khUiY = kreslingHapticUIY();
        float khBtnH = 24, khGap = 5;
        float khBtnY = khUiY + 16;
        float khBW = (khFullW - 2 * khGap) / 3;
        for (int i = 0; i < 3; i++) {
          float bx = khX0 + i * (khBW + khGap);
          if (mouseX >= bx && mouseX <= bx + khBW && mouseY >= khBtnY && mouseY <= khBtnY + khBtnH) {
            kreslingTargetType = i;
            redraw();
            return true;
          }
        }
        float khGenY = khBtnY + khBtnH + 8;
        float khGW = (khFullW - khGap) / 2;
        if (mouseX >= khX0 && mouseX <= khX0 + khGW && mouseY >= khGenY && mouseY <= khGenY + khBtnH) {
          kreslingGenerateAndApply();   // Generate
          return true;
        }
        float khRx = khX0 + khGW + khGap;
        if (mouseX >= khRx && mouseX <= khRx + khGW && mouseY >= khGenY && mouseY <= khGenY + khBtnH) {
          kreslingCheckCurrent();   // Check current settings (no change)
          return true;
        }
      }
    }
    
    // Check print sub-tab buttons and page size buttons (Print tab)
    if (activeMainTab == MAIN_TAB_PRINT) {
      // Print sub-tab buttons
      float ptSx = x + SIDEBAR_PADDING;
      float ptSy = contentY + SIDEBAR_PADDING;
      float ptTabWidth = printSubTabWidth();
      float ptTabHeight = 31;
      for (int i = 0; i < printTabCount(); i++) {
        float tx = ptSx + i * (ptTabWidth + SIDEBAR_PADDING/2);
        if (mouseX >= tx && mouseX <= tx + ptTabWidth &&
            mouseY >= ptSy && mouseY <= ptSy + ptTabHeight) {
          activePrintTab = i;
          updateSidebarControlsVisibility();
          redraw();
          return true;
        }
      }
      
      // Page size buttons (only on Placement sub-tab; hidden in workshop mode)
      if (activePrintTab == 0 && !workshopMode) {
        float psSy = contentY + SIDEBAR_PADDING + ptTabHeight + 12 + 22;  // after sub-tabs + gap + label
        float psBtnW = (w - 2 * SIDEBAR_PADDING - 3 * 6) / 4;
        float psBtnH = 30;
        float psSx = x + SIDEBAR_PADDING;
        for (int i = 0; i < PAGE_SIZE_NAMES.length; i++) {
          float bx = psSx + i * (psBtnW + 6);
          if (mouseX >= bx && mouseX <= bx + psBtnW &&
              mouseY >= psSy && mouseY <= psSy + psBtnH) {
            applyPageSize(i);
            return true;
          }
        }
      }
      // Check cutout controls (only on Cutouts sub-tab)
      if (activePrintTab == 1) {
        if (handleCutoutControlClick()) {
          return true;
        }
      }
    }

    // Assembly tab click handling
    if (activeMainTab == MAIN_TAB_ASSEM) {
      if (activeAssembly == null) return true;
      float sx      = x + SIDEBAR_PADDING;
      float availW2 = w - 2 * SIDEBAR_PADDING;
      float sy      = contentY + SIDEBAR_PADDING;
      final int ROW_H = 28;
      final int BTN   = 22;
      int shapeCount2 = (shapes != null) ? shapes.size() : 0;

      // ---- Section 1: SHAPE PALETTE ----
      sy += 18; // title
      if (shapeCount2 == 0) {
        sy += 36;
      } else {
        int maxVisible2 = min(shapeCount2, 5);
        float listY2 = sy;
        for (int i = 0; i < maxVisible2; i++) {
          float rowY = listY2 + i * ROW_H;
          if (mouseX >= sx && mouseX <= sx + availW2 &&
              mouseY >= rowY && mouseY <= rowY + ROW_H) {
            activeAssembly.paintShapeIdx = i;
            activeAssembly.cellSizeMM = shapes.get(i).uiTopW;
            return true;
          }
        }
        sy = listY2 + maxVisible2 * ROW_H + 4;
        // Erase row
        if (mouseX >= sx && mouseX <= sx + availW2 &&
            mouseY >= sy && mouseY <= sy + ROW_H - 2) {
          activeAssembly.paintShapeIdx = -1;
          return true;
        }
        sy += ROW_H + 4;
      }

      // ---- Divider + Section 2: GRID ----
      sy += 12 + 18; // divider + title

      // W/H +/-
      float bxW = sx + 18;
      if (mouseX >= bxW && mouseX <= bxW + BTN && mouseY >= sy && mouseY <= sy + BTN) {
        activeAssembly.resizeGrid(max(1, activeAssembly.gridW - 1), activeAssembly.gridH); return true;
      }
      float pxW = bxW + BTN + 28;
      if (mouseX >= pxW && mouseX <= pxW + BTN && mouseY >= sy && mouseY <= sy + BTN) {
        activeAssembly.resizeGrid(min(16, activeAssembly.gridW + 1), activeAssembly.gridH); return true;
      }
      float hStart = sx + 110;
      float bxH = hStart + 18;
      if (mouseX >= bxH && mouseX <= bxH + BTN && mouseY >= sy && mouseY <= sy + BTN) {
        activeAssembly.resizeGrid(activeAssembly.gridW, max(1, activeAssembly.gridH - 1)); return true;
      }
      float pxH = bxH + BTN + 28;
      if (mouseX >= pxH && mouseX <= pxH + BTN && mouseY >= sy && mouseY <= sy + BTN) {
        activeAssembly.resizeGrid(activeAssembly.gridW, min(16, activeAssembly.gridH + 1)); return true;
      }
      sy += 30;

      // Grid cells
      int dispCols = min(activeAssembly.gridW, 12);
      int dispRows = min(activeAssembly.gridH, 8);
      float cellPx = min(30.0, (availW2 - (dispCols - 1) * 2.0) / dispCols);
      for (int r = 0; r < dispRows; r++) {
        for (int c = 0; c < dispCols; c++) {
          float cellX = sx + c * (cellPx + 2);
          float cellY = sy + r * (cellPx + 2);
          if (mouseX >= cellX && mouseX <= cellX + cellPx &&
              mouseY >= cellY && mouseY <= cellY + cellPx) {
            int cur = activeAssembly.shapeGrid[r][c];
            if (activeAssembly.paintShapeIdx < 0) {
              activeAssembly.shapeGrid[r][c] = -1;
            } else {
              activeAssembly.shapeGrid[r][c] =
                (cur == activeAssembly.paintShapeIdx) ? -1 : activeAssembly.paintShapeIdx;
            }
            // Sync cellSizeMM from paint shape if not yet set
            if (activeAssembly.paintShapeIdx >= 0 && shapes != null &&
                activeAssembly.paintShapeIdx < shapes.size())
              activeAssembly.cellSizeMM = shapes.get(activeAssembly.paintShapeIdx).uiTopW;
            return true;
          }
        }
      }
      sy += dispRows * (cellPx + 2) + 6;

      // Clear / Fill buttons
      float btnW = (availW2 - 6) / 2;
      float btnH = 26;
      if (mouseX >= sx && mouseX <= sx + btnW && mouseY >= sy && mouseY <= sy + btnH) {
        activeAssembly.clearAll(); return true;
      }
      float fillBtnX = sx + btnW + 6;
      if (mouseX >= fillBtnX && mouseX <= fillBtnX + btnW &&
          mouseY >= sy && mouseY <= sy + btnH) {
        activeAssembly.fillAll(); return true;
      }
      sy += btnH + 8;

      // ---- Divider + Section 3: VIEW ----
      sy += 12 + 18; // divider + title
      float viewBtnW = (availW2 - 6) / 2;
      float viewBtnH = 30;
      if (mouseX >= sx && mouseX <= sx + viewBtnW &&
          mouseY >= sy && mouseY <= sy + viewBtnH) {
        assemblyShowTemplate = false;
        view3DMode = true;
        return true;
      }
      float tplBtnX = sx + viewBtnW + 6;
      if (mouseX >= tplBtnX && mouseX <= tplBtnX + viewBtnW &&
          mouseY >= sy && mouseY <= sy + viewBtnH) {
        assemblyShowTemplate = true;
        view3DMode = false;
        return true;
      }
      sy += viewBtnH + 6;

      // True Colour toggle
      float tcBtnH = 26;
      if (mouseX >= sx && mouseX <= sx + availW2 &&
          mouseY >= sy && mouseY <= sy + tcBtnH) {
        assemblyTrueColor = !assemblyTrueColor;
        return true;
      }

      return true; // consume all assembly tab clicks
    }

    // Only check content buttons if in texture tab
    if (activeMainTab != MAIN_TAB_TEXTURE) {
      return false;
    }
    
    // Check texture sub-tab buttons
    for (SidebarButton btn : buttons) {
      if (btn.isMouseOver() && btn.enabled) {
        handleTextureTabClick(btn.id);
        return true;
      }
    }
    
    // Check solid-fill swatch row
    {
      final int SW_SIZE = 22;
      final int SW_GAP  = 4;
      float swRowY = contentY + SIDEBAR_PADDING + 16;
      if (mouseY >= swRowY && mouseY <= swRowY + SW_SIZE) {
        for (int _i = 0; _i < 9; _i++) {
          float swX = x + SIDEBAR_PADDING + _i * (SW_SIZE + SW_GAP);
          if (mouseX >= swX && mouseX <= swX + SW_SIZE) {
            ShapeSpec _sel = (shapes != null && shapes.size() > 0) ? shapes.get(selectedShapeIdx) : null;
            if (_sel != null) {
              if (_i == 8) {
                // "none" swatch — clear fill
                _sel.fillColorEnabled = false;
                fillColorEnabled = false;
              } else {
                _sel.shapeColor    = SWATCH_PALETTE[_i];
                _sel.fillColorEnabled = true;
                shapeColor        = SWATCH_PALETTE[_i];
                fillColorEnabled  = true;
              }
              saveGlobalsTo(_sel);
              redraw();
            }
            return true;
          }
        }
      }
    }
    
    // Tracking has only ControlP5 widgets, which handle their own clicks.
    if (activeTextureTab == TEX_TAB_TRACKING) return true;

    // Check texture upload area buttons (per-panel and strip)
    float sx = x + SIDEBAR_PADDING;
    float sy = contentY + SIDEBAR_PADDING + 116; // Must match drawTextureUploadArea()
    float areaWidth = w - 2 * SIDEBAR_PADDING;
    
    // Check per-panel actions and rows. All geometry comes from the shared helpers, so this
    // cannot drift away from what drawPerPanelUploadButtons() painted.
    if (activeTextureTab == TEX_TAB_PER_PANEL) {
      float[] restoreR = panelActionRect(0);
      if (mouseX >= restoreR[0] && mouseX <= restoreR[0] + restoreR[2] &&
          mouseY >= restoreR[1] && mouseY <= restoreR[1] + restoreR[3]) {
        restorePerPanelTexturesToDefault();
        return true;
      }
      float[] applyR = panelActionRect(1);
      if (mouseX >= applyR[0] && mouseX <= applyR[0] + applyR[2] &&
          mouseY >= applyR[1] && mouseY <= applyR[1] + applyR[3]) {
        applyPanelTextureToAll();
        return true;
      }

      float[] v = panelListViewport();
      boolean inList = mouseY >= v[1] && mouseY <= v[1] + v[3];
      if (inList) {
        int numPanels = max(3, nSides);
        boolean scrollable = panelScrollMax() > 0;
        float listW = v[2] - (scrollable ? 8 : 0);
        float labelWidth = 72, toggleW = 50, toggleH = 24, spacing = 7;

        for (int i = 0; i < numPanels; i++) {
          float[] r = panelRowRect(i);
          if (mouseY < r[1] || mouseY > r[1] + toggleH) continue;

          float toggleX = r[0] + labelWidth;
          if (mouseX >= toggleX && mouseX <= toggleX + toggleW) {
            perPanelEnabled[i] = !perPanelEnabled[i];
            saveGlobalsTo(shapes != null && shapes.size() > 0 ? shapes.get(selectedShapeIdx) : null);
            return true;
          }
          float uploadX = toggleX + toggleW + spacing;
          float buttonW = listW - (uploadX - r[0]);
          if (mouseX >= uploadX && mouseX <= uploadX + buttonW) {
            boolean hasTexture = panelTextures != null && i < panelTextures.length && panelTextures[i] != null;
            if (hasTexture) editPanelTexture(i);
            else            selectPanelTexture(i);
            return true;
          }
        }
        return true;   // swallow clicks inside the list so they don't fall through
      }
    }

    // Check wrap upload and edit buttons — geometry mirrors drawWrapUploadButton()
    if (activeTextureTab == TEX_TAB_WRAP) {
      float bx = sx + SIDEBAR_PADDING;
      float by = sy + 50;
      float fullBtnWidth = areaWidth - 2 * SIDEBAR_PADDING;
      float restoreBtnHeight = 28;
      float btnHeight = 44;

      if (mouseX >= bx && mouseX <= bx + fullBtnWidth &&
          mouseY >= by && mouseY <= by + restoreBtnHeight) {
        restoreWrapTextureToDefault();
        return true;
      }

      by += restoreBtnHeight + 10;

      if (mouseX >= bx && mouseX <= bx + fullBtnWidth &&
          mouseY >= by && mouseY <= by + btnHeight) {
        if (wrapImg != null) editWrapTexture(); else selectWrapTexture();
        return true;
      }

      float[] stackR = wrapStackToggleRect();
      if (stackR != null && wrapUnavailableReason().length() == 0 &&
          mouseX >= stackR[0] && mouseX <= stackR[0] + stackR[2] &&
          mouseY >= stackR[1] && mouseY <= stackR[1] + stackR[3]) {
        setWrapAcrossStack(!wrapStackOn(selectedShapeIdx));
        return true;
      }
    }

    // Check strip upload and edit buttons
    if (activeTextureTab == TEX_TAB_STRIP) {
      float bx = sx + SIDEBAR_PADDING;
      float by = sy + 50;
      float btnWidth = (areaWidth - 2 * SIDEBAR_PADDING - 7) / 2;
      float btnHeight = 44;
      float spacing = 7;
      
      // Check Restore to Default button
      float restoreBtnWidth = areaWidth - 2 * SIDEBAR_PADDING;
      float restoreBtnHeight = 28;
      float restoreBtnX = bx;
      float restoreBtnY = by;
      if (mouseX >= restoreBtnX && mouseX <= restoreBtnX + restoreBtnWidth &&
          mouseY >= restoreBtnY && mouseY <= restoreBtnY + restoreBtnHeight) {
        restoreStripTextureToDefault();
        return true;
      }
      
      // Adjust Y for upload/edit button
      by += restoreBtnHeight + 10;
      
      // Combined Upload/Edit button
      float fullBtnWidth = areaWidth - 2 * SIDEBAR_PADDING;
      if (mouseX >= bx && mouseX <= bx + fullBtnWidth &&
          mouseY >= by && mouseY <= by + btnHeight) {
        boolean hasStripTexture = stripImg != null;
        if (hasStripTexture) {
          editStripTexture();
        } else {
          selectStripTexture();
        }
        return true;
      }
    }
    
    // Check texture bleed toggle
    {
      float bleedSy = contentY + contentHeight - 145;
      float bleedToggleW = 55;
      float bleedToggleH = 24;
      float bleedToggleX = x + SIDEBAR_PADDING;
      if (mouseX >= bleedToggleX && mouseX <= bleedToggleX + bleedToggleW &&
          mouseY >= bleedSy && mouseY <= bleedSy + bleedToggleH) {
        textureBleed = !textureBleed;
        saveGlobalsTo(shapes != null && shapes.size() > 0 ? shapes.get(selectedShapeIdx) : null);
        return true;
      }
      float[] lg = lightGrayToggleRect();
      if (tLightGrayCutLines != null &&
          mouseX >= lg[0] && mouseX <= lg[0] + lg[2] && mouseY >= lg[1] && mouseY <= lg[1] + lg[3]) {
        tLightGrayCutLines.setValue(uiLightGrayCutLines ? 0 : 1);   // its handler stores it
        return true;
      }
    }
    
    // Check lid texture controls
    if (checkLidTextureClick()) return true;
    
    return true; // Consumed the click (within sidebar bounds)
  }
  
  boolean checkLidTextureClick() {
    float sx = x + SIDEBAR_PADDING;
    float sy = contentY + contentHeight - 110; // Match drawLidTextureControls()
    float areaWidth = w - 2 * SIDEBAR_PADDING;
    
    sy += 25; // Account for header spacing (matches drawLidTextureControls)
    sx += 5; // Account for padding (matches drawLidRow)
    
    // Top lid toggle
    float toggleX = sx + 77;
    float toggleW = 55;
    float toggleH = 26;
    if (mouseX >= toggleX && mouseX <= toggleX + toggleW &&
        mouseY >= sy && mouseY <= sy + toggleH) {
      topLidEnabled = !topLidEnabled;
      saveGlobalsTo(shapes != null && shapes.size() > 0 ? shapes.get(selectedShapeIdx) : null);
      return true;
    }
    
    // Top lid upload and edit buttons
    float uploadX = toggleX + toggleW + 11;
    float buttonW = areaWidth - 10 - (uploadX - sx);
    
    // Top lid combined upload/edit button
    if (mouseX >= uploadX && mouseX <= uploadX + buttonW &&
        mouseY >= sy && mouseY <= sy + toggleH) {
      boolean hasTexture = lidImgTop != null;
      if (hasTexture) {
        editLidTexture(true);
      } else {
        selectLidTexture(true);
      }
      return true;
    }
    
    sy += 35; // Move to bottom lid row (matches drawLidTextureControls)
    
    // Bottom lid toggle
    if (mouseX >= toggleX && mouseX <= toggleX + toggleW &&
        mouseY >= sy && mouseY <= sy + toggleH) {
      bottomLidEnabled = !bottomLidEnabled;
      saveGlobalsTo(shapes != null && shapes.size() > 0 ? shapes.get(selectedShapeIdx) : null);
      return true;
    }
    
    // Bottom lid combined upload/edit button
    if (mouseX >= uploadX && mouseX <= uploadX + buttonW &&
        mouseY >= sy && mouseY <= sy + toggleH) {
      boolean hasTexture = lidImgBot != null;
      if (hasTexture) {
        editLidTexture(false);
      } else {
        selectLidTexture(false);
      }
      return true;
    }
    return false;
  }
  
  void mouseMoved() {
    // Update main tab hover states
    for (SidebarButton tab : mainTabs) {
      tab.hover = tab.isMouseOver();
    }
    
    // Update button hover states
    for (SidebarButton btn : buttons) {
      btn.hover = btn.isMouseOver() && btn.enabled;
    }
  }
  
  void handleMainTabClick(String id) {
    if (id.startsWith("main_tab_")) {
      int tabIndex = int(id.charAt(9)) - '0';
      activeMainTab = tabIndex;
      
      // Update main tab button states
      for (SidebarButton tab : mainTabs) {
        if (tab.id.startsWith("main_tab_")) {
          int btnIndex = int(tab.id.charAt(9)) - '0';
          tab.setActive(btnIndex == activeMainTab);
        }
      }
      
      // Update control visibility based on active tab
      updateSidebarControlsVisibility();
      
      redraw();
    }
  }
  
  void handleTextureTabClick(String id) {
    // Texture sub-tab selection
    if (id.startsWith("texture_tab_")) {
      int tabIndex = int(id.charAt(12)) - '0';
      activeTextureTab = tabIndex;
      
      // Map tab index to texture mode constant
      // Tab 0 = Per-Panel (TEX_PER_PANEL = 1)
      // Tab 1 = Strip (TEX_STRIP_BENT = 2)
      // Tab 2 = Wrap (TEX_WRAP_FULL = 3)
      if (tabIndex == TEX_TAB_PER_PANEL) {
        sideTextureMode = TEX_PER_PANEL;
        uiTextureMode = TEX_PER_PANEL;
      } else if (tabIndex == TEX_TAB_STRIP) {
        sideTextureMode = TEX_STRIP_BENT;
        uiTextureMode = TEX_STRIP_BENT;
      } else if (tabIndex == TEX_TAB_WRAP) {
        sideTextureMode = TEX_WRAP_FULL;
        uiTextureMode = TEX_WRAP_FULL;
        enableLidsForWrap();
      }
      // Tab 3 = Tracking, which is not a texture mode and leaves sideTextureMode alone.
      // The selection is per-shape state, so it has to be written back: loadGlobalsFrom()
      // restores activeTextureTab from the ShapeSpec while drawing, and would otherwise undo
      // this on the next frame. Tabs 0 and 1 got away with it because update() re-derives
      // them from sideTextureMode, which was already being saved. Tracking has no such
      // backing value.
      if (shapes != null && shapes.size() > 0) saveGlobalsTo(shapes.get(selectedShapeIdx));
      updateSidebarControlsVisibility();

      // Update tab button states
      for (SidebarButton btn : buttons) {
        if (btn.id.startsWith("texture_tab_")) {
          int btnIndex = int(btn.id.charAt(12)) - '0';
          btn.setActive(btnIndex == activeTextureTab);
        }
      }
      
      // Sync with UI slider if it exists
      if (sTextureMode != null) {
        sTextureMode.setValue(uiTextureMode);
      }
      
      // Persist the change so loadGlobalsFrom() doesn't revert it next frame
      saveGlobalsTo(shapes != null && shapes.size() > 0 ? shapes.get(selectedShapeIdx) : null);
      
      redraw();
      return;
    }
  }
  
  // Restore per-panel textures to default (clear all)
  // Scrolls the per-panel list when the pointer is inside it. Returns true when the event was
  // consumed, so the caller knows not to also zoom the 3D view.
  boolean handleMouseWheel(float count) {
    if (activeMainTab == MAIN_TAB_FRAME) return handleFrameTabWheel(count);
    if (activeMainTab != MAIN_TAB_TEXTURE || activeTextureTab != TEX_TAB_PER_PANEL) return false;
    if (mouseX < x || mouseX > x + w) return false;
    float[] v = panelListViewport();
    if (mouseY < v[1] || mouseY > v[1] + v[3]) return false;
    if (panelScrollMax() <= 0) return false;
    panelScrollY = constrain(panelScrollY + count * PANEL_ROW_H * 0.6, 0, panelScrollMax());
    return true;
  }

  // Which panel "Apply to All" copies from: the one most recently uploaded or edited, falling
  // back to the first panel that has a texture. Returns -1 when no panel has one yet, which is
  // when the button is disabled.
  int panelTextureSourceIndex() {
    int numPanels = max(3, nSides);
    if (panelTextures == null) return -1;
    if (currentPanelUploadIndex >= 0 && currentPanelUploadIndex < min(numPanels, panelTextures.length)
        && panelTextures[currentPanelUploadIndex] != null) {
      return currentPanelUploadIndex;
    }
    for (int i = 0; i < min(numPanels, panelTextures.length); i++) {
      if (panelTextures[i] != null) return i;
    }
    return -1;
  }

  // Copies the source panel's texture and on/off state onto every panel, so a single setup can
  // be spread across the whole object without configuring each face by hand.
  void applyPanelTextureToAll() {
    int src = panelTextureSourceIndex();
    if (src < 0) {
      println("[Sidebar] Apply to All: no panel has a texture yet");
      return;
    }
    int numPanels = max(3, nSides);

    if (panelTextures == null || panelTextures.length != numPanels) {
      PImage[] resized = new PImage[numPanels];
      if (panelTextures != null) {
        for (int i = 0; i < min(panelTextures.length, numPanels); i++) resized[i] = panelTextures[i];
      }
      panelTextures = resized;
      src = min(src, numPanels - 1);
    }
    if (perPanelEnabled == null || perPanelEnabled.length != numPanels) {
      boolean[] re = new boolean[numPanels];
      if (perPanelEnabled != null) {
        for (int i = 0; i < min(perPanelEnabled.length, numPanels); i++) re[i] = perPanelEnabled[i];
      }
      perPanelEnabled = re;
    }

    PImage srcImg = panelTextures[src];
    boolean srcOn = perPanelEnabled[src];
    for (int i = 0; i < numPanels; i++) {
      panelTextures[i]   = srcImg;
      perPanelEnabled[i] = srcOn;
    }

    // Per-panel textures only render in per-panel mode; match what an upload does.
    sideTextureMode = TEX_PER_PANEL;
    uiTextureMode   = TEX_PER_PANEL;
    if (sTextureMode != null) sTextureMode.setValue(TEX_PER_PANEL);
    if (shapes != null && selectedShapeIdx >= 0 && selectedShapeIdx < shapes.size()) {
      shapes.get(selectedShapeIdx).panelTextures = panelTextures;
    }
    saveGlobalsTo(shapes != null && shapes.size() > 0 ? shapes.get(selectedShapeIdx) : null);
    redraw();
    println("[Sidebar] Applied panel " + (src + 1) + " texture to all " + numPanels + " panels");
  }

  void restorePerPanelTexturesToDefault() {
    int numPanels = max(3, nSides);
    
    // Clear all panel textures
    if (panelTextures != null) {
      for (int i = 0; i < panelTextures.length; i++) {
        panelTextures[i] = null;
      }
    }
    
    // Reset all toggles to ON (default state)
    if (perPanelEnabled == null || perPanelEnabled.length != numPanels) {
      perPanelEnabled = new boolean[numPanels];
    }
    for (int i = 0; i < numPanels; i++) {
      perPanelEnabled[i] = false;
    }
    
    println("[Sidebar] Per-panel textures restored to default");
  }
  
  // Restore strip texture to default (clear)
  void restoreStripTextureToDefault() {
    applyStripEdit(null, true);
    println("[Sidebar] Strip texture restored to default");
  }

  // A wrap covers both lids as well as the wall, so applying one switches them on. With them
  // off the image has nowhere to land at either end, and a bare cap against a wrapped wall
  // reads as a fault rather than a choice. This fires only when wrap is applied — picking the
  // tab, or loading an image — so a lid deliberately turned off afterwards stays off.
  void enableLidsForWrap() {
    topLidEnabled = true;
    bottomLidEnabled = true;
  }

  // Restore wrap texture to default (clear)
  void restoreWrapTextureToDefault() {
    wrapImg = null;
    originalWrapImg = null;
    saveGlobalsTo(shapes != null && shapes.size() > 0 ? shapes.get(selectedShapeIdx) : null);
    wrapShareImage(null);
    println("[Sidebar] Wrap texture restored to default");
  }
  
  void update() {
    // Sync sidebar state with global variables
    // Map texture mode constant to tab index
    // TEX_PER_PANEL (1) -> Tab 0
    // TEX_STRIP_BENT (2) -> Tab 1
    // Tracking is not a texture mode, so leave the selection alone while it is showing.
    if (activeTextureTab != TEX_TAB_TRACKING) {
      if (sideTextureMode == TEX_PER_PANEL) {
        activeTextureTab = TEX_TAB_PER_PANEL;
      } else if (sideTextureMode == TEX_STRIP_BENT) {
        activeTextureTab = TEX_TAB_STRIP;
      } else if (sideTextureMode == TEX_WRAP_FULL) {
        activeTextureTab = TEX_TAB_WRAP;
      }
    }
    
    // Don't override local lid enabled states - they control independently
    uiShowLidTextures = topLidEnabled || bottomLidEnabled;
    
    // Update tab button states
    for (SidebarButton btn : buttons) {
      if (btn.id.startsWith("texture_tab_")) {
        int btnIndex = int(btn.id.charAt(12)) - '0';
        btn.setActive(btnIndex == activeTextureTab);
      }
    }
  }
  
  void resetShapeToDefault() {
    // Reset shape parameters to default values (30mm circumscribed diameter)
    if (sTopSize != null) sTopSize.setValue(30);
    if (sBotSize != null) sBotSize.setValue(30);
    if (sSideLen != null) sSideLen.setValue(30);
    
    // Update UI variables (diameter values)
    uiTopW = 30;
    uiBotW = 30;
    uiHeight = 30;
    
    applyToModel(); // writes cylinder + calls setParams + saveGlobalsTo selected shape
    println("[Sidebar] Shape reset to default: 30mm diameter x 30mm diameter x 30mm height");
  }
}

// Global sidebar instance
SidebarPanel sidebar;

// TEXTURE FILE SELECTION CALLBACKS
// Functions called when user selects texture files

// Texture upload callbacks
void selectPanelTexture(int panelIndex) {
  // Store the panel index globally so callback can access it
  currentPanelUploadIndex = panelIndex;
  selectInput("Select texture for panel " + (panelIndex + 1), "panelTextureSelected");
}

void panelTextureSelected(File selection) {
  int panelIndex = currentPanelUploadIndex;
  
  println("[Sidebar] panelTextureSelected callback triggered for panel " + (panelIndex + 1));
  
  if (selection == null) {
    println("[Sidebar] Panel " + (panelIndex + 1) + " texture selection cancelled");
    return;
  }
  
  println("[Sidebar] Loading texture for panel " + (panelIndex + 1) + ": " + selection.getAbsolutePath());
  PImage panelImg = loadImage(selection.getAbsolutePath());
  
  if (panelImg == null) {
    println("[Sidebar] ERROR: Failed to load texture for panel " + (panelIndex + 1));
    return;
  }
  
  println("[Sidebar] SUCCESS: Panel " + (panelIndex + 1) + " texture loaded: " + panelImg.width + "x" + panelImg.height + " px");
  
  // Ensure arrays are sized correctly
  int numPanels = max(3, nSides);
  if (panelTextures == null) {
    panelTextures = new PImage[numPanels];
  } else if (panelTextures.length != numPanels) {
    PImage[] newArray = new PImage[numPanels];
    for (int i = 0; i < min(panelTextures.length, numPanels); i++) {
      newArray[i] = panelTextures[i];
    }
    panelTextures = newArray;
  }
  
  // Store texture for this specific panel
  panelTextures[panelIndex] = panelImg;
  println("[Sidebar] Stored texture in panelTextures[" + panelIndex + "] = " + (panelTextures[panelIndex] != null ? "SUCCESS" : "FAILED"));
  println("[Sidebar] New texture dimensions: " + panelImg.width + "x" + panelImg.height);
  println("[Sidebar] panelTextures array length: " + panelTextures.length);
  
  // Persist to selected ShapeSpec
  if (shapes != null && selectedShapeIdx >= 0 && selectedShapeIdx < shapes.size()) {
    shapes.get(selectedShapeIdx).panelTextures = panelTextures;
  }
  
  // Enable toggle for this panel
  if (sidebar != null && sidebar.perPanelEnabled != null && panelIndex < sidebar.perPanelEnabled.length) {
    sidebar.perPanelEnabled[panelIndex] = true;
    println("[Sidebar] Enabled toggle for panel " + (panelIndex + 1));
  }
  
  // Switch to per-panel mode
  sideTextureMode = TEX_PER_PANEL;
  uiTextureMode = TEX_PER_PANEL;
  if (sidebar != null) {
    sidebar.activeTextureTab = 0;
  }
  if (sTextureMode != null) {
    sTextureMode.setValue(TEX_PER_PANEL);
  }
  
  // Persist mode and toggle state so loadGlobalsFrom() doesn't revert it
  saveGlobalsTo(shapes != null && shapes.size() > 0 ? shapes.get(selectedShapeIdx) : null);
  
  println("[Sidebar] Mode: sideTextureMode=" + sideTextureMode + " (TEX_PER_PANEL=" + TEX_PER_PANEL + ")");
  println("[Sidebar] panelTextures array length: " + (panelTextures != null ? panelTextures.length : "NULL"));
  println("[Sidebar] Panel " + (panelIndex + 1) + " texture enabled, triggering redraw");
  
  // If cropper was active (uploading from within editor), reopen it with the new image
  if (cropperActive && imageCropper.cropperMode == CROP_MODE_PANEL && imageCropper.cropperPanelIndex == panelIndex) {
    println("[Sidebar] Reopening cropper with new image");
    imageCropper.open(CROP_MODE_PANEL, panelIndex, panelImg);
  }
  
  redraw();
  loop(); // Force continuous rendering
}

void selectStripTexture() {
  println("[Sidebar] Upload strip texture");
  selectInput("Select strip texture image", "stripTextureSelected");
}

void stripTextureSelected(File selection) {
  if (selection == null) {
    println("[Sidebar] Strip texture selection cancelled");
  } else {
    println("[Sidebar] Strip texture: " + selection.getAbsolutePath());
    applyStripEdit(loadImage(selection.getAbsolutePath()), true);
    if (stripImg != null) {
      println("[Sidebar] Strip texture loaded: " + stripImg.width + "x" + stripImg.height);
      // Switch to strip mode. applyStripEdit() has already persisted the artwork itself;
      // this saves the mode change with it. (Assigning stripImg to the ShapeSpec by hand
      // here is what used to leave stripImgSrc pointing at the previous image.)
      sideTextureMode = TEX_STRIP_BENT;
      uiTextureMode = TEX_STRIP_BENT;
      if (sTextureMode != null) sTextureMode.setValue(TEX_STRIP_BENT);
      saveGlobalsTo(shapes != null && shapes.size() > 0 ? shapes.get(selectedShapeIdx) : null);
      // Open cropper so user can select the region to use
      originalStripImg = stripImg.get();
      imageCropper.open(CROP_MODE_STRIP, -1, stripImg);
    }
    redraw();
  }
}

// ---------------------------------------------------------------------------
// Whole-surface wrap (TEX_WRAP_FULL) — see WrapFrame.pde
// ---------------------------------------------------------------------------

void selectWrapTexture() {
  println("[Sidebar] Upload wrap texture");
  selectInput("Select wrap texture image", "wrapTextureSelected");
}

void wrapTextureSelected(File selection) {
  if (selection == null) {
    println("[Sidebar] Wrap texture selection cancelled");
    return;
  }
  println("[Sidebar] Wrap texture: " + selection.getAbsolutePath());
  wrapImg = loadImage(selection.getAbsolutePath());
  if (wrapImg == null) {
    println("[Sidebar] WARNING: failed to load wrap texture");
    return;
  }
  println("[Sidebar] Wrap texture loaded: " + wrapImg.width + "x" + wrapImg.height);

  sideTextureMode = TEX_WRAP_FULL;
  uiTextureMode   = TEX_WRAP_FULL;
  if (sTextureMode != null) sTextureMode.setValue(TEX_WRAP_FULL);
  if (sidebar != null) sidebar.enableLidsForWrap();
  saveGlobalsTo(shapes != null && shapes.size() > 0 ? shapes.get(selectedShapeIdx) : null);
  wrapShareImage(wrapImg);

  // Straight into the cropper, so the image can be trimmed to the wrap's aspect before it
  // is ever printed stretched.
  originalWrapImg = wrapImg.get();
  imageCropper.open(CROP_MODE_WRAP, -1, wrapImg);
  redraw();
}

void editWrapTexture() {
  if (wrapImg == null) {
    println("[Sidebar] Cannot edit wrap texture - no texture loaded");
    return;
  }
  println("[Sidebar] Edit wrap texture");
  if (originalWrapImg == null) originalWrapImg = wrapImg.get();
  imageCropper.open(CROP_MODE_WRAP, -1, wrapImg);
}

void selectLidTexture(boolean isTop) {
  println("[Sidebar] Upload " + (isTop ? "top" : "bottom") + " lid texture");
  if (isTop) {
    selectInput("Select top lid texture", "topLidTextureSelected");
  } else {
    selectInput("Select bottom lid texture", "bottomLidTextureSelected");
  }
}

void topLidTextureSelected(File selection) {
  if (selection == null) {
    println("[Sidebar] Top lid texture selection cancelled");
  } else {
    println("[Sidebar] Top lid texture: " + selection.getAbsolutePath());
    lidImgTop = loadImage(selection.getAbsolutePath());
    if (lidImgTop != null) {
      println("[Sidebar] Top lid texture loaded: " + lidImgTop.width + "x" + lidImgTop.height);
      sidebar.topLidEnabled = true;
      uiShowLidTextures = true;
      if (tShowLidTextures != null) tShowLidTextures.setValue(1);
      if (shapes != null && selectedShapeIdx >= 0 && selectedShapeIdx < shapes.size()) {
        shapes.get(selectedShapeIdx).lidImgTop      = lidImgTop;
        shapes.get(selectedShapeIdx).topLidEnabled  = true;
      }
      
      // If cropper was active (uploading from within editor), reopen it with the new image
      if (cropperActive && imageCropper.cropperMode == CROP_MODE_LID && imageCropper.cropperPanelIndex == 0) {
        println("[Sidebar] Reopening cropper with new image");
        imageCropper.open(CROP_MODE_LID, 0, lidImgTop);
      }
    }
    redraw();
  }
}

void bottomLidTextureSelected(File selection) {
  if (selection == null) {
    println("[Sidebar] Bottom lid texture selection cancelled");
  } else {
    println("[Sidebar] Bottom lid texture: " + selection.getAbsolutePath());
    lidImgBot = loadImage(selection.getAbsolutePath());
    if (lidImgBot != null) {
      println("[Sidebar] Bottom lid texture loaded: " + lidImgBot.width + "x" + lidImgBot.height);
      sidebar.bottomLidEnabled = true;
      uiShowLidTextures = true;
      if (tShowLidTextures != null) tShowLidTextures.setValue(1);
      if (shapes != null && selectedShapeIdx >= 0 && selectedShapeIdx < shapes.size()) {
        shapes.get(selectedShapeIdx).lidImgBot         = lidImgBot;
        shapes.get(selectedShapeIdx).bottomLidEnabled  = true;
      }
      
      // If cropper was active (uploading from within editor), reopen it with the new image
      if (cropperActive && imageCropper.cropperMode == CROP_MODE_LID && imageCropper.cropperPanelIndex == 1) {
        println("[Sidebar] Reopening cropper with new image");
        imageCropper.open(CROP_MODE_LID, 1, lidImgBot);
      }
    }
    redraw();
  }
}


// TEXTURE EDITING FUNCTIONS
// Open image cropper for editing loaded textures

// Edit texture functions (open cropper)
void editPanelTexture(int panelIndex) {
  if (panelTextures == null || panelIndex < 0 || panelIndex >= panelTextures.length || panelTextures[panelIndex] == null) {
    println("[Sidebar] Cannot edit panel " + (panelIndex + 1) + " - no texture loaded");
    return;
  }
  
  println("[Sidebar] Edit panel " + (panelIndex + 1) + " texture");
  
  // Store original texture if not already stored
  if (originalPanelTextures == null) {
    originalPanelTextures = new PImage[panelTextures.length];
  } else if (originalPanelTextures.length != panelTextures.length) {
    PImage[] newArray = new PImage[panelTextures.length];
    for (int i = 0; i < min(originalPanelTextures.length, panelTextures.length); i++) {
      newArray[i] = originalPanelTextures[i];
    }
    originalPanelTextures = newArray;
  }
  
  if (originalPanelTextures[panelIndex] == null) {
    originalPanelTextures[panelIndex] = panelTextures[panelIndex].get();
  }
  
  // Open cropper
  imageCropper.open(CROP_MODE_PANEL, panelIndex, panelTextures[panelIndex]);
}

void editStripTexture() {
  if (stripImg == null) {
    println("[Sidebar] Cannot edit strip texture - no texture loaded");
    return;
  }
  
  println("[Sidebar] Edit strip texture");
  
  // Store original texture if not already stored
  if (originalStripImg == null) {
    originalStripImg = stripImg.get();
  }
  
  // Open cropper
  imageCropper.open(CROP_MODE_STRIP, -1, stripImg);
}

void editLidTexture(boolean isTop) {
  PImage lidImg = isTop ? lidImgTop : lidImgBot;
  
  if (lidImg == null) {
    println("[Sidebar] Cannot edit " + (isTop ? "top" : "bottom") + " lid texture - no texture loaded");
    return;
  }
  
  println("[Sidebar] Edit " + (isTop ? "top" : "bottom") + " lid texture");
  
  // Store original texture if not already stored
  if (isTop) {
    if (originalLidImgTop == null) {
      originalLidImgTop = lidImgTop.get();
    }
  } else {
    if (originalLidImgBot == null) {
      originalLidImgBot = lidImgBot.get();
    }
  }
  
  // Open cropper (0 for top, 1 for bottom)
  imageCropper.open(CROP_MODE_LID, isTop ? 0 : 1, lidImg);
}
