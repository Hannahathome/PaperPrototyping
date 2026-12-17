import controlP5.*;
import processing.svg.*;
import processing.pdf.*;
boolean bSavePDF = false;
String pdfFilename = "output/results.pdf";
String svgFilename = "output/results.svg";
int exportNotifyTimer = 0;    // frames remaining to show export notification
String exportNotifyPath = ""; // path shown in export notification
String timestamp = "";
PGraphicsPDF pdf;
PGraphics svg;
int nSides = 4; //starting number of sides
int controlMode = 0;

//--RH-- Fiducial Marker Variables
PImage img;             // Declare variable for the image
int[][] pixelArray;     // 2D integer array to store pixel values
Marker[] m = null;      // Will be initialized on demand (lazy loading)
color ck = color(0);
int Start_Index = 48;   // Marker starting index
int Marker_Size = 20;   // Marker size in mm
int Marker_Pos = 1;     // Marker position
int markerGrid = 1;     // markers per side (NxN grid) — >1 tiles multiple markers on large lids
// Free-placement of markers: per-marker CENTRE offset (mm) from the lid centre. Initialised
// to the grid layout; the user can drag each marker when markerFreePlace is on.
ArrayList<PVector> markerOffsets = new ArrayList<PVector>();
ArrayList<PVector> markerOffsetsBot = new ArrayList<PVector>();   // the same, for the bottom lid
boolean markerFreePlace = false;
int draggedMarkerIdx = -1;
boolean draggedMarkerTop = true;   // which lid's list draggedMarkerIdx indexes
PVector markerDragOffset = new PVector();
int nRep = 1;           // Number of template repeats (mirrors selectedShape.nRep)
boolean freePlacementMode = true;  // Always use free placement for repeat copies
PVector[] repPositions = null;      // Per-copy positions in MM (mirrors selectedShape.repPositions)
int draggedRepIdx = -1;             // Which copy is being dragged (-1 = none)
int draggedShapeIdx = -1;           // Which shape is being dragged (-1 = none)
PVector dragOffset = new PVector(); // Mouse offset within the dragged copy (in mm)
int draggedCutoutIdx = -1;          // Which cutout is being dragged (-1 = none)
PVector cutoutDragOffset = new PVector(); // Mouse offset within the dragged cutout (in mm)
float canvasOffsetX = 0;            // Current screen X of the A4 canvas top-left (updated each draw)
float canvasOffsetY = 0;            // Current screen Y of the A4 canvas top-left (updated each draw)

// --- Multi-shape support ---
ArrayList<ShapeSpec> shapes = null; // All shapes on the page
int selectedShapeIdx = 0;           // Index of the currently selected / edited shape

// --- Bar Assembly mode ---
BarAssembly activeAssembly = null;     // Current assembly definition
boolean assemblyMode = false;          // True while in assembly mode
boolean workshopMode = true;           // True = simplified "workshop" UI (hides Assembly button). The default at start-up
boolean assemblyShowTemplate = false;  // True = show flat template, false = show 3D view
boolean assemblyTrueColor = false;     // True = use shape's own colour/texture in 3D assembly view
// Assembly piece drag (0=strip, 1=bottomLid, 2=topLid, -1=none)
int asmDragPiece = -1;
PVector asmDragOffset = new PVector(); // mouse offset from piece translate origin at drag start (px)

// --- Solid fill color (per-shape, mirrored from ShapeSpec via global-swap) ---
color shapeColor = color(255);      // Active fill color
boolean fillColorEnabled = false;   // Whether solid fill is active for current shape
boolean bExportingCutFile = false;  // True while writing SVG cut file — suppresses color fill
//--RH--
//----------------------------------------------------------------------------------

// The window opens at this size and is resizable; maximise it with the window button.
//
// Do NOT size this from displayWidth / displayHeight. In settings() they report raw device
// pixels -- 3840x2160 on a 4K panel at 200% scaling -- so asking for displayWidth-80 built a
// 3760x2040 canvas that the OS then displayed across about 1880 logical pixels. Every control
// rendered at half size, text was resampled to mush, the window could not be resized, and the
// mouse position no longer matched what was drawn.
//
// Growing the window programmatically instead is not an option on this JOGL/NEWT build:
// surface.setSize() from setup() deadlocks the window event thread, and the native
// setMaximized() throws on the GL animator thread whether called from setup() or the first
// frame. A fixed opening size the user can maximise is the one approach that behaves.
void settings() {
  size(1500, 900, P2D);
}

void setup() {
  // Resizable, and never resized by computing a pixel size ourselves -- see settings().
  surface.setResizable(true);
  ensurePlaceholderAssets();  // data/ artwork is gitignored; generate it if absent
  setParams(false);
  background(200);
  toolbar = new Toolbar();
  toolbar.setup();
  sidebar = new SidebarPanel();
  sidebar.setup();
  initShapeUI();
  
  // Initialize 3D buffer (adjust for sidebar)
  view3DBuffer = createGraphics(view3DBufW(), view3DBufH(), P3D);
  
  // Initialize mini 3D buffer for 2D mode
  mini3DBuffer = createGraphics(MINI_3D_WIDTH, MINI_3D_HEIGHT, P3D);
  
  // Initialize image cropper
  imageCropper = new ImageCropper();
  
  // Initialize the shapes list with the current (default) shape
  shapes = new ArrayList<ShapeSpec>();
  shapes.add(shapeFromCurrentGlobals());
  selectedShapeIdx = 0;
  
  // Initialize free placement positions for the first shape
  initRepPositions();

  // Initialize bar assembly with a 2-bar default (2x1)
  activeAssembly = new BarAssembly(5, 1);
  activeAssembly.setCell(0, 0, 0);
  activeAssembly.setCell(0, 1, 0);
  
  //--RH-- Markers: Lazy loaded when user enables toggle (not in setup to avoid PDF issues)
  //--RH--

  relayout();   // size every zone, buffer and widget to the window we actually opened at

  if (AUDIT_MODE) auditInit();  // TEMP: layout measurement harness, see LayoutAudit.pde
  if (FRAME_SELFTEST) frameSelfTestRun();  // frame geometry checks, see FrameSelfTest.pde
  if (TEXTURE_SELFTEST) textureSelfTestRun();  // texture state checks, see TextureSelfTest.pde
  if (HOLLOW_SELFTEST) hollowSelfTestRun();  // inner wall sizing, see HollowSelfTest.pde
  if (PAGES_SELFTEST) pagesSelfTestRun();  // page assignment checks, see PagesSelfTest.pde
  if (MARKER_SELFTEST) markerSelfTestRun();  // marker lid and ID checks, see MarkerSelfTest.pde
}

void draw() {
  _pageBarDrawn = false;  // only the 2D page view draws it
  syncLinkedHoles();       // connected hollow shapes keep equal holes (HollowJoint.pde)
  updateHollowCaptions();

  // One buffer rebuild per frame at most, however many resize events arrived.
  ensureView3DBuffer();

  // Rebuild the rotated strip texture if it changed. Must happen here, before any
  // rendering starts — see updateStripRotation().
  updateStripRotation();

  // Update continuous lid movement if button is held
  updateHeldLidButton();
  
  if (!bSavePDF) {
    background(200);
    
    // PLATONIC SOLIDS TEST MODE
    if (platonicTestMode) {
      if (platonicSelectedSolid < 0) {
        drawPlatonicSolidGallery();
      } else {
        drawPlatonicSolidDetailed(platonicSelectedSolid);
      }
      return;  // Skip normal rendering
    }
    
    // PLATONIC SOLIDS EDIT MODE
    if (platonicEditMode) {
      drawTemplateEditMode();
      return;  // Skip normal rendering
    }

    // BAR ASSEMBLY MODE — flat template view (only when assemblyShowTemplate is on)
    if (assemblyMode && assemblyShowTemplate) {
      float availW2 = width - LEFT_SIDEBAR_WIDTH;
      float availH2 = height - TOOLBAR_HEIGHT - BOTTOM_EXPORT_HEIGHT;
      float cOffX = LEFT_SIDEBAR_WIDTH + (availW2 - widthA4_display) / 2;
      float cOffY = TOOLBAR_HEIGHT + (availH2 - heightA4_display) / 2;
      canvasOffsetX = cOffX;
      canvasOffsetY = cOffY;
      pushMatrix();
      translate(cOffX, cOffY);
      scale(SCREEN_SCALE);
      drawA4Paper();
      setParams(false);
      pushMatrix();
      drawCalibCrosses();
      translate(patX_px, patY_px);
      rotate(radians(patRotation));
      drawAssemblyPlan(activeAssembly);
      popMatrix();
      popMatrix();
      toolbar.draw();
      toolbar.drawDropdown();
      sidebar.draw();
      drawBottomExportButton();
      drawDebugCursor();
      return;
    }

    // Check if in 3D mode
    if (view3DMode) {
      draw3DView();
      // Position 3D view to the right of sidebar
      image(view3DBuffer, LEFT_SIDEBAR_WIDTH, TOOLBAR_HEIGHT);

      // --- Connect mode: highlight the face under the cursor + the snap zone ---
      drawFaceHighlights();

      // --- Show Selected / Show All overlay buttons ---
      draw3DViewModeButtons();
      draw3DStyleSwitch();
      
      toolbar.draw();
      toolbar.drawDropdown();  // Draw dropdown menu if active
      sidebar.draw();
      drawBottomExportButton();
      drawDebugCursor();
      
      // Draw cropper overlay last (if active)
      if (cropperActive && imageCropper != null) {
        imageCropper.draw();
      }
      return;
    }
    
    currentPage = constrain(currentPage, 0, pageCount - 1);
    _pageHasOverflow = false;

    if (pageOverview) {
      drawPageOverview();
    } else {
      // Calculate available space and center the A4 canvas
      float availableWidth = width - LEFT_SIDEBAR_WIDTH;
      float availableHeight = height - TOOLBAR_HEIGHT - PAGE_BAR_H - BOTTOM_EXPORT_HEIGHT;
      float centerOffsetX = LEFT_SIDEBAR_WIDTH + (availableWidth - widthA4_display) / 2;
      float centerOffsetY = TOOLBAR_HEIGHT + PAGE_BAR_H + (availableHeight - heightA4_display) / 2;
      canvasOffsetX = centerOffsetX;  // save for mouse coordinate transforms
      canvasOffsetY = centerOffsetY;

      pushMatrix();
      translate(centerOffsetX, centerOffsetY);
      scale(SCREEN_SCALE);  // Scale down for screen display

      drawA4Paper();
      drawPageView(currentPage);

      // Draw shape parameter info note at the bottom of the A4 page
      drawShapeInfoNote();

      popMatrix();  // Close sidebar/toolbar offset matrix
    }
    
    // Draw UI elements AFTER everything else (on top)
    drawPageBar();
    toolbar.draw();
    toolbar.drawDropdown();  // Draw dropdown menu if active
    sidebar.draw();
    drawBottomExportButton();
      drawDebugCursor();
    
    // Draw cropper overlay last (if active)
    if (cropperActive && imageCropper != null) {
      imageCropper.draw();
    }
  } else {
    exportPlan();
    bSavePDF = false;
    exportNotifyTimer = 240;  // ~4 seconds at 60fps
    exportNotifyPath = pdfFilename
      + (lastExportPageCount > 1 ? "  (" + lastExportPageCount + " pages)" : "")
      + (lastExportFrameCount > 0 || !lastExportFrameNote.isEmpty()
         ? "  (+" + lastExportFrameCount + " frame" + (lastExportFrameCount == 1 ? "" : "s") + ".scad"
           + lastExportFrameNote + ")"
         : "");
  }
}

// Draws one page's crosses and templates. The caller has already applied the page matrix and
// set SCREEN_SCALE to match, so the overview can run this once per sheet at thumbnail size.
void drawPageView(int page) {
  setParams(false);
  pushMatrix();
  drawCalibCrosses();
  translate(patX_px, patY_px);
  
  // --- Multi-shape draw loop ---
  _baseDrawnThisFrame = !basePlateOnPage(page);   // draws once, on its own page
  _baseDrawnValid = false;           // stays false if the base is on another page
  _piecesCapturedThisFrame = false;  // distance-overlay bboxes captured once
  int _autoIdx = (shapes.size() > 0) ? shapes.get(0).markerStartIndex : Start_Index;
  for (int si = 0; si < shapes.size(); si++) {
    ShapeSpec _s = shapes.get(si);
    loadGlobalsFrom(_s);
    setParams(false);
    _drawingShapeIdx = si;   // tells drawConnectionSlits() whose lid it is drawing
    _s.cachedBBox    = getTemplateBBox();
    _s.cachedBBoxTop = _bboxTopTemp;
    _s.cachedLidTop  = _bboxLidTopTemp;
    _s.cachedLidW    = _bboxLidWTemp;
    _s.cachedLidH    = _bboxLidHTemp;
    _s.cachedLidBox   = _bboxLidBoxTemp;
    _s.cachedStripBox = _bboxStripBoxTemp;
    _s.cachedParts    = _bboxPartsTemp;
    PVector bbox = _s.cachedBBox;
    
    for (int rep = 0; rep < _s.nRep; rep++) {
      if (autoMarkerIDs) { Start_Index = _autoIdx; _autoIdx += markerIdsPerCopy(_s); }
      else Start_Index = _s.markerStartIndex + rep * max(1, markerIdsPerCopy(_s));
      // A copy draws in up to two passes: the strip (with its lids, unless they are apart)
      // and the lids on their own. Each pass is skipped on a page it is not on -- after the
      // ID, see Pages.pde.
      boolean apart = lidsApart(_s, rep);
      for (int pass = 0; pass < 2; pass++) {
        boolean lidPass = pass == 1;
        if (lidPass ? !(apart && repLidPage(_s, rep) == page) : repPage(_s, rep) != page) continue;
        drawPart = lidPass ? PART_LIDS : (apart ? PART_STRIP : PART_ALL);
        pushMatrix();
        PVector repOff = lidPass ? lidPassOffset(_s, rep, _s.cachedLidTop) : repOffset(_s, rep, bbox);
        translate(repOff.x, repOff.y);
        rotate(radians(_s.patRotation));   // this shape only (Pages.pde)
        // This part's box in the copy frame: { left, top, w, h }
        float[] box = lidPass ? lidPartBox(_s) : stripPartBox(_s, rep);
        boolean lidsSelected = selectedLidPart && rep == selectedRepIdx;
        
        // Selection highlight (orange) when multiple shapes exist, or when the lids are apart
        // (so it shows which part Move acts on).
        if ((shapes.size() > 1 || apart) && si == selectedShapeIdx && (!apart || lidPass == lidsSelected)) {
          pushStyle();
          noFill();
          stroke(SELECTION_ORANGE);
          strokeWeight(2.5 / SCREEN_SCALE);
          rect(box[0] - 2 / SCREEN_SCALE, box[1] - 2 / SCREEN_SCALE,
               box[2] + 4 / SCREEN_SCALE, box[3] + 4 / SCREEN_SCALE);
          popStyle();
        }
        
        // Drag highlight (blue): the one piece being dragged, or the whole part of the copy
        if (freePlacementMode && si == draggedShapeIdx && rep == draggedRepIdx && lidPass == draggedLidPart) {
          float[] hb = draggedPartKind != TP_NONE ? tpPartRect(_s, draggedPartKind) : null;
          if (hb == null) hb = box;
          pushStyle();
          noFill();
          stroke(50, 150, 255);
          strokeWeight(2 / SCREEN_SCALE);
          rect(hb[0] - 2 / SCREEN_SCALE, hb[1] - 2 / SCREEN_SCALE,
               hb[2] + 4 / SCREEN_SCALE, hb[3] + 4 / SCREEN_SCALE);
          popStyle();
        }

        // Hover (light blue): which piece a drag here would pick up (TemplateParts.pde)
        if (freePlacementMode && !pageOverview && draggedShapeIdx < 0 && !mousePressed &&
            mouseInCanvasArea() && page == currentPage) {
          PVector mMM = screenToPatternMM(mouseX, mouseY);
          int[] hit = pickShapeAt(mMM, page);
          if (hit[0] == si && hit[1] == rep && (hit[2] == 1) == lidPass) {
            int kind = (keyPressed && keyCode == SHIFT) ? TP_NONE : partUnderPointer(_s, rep, lidPass, mMM);
            float[] hb = kind != TP_NONE ? tpPartRect(_s, kind) : box;
            pushStyle();
            noFill();
            stroke(120, 180, 255);
            strokeWeight(1.5 / SCREEN_SCALE);
            rect(hb[0] - 1 / SCREEN_SCALE, hb[1] - 1 / SCREEN_SCALE,
                 hb[2] + 2 / SCREEN_SCALE, hb[3] + 2 / SCREEN_SCALE);
            fill(60, 120, 200);
            noStroke();
            textAlign(LEFT, TOP);
            pageText(10 / SCREEN_SCALE);
            text(kind != TP_NONE ? "drag: " + tpName(kind) + "  (Shift: whole template)" : "drag: whole template",
                 hb[0] + 2 / SCREEN_SCALE, hb[1] + hb[3] + 2 / SCREEN_SCALE);
            popStyle();
          }
        }
        
        // Outline (red) for a part the cutter cannot reach all of
        if (copyOutsideCutArea(repOff, new PVector(box[2], box[3], box[0]), box[1])) {
          _pageHasOverflow = true;
          pushStyle();
          noFill();
          stroke(200, 40, 40);
          strokeWeight(1.5 / SCREEN_SCALE);
          rect(box[0], box[1], box[2], box[3]);
          popStyle();
        }

        // Shape label: small text at top-left of the part
        if (_s.label != null && !_s.label.isEmpty()) {
          pushStyle();
          fill(80);
          noStroke();
          textAlign(LEFT, BOTTOM);
          pageText(10 / SCREEN_SCALE);
          String lbl = _s.label + (apart ? (lidPass ? " (lids)" : " (strip)") : "");
          if (lidPass) text(lbl, 0, box[1] - 3 / SCREEN_SCALE);
          else text(lbl, 0, -tabDepth_px - 3 / SCREEN_SCALE);
          popStyle();
        }
        
        // Lid images are drawn inside drawPlan(), each right after its lid's solid fill, so
        // the fill is always underneath (drawLidTextureInFrame, color_fill.pde).
        drawPlan(true);
        popMatrix();
        drawPart = PART_ALL;
      }
    }
  }
  _drawingShapeIdx = -1;
  // Restore globals to selected shape so the sidebar reflects correct values
  loadGlobalsFrom(shapes.get(selectedShapeIdx));
  setParams(false);
  // Always trust the actual toggle state — loadGlobalsFrom may carry a stale uiLock
  if (tLock != null) uiLock = tLock.getState();
  // The base belongs to no copy, so the per-copy check above never sees it
  if (_baseDrawnValid && copyOutsideCutArea(
        repOffset(shapes.get(0), 0, shapes.get(0).cachedBBox),
        new PVector((_baseBBoxW + CUT_GAP_MM) * MM_current, (_baseBBoxH + CUT_GAP_MM) * MM_current, _baseBBoxX * MM_current),
        _baseBBoxY * MM_current, shapes.get(0).patRotation)) {
    _pageHasOverflow = true;
  }
  // Distance overlay (preview only, in the pattern frame)
  if (!pageOverview) drawDistanceOverlay();
  popMatrix();  // Close drawCalibCrosses/translate matrix
}

void drawA4Paper() {
  background(200);
  drawPaperSheet();
}

void drawPaperSheet() {
  pushMatrix();
  fill(255);
  stroke(0);
  rect(0, 0, widthA4, heightA4);
  popMatrix();
}

void drawPlan(boolean img) {
  pushStyle();
  rectMode(CORNER);
  // Only compensate for screen scaling when NOT exporting to PDF
  // (SVG exports call this via beginRecord, so strokeWeight is already set by caller)
  if (!bSavePDF) {
    strokeWeight(1 / SCREEN_SCALE);  // Compensate for screen scaling
  }
  // For PDF/SVG exports, strokeWeight is set by the caller

  // BASE ONLY: print/cut just the base plate — skip the strip, lids, cutouts and markers.
  if (baseOnly) {
    if (!ink()) { popStyle(); return; }   // the base plate has no fill
    if (!bSavePDF) strokeWeight(1 / SCREEN_SCALE);
    if (!_baseDrawnThisFrame) {
      pushMatrix();
      float baseAnchorY = 20 * MM_current;   // small top margin (no lids to sit below)
      translate(baseOffsetX * MM_current, baseAnchorY + baseOffsetY * MM_current);
      if (baseBoxMode) drawBaseBox(); else drawBasePlate();
      popMatrix();
      _baseDrawnThisFrame = true;
      _baseAnchorYmm = baseAnchorY / MM_current;
      _baseBBoxX = baseOffsetX;
      _baseBBoxY = _baseAnchorYmm + baseOffsetY;
      float _blT = baseTwoPlates ? 2 * baseLengthMM : baseLengthMM;
      _baseBBoxW = baseBoxMode ? (baseWidthMM + 2 * baseWallHeightMM) : baseWidthMM;
      _baseBBoxH = baseBoxMode ? (_blT + 2 * baseWallHeightMM) : _blT;
      _baseDrawnValid = true;
    }
    popStyle();
    return;
  }

  // Draw cutouts FIRST so inner cuts are processed before outlines on cutting machines.
  // They are holes in the top lid, so they travel with the lids (drawPart, Pages.pde).
  if (ink() && partLids() && printTopLid && cutouts != null && cutouts.size() > 0) {
    // Apply top lid rotation so cutouts rotate with the lid
    PVector lidCenter = getTopLidCenterMM();
    float lcx = lidCenter.x * MM_current;
    float lcy = lidCenter.y * MM_current;
    pushMatrix();
    translate(lcx, lcy);
    rotate(radians(uiTopLidRotation));
    translate(-lcx, -lcy);
    if (bSavePDF) {
      drawAllCutoutsExport(MM_current);
    } else {
      drawAllCutouts(MM_current);
    }
    popMatrix();
  }
  
  pushMatrix();

  if ((perEdgeMode || cuboidMode) && edgeTop_px != null && edgeBot_px != null) { //variable prisms / cuboid
    int nEdges = min(edgeTop_px.length, edgeBot_px.length);
    float hPxPerEdge = cuboidMode && edgeSlantH_px != null ? edgeSlantH_px[0] : cylinderH_px;

    // drawPart (Pages.pde): the strip and the lids can go to different pages.
    if (partStrip()) {
    // Connection slits and scaffold rig cutouts in a cuboid's walls: first in the cut file,
    // on top elsewhere, as in the uniform strip below.
    if (bExportingCutFile && ink()) drawConnectionSlitsOnPanels();
    if (bExportingCutFile && ink()) drawRigCutoutsOnPanels();

    if (splitStrip && nEdges >= 4) {
      // --- SPLIT STRIP MODE (per-edge / cuboid) ---
      int splitAt = (int)ceil(nEdges / 2.0);
      float stripHeight = getStripHeight();
      float splitSpacing = stripHeight + tabDepth_px * 2 + 10 * MM_current;

      // === HALF 1: panels [0..splitAt) ===
      pushMatrix();
      translate(uiSplitHalf1OffsetX * MM_current, uiSplitHalf1OffsetY * MM_current);
      rotate(radians(uiSplitHalf1Rotation));
      // Solid fill FIRST: it is the background under any texture
      if (solidFillHere()) {
        drawSolidColorPanelsPerEdge_Range(shapeColor, 0, splitAt);
      }
      if (ink() && sideTextureMode == TEX_STRIP_BENT && stripImg != null) {
        drawTriangleStripTexture_PerEdge_Range(g, stripImg, 0, splitAt);
      } else if (ink() && sideTextureMode == TEX_PER_PANEL) {
        drawPerPanelTexturesPerEdge_Range(g, 0, splitAt);
      }
      if (ink()) drawTrapezoidsPerEdge_Range(0, 0, edgeTop_px, edgeBot_px, hPxPerEdge, (cols-1), true, 0, splitAt, true, true);
      popMatrix();
      pushMatrix();
      translate(uiSplitHalf1OffsetX * MM_current, uiSplitHalf1OffsetY * MM_current);
      rotate(radians(uiSplitHalf1Rotation));
      if (ink()) drawTzFoldlinesPerEdge_Range(0, 0, edgeTop_px, edgeBot_px, hPxPerEdge, (cols-1), 0, splitAt);
      popMatrix();

      // === HALF 2: panels [splitAt..nEdges) ===
      pushMatrix();
      translate(uiSplitHalf2OffsetX * MM_current, splitSpacing + uiSplitHalf2OffsetY * MM_current);
      rotate(radians(uiSplitHalf2Rotation));
      // Solid fill FIRST: it is the background under any texture
      if (solidFillHere()) {
        drawSolidColorPanelsPerEdge_Range(shapeColor, splitAt, nEdges);
      }
      if (ink() && sideTextureMode == TEX_STRIP_BENT && stripImg != null) {
        drawTriangleStripTexture_PerEdge_Range(g, stripImg, splitAt, nEdges);
      } else if (ink() && sideTextureMode == TEX_PER_PANEL) {
        drawPerPanelTexturesPerEdge_Range(g, splitAt, nEdges);
      }
      if (ink()) drawTrapezoidsPerEdge_Range(0, 0, edgeTop_px, edgeBot_px, hPxPerEdge, (cols-1), true, splitAt, nEdges, true, true);
      popMatrix();
      pushMatrix();
      translate(uiSplitHalf2OffsetX * MM_current, splitSpacing + uiSplitHalf2OffsetY * MM_current);
      rotate(radians(uiSplitHalf2Rotation));
      if (ink()) drawTzFoldlinesPerEdge_Range(0, 0, edgeTop_px, edgeBot_px, hPxPerEdge, (cols-1), splitAt, nEdges);
      popMatrix();
    } else {
      // --- NORMAL SINGLE STRIP (per-edge / cuboid) ---
      // Panels + folds
      pushMatrix();
      // Solid fill FIRST: it is the background under any texture
      if (solidFillHere()) {
        drawSolidColorPanelsPerEdge(shapeColor);
      }
      // Draw textured side panels based on mode
      if (ink() && sideTextureMode == TEX_STRIP_BENT && stripImg != null) {
        drawTriangleStripTexture_PerEdge(g, stripImg);
      } else if (ink() && sideTextureMode == TEX_PER_PANEL) {
        drawPerPanelTexturesPerEdge(g);
      }
      if (!ink()) {
        // fill pass: nothing else
      } else if (cuboidMode && edgeSlantH_px != null) {
        drawTrapezoidsPerEdgeHollow(0, 0, edgeTop_px, edgeBot_px, edgeSlantH_px, (cols-1), true);
        drawTzFoldlinesPerEdge(0, 0, edgeTop_px, edgeBot_px, edgeSlantH_px[0], (cols-1));
      } else {
        drawTrapezoidsPerEdgeHollow(0, 0, edgeTop_px, edgeBot_px, cylinderH_px, (cols-1), true);
        drawTzFoldlinesPerEdge(0, 0, edgeTop_px, edgeBot_px, cylinderH_px, (cols-1));
      }
      popMatrix();
    }
    if (!bExportingCutFile && ink()) drawConnectionSlitsOnPanels();
    if (!bExportingCutFile && ink()) drawRigCutoutsOnPanels();
    }  // partStrip

    if (partLids()) {
    // Use actual strip height to prevent overlap
    float stripHeight = getStripHeight();
    // When split, lids need to be below both halves
    if (splitStrip && nEdges >= 4) {
      float splitSpacingLid = stripHeight + tabDepth_px * 2 + 10 * MM_current;
      stripHeight = splitSpacingLid + stripHeight;
    }
    float neckDepth_px2 = tabDepth_px * TAB_DEPTH_FRACTION;

    if (cuboidMode) {
      // --- CUBOID RECTANGULAR LIDS ---
      float botLidW = edgeBot_px[0];  // Length edges (index 0, 2)
      float botLidD = edgeBot_px[1];  // Width edges (index 1, 3)
      float topLidW = edgeTop_px[0];
      float topLidD = edgeTop_px[1];
      
      PVector botDimCub = getRectangularLidDimensions(botLidW, botLidD, tabDepth_px);
      PVector topDimCub = getRectangularLidDimensions(topLidW, topLidD, tabDepth_px);
      float extraLidSpace = max(0, topDimCub.y - botDimCub.y);
      float lidSpacing = max(stripHeight * LID_SPACING_MARGIN, stripHeight + tabDepth_px + extraLidSpace + 2 * MM_current);

      if (printBotLid) {   // a lid left off the template is not cut or printed
      // Bottom lid
      pushMatrix();
      translate((uiLidOffsetX + uiBotLidOffsetX) * MM_current, lidSpacing + (uiLidOffsetY + uiBotLidOffsetY) * MM_current);
      pushMatrix();
      translate(botDimCub.x/2, botDimCub.y/2);
      rotate(radians(uiBotLidRotation));
      translate(-botDimCub.x/2, -botDimCub.y/2);
      if (solidFillHere()) {
        pushStyle();
        fill(shapeColor);
        noStroke();
        float lb = textureBleedPx();   // print bleed past the outline (TextureBleed.pde)
        rect(tabDepth_px - lb, tabDepth_px - lb, botLidW + 2 * lb, botLidD + 2 * lb);
        popStyle();
      }
      drawLidTextureInFrame(false);   // the lid's own image, over the fill
      if (ink()) {
      // Mounting slits for any shape connected to this face — cut before the lid outline.
      drawConnectionSlits(false);
      drawChildMateMarks(false);
      drawRectangularLid(botLidW, botLidD, neckDepth_px2, tabInset_bot_px, arrowheadFlare_bot_px);
      drawLidMarkers(false, img);
      }
      popMatrix();
      popMatrix();
      }

      if (printTopLid) {   // a lid left off the template is not cut or printed
      // Top lid (offset to the right)
      pushMatrix();
      translate((uiLidOffsetX + uiTopLidOffsetX) * MM_current, lidSpacing + (uiLidOffsetY + uiTopLidOffsetY) * MM_current);
      translate(botDimCub.x, botDimCub.y - topDimCub.y);
      pushMatrix();
      translate(topDimCub.x/2, topDimCub.y/2);
      rotate(radians(uiTopLidRotation));
      translate(-topDimCub.x/2, -topDimCub.y/2);
      if (solidFillHere()) {
        pushStyle();
        fill(shapeColor);
        noStroke();
        float lb = textureBleedPx();   // print bleed past the outline (TextureBleed.pde)
        rect(tabDepth_px - lb, tabDepth_px - lb, topLidW + 2 * lb, topLidD + 2 * lb);
        popStyle();
      }
      drawLidTextureInFrame(true);
      if (ink()) {
      drawConnectionSlits(true);
      // Scaffold rigs that reach the top lid cut their window here, before the outline.
      drawRigCutoutsOnTopLid();
      drawChildMateMarks(true);
      drawRectangularLid(topLidW, topLidD, neckDepth_px2, tabInset_top_px, arrowheadFlare_top_px);
      drawLidMarkers(true, img);
      }
      popMatrix();
      popMatrix();
      }
    } else {
      // --- VARIABLE POLYGON LIDS (non-cuboid per-edge mode) ---
      PVector botDim = getPolygonLidVarDimensions(edgeBot_px, tabDepth_px);
      PVector topDim = getPolygonLidVarDimensions(edgeTop_px, tabDepth_px);
      float extraLidSpace = max(0, topDim.y - botDim.y);
      float lidSpacing = max(stripHeight * LID_SPACING_MARGIN, stripHeight + tabDepth_px + extraLidSpace + 2 * MM_current);

      if (printBotLid) {   // a lid left off the template is not cut or printed
      // --- BOTTOM LID (always draw outline) ---
      pushMatrix();
      translate((uiLidOffsetX + uiBotLidOffsetX) * MM_current, lidSpacing + (uiLidOffsetY + uiBotLidOffsetY) * MM_current);
      PVector botOff = getPolygonLidVarOffset(edgeBot_px, tabDepth_px);
      
      pushMatrix();
      translate(botOff.x + botDim.x/2, botOff.y + botDim.y/2); // Move to center
      rotate(radians(uiBotLidRotation)); // Apply rotation
      translate(-(botDim.x/2), -(botDim.y/2)); // Move back
      if (solidFillHere()) {
        drawSolidColorVarLid(edgeBot_px, shapeColor);
      }
      drawLidTextureInFrame(false);
      if (ink()) {
        drawPolygonLidVarHollow(edgeBot_px, neckDepth_px2, tabInset_bot_px, arrowheadFlare_bot_px, false);
        drawLidMarkers(false, img);
      }
      popMatrix();
      popMatrix();
      }

      if (printTopLid) {   // a lid left off the template is not cut or printed
      // --- TOP LID (always draw outline) - match uniform mode: translate(width, height_diff) ---
      pushMatrix();
      translate((uiLidOffsetX + uiTopLidOffsetX) * MM_current, lidSpacing + (uiLidOffsetY + uiTopLidOffsetY) * MM_current);
      translate(botDim.x, botDim.y - topDim.y);
      
      pushMatrix();
      PVector topOff = getPolygonLidVarOffset(edgeTop_px, tabDepth_px);
      translate(topOff.x + topDim.x/2, topOff.y + topDim.y/2); // Move to center
      rotate(radians(uiTopLidRotation)); // Apply rotation
      translate(-(topDim.x/2), -(topDim.y/2)); // Move back
      if (solidFillHere()) {
        drawSolidColorVarLid(edgeTop_px, shapeColor);
      }
      drawLidTextureInFrame(true);
      if (ink()) {
        drawPolygonLidVarHollow(edgeTop_px, neckDepth_px2, tabInset_top_px, arrowheadFlare_top_px, true);
        drawLidMarkers(true, img);
      }
      popMatrix();
      popMatrix();
      }
    }
    }  // partLids
  } else {
    // if not variable prism, use the uniform pattern:

    // Mounting slits for anything connected to a WALL. Drawn at the strip origin, outside
    // the per-half matrices, because the poses already carry the split-strip offsets.
    //
    // Position in the file matters and differs by output. In the SVG cut file the slits are
    // inner cuts and must be emitted BEFORE the panel outlines, so the sheet stays anchored
    // until the perimeter is cut last — the same rule the cutouts and the base plate follow.
    // On screen and in the printed PDF there are fills and textures to contend with, and a
    // ring emitted first would be painted over, so there it goes on top instead.
    if (partStrip()) {
    if (bExportingCutFile && ink()) drawConnectionSlitsOnPanels();
    if (bExportingCutFile && ink()) drawRigCutoutsOnPanels();

    if (splitStrip && nSides >= 4) {
      // --- SPLIT STRIP MODE (uniform) ---
      int splitAt = (int)ceil(nSides / 2.0);  // ceil(n/2) panels in first half
      float stripHeight = getStripHeight();
      float splitSpacing = stripHeight + tabDepth_px * 2 + 10 * MM_current;

      // === HALF 1: panels [0..splitAt) ===
      pushMatrix();
      translate(uiSplitHalf1OffsetX * MM_current, uiSplitHalf1OffsetY * MM_current);
      rotate(radians(uiSplitHalf1Rotation));
      if (solidFillHere()) {
        drawSolidColorPanels_Range(shapeColor, 0, splitAt);
      }
      if (!ink()) {
        // fill pass: nothing else
      } else if (sideTextureMode == TEX_WRAP_FULL) {
        drawWrapWall_Range(g, 0, splitAt);
      } else if (sideTextureMode == TEX_STRIP_BENT && stripImg != null) {
        drawTriangleStripTexture_Uniform_Range(g, stripImg, 0, splitAt);
      } else if (sideTextureMode == TEX_PER_PANEL) {
        drawPerPanelTexturesUniform_Range(g, 0, splitAt);
      }
      if (ink()) {
        drawTrapezoids_Range(0, 0, cellTopL_px, cellBaseL_px, cylinderH_px, (cols-1), 0, splitAt, img);
        drawTzFoldlines_Range(0, 0, cellTopL_px, cellBaseL_px, cylinderH_px, (cols-1), 0, splitAt);
        drawTzTopFolds_Range(0, 0, cellTopL_px, cellBaseL_px, cylinderH_px, (cols-1), 0, splitAt, true, true);
      }
      popMatrix();

      // === HALF 2: panels [splitAt..nSides) ===
      pushMatrix();
      translate(uiSplitHalf2OffsetX * MM_current, splitSpacing + uiSplitHalf2OffsetY * MM_current);
      rotate(radians(uiSplitHalf2Rotation));
      if (solidFillHere()) {
        drawSolidColorPanels_Range(shapeColor, splitAt, nSides);
      }
      if (!ink()) {
        // fill pass: nothing else
      } else if (sideTextureMode == TEX_WRAP_FULL) {
        drawWrapWall_Range(g, splitAt, nSides);
      } else if (sideTextureMode == TEX_STRIP_BENT && stripImg != null) {
        drawTriangleStripTexture_Uniform_Range(g, stripImg, splitAt, nSides);
      } else if (sideTextureMode == TEX_PER_PANEL) {
        drawPerPanelTexturesUniform_Range(g, splitAt, nSides);
      }
      if (ink()) {
        drawTrapezoids_Range(0, 0, cellTopL_px, cellBaseL_px, cylinderH_px, (cols-1), splitAt, nSides, img);
        drawTzFoldlines_Range(0, 0, cellTopL_px, cellBaseL_px, cylinderH_px, (cols-1), splitAt, nSides);
        drawTzTopFolds_Range(0, 0, cellTopL_px, cellBaseL_px, cylinderH_px, (cols-1), splitAt, nSides, true, true);
      }
      popMatrix();
    } else {
      // --- NORMAL SINGLE STRIP ---
      pushMatrix();
      // Kresling: shear the WHOLE strip (panels, fold lines, tabs and flaps) into the
      // parallelogram unfolded state. The original strip drawing stays leading — we just
      // apply a shear transform around the strip origin so the top edge slides sideways
      // while the bottom edge (y=0) stays put, and the tabs shear along with it.
      if (kreslingMode && !hollowMode) {
        shearX(kreslingShearAngle());
      }
      // Draw solid colour fill FIRST (always, as background under any texture)
      if (solidFillHere()) {
        drawSolidColorPanels(shapeColor);
      }
      // Draw textured side panels based on mode
      if (!ink()) {
        // fill pass: nothing else
      } else if (sideTextureMode == TEX_WRAP_FULL) {
        drawWrapWall(g);
      } else if (sideTextureMode == TEX_STRIP_BENT && stripImg != null) {
        drawTriangleStripTexture_Uniform(g, stripImg);
      } else if (sideTextureMode == TEX_PER_PANEL) {
        drawPerPanelTexturesUniform(g);
      }
      // Kresling internal fold lines FIRST — so they are emitted first in the SVG and get
      // cut/scored before the outline (keeps the sheet anchored while the outline is cut last).
      if (ink()) {
      if (kreslingMode) drawKreslingFoldlines(0, 0, cellTopL_px, cellBaseL_px, cylinderH_px, (rows-1), kreslingSegments);
      // Then draw outlines and fold lines OVER the texture (original strip stays leading)
      drawTrapezoidsHollow(0, 0, cellTopL_px, cellBaseL_px, cylinderH_px, (cols-1), (rows-1), img);
      drawTzFoldlines(0, 0, cellTopL_px, cellBaseL_px, cylinderH_px, (cols-1), (rows-1));
      drawTzTopFolds(0, 0, cellTopL_px, cellBaseL_px, cylinderH_px, (cols-1), (rows-1));
      }
      popMatrix();
    }
    // Preview and print layer: the wall slits go on top, where fills and textures cannot
    // bury them. The cut file drew them first instead — see the note above the strip.
    if (!bExportingCutFile && ink()) drawConnectionSlitsOnPanels();
    if (!bExportingCutFile && ink()) drawRigCutoutsOnPanels();
    }  // partStrip

    // Use actual strip height to prevent overlap
    float stripHeight = getStripHeight();
    // When split, lids need to be below both halves
    if (splitStrip && nSides >= 4) {
      float splitSpacingLid = stripHeight + tabDepth_px * 2 + 10 * MM_current;
      stripHeight = splitSpacingLid + stripHeight;
    }
    PVector lidBaseSize = getPolygonLidDimensions(nSides, cellBaseL_px, tabDepth_px);
    PVector lidTopSize  = getPolygonLidDimensions(nSides, cellTopL_px, tabDepth_px);
    // When top lid is taller than base lid (inverted frustum), it shifts up by (lidTopSize.y - lidBaseSize.y)
    // so lidSpacing must absorb that extra height to prevent it overlapping the strip.
    float extraLidSpace = max(0, lidTopSize.y - lidBaseSize.y);
    // lidSpacing must clear the LID_SPACING_MARGIN ratio, the bottom tabs, and any extra lid height
    float lidSpacing = max(stripHeight * LID_SPACING_MARGIN, stripHeight + tabDepth_px + extraLidSpace + 2 * MM_current);

    float neckDepth_px2 = tabDepth_px * TAB_DEPTH_FRACTION;
    
    if (partLids()) {
    if (printBotLid) {   // a lid left off the template is not cut or printed
    // Always draw bottom lid outline
    pushMatrix();
    translate((uiLidOffsetX + uiBotLidOffsetX) * MM_current, lidSpacing + (uiLidOffsetY + uiBotLidOffsetY) * MM_current);
    translate(lidBaseSize.x/2, lidBaseSize.y/2); // Move to center
    rotate(radians(uiBotLidRotation)); // Apply rotation
    translate(-lidBaseSize.x/2, -lidBaseSize.y/2); // Move back
    if (solidFillHere()) {
      drawSolidColorLid(nSides, cellBaseL_px, shapeColor);
    }
    drawLidTextureInFrame(false);   // the lid's own image, over the fill
    if (ink()) {
    // Mounting slits for any shape connected to this face — cut before the lid outline.
    drawConnectionSlits(false);
    // If THIS shape is a child, the other half of its pairing mark goes on the lid it mates by.
    drawChildMateMarks(false);
    drawPolygonLidHollow(nSides, cellBaseL_px, neckDepth_px2, tabInset_bot_px, arrowheadFlare_bot_px, false);
    drawLidMarkers(false, img);
    }
    popMatrix();
    }
    
    if (printTopLid) {   // a lid left off the template is not cut or printed
    // Always draw top lid outline
    pushMatrix();
    translate((uiLidOffsetX + uiTopLidOffsetX) * MM_current, lidSpacing + (uiLidOffsetY + uiTopLidOffsetY) * MM_current);
    translate(lidBaseSize.x, lidBaseSize.y - lidTopSize.y);
    translate(lidTopSize.x/2, lidTopSize.y/2); // Move to center
    rotate(radians(uiTopLidRotation)); // Apply rotation
    translate(-lidTopSize.x/2, -lidTopSize.y/2); // Move back
    if (solidFillHere()) {
      drawSolidColorLid(nSides, cellTopL_px, shapeColor);
    }
    drawLidTextureInFrame(true);
    if (ink()) {
    // Mounting slits for any shape connected to this face — cut before the lid outline.
    drawConnectionSlits(true);
    // Scaffold rigs that reach the top lid cut their window here, also before the outline.
    drawRigCutoutsOnTopLid();
    drawChildMateMarks(true);
    drawPolygonLidHollow(nSides, cellTopL_px, neckDepth_px2, tabInset_top_px, arrowheadFlare_top_px, true);
    drawLidMarkers(true, img);
    }
    popMatrix();
    }
    }  // partLids

    // Capture the main-piece bboxes (once) for the distance overlay. Only for a copy drawn
    // whole: with the lids on another page the distances between the pieces mean nothing.
    if (ink() && showDistances && !_piecesCapturedThisFrame && drawPart == PART_ALL) {
      float stripW = nSides * max(cellBaseL_px, cellTopL_px);
      float botX = (uiLidOffsetX + uiBotLidOffsetX) * MM_current;
      float botY = lidSpacing + (uiLidOffsetY + uiBotLidOffsetY) * MM_current;
      float topX = (uiLidOffsetX + uiTopLidOffsetX) * MM_current + lidBaseSize.x;
      float topY = lidSpacing + (uiLidOffsetY + uiTopLidOffsetY) * MM_current + (lidBaseSize.y - lidTopSize.y);
      captureMainPieceBBoxes(stripW, getStripHeight(),
                             botX, botY, lidBaseSize.x, lidBaseSize.y,
                             topX, topY, lidTopSize.x, lidTopSize.y);
    }

    // Base plate (optional): a plate with slits at the bottom-lid tab bases. Placed below
    // the lids by default, then nudged by the user offset (like the lids). Drawn ONCE per
    // frame (during the first shape), so it isn't duplicated across the multi-shape loop.
    if (ink() && baseEnabled && !_baseDrawnThisFrame && partStrip()) {
      pushMatrix();
      float baseAnchorY = lidSpacing + lidBaseSize.y + 20 * MM_current;
      translate(baseOffsetX * MM_current, baseAnchorY + baseOffsetY * MM_current);
      if (baseBoxMode) drawBaseBox(); else drawBasePlate();
      popMatrix();
      _baseDrawnThisFrame = true;
      // Capture the pattern-mm bbox so the base can be dragged in the preview
      _baseAnchorYmm = baseAnchorY / MM_current;
      _baseBBoxX = baseOffsetX;
      _baseBBoxY = _baseAnchorYmm + baseOffsetY;
      float _baseLtotal = baseTwoPlates ? 2 * baseLengthMM : baseLengthMM;
      _baseBBoxW = baseBoxMode ? (baseWidthMM + 2 * baseWallHeightMM) : baseWidthMM;
      _baseBBoxH = baseBoxMode ? (_baseLtotal + 2 * baseWallHeightMM) : _baseLtotal;
      _baseDrawnValid = true;
    }
    
  }
  
  popMatrix();     //
  popStyle();
}

// How many .scad frames the last export wrote, for the on-screen notification.
int lastExportFrameCount = 0;
String lastExportFrameNote = "";  // scaffolds that shared a file or were left out
int lastExportPageCount = 1;  // and how many sheets

void exportPlan() {
  timestamp = month()+"_"+day()+"_"+hour()+"_"+minute()+"_"+second();
  setParams(false);
  drawFrontPDF(); //pdf

  // Internal support frames, one .scad per different scaffold. Written here, while the
  // sketch is still at print scale: the writer works purely in mm and never reads a _px
  // global, but keeping it on this side of the MM_V flip below means a slip cannot go
  // unnoticed at 96 DPI. See FrameSCAD.pde.
  lastExportFrameCount = exportFrameSCAD(frameExportBaseName(), timestamp).size();
  lastExportFrameNote = frameExportNote(lastExportFrameCount);
  exportShapeRecord(frameExportBaseName(), timestamp);

  setParams(true);
  saveFrontFold(); //cut
  saveFrontCalib(); //calibs
}

// Returns the bounding box of one full template (strip + lids) in current pixel units.
// Used to position repeated copies on the page (see nRep).
// .x = total width  (from overallLeft to rightmost edge)
// .y = total height (from overallTop  to bottom of lids)
// .z = overallLeft: x offset from template origin to left edge (≤ 0)
// Also writes overallTop into the ShapeSpec via a companion cachedBBoxTop field —
// the caller must store the result into _s.cachedBBox and _s.cachedBBoxTop themselves.
// This function only sets globals; the draw loop assigns both fields after calling.
PVector getTemplateBBox() {
  float stripH = getStripHeight();
  float gap = 5 * MM_current;

  // When split mode is active, effective strip height is doubled + spacing
  if (splitStrip) {
    float splitSpacing = stripH + tabDepth_px * 2 + 10 * MM_current;
    stripH = splitSpacing + stripH;
  }

  // Simulate the actual strip geometry to get a tight AABB (includes flap corners).
  float[] aabb = computeStripAABB();
  float stripMinX = aabb[0];
  float stripMinY = aabb[1];  // may be < 0 when strip rotates upward (tapered)
  float stripMaxX = aabb[2];

  // Top of the bounding rect: the strip AABB already includes tab extents (added in the
  // AABB simulation), so stripMinY is the true topmost point of the strip + tabs.
  float overallTop = stripMinY;

  // Lids are drawn below lidSpacing from y=0.  Bottom of the whole template.
  // lidSpacing is computed per-branch so we can account for inverted frustum:
  // both lids are bottom-aligned at y = lidSpacing + baseDim.y, but the top lid
  // starts higher by (topDim.y - baseDim.y) when top > base, so lidSpacing must
  // absorb that extra height to prevent the top lid from overlapping the strip.
  float lidBottom;
  float overallLeft, lidRight, bboxW;
  if ((perEdgeMode || cuboidMode) && edgeBot_px != null && edgeTop_px != null) {
    PVector botDim, topDim;
    if (cuboidMode) {
      botDim = getRectangularLidDimensions(edgeBot_px[0], edgeBot_px[1], tabDepth_px);
      topDim = getRectangularLidDimensions(edgeTop_px[0], edgeTop_px[1], tabDepth_px);
    } else {
      botDim = getPolygonLidVarDimensions(edgeBot_px, tabDepth_px);
      topDim = getPolygonLidVarDimensions(edgeTop_px, tabDepth_px);
    }
    float extraLidSpace = max(0, topDim.y - botDim.y);
    float lidSpacing = max(stripH * LID_SPACING_MARGIN, stripH + tabDepth_px + extraLidSpace + 2 * MM_current);
    lidRight   = botDim.x + topDim.x;
    lidBottom  = lidSpacing + botDim.y;  // both lids end at lidSpacing + botDim.y
    _bboxLidTopTemp = lidSpacing - extraLidSpace;
    overallLeft = min(stripMinX, 0);
    bboxW       = max(stripMaxX, lidRight) - overallLeft + gap;
  } else {
    PVector lidBaseDim = getPolygonLidDimensions(nSides, cellBaseL_px, tabDepth_px);
    PVector lidTopDim  = getPolygonLidDimensions(nSides, cellTopL_px, tabDepth_px);
    float extraLidSpace = max(0, lidTopDim.y - lidBaseDim.y);
    float lidSpacing = max(stripH * LID_SPACING_MARGIN, stripH + tabDepth_px + extraLidSpace + 2 * MM_current);
    lidRight   = lidBaseDim.x + lidTopDim.x;
    lidBottom  = lidSpacing + lidBaseDim.y;  // both lids end at lidSpacing + lidBaseDim.y
    _bboxLidTopTemp = lidSpacing - extraLidSpace;
    overallLeft = min(stripMinX, 0);
    bboxW       = max(stripMaxX, lidRight) - overallLeft + gap;
  }

  float bboxH = lidBottom - overallTop + gap;

  // The lid group on its own, for lids printed apart from the strip (Pages.pde)
  _bboxLidWTemp = lidRight + gap;
  _bboxLidHTemp = lidBottom - _bboxLidTopTemp + gap;

  // Every part where it actually is, offsets included, so a lid or strip dragged away from
  // the rest is still inside the template's box (TemplateParts.pde).
  _bboxPartsTemp = templatePartRects();
  float[] rest = tpGroupBox(_bboxPartsTemp, false);
  float[] lids = tpGroupBox(_bboxPartsTemp, true);   // null when both lids are left off
  _bboxStripBoxTemp = new float[]{ rest[0], rest[1], rest[2] + gap, rest[3] + gap };
  _bboxLidBoxTemp   = lids == null ? null : new float[]{ lids[0], lids[1], lids[2] + gap, lids[3] + gap };
  float[] all = tpUnion(rest, lids);
  overallLeft = all[0];
  overallTop  = all[1];
  bboxW = all[2] + gap;
  bboxH = all[3] + gap;

  // Pack overallTop into a temporary global so the draw loop can store it.
  _bboxTopTemp = overallTop;

  return new PVector(bboxW, bboxH, overallLeft);
}
// Temporary variable written by getTemplateBBox(), read immediately after by the draw loop.
float _bboxTopTemp = 0;
float _bboxLidTopTemp = 0, _bboxLidWTemp = 0, _bboxLidHTemp = 0;  // lid group, same frame
float[] _bboxLidBoxTemp, _bboxStripBoxTemp;  // { left, top, w, h }, see getTemplateBBox()
ArrayList<float[]> _bboxPartsTemp;

// Initialise free placement positions from the current auto-grid layout.
// Positions are stored in physical mm, relative to the patX/patY origin.
// Also syncs the result back into the selected ShapeSpec.
void initRepPositions() {
  PVector bbox = getTemplateBBox();
  float top = _bboxTopTemp;
  repPositions = new PVector[nRep];
  for (int i = 0; i < nRep; i++) {
    repPositions[i] = gridOffset(patRotation, bbox, top, i).div(MM_current);
  }
  // Sync to selected shape
  if (shapes != null && selectedShapeIdx >= 0 && selectedShapeIdx < shapes.size()) {
    ShapeSpec sel = shapes.get(selectedShapeIdx);
    sel.repPositions = repPositions;
    sel.repPages = resizedRepPages(sel.repPages, nRep);
  }
}

// Convert a screen pixel coordinate to the pattern-space position in mm
// (relative to the patX/patY origin, along the page). See toCopyMM() for a copy's own frame.
PVector screenToPatternMM(float sx, float sy) {
  return screenToPatternMM(sx, sy, canvasOffsetX, canvasOffsetY, SCREEN_SCALE);
}

// The same for a sheet drawn at (originX, originY) at the given scale, as in the overview.
PVector screenToPatternMM(float sx, float sy, float originX, float originY, float viewScale) {
  float canvasX = (sx - originX) / viewScale;
  float canvasY = (sy - originY) / viewScale;
  // Undo the translate(patX_px, patY_px)
  float rx = canvasX - patX_px;
  float ry = canvasY - patY_px;
  return new PVector(rx / MM_current, ry / MM_current);
}

void drawBottomExportButton() {
  // Skip drawing when cropper is active
  if (cropperActive) return;
  
  pushStyle();
  
  // Draw export bar background (same color as sidebar)
  fill(240, 240, 245);
  noStroke();
  rect(LEFT_SIDEBAR_WIDTH, height - BOTTOM_EXPORT_HEIGHT, width - LEFT_SIDEBAR_WIDTH, BOTTOM_EXPORT_HEIGHT);
  
  // Caption sits directly above the filename field. It used to be drawn 140 px to its left,
  // where it ran into whichever control the flow layout had put there.
  float exportBarX = width - EXPORT_RIGHT_W;
  float fieldTop   = height - BOTTOM_EXPORT_HEIGHT + 18;
  fill(110);
  textAlign(LEFT, BOTTOM);
  uiText(11);
  text("File name", exportBarX, fieldTop - 3);

  // Export success notification: green fading text above the export button
  if (exportNotifyTimer > 0) {
    exportNotifyTimer--;
    float fadeAlpha = min(255, exportNotifyTimer * 3.5);
    fill(30, 160, 60, fadeAlpha);
    textAlign(RIGHT, BOTTOM);
    uiText(12);
    text("Saved: " + exportNotifyPath, width - 10, fieldTop - 3);
  }
  
  popStyle();
}

// ---------------------------------------------------------------------------
// Draw shape parameter info note at the bottom of the A4 page.
// Uses distinct colors per shape for differentiation.
// Called within the A4 canvas coordinate space (0,0 = top-left of page).
// ---------------------------------------------------------------------------
void drawShapeInfoNote() {
  if (shapes == null || shapes.size() == 0) return;
  
  pushStyle();
  textAlign(LEFT, BOTTOM);
  pageText(8 / SCREEN_SCALE);
  
  // Distinct colors for each shape (up to 8, then cycle)
  color[] shapeColors = {
    color(220, 60, 60),    // red
    color(40, 120, 200),   // blue
    color(30, 160, 70),    // green
    color(180, 100, 20),   // orange
    color(130, 50, 180),   // purple
    color(0, 160, 160),    // teal
    color(180, 50, 120),   // magenta
    color(100, 100, 100)   // grey
  };
  
  float margin = 5 * MM;
  float lineH = 10 / SCREEN_SCALE;  // line spacing in px
  float y = heightA4 - margin;
  
  // Draw from bottom up so last shape is lowest
  for (int i = shapes.size() - 1; i >= 0; i--) {
    ShapeSpec s = shapes.get(i);
    color c = shapeColors[i % shapeColors.length];
    fill(c);
    noStroke();
    
    // Build info string
    String name = (s.label != null && !s.label.isEmpty()) ? s.label : ("Shape " + (i + 1));
    float topW = s.cylinder.x / s.nSides;  // per-side top width
    float botW = s.cylinder.y / s.nSides;  // per-side bottom width
    float h = s.cylinder.z;
    float sideDiff = abs(botW - topW);
    float slantH = sqrt(h * h + sideDiff * sideDiff);
    String info = name + ":  " + s.nSides + " sides,  H=" + nf(h, 0, 1) + "mm,  Top=" + nf(topW, 0, 1) + "mm,  Bot=" + nf(botW, 0, 1) + "mm";
    info += ",  Hyp=" + nf(slantH, 0, 1) + "mm";
    if (s.nRep > 1) info += ",  x" + s.nRep;
    
    // Draw color indicator square
    float sq = 6 / SCREEN_SCALE;
    rect(margin, y - lineH + 2, sq, sq);
    // Draw text
    text(info, margin + 9 / SCREEN_SCALE, y);
    
    y -= lineH;
  }
  
  popStyle();
}

// Track bottom export button click to avoid multiple triggers
boolean bottomExportClicked = false;

// Returns the screen rect [x, y, w, h] of the two 3D view mode buttons.
// btn 0 = "Selected", btn 1 = "All"
float[] get3DViewBtnRect(int btnIdx) {
  float btnW = 90, btnH = 28, gap = 6;
  float bx = width - (4 * btnW + 3 * gap + 10);  // Selected, All, Connect, Disconnect
  float by = TOOLBAR_HEIGHT + 10;
  return new float[]{ bx + btnIdx * (btnW + gap), by, btnW, btnH };
}

// Returns the screen rect [x, y, w, h] of the Connect toggle button.
// Wireframe used to sit between All and Connect; it is now one of the three view styles in
// the bottom-right switch (View3DStyle.pde).
float[] getConnectBtnRect() {
  float[] allBtn = get3DViewBtnRect(1);  // "All" button
  float gap = 6;
  return new float[]{ allBtn[0] + allBtn[2] + gap, allBtn[1], allBtn[2], allBtn[3] };
}

// Returns the screen rect [x, y, w, h] of the Disconnect button.
float[] getDisconnectBtnRect() {
  float[] cb = getConnectBtnRect();
  float gap = 6;
  return new float[]{ cb[0] + cb[2] + gap, cb[1], cb[2], cb[3] };
}

// Returns the screen rect [x, y, w, h] of the shape navigation arrow buttons.
// btn 0 = left arrow (◄), btn 1 = right arrow (►)
float[] get3DViewArrowRect(int btnIdx) {
  float arrowW = 32, arrowH = 28, gap = 4;
  // Position them to the left of the mode buttons, with room for the name label
  float[] modeBtn0 = get3DViewBtnRect(0);
  float labelW = 120;
  float bx = modeBtn0[0] - (labelW + 2 * arrowW + gap + 16);
  float by = TOOLBAR_HEIGHT + 10;
  return new float[]{ bx + btnIdx * (arrowW + gap), by, arrowW, arrowH };
}

void draw3DViewModeButtons() {
  if (shapes == null) return;
  pushStyle();
  textAlign(CENTER, CENTER);
  uiText(12);
  
  // --- Selected / All toggle buttons ---
  String[] labels = { "Selected", "All" };
  boolean[] active = { !view3DShowAll, view3DShowAll };
  
  for (int i = 0; i < 2; i++) {
    float[] r = get3DViewBtnRect(i);
    boolean hov = mouseX >= r[0] && mouseX <= r[0]+r[2] && mouseY >= r[1] && mouseY <= r[1]+r[3];
    color bg = active[i] ? color(80, 130, 200) : (hov ? color(60, 70, 100) : color(40, 50, 80));
    fill(bg);
    noStroke();
    rect(r[0], r[1], r[2], r[3], 5);
    fill(255);
    text(labels[i], r[0] + r[2]/2, r[1] + r[3]/2);
  }
  
  // --- Connect toggle button ---
  {
    float[] r = getConnectBtnRect();
    boolean hov = mouseX >= r[0] && mouseX <= r[0]+r[2] && mouseY >= r[1] && mouseY <= r[1]+r[3];
    color bg = connectMode ? color(230, 140, 40) : (hov ? color(60, 70, 100) : color(40, 50, 80));
    fill(bg);
    noStroke();
    rect(r[0], r[1], r[2], r[3], 5);
    fill(255);
    text("Connect", r[0] + r[2]/2, r[1] + r[3]/2);
  }

  // --- Disconnect button (only meaningful while connecting) ---
  {
    float[] r = getDisconnectBtnRect();
    boolean armed = connectMode && connections != null &&
                    selectedConnectionIdx >= 0 && selectedConnectionIdx < connections.size();
    boolean hov = mouseX >= r[0] && mouseX <= r[0]+r[2] && mouseY >= r[1] && mouseY <= r[1]+r[3];
    color bg = !armed ? color(34, 40, 62) : (hov ? color(190, 70, 60) : color(150, 55, 50));
    fill(bg);
    noStroke();
    rect(r[0], r[1], r[2], r[3], 5);
    fill(armed ? 255 : color(105));
    text("Disconnect", r[0] + r[2]/2, r[1] + r[3]/2);
  }

  // --- Connect mode hint + fit warning ---
  if (connectMode) {
    float[] r = getConnectBtnRect();
    textAlign(RIGHT, TOP);
    uiText(11);
    fill(230, 140, 40);
    float hintY = r[1] + r[3] + 6;

    if (selectedFaceShapeIdx < 0 || selectedFaceShapeIdx >= shapes.size()) {
      text("Click a LID of the shape you want to attach", r[0] + r[2], hintY);
    } else {
      ShapeSpec src = shapes.get(selectedFaceShapeIdx);
      String srcName = (src.label != null && !src.label.isEmpty())
                     ? src.label : ("Shape " + (selectedFaceShapeIdx + 1));
      String srcFace = srcName + " · " + faceName(selectedFaceKind, selectedFaceIndex);
      if (faceIsLid(selectedFaceKind)) {
        text("Now click any face — lid or wall — on another shape to join " + srcFace +
             " to it · click the same face again to deselect", r[0] + r[2], hintY);
      } else {
        // A child mates by one of its own lids, so a wall cannot start a join. Say so
        // rather than leaving the next click silently doing nothing.
        text(srcFace + " can host a shape but cannot be attached by — pick a LID to attach with",
             r[0] + r[2], hintY);
      }
    }
    hintY += 16;

    // What the keys and the Disconnect button will act on.
    if (connections != null && selectedConnectionIdx >= 0 && selectedConnectionIdx < connections.size()) {
      Connection c = connections.get(selectedConnectionIdx);
      if (c.childShapeIdx < shapes.size() && c.parentShapeIdx < shapes.size()) {
        ShapeSpec ch = shapes.get(c.childShapeIdx);
        String chName = (ch.label != null && !ch.label.isEmpty())
                      ? ch.label : ("Shape " + (c.childShapeIdx + 1));
        ShapeSpec ph = shapes.get(c.parentShapeIdx);
        String phName = (ph.label != null && !ph.label.isEmpty())
                      ? ph.label : ("Shape " + (c.parentShapeIdx + 1));
        fill(150, 200, 255);
        text("Selected: " + chName + " on " + phName + " · " + faceName(c.parentFaceKind, c.parentFaceIndex) +
             ", mating by its " + (c.childFlipped ? "TOP" : "BOTTOM") + " lid",
             r[0] + r[2], hintY);
        hintY += 16;
        text("F flips · drag or arrows move (Shift = 5mm) · , . spin · Del detaches · Ctrl+Z undo",
             r[0] + r[2], hintY);
        hintY += 16;

        if (connectionNeedsNoCut(c)) {
          // Say so, or the missing slit ring reads as something having gone wrong.
          fill(120, 220, 160);
          text(connectionCutsInner(c)
                 ? "Rims match — slits for the inner tabs only; the outer edges tab together, fixed centred"
                 : "Rims match — no slits cut; the two tab together at the lid, fixed centred",
               r[0] + r[2], hintY);
          if (holesLinked(c)) {
            hintY += 16;
            text("The holes have been made equal — changing one shape's inner size changes the other's too",
                 r[0] + r[2], hintY);
          }
          if (c.continueWrap) {
            hintY += 16;
            text("Texture wraps across this joint — , . turn it one panel at a time",
                 r[0] + r[2], hintY);
          }
        } else if (!connectionFitsInParentFrame(c)) {
          // Warn when the footprint runs off the edge of its host face — a slit ring crossing
          // an outline, or a wall's fold lines, destroys the piece.
          fill(230, 60, 60);
          text(c.onLid() && ph.hollowMode ? "Slits miss the ring or run too close to its edge — move it or change a size"
                         : c.onLid() ? "Footprint overhangs the host lid — move it inward"
                         : "Footprint reaches the panel's fold lines — move it inward",
               r[0] + r[2], hintY);
        }
      }
    }
  }

  // --- Shape navigation arrows + name label (only when multiple shapes exist) ---
  if (shapes.size() > 1) {
    // Arrow buttons
    String[] arrows = { "\u25c4", "\u25ba" };
    boolean[] enabled = { selectedShapeIdx > 0, selectedShapeIdx < shapes.size() - 1 };
    for (int i = 0; i < 2; i++) {
      float[] r = get3DViewArrowRect(i);
      boolean hov = mouseX >= r[0] && mouseX <= r[0]+r[2] && mouseY >= r[1] && mouseY <= r[1]+r[3];
      color bg = !enabled[i] ? color(30, 35, 55) : (hov ? color(60, 70, 100) : color(40, 50, 80));
      fill(bg);
      noStroke();
      rect(r[0], r[1], r[2], r[3], 5);
      fill(enabled[i] ? 255 : color(100));
      text(arrows[i], r[0] + r[2]/2, r[1] + r[3]/2);
    }
    // Name / number label to the right of the right arrow
    float[] rR = get3DViewArrowRect(1);
    float labelW = 120, labelH = 28, labelGap = 6;
    float lx = rR[0] + rR[2] + labelGap;
    float ly = rR[1];
    ShapeSpec cur = shapes.get(selectedShapeIdx);
    String shapeName = (cur.label != null && !cur.label.isEmpty())
      ? cur.label
      : "Shape " + (selectedShapeIdx + 1);
    fill(40, 50, 80);
    noStroke();
    rect(lx, ly, labelW, labelH, 5);
    fill(220);
    textAlign(CENTER, CENTER);
    uiText(11);
    // Clip text to fit — Processing has no built-in clip, so truncate manually
    String display = shapeName;
    while (textWidth(display) > labelW - 8 && display.length() > 1) {
      display = display.substring(0, display.length() - 1);
    }
    if (!display.equals(shapeName)) display = display.substring(0, display.length() - 1) + "\u2026";
    text(display, lx + labelW/2, ly + labelH/2);
  }
  popStyle();
}

void windowResized() {
  // No forced re-size here: calling surface.setSize() from inside windowResized() re-enters
  // the JOGL event thread and deadlocks it. MIN_WIN_W / MIN_WIN_H are the supported minimum
  // -- below them the export bar clips at the right edge rather than overlapping itself.
  relayout();
}

// The single place that reacts to the window size. Everything that caches a coordinate or a
// buffer size must be refreshed from here, so there is one layout authority instead of the
// three that used to walk through each other.
void relayout() {
  // ControlP5's hit-testing is clamped to the size it was built at; tell it the new one or
  // every control below the old height stops responding.
  syncControlP5Bounds();

  // The export bar decides its own height (it wraps on narrow windows), so it goes first —
  // everything below reads BOTTOM_EXPORT_HEIGHT.
  updateExportControlPositions();

  // Do NOT allocate the P3D buffer here. Dragging a window edge fires windowResized() on
  // every mouse move, and building a P3D framebuffer per event stalls the drag hard enough
  // that the window looks like it cannot be resized at all. Flag it and rebuild once, in
  // draw(), after the size has settled.
  view3DBufferDirty = true;
  if (mini3DBuffer == null) {
    mini3DBuffer = createGraphics(MINI_3D_WIDTH, MINI_3D_HEIGHT, P3D);
  }

  if (toolbar != null) toolbar.setup();      // the Info button is anchored to the right edge
  if (sidebar != null) sidebar.relayout();   // panel rect + contentY, then rebuild the tabs

  updateSidebarControlsVisibility();
  fitPageToCanvas();                          // the page follows the window
  updateExportControlPositions();             // re-run: the sidebar pass can resize widgets
}

// The 3D view is blitted at (LEFT_SIDEBAR_WIDTH, TOOLBAR_HEIGHT) into the area above the
// export bar. Sizing the buffer to the window minus the toolbar rendered 90 px that the
// export bar then painted over, and pushed the scene 45 px below the visible centre.
// Diagnostic overlay, toggled with F9. Draws a crosshair at the mouse position Processing
// reports, so a mismatch between that and the real cursor is visible at a glance.
boolean debugCursor = false;

void drawDebugCursor() {
  if (!debugCursor) return;
  pushStyle();
  stroke(255, 0, 0);
  strokeWeight(1);
  line(mouseX - 40, mouseY, mouseX + 40, mouseY);
  line(mouseX, mouseY - 40, mouseX, mouseY + 40);
  noFill();
  ellipse(mouseX, mouseY, 16, 16);
  fill(255, 0, 0);
  noStroke();
  textAlign(LEFT, TOP);
  uiText(12);
  text("mouse " + mouseX + "," + mouseY
     + "   win " + width + "x" + height
     + "   pixel " + pixelWidth + "x" + pixelHeight
     + "   density " + pixelDensity + "/" + displayDensity(),
     12, height - 18);
  popStyle();
}

// True when the pointer is over the drawing area rather than the surrounding chrome. Any
// pick that works in page coordinates must be gated on this.
boolean mouseInCanvasArea() {
  return mouseX >= LEFT_SIDEBAR_WIDTH &&
         mouseY >= TOOLBAR_HEIGHT &&
         mouseY <= height - BOTTOM_EXPORT_HEIGHT;
}

// Set by relayout(); acted on once per frame by ensureView3DBuffer().
boolean view3DBufferDirty = true;

void ensureView3DBuffer() {
  if (!view3DBufferDirty && view3DBuffer != null
      && view3DBuffer.width == view3DBufW() && view3DBuffer.height == view3DBufH()) return;
  view3DBufferDirty = false;
  if (view3DBuffer == null || view3DBuffer.width != view3DBufW() || view3DBuffer.height != view3DBufH()) {
    view3DBuffer = createGraphics(view3DBufW(), view3DBufH(), P3D);
  }
}

int view3DBufW() { return max(1, width  - LEFT_SIDEBAR_WIDTH); }
int view3DBufH() { return max(1, height - TOOLBAR_HEIGHT - BOTTOM_EXPORT_HEIGHT); }





/* Explaination for reference 
drawPlan(img)
 --> Prepares basic styles: pushStyle(); rectMode(CORNER); strokeWeight(1);.
 --> Opens a local positioning block: pushMatrix();.
 --> It has two paths depending on whether you’re in per-edge mode:
 
 A) If perEdgeMode is true and edgeTop_px/edgeBot_px are set:
 --> Draws the side panels and fold lines per edge:
 --> drawTrapezoidsPerEdge(0, 0, edgeTop_px, edgeBot_px, cylinderH_px, (cols-1), true);
 --> drawTzFoldlinesPerEdge(0, 0, edgeTop_px, edgeBot_px, cylinderH_px, (cols-1));
 Computes side size for spacing lids:
 --> PVector sideSize = getTrapezoidsDimensions(0, 0, cellTopL_px, cellBaseL_px, cylinderH_px, (cols-1), (rows-1));
 --> Moves down to the lids area: translate(0, 1.2f * sideSize.y);
 --> Sets lid “neck” depth: float neckDepth_px2 = tabDepth_px * 0.2f;
 --> Bottom lid (based on bottom edges):
 --> botOff = getPolygonLidVarOffset(edgeBot_px, tabDepth_px);
 --> botDim = getPolygonLidVarDimensions(edgeBot_px, tabDepth_px);
 --> translate(botOff.x, botOff.y);
 --> drawPolygonLidVar_Legacy(edgeBot_px, neckDepth_px2, tabInset_bot_px, arrowheadFlare_bot_px);
 --> Move to top lid spot:
 --> topDim = getPolygonLidVarDimensions(edgeTop_px, tabDepth_px);
 --> translate(botDim.x, botDim.y - topDim.y);
 --> topOff = getPolygonLidVarOffset(edgeTop_px, tabDepth_px);
 --> translate(topOff.x, topOff.y);
 --> drawPolygonLidVar_Legacy(edgeTop_px, neckDepth_px2, tabInset_top_px, arrowheadFlare_top_px);
 
 B) Otherwise (uniform prism):
 --> Draws side panels and fold lines for a regular layout:
 --> drawTrapezoids(0, 0, cellTopL_px, cellBaseL_px, cylinderH_px, (cols-1), (rows-1), img);
 The last flag img is the one you pass from the exporter:
 --> In PDF: drawPlan(true) → ask to include images
 --> In SVG: drawPlan(false) → dont include images
 --> drawTzFoldlines(0, 0, cellTopL_px, cellBaseL_px, cylinderH_px, (cols-1), (rows-1));
 --> drawTzTopFolds(0, 0, cellTopL_px, cellBaseL_px, cylinderH_px, (cols-1), (rows-1));
 Compute size to place lids:
 --> sideSize = getTrapezoidsDimensions(0, 0, cellTopL_px, cellBaseL_px, cylinderH_px, (cols-1), (rows-1));
 --> Move to lids area: translate(0, 1.2f * sideSize.y);
 --> Set neck depth: neckDepth_px2 = tabDepth_px * 0.2f;
 Compute lid sizes:
 --> lidBaseSize = getPolygonLidDimensions(nSides, cellBaseL_px, tabDepth_px);
 --> lidTopSize = getPolygonLidDimensions(nSides, cellTopL_px, tabDepth_px);
 --> Draw bottom and top lids:
 --> drawPolygonLid(nSides, cellBaseL_px, neckDepth_px2, tabInset_bot_px, arrowheadFlare_bot_px);
 --> Move to top lid: translate(lidBaseSize.x, lidBaseSize.y - lidTopSize.y);
 --> drawPolygonLid(nSides, cellTopL_px, neckDepth_px2, tabInset_top_px, arrowheadFlare_top_px);
 Close the local positioning and styles: popMatrix(); popStyle();.
 */


//20251030 - added UI V1
//20251103 - corrected the button range, added labels, added locking mechanism
//20251103 - added advanced functions + extra info for the designer
//20251104 - added additional functions to control the shape + remove folding lines for cylinders
//20251105 - horrible attempt at adding varability
//20251105 - first draft variability with gpt5 + gemini
//20251112 - fixed dashlines between panels
//20251112 - texture editting v1 --> current images do not skew
//20251121 - fixed texturing on the skewed edges
//20251124 - texturing can now be printed for non-variable mode /w copilot
//20251125 - texturing for per-edge mode ready /w code gemini
//20251126 - texturing along the strip with continous image /w gemini
//20251127 - added texturing to lids + texuring ui 
//20251128 - improved readabilyt of code with claude 4.5 + feedback from Bas van Rossem 
//20251129 - added 3D view mode + toolbar integration
//20251130 - fixed texture orientation in 3D view + minor toolbar fixes
//----------------------------------------------------------------------------------
