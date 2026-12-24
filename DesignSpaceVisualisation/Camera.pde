// CAMERA.PDE - One orbit / pan / zoom camera shared by every cell
//
// Left-drag on the figure orbits (turntable: yaw about the vertical axis, tilt clamped),
// right-drag or shift-drag pans, the wheel zooms. Every cell reads the same numbers.
//
// The zoom is relative: 1 fits the largest shape in the table into a cell, so the shapes
// keep their size in the cell when the window or the table changes. Pan is in on-screen
// pixels; an export at scale k multiplies it by k, so the figure frames what is on screen.

float rotX, rotY;          // radians
float panX, panY;          // screen px, within a cell
float zoomMul = 1;

boolean dragging = false;
TableLayout lastLayout;    // for the mouse handlers

void resetView() {
  rotX = -0.5;             // looking down a little, so the top (and a hollow's hole) shows
  rotY = -PI / 9;
  panX = 0;
  panY = 0;
  zoomMul = 1;
}

void applyProjection(PGraphics pg) {
  float w = pg.width, h = pg.height;
  pg.camera();
  if (orthoView) {
    float depth = max(w, h) * 20;
    pg.ortho(-w / 2, w / 2, -h / 2, h / 2, -depth, depth);
  } else {
    pg.perspective();
  }
}

// px per mm at scale 1, for a shape area of w x h on-screen pixels
float fitZoom(float w, float h) {
  return 0.86 * min(w, h) / max(1, tableExtentMM());
}

void applyModelView(PGraphics pg, TableLayout L, float k) {
  float w = pg.width, h = pg.height;
  pg.translate(w / 2 + panX * k, h / 2 + panY * k, 0);
  pg.scale(fitZoom(L.cellW, L.cellH - L.labelH) * zoomMul * k);
  pg.rotateX(rotX);
  pg.rotateY(rotY);
}

boolean overFigure() {
  TableLayout L = lastLayout;
  if (L == null) return false;
  if (showUI && (mouseX < SIDEBAR_W || cp5.isMouseOver())) return false;
  return mouseX >= L.x && mouseX < L.x + L.w && mouseY >= L.y && mouseY < L.y + L.h;
}

void mousePressed() {
  dragging = overFigure();
}

void mouseReleased() {
  dragging = false;
}

void mouseDragged() {
  if (!dragging) return;
  float dx = mouseX - pmouseX;
  float dy = mouseY - pmouseY;
  boolean pan = mouseButton == RIGHT || mouseButton == CENTER || (keyPressed && keyCode == SHIFT);
  if (pan) {
    panX += dx;
    panY += dy;
  } else {
    rotY += dx * 0.01;
    rotX  = constrain(rotX - dy * 0.01, -HALF_PI, HALF_PI);
  }
}

void mouseWheel(MouseEvent e) {
  if (!overFigure()) return;
  zoomMul = constrain(zoomMul * pow(0.9, e.getCount()), 0.1, 10);
}
