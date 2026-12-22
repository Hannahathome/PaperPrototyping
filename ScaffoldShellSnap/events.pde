////----------------------------------------------------------------------
//// all actions done with buttons and mouse drag
////--------------------------------------------------------------

void mousePressed() {
  // Face-selection toggle bookkeeping — reset on every press so a press that never reaches
  // a face (a button, the sidebar) cannot leave a stale flag for mouseReleased to act on.
  _facePressWasSelected = false;
  _connDragMoved = false;

  // Check cropper first (highest priority when active)
  if (cropperActive && imageCropper != null) {
    imageCropper.handleMousePressed();
    return;
  }
  
  // Everything from here to the export-bar check converts the pointer into page coordinates
  // and picks whatever sits under it. That is only meaningful over the canvas: over the
  // sidebar or the toolbar, screenToPatternMM() still returns a page position, and a pick
  // there swallows the click before the UI ever sees it.
  //
  // It used to be masked because the page was drawn at a fixed 1:1 scale in the top-left of
  // the canvas, so chrome coordinates mapped outside every shape. Now that the page scales to
  // fill the canvas, they map straight onto it -- which is why the buttons stopped responding
  // as soon as the window was resized.
  if (mouseInCanvasArea()) {
  if (handlePageBarClick()) return;
  if (handleOverviewClick()) return;

  // Assembly template piece drag — check before UI so clicks on the canvas work
  if (assemblyMode && assemblyShowTemplate && activeAssembly != null && !view3DMode) {
    float pxX = (mouseX - canvasOffsetX) / SCREEN_SCALE - patX_px;
    float pxY = (mouseY - canvasOffsetY) / SCREEN_SCALE - patY_px;
    int piece = pickAsmPiece(activeAssembly, pxX, pxY);
    if (piece >= 0) {
      asmDragPiece = piece;
      asmDragOffset.set(pxX - activeAssembly._pieceTX[piece],
                        pxY - activeAssembly._pieceTY[piece]);
      return;
    }
  }

  // Marker free-placement pick — drag individual markers on either lid of the selected shape
  if (markerFreePlace && markerLids != 0 && !view3DMode) {
    float half = Marker_Size * (9.0 / 7.0) / 2.0;
    for (int li = 0; li < 2; li++) {
      boolean isTop = (li == 0);
      if ((markerLids & markerLidFlag(isTop)) == 0) continue;
      PVector p = pointerOnMarkerLid(isTop);
      if (p == null) continue;
      ArrayList<PVector> offs = markerOffsetsFor(isTop);
      ensureMarkerOffsets(offs);
      for (int i = offs.size() - 1; i >= 0; i--) {
        PVector off = offs.get(i);
        if (abs(p.x - off.x) <= half && abs(p.y - off.y) <= half) {
          draggedMarkerIdx = i;
          draggedMarkerTop = isTop;
          markerDragOffset.set(p.x - off.x, p.y - off.y);
          return;
        }
      }
    }
  }

  // Wall-connection drag pick — grab the slit ring of a child mounted on a side panel and
  // move it on the page. The 3D view can only offer this when the wall happens to be facing
  // you; here it is always available, and exact.
  if (!view3DMode && connections != null && !connections.isEmpty()) {
    PVector mMM = stripPointerMM();
    int picked = mMM == null ? -1 : pickPanelConnectionAt(mMM.x, mMM.y);
    if (picked >= 0) {
      Connection pc = connections.get(picked);
      PVector local = panelConnectionLocalAt(pc, mMM.x, mMM.y);
      if (local != null) {
        selectedConnectionIdx = picked;
        draggedPanelConnIdx   = picked;
        panelConnDragGrab.set(local.x - pc.posLocal.x, local.y - pc.posLocal.y);
        pushConnectionUndo("");   // once per grab, as with the 3D drag
        return;
      }
    }
  }

  // Base slit (mounting cutout) drag pick — move each shape's slit pattern within the base
  if (baseSlitFreePlace && (baseEnabled || baseOnly) && _baseDrawnValid && !view3DMode) {
    PVector mMM = basePointerMM();
    float bcx = _baseBBoxX + _baseBBoxW / 2.0;
    float bcy = _baseBBoxY + _baseBBoxH / 2.0;
    ensureBaseSlitOffsets();
    for (int i = baseSlitOffsets.size() - 1; i >= 0; i--) {
      PVector off = baseSlitOffsets.get(i);
      float cx = bcx + off.x, cy = bcy + off.y;
      if (dist(mMM.x, mMM.y, cx, cy) <= baseSlitRadiusMM(i)) {
        draggedSlitIdx = i;
        slitDragGrab.set(mMM.x - cx, mMM.y - cy);
        return;
      }
    }
  }

  // Base plate drag pick — move the whole base cutout in the preview
  if ((baseEnabled || baseOnly) && _baseDrawnValid && !view3DMode) {
    PVector mMM = basePointerMM();
    if (mMM.x >= _baseBBoxX && mMM.x <= _baseBBoxX + _baseBBoxW &&
        mMM.y >= _baseBBoxY && mMM.y <= _baseBBoxY + _baseBBoxH) {
      draggedBase = true;
      baseDragGrab.set(mMM.x - _baseBBoxX, mMM.y - _baseBBoxY);
      return;
    }
  }

  // Free placement drag pick — check before UI so clicks on the canvas work
  if (freePlacementMode && !view3DMode) {
    int[] picked = pickShape(mouseX, mouseY);
    if (picked[0] >= 0) {
      // Select the tapped shape if it's different
      if (picked[0] != selectedShapeIdx) {
        saveGlobalsTo(shapes.get(selectedShapeIdx));
        selectedShapeIdx = picked[0];
        loadGlobalsFrom(shapes.get(selectedShapeIdx));
        setParams(false);
        syncUIToSelectedShape();
      }
      selectedRepIdx  = picked[1];
      selectedLidPart = picked[2] == 1;
      draggedLidPart  = selectedLidPart;
      draggedShapeIdx = picked[0];
      draggedRepIdx   = picked[1];
      PVector mMM = screenToPatternMM(mouseX, mouseY);
      PVector rp  = draggedRepPosition();
      dragOffset.set(mMM.x - rp.x, mMM.y - rp.y);
      // One piece of the template, unless Shift is held (TemplateParts.pde)
      draggedPartKind = (keyPressed && keyCode == SHIFT) ? TP_NONE
                      : partUnderPointer(shapes.get(picked[0]), picked[1], picked[2] == 1, mMM);
      partDragLastMM.set(mMM);
      return;
    }
  }
  
  // Cutout drag pick — check on canvas in 2D mode
  if (!view3DMode && cutouts != null && cutouts.size() > 0) {
    PVector mMM = cutoutPointerMM();
    // Transform mouse into lid-rotated coordinate space
    PVector lidC = getTopLidCenterMM();
    float angle = -radians(uiTopLidRotation);
    float dx = mMM.x - lidC.x;
    float dy = mMM.y - lidC.y;
    float rmx = lidC.x + dx * cos(angle) - dy * sin(angle);
    float rmy = lidC.y + dx * sin(angle) + dy * cos(angle);
    int picked = selectCutoutAt(rmx, rmy);
    if (picked >= 0) {
      draggedCutoutIdx = picked;
      cutoutDragOffset.set(rmx - cutouts.get(picked).x_mm, rmy - cutouts.get(picked).y_mm);
      syncCutoutPosControls(cutouts.get(picked).x_mm, cutouts.get(picked).y_mm);
      return;
    }
  }
  
  }

  // Reset bottom export button click state
  bottomExportClicked = false;
  
  // 3D view mode overlay buttons (Selected / All) + shape nav arrows
  if (view3DMode) {
    // Mode toggle buttons
    for (int i = 0; i < 2; i++) {
      float[] r = get3DViewBtnRect(i);
      if (mouseX >= r[0] && mouseX <= r[0]+r[2] && mouseY >= r[1] && mouseY <= r[1]+r[3]) {
        view3DShowAll = (i == 1);
        return;
      }
    }
    // Textured / Scaffold / Wireframe switch, bottom right
    if (handle3DStyleClick()) return;
    // Connect toggle button
    {
      float[] r = getConnectBtnRect();
      if (mouseX >= r[0] && mouseX <= r[0]+r[2] && mouseY >= r[1] && mouseY <= r[1]+r[3]) {
        connectMode = !connectMode;
        if (!connectMode) clearFaceSelection();
        println("[Connection] Connect mode: " + connectMode);
        return;
      }
    }
    // Disconnect button
    {
      float[] r = getDisconnectBtnRect();
      if (mouseX >= r[0] && mouseX <= r[0]+r[2] && mouseY >= r[1] && mouseY <= r[1]+r[3]) {
        if (connectMode) disconnectSelected();
        return;
      }
    }
    // Shape navigation arrows
    if (shapes != null && shapes.size() > 1) {
      for (int i = 0; i < 2; i++) {
        float[] r = get3DViewArrowRect(i);
        if (mouseX >= r[0] && mouseX <= r[0]+r[2] && mouseY >= r[1] && mouseY <= r[1]+r[3]) {
          int next = selectedShapeIdx + (i == 0 ? -1 : 1);
          if (next >= 0 && next < shapes.size()) {
            selectedShapeIdx = next;
            followSelectionToPage();
            loadGlobalsFrom(shapes.get(selectedShapeIdx));
            setParams(false);
          }
          return;
        }
      }
    }

    // Connect mode: click a lid face to attach the SELECTED shape to it, or to grab a
    // connection that is already there. faceHits was filled by draw3DView() while the 3D
    // transform was applied, so this is a plain point-in-polygon test.
    if (connectMode && shapes != null) {
      float bx = mouseX - LEFT_SIDEBAR_WIDTH;
      float by = mouseY - TOOLBAR_HEIGHT;
      FaceHit f = pickFace(bx, by);
      if (f != null) {
        PVector local = faceScreenToLocal(f, bx, by);

        // Precedence on a face click:
        //   1. a connection under the pointer  -> grab it (drag / select for Del)
        //   2. a LID already picked on ANOTHER shape -> join them
        //   3. otherwise -> make this the picked face
        int hit = pickConnectionOnFace(f, local);

        // A child always mates by one of its own LIDS, so only a lid can start a join. A
        // wall can host one, and can be selected to reach the child sitting on it, but it
        // cannot be the face that attaches.
        boolean canStartJoin = selectedFaceShapeIdx >= 0 &&
                               selectedFaceShapeIdx != f.shapeIdx &&
                               faceIsLid(selectedFaceKind);

        if (hit < 0 && canStartJoin) {
          // Two-click connect. The FIRST face picked is the child's mating lid, so picking
          // the child's top face gives a top-to-top joint and the child is turned over —
          // that is what childFlipped means to the 3D pose and to the slit ring.
          int childIdx = selectedFaceShapeIdx;
          boolean childUsesTop = faceIsTopLid(selectedFaceKind);
          hit = addConnection(f.shapeIdx, childIdx, f.kind, f.index, new PVector(0, 0));
          if (hit >= 0) {
            connections.get(hit).childFlipped = childUsesTop;
            println("[Connection] " + (childUsesTop ? "top" : "bottom") + " of shape " + childIdx +
                    " -> " + f.name() + " of shape " + f.shapeIdx);
          }
          _facePressWasSelected = false;
          selectFace(f.shapeIdx, f.kind, f.index);   // host face stays lit for the next join
        } else {
          // Remember whether it was already picked; mouseReleased turns that into a
          // deselect if the pointer never moved.
          _facePressWasSelected = isFaceSelected(f.shapeIdx, f.kind, f.index);
          selectFace(f.shapeIdx, f.kind, f.index);
          // Clicking a face that hosts a child, but missing its footprint, still selects
          // that child — otherwise it could not be disconnected.
          if (hit < 0) hit = nearestConnectionOnFace(f, local);
        }

        selectedConnectionIdx = hit;   // -1 when the face holds nothing
        // A wall turns edge-on far more readily than a lid, and there the face's two screen
        // axes collapse onto one line. Select it, but do not arm a drag that could only
        // fling the child somewhere arbitrary — the arrow keys and the flat pattern still
        // move it.
        if (hit >= 0 && faceMappingUsable(f)) {
          draggedConnectionIdx = hit;
          draggedFace          = f;
          Connection c = connections.get(hit);
          connDragGrab.set(local.x - c.posLocal.x, local.y - c.posLocal.y);
          // Once per grab, not once per frame — mouseDragged must not push.
          pushConnectionUndo("");
        }
        return;
      }
    }

    // Not connecting: a click picks the shape under it, the same way clicking a shape on the
    // flat pattern does. Resolved on RELEASE, because a press here also starts a camera
    // orbit — only a click that does not move should change the selection.
    if (!connectMode && shapes != null && shapes.size() > 1) {
      FaceHit f = pickFace(mouseX - LEFT_SIDEBAR_WIDTH, mouseY - TOOLBAR_HEIGHT);
      _shapePressIdx  = (f != null) ? f.shapeIdx : -1;
      _shapePressMoved = false;
      // Deliberately no `return`: the orbit handler still needs this press.
    }
  }

  // Template edit mode - handle thumbnail clicks
  if (platonicEditMode) {
    handleTemplateEditModeClick();
    return; // Don't process other UI when in edit mode
  }
  
  // Check if clicking in mini 3D view
  if (isMouseInMini3DView()) {
    isDraggingMini3D = true;
    return;
  }
  
  // Check toolbar first (before other UI)
  if (toolbar != null && toolbar.mousePressed()) {
    return;  // Toolbar handled the click
  }
  
  // Check sidebar next
  if (sidebar != null && sidebar.mousePressed()) {
    return;  // Sidebar handled the click
  }
  
  // Check lid movement buttons (must be after sidebar check to allow proper visibility)
  if (checkLidButtonPress()) {
    return;  // Lid button was pressed
  }
  
  // Other mouse handling can go here if needed
}

void mouseMoved() {
  // Update toolbar hover states
  if (toolbar != null) {
    toolbar.mouseMoved();
  }
  
  // Update sidebar hover states
  if (sidebar != null) {
    sidebar.mouseMoved();
  }
}

// Keyboard shortcuts are switched off: everything is done with the mouse. The handlers below
// are kept so they can be switched back on by setting this to true. Typing in the image
// cropper is text input, not a shortcut, and keeps working either way.
final boolean KEY_SHORTCUTS_ENABLED = false;

void keyPressed() {
  // When the texture cropper is open, route all key events to it
  if (cropperActive && imageCropper != null) {
    imageCropper.handleKeyPressed(key, keyCode);
    return;
  }
  // Processing quits the sketch on Escape by default; with shortcuts off that is swallowed
  // too, so a stray key press cannot close the window and lose the work.
  if (!KEY_SHORTCUTS_ENABLED) {
    if (key == ESC) key = 0;
    return;
  }
  
  // Check if any ControlP5 textfield has focus - if so, ignore keyboard shortcuts
  if (cp5__prism != null && cp5__prism.isMouseOver()) {
    return; // Let ControlP5 handle the key event
  }
  
  // F9 toggles a crosshair drawn at (mouseX, mouseY). If it does not sit exactly under the
  // real cursor, the mouse coordinates Processing reports disagree with the window -- a
  // display-scaling problem, not a layout one. If it tracks the cursor perfectly but a button
  // still will not click, the fault is in that button's hit test.
  if (keyCode == 120) {   // F9
    debugCursor = !debugCursor;
    println("[Debug] cursor overlay: " + debugCursor
      + "  win=" + width + "x" + height
      + "  pixel=" + pixelWidth + "x" + pixelHeight
      + "  pixelDensity=" + pixelDensity
      + "  displayDensity=" + displayDensity());
    return;
  }

  // Undo / redo for connection editing. Deliberately ahead of every mode-specific handler,
  // and not gated on connectMode: a join can be made in the 3D view and then moved on the
  // flat pattern, so the two would otherwise disagree about whether it can be taken back.
  // Ctrl+Z undoes, Ctrl+Y or Ctrl+Shift+Z redoes. See ConnectionUndo.pde for what is covered.
  // keyCode, not key: with Ctrl held, Java delivers Ctrl+Z as the control character 26
  // rather than 'z', so testing `key` would never match. keyCode stays 'Z' (90).
  if (keyEvent != null && (keyEvent.isControlDown() || keyEvent.isMetaDown())) {
    if (keyCode == 'Z' && keyEvent.isShiftDown()) { redoConnections(); return; }
    if (keyCode == 'Z')                           { undoConnections(); return; }
    if (keyCode == 'Y')                           { redoConnections(); return; }
  }

  if ((key == 'o' || key == 'O') && _pageBarDrawn) {
    pageOverview = !pageOverview;
    redraw();
    return;
  }
  if (key == 'e' || key == 'E') {
    bSavePDF = true;
  }
  if (key == 'g' || key == 'G') {
    view3DMode = !view3DMode;
    if (toolbar != null) toolbar.update();
    println("[Keys] 3D view mode: " + view3DMode);
  }
  if (key == 'm' || key == 'M') {
    showMini3DView = !showMini3DView;
    println("[Keys] Mini 3D view toggle: " + showMini3DView);
  }
  if (key == 'r' || key == 'R') {
    reset3DView();
    println("[Keys] 3D view reset");
  }
  
  // Platonic solids test mode controls
  if (key == 'k' || key == 'K') {
    platonicTestMode = !platonicTestMode;
    if (toolbar != null) toolbar.update();
    println("[Keys] Platonic test mode: " + platonicTestMode);
  }
  if (platonicTestMode && (key == 't' || key == 'T')) {
    platonicShowTabs = !platonicShowTabs;
    println("[Keys] Platonic tabs: " + platonicShowTabs);
  }
  if (platonicTestMode && key == '0') {
    platonicSelectedSolid = -1;
    println("[Keys] Platonic: Gallery view");
  }
  if (platonicTestMode && key >= '1' && key <= '5') {
    platonicSelectedSolid = key - '1';
    println("[Keys] Platonic: " + SOLID_NAMES[platonicSelectedSolid]);
  }
  if (platonicTestMode && (key == '+' || key == '=')) {
    platonicTestScale += 20;
    println("[Keys] Platonic scale: " + platonicTestScale);
  }
  if (platonicTestMode && (key == '-' || key == '_')) {
    platonicTestScale = max(50, platonicTestScale - 20);
    println("[Keys] Platonic scale: " + platonicTestScale);
  }
  // Template system test
  if (key == 'p' || key == 'P') {
    println("[Keys] Generating production templates...");
    generateProductionTemplates();
  }
  
  // Zoom controls (Ctrl+ and Ctrl-)
  if (view3DMode && keyCode == CONTROL) {
    // Control key is held, check for +/- or =/minus
  }
  if (view3DMode && (key == '+' || key == '=')) {
    zoom3D += 5.0;
    zoom3D = constrain(zoom3D, 20, 300);
    println("[Zoom] 3D zoom in: " + zoom3D);
  }
  if (view3DMode && (key == '-' || key == '_')) {
    zoom3D -= 5.0;
    zoom3D = constrain(zoom3D, 20, 300);
    println("[Zoom] 3D zoom out: " + zoom3D);
  }
  
  // Skip per-edge and control mode if in platonic test mode
  if (platonicTestMode) return;
  
  // Template edit mode controls
  if (platonicEditMode) {
    // Size adjustment with +/- keys
    if (key == '+' || key == '=') {
      if (selectedTemplate != null) {
        selectedTemplate.edgeLength_mm = min(200, selectedTemplate.edgeLength_mm + 1);
        println("[Edit Mode] Edge length: " + selectedTemplate.edgeLength_mm + " mm");
      }
    }
    if (key == '-' || key == '_') {
      if (selectedTemplate != null) {
        selectedTemplate.edgeLength_mm = max(10, selectedTemplate.edgeLength_mm - 1);
        println("[Edit Mode] Edge length: " + selectedTemplate.edgeLength_mm + " mm");
      }
    }
    return; // Block other controls when in edit mode
  }
  
  // Connect mode: DELETE removes the selected connection, , / . spin the child on its face,
  // the arrows nudge it across the face. The arrows matter most on a wall, which the 3D view
  // often shows edge-on or hides altogether — there they are the only way to place it
  // without going to the flat pattern.
  if (connectMode && connections != null &&
      selectedConnectionIdx >= 0 && selectedConnectionIdx < connections.size()) {
    Connection selConn = connections.get(selectedConnectionIdx);
    if (key == DELETE || key == BACKSPACE) {
      disconnectSelected();
      return;
    }
    if (key == 'f' || key == 'F') {
      flipSelectedConnection();   // swap which lid of the child mates with the host face
      return;
    }
    if (key == ',' || key == '<' || key == '.' || key == '>') {
      pushConnectionUndo("spin:" + selectedConnectionIdx);   // a held key is one step
      selConn.spinDeg += ((key == ',' || key == '<') ? -1 : 1) * connectionSpinStepDeg(selConn);
      wrapSnapJointSpin(selConn);
      // Spinning changes how far the footprint reaches, so a child sitting flush against a
      // fold line has to be re-settled or it creeps over the edge.
      snapConnectionInParentFrame(selConn);
      return;
    }
    if (key == CODED) {
      float stepMM = (keyEvent != null && keyEvent.isShiftDown()) ? CONNECTION_NUDGE_COARSE_MM
                                                                  : CONNECTION_NUDGE_FINE_MM;
      if (keyCode == LEFT)  { nudgeSelectedConnection(-stepMM, 0); return; }
      if (keyCode == RIGHT) { nudgeSelectedConnection( stepMM, 0); return; }
      if (keyCode == UP)    { nudgeSelectedConnection(0, -stepMM); return; }
      if (keyCode == DOWN)  { nudgeSelectedConnection(0,  stepMM); return; }
    }
  }

  // Delete selected cutout with DELETE or BACKSPACE
  if ((key == DELETE || key == BACKSPACE) && selectedCutoutIndex >= 0) {
    removeSelectedCutout();
    return;
  }
  
  if (key >= '1' && key <= '4') {
    controlMode = key-'0';
  }
  // --- Per-edge controls--> now kinda  janky but he they work
  if (key == 'P' || key == 'p') {
    togglePerEdgeMode();
    return;
  }

  if (!perEdgeMode) return;
  if (key == '[') {
    selectPreviousEdge();
    return;
  }
  if (key == ']') {
    selectNextEdge();
    return;
  }
  boolean shift = keyEvent != null && (keyEvent.isShiftDown());
  if (key == 'T') {
    incrementTopEdge(+ (shift ? stepCoarse : stepFine));
    return;
  }
  if (key == 't') {
    incrementTopEdge(- (shift ? stepCoarse : stepFine));
    return;
  }

  if (key == 'B') {
    incrementBottomEdge(+ (shift ? stepCoarse : stepFine));
    return;
  }
  if (key == 'b') {
    incrementBottomEdge(- (shift ? stepCoarse : stepFine));
    return;
  }

  if (key == 'C' || key == 'c') {
    copyTopEdgesToBottom();
    return;
  }
  if (key == 'A' || key == 'a') {
    setAllEdgesFromUniformSliders();
    return;
  }
  if (key == 'N' || key == 'n') {
    normalizeTopEdgesToTarget();
    return;
  }
}
void keyReleased() {
  if (!KEY_SHORTCUTS_ENABLED) return;
  if (key >= '1' && key <= '4') {
    controlMode = 0;
  }
}

void mouseReleased() {
  endOverviewDrag();

  // Connect mode: a click that did not drag, on a face that was ALREADY selected, clears
  // the selection. Resolving this on release (not press) is what lets you still press a
  // selected face and drag its connection.
  if (connectMode && _facePressWasSelected && !_connDragMoved) {
    clearFaceSelection();
  }
  _facePressWasSelected = false;
  _connDragMoved = false;

  // Click-to-select in the 3D view: a press that landed on a shape and never turned into an
  // orbit. Selecting also has to pull the sidebar across, or the panel would keep showing
  // the shape you just clicked away from.
  if (_shapePressIdx >= 0 && !_shapePressMoved && !connectMode &&
      shapes != null && _shapePressIdx < shapes.size() && _shapePressIdx != selectedShapeIdx) {
    saveGlobalsTo(shapes.get(selectedShapeIdx));
    selectedShapeIdx = _shapePressIdx;
    followSelectionToPage();
    loadGlobalsFrom(shapes.get(selectedShapeIdx));
    setParams(false);
    syncUIToSelectedShape();
  }
  _shapePressIdx = -1;
  _shapePressMoved = false;

  // Reset assembly piece drag
  asmDragPiece = -1;
  // Reset free placement drag
  draggedShapeIdx = -1;
  draggedRepIdx   = -1;
  draggedLidPart  = false;
  draggedPartKind = TP_NONE;
  // Reset cutout drag
  draggedCutoutIdx = -1;
  // Reset a Scaffold tab slider drag
  frameSliderDragId = null;
  // Reset marker drag
  draggedMarkerIdx = -1;
  // Reset base plate drag
  draggedBase = false;
  // Reset base slit drag
  draggedSlitIdx = -1;
  // Reset connection drag
  draggedConnectionIdx = -1;
  draggedFace = null;
  draggedPanelConnIdx = -1;

  // Check cropper first
  if (cropperActive && imageCropper != null) {
    imageCropper.handleMouseReleased();
    return;
  }
  
  // Release mini 3D dragging
  isDraggingMini3D = false;
}

void mouseWheel(MouseEvent event) {
  // Check cropper first
  if (cropperActive && imageCropper != null) {
    imageCropper.handleMouseWheel(event.getCount());
    return;
  }
  
  // Scroll the per-panel texture list when the pointer is over it. Needed once a shape has
  // more sides than the list can show at once (roughly eight).
  if (sidebar != null && sidebar.handleMouseWheel(event.getCount())) return;

  if (handlePageWheel(event.getCount())) return;

  // Handle 3D zoom (only in canvas area, not in bottom bar)
  boolean in3DView = view3DMode || (assemblyMode && !assemblyShowTemplate);
  if (in3DView && mouseY < height - BOTTOM_EXPORT_HEIGHT) {
    float e = event.getCount();
    zoom3D -= e * 5.0;  // Scroll down = zoom out, scroll up = zoom in
    zoom3D = constrain(zoom3D, 20, 300);  // Limit zoom range
    println("[Zoom] 3D zoom: " + zoom3D);
  }
}

void mouseDragged() {
  // Check cropper first
  if (cropperActive && imageCropper != null) {
    imageCropper.handleMouseDragged();
    return;
  }

  // A Scaffold tab slider being dragged (FrameSidebar.pde).
  if (handleFrameSliderDrag()) return;

  if (ovDragging) {
    dragCopyInOverview();
    return;
  }

  // Assembly piece drag
  if (assemblyMode && assemblyShowTemplate && activeAssembly != null && asmDragPiece >= 0) {
    float pxX = (mouseX - canvasOffsetX) / SCREEN_SCALE - patX_px;
    float pxY = (mouseY - canvasOffsetY) / SCREEN_SCALE - patY_px;
    float newTX = pxX - asmDragOffset.x;
    float newTY = pxY - asmDragOffset.y;
    BarAssembly a = activeAssembly;
    // Offsets are stored in mm; recover natural base (in px) then divide by MM_current.
    if (asmDragPiece == 0) {
      a.stripOffset.set(newTX / MM_current, newTY / MM_current);
    } else if (asmDragPiece == 1) {
      float lidSpacing = a._pieceTY[1] - a.bottomLidOffset.y * MM_current;
      a.bottomLidOffset.set(newTX / MM_current, (newTY - lidSpacing) / MM_current);
    } else {
      float topLidBaseX = a._pieceTX[2] - a.topLidOffset.x * MM_current;
      float topLidBaseY = a._pieceTY[2] - a.topLidOffset.y * MM_current;
      a.topLidOffset.set((newTX - topLidBaseX) / MM_current, (newTY - topLidBaseY) / MM_current);
    }
    redraw();
    return;
  }

  // Free placement drag
  if (freePlacementMode && draggedShapeIdx >= 0 && draggedRepIdx >= 0) {
    ShapeSpec _ds = shapes.get(draggedShapeIdx);
    if (draggedPartKind != TP_NONE) {
      // One piece: move it by how far the pointer went since the last event
      PVector mMM = screenToPatternMM(mouseX, mouseY);
      tpMovePart(draggedPartKind, mMM.x - partDragLastMM.x, mMM.y - partDragLastMM.y);
      partDragLastMM.set(mMM);
      redraw();
      return;
    }
    if (_ds.repPositions != null && draggedRepIdx < _ds.repPositions.length) {
      PVector mMM = screenToPatternMM(mouseX, mouseY);
      draggedRepPosition().set(mMM.x - dragOffset.x, mMM.y - dragOffset.y);
      // Keep global repPositions in sync for the selected shape
      if (draggedShapeIdx == selectedShapeIdx) repPositions = _ds.repPositions;
    }
    redraw();
    return;
  }
  
  // Base slit (mounting cutout) drag
  // Wall-connection drag on the page. Both this and the slit drawing go through
  // sidePanelPosesPx(), so the ring under the pointer is the ring that gets cut.
  if (draggedPanelConnIdx >= 0 && connections != null && draggedPanelConnIdx < connections.size()) {
    PVector mMM = stripPointerMM();
    if (mMM == null) return;
    Connection c = connections.get(draggedPanelConnIdx);
    PVector local = panelConnectionLocalAt(c, mMM.x, mMM.y);
    if (local != null) {
      c.posLocal.set(local.x - panelConnDragGrab.x, local.y - panelConnDragGrab.y);
      snapConnection(c);   // the parent IS the selected shape here, so its globals are loaded
    }
    return;
  }

  if (draggedSlitIdx >= 0 && draggedSlitIdx < baseSlitOffsets.size()) {
    PVector mMM = basePointerMM();
    float bcx = _baseBBoxX + _baseBBoxW / 2.0;
    float bcy = _baseBBoxY + _baseBBoxH / 2.0;
    baseSlitOffsets.get(draggedSlitIdx).set(mMM.x - slitDragGrab.x - bcx, mMM.y - slitDragGrab.y - bcy);
    redraw();
    return;
  }

  // Base plate drag
  if (draggedBase) {
    PVector mMM = basePointerMM();
    baseOffsetX = constrain(mMM.x - baseDragGrab.x, -200, 200);
    baseOffsetY = constrain(mMM.y - baseDragGrab.y - _baseAnchorYmm, -200, 200);
    boolean prev = _syncingUI;
    _syncingUI = true;
    if (sBaseOffsetX != null) sBaseOffsetX.setValue(baseOffsetX);
    if (sBaseOffsetY != null) sBaseOffsetY.setValue(baseOffsetY);
    _syncingUI = prev;
    redraw();
    return;
  }

  // Marker drag
  ArrayList<PVector> dragOffs = markerOffsetsFor(draggedMarkerTop);
  if (draggedMarkerIdx >= 0 && draggedMarkerIdx < dragOffs.size()) {
    PVector p = pointerOnMarkerLid(draggedMarkerTop);
    if (p != null) dragOffs.get(draggedMarkerIdx).set(p.x - markerDragOffset.x, p.y - markerDragOffset.y);
    redraw();
    return;
  }

  // Cutout drag
  if (draggedCutoutIdx >= 0 && draggedCutoutIdx < cutouts.size()) {
    PVector mMM = cutoutPointerMM();
    // Transform mouse into lid-rotated coordinate space
    PVector lidC = getTopLidCenterMM();
    float angle = -radians(uiTopLidRotation);
    float dx = mMM.x - lidC.x;
    float dy = mMM.y - lidC.y;
    float rmx = lidC.x + dx * cos(angle) - dy * sin(angle);
    float rmy = lidC.y + dx * sin(angle) + dy * cos(angle);
    Cutout c = cutouts.get(draggedCutoutIdx);
    c.x_mm = rmx - cutoutDragOffset.x;
    c.y_mm = rmy - cutoutDragOffset.y;
    // Keep the Move sliders (and hidden numberboxes) in sync with the drag
    syncCutoutPosControls(c.x_mm, c.y_mm);
    redraw();
    return;
  }
  
  // Handle mini 3D view rotation
  if (isDraggingMini3D) {
    float deltaX = mouseX - pmouseX;
    float deltaY = mouseY - pmouseY;
    angleX -= deltaY * 0.01;
    angleZ -= deltaX * 0.01;
    // Mark as custom view when user manually rotates
    currentViewPreset = "Custom";
    return;
  }
  
  // Connection drag across a 3D face. MUST come before the camera-orbit handler below,
  // or dragging a connection would spin the view instead of moving it.
  if (connectMode && draggedConnectionIdx >= 0 && draggedFace != null &&
      connections != null && draggedConnectionIdx < connections.size()) {
    // The face can turn edge-on mid-drag, at which point its screen axes stop being
    // invertible. Hold the child still rather than throwing it across the panel.
    if (!faceMappingUsable(draggedFace)) return;
    float bx = mouseX - LEFT_SIDEBAR_WIDTH;
    float by = mouseY - TOOLBAR_HEIGHT;
    PVector local = faceScreenToLocal(draggedFace, bx, by);
    Connection c = connections.get(draggedConnectionIdx);
    c.posLocal.set(local.x - connDragGrab.x, local.y - connDragGrab.y);
    snapConnectionInParentFrame(c);   // magnetic pull onto the face's guides
    _connDragMoved = true;       // a real drag, so the release must not toggle the selection
    return;
  }

  // Handle 3D rotation (only in canvas area, not in sidebar or bottom bar)
  boolean in3DRotateArea = (view3DMode || (assemblyMode && !assemblyShowTemplate))
                           && mouseY > TOOLBAR_HEIGHT
                           && mouseY < height - BOTTOM_EXPORT_HEIGHT
                           && mouseX > LEFT_SIDEBAR_WIDTH;
  if (in3DRotateArea) {
    float deltaX = mouseX - pmouseX;
    float deltaY = mouseY - pmouseY;
    angleX -= deltaY * 0.01;
    angleZ -= deltaX * 0.01;
    // Mark as custom view when user manually rotates
    currentViewPreset = "Custom";
    _shapePressMoved = true;   // an orbit, so the release must not re-select a shape
    return;
  }
  
  if (controlMode == 1) {
    float rate = 0.3;
    cylinder.x -= (mouseY - pmouseY) * rate;
    cylinder.x = max(cylinder.x, 0);
    println("TopPerimeter: ", nf(cylinder.x, 0, 2), "mm");
  }
  if (controlMode == 2) {
    float rate = 0.3; // Control the sensitivity of the mouse drag
    cylinder.y += (mouseY - pmouseY) * rate;
    cylinder.y = max(cylinder.y, 0);
    println("BasePerimeter: ", nf(cylinder.y, 0, 2), "mm");
  }
  if (controlMode == 3) {
    float rate = 0.3; // Control the sensitivity of the mouse drag
    cylinder.z += (mouseY - pmouseY) * rate;
    cylinder.z = max(cylinder.z, 0);
    println("Height: ", nf(cylinder.z, 0, 2), "mm");
  }
  if (controlMode == 4) {
    float rate = 0.3;
    cylinder.x += (mouseX - pmouseX) * rate;
    cylinder.x = max(cylinder.x, 0);
    cylinder.y += (mouseX - pmouseX) * rate;
    cylinder.y = max(cylinder.y, 0);
    println("TopPerimeter: ", nf(cylinder.x, 0, 2), "mm");
    println("BasePerimeter: ", nf(cylinder.y, 0, 2), "mm");
  }
}

// Route printable key events to the cropper's text-input handler
void keyTyped() {
  if (cropperActive && imageCropper != null && imageCropper.textEditMode) {
    imageCropper.handleKeyTyped(key);
  }
}

//----------------------------------------------------------------------
// TEMPLATE EDIT MODE EVENT HANDLERS
//----------------------------------------------------------------------

/**
 * Handle mouse clicks in template edit mode
 * Detects thumbnail selection clicks
 */
void handleTemplateEditModeClick() {
  // Calculate thumbnail positions (must match drawThumbnailGrid in snippet.pde)
  float thumbnailSize = 80;
  float thumbnailSpacing = 10;
  float topMargin = TOOLBAR_HEIGHT + 20;
  float thumbnailY = topMargin;
  
  float totalThumbnailWidth = (thumbnailSize + thumbnailSpacing) * 5 - thumbnailSpacing;
  float thumbnailStartX = (width - totalThumbnailWidth) / 2;
  
  // Check if clicking on a thumbnail
  for (int i = 0; i < 5; i++) {
    float x = thumbnailStartX + i * (thumbnailSize + thumbnailSpacing);
    float y = thumbnailY;
    
    if (mouseX >= x && mouseX <= x + thumbnailSize &&
        mouseY >= y && mouseY <= y + thumbnailSize) {
      // Thumbnail clicked!
      selectedThumbnailIndex = i;
      selectedTemplateType = SOLID_NAMES[i];
      
      // Create new template for selected solid
      selectedTemplate = new PlatonicSolidTemplate(selectedTemplateType, 40.0);
      selectedTemplate.templateName = selectedTemplateType + "_custom";
      
      println("[Edit Mode] Selected: " + selectedTemplateType);
      return;
    }
  }
}

// ---------------------------------------------------------------------------
// Hit-test all shapes and their rep copies.
// Returns int[3] = {shapeIdx, repIdx, part}, or {-1, -1, 0} if nothing was hit. part is 1
// when the hit is a copy's lids printed on a page apart from its strip (Pages.pde), else 0.
// Checks in reverse draw order so the topmost-drawn copy is picked first.
// Requires each shape's cachedBBox to be populated by the draw loop.
// ---------------------------------------------------------------------------
int[] pickShape(float sx, float sy) {
  return pickTemplateAt(screenToPatternMM(sx, sy), currentPage);
}

// What a press on the page grabs: a template, or else the drag frame around one
// (TemplateParts.pde). Templates come first, so a frame never covers a neighbour.
int[] pickTemplateAt(PVector mMM, int page) {
  int[] hit = pickShapeAt(mMM, page);
  return hit[0] >= 0 ? hit : pickShapeAt(mMM, page, dragFramePx());
}

// The same for a position already in pattern mm, on a given page.
int[] pickShapeAt(PVector mMM, int page) { return pickShapeAt(mMM, page, 0); }

// grow: how far outside its box (px) a template still counts as hit.
int[] pickShapeAt(PVector mMM, int page, float grow) {
  if (shapes == null) return new int[]{-1, -1, 0};
  for (int si = shapes.size() - 1; si >= 0; si--) {
    ShapeSpec _ps = shapes.get(si);
    if (_ps.repPositions == null || _ps.cachedBBox == null) continue;
    for (int ri = _ps.repPositions.length - 1; ri >= 0; ri--) {
      // Lids apart: their box is placed by repLidPositions, its top-left at that point
      if (lidsApart(_ps, ri) && repLidPage(_ps, ri) == page) {
        PVector off = lidPassOffset(_ps, ri, _ps.cachedLidTop);   // px
        float[] lb = lidPartBox(_ps);
        if (boxHasMM(grownBox(lb, grow), toCopyMM(_ps, off, mMM))) {
          return new int[]{si, ri, 1};
        }
      }
      if (repPage(_ps, ri) != page) continue;
      // box = { left, top, w, h } in px; left ≤ 0, top ≤ -tabDepth
      float[] box = stripPartBox(_ps, ri);
      if (boxHasMM(grownBox(box, grow), toCopyMM(_ps, repOffset(_ps, ri, _ps.cachedBBox), mMM))) {
        return new int[]{si, ri, 0};
      }
    }
  }
  return new int[]{-1, -1, 0};
}

// Whether a { left, top, w, h } box in px holds a point in mm, both in the same copy frame.
boolean boxHasMM(float[] box, PVector p) {
  float x = p.x * MM_current, y = p.y * MM_current;
  return x >= box[0] && x <= box[0] + box[2] && y >= box[1] && y <= box[1] + box[3];
}

// Legacy single-shape helper (kept for callers that still reference it).
int pickRepeat(float sx, float sy) {
  int[] hit = pickShape(sx, sy);
  return (hit[0] == selectedShapeIdx) ? hit[1] : -1;
}
