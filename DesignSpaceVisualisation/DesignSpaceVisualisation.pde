// DESIGNSPACEVISUALISATION.PDE - An overview table of ScaffoldShell shapes, for papers
//
// Not a fabrication tool: nothing here is cut or printed. It draws a table of small shell
// shapes, each a stack of two frustums (bottom -> middle -> top), and varies them along up
// to two table axes. Three things can vary ("factors", Table.pde):
//
//   PROFILE   the radii at the top, middle and bottom, each "small" or "large": the
//             8 flush combinations of the binary morphological matrix (Slim Prism ...
//             Wide Prism), plus 8 stepped ones where the two shapes have different
//             diameters at the joint (Table.pde)
//   SIDES     the number of sides N
//   HOLLOW    solid, or hollow (ScaffoldShellSnap's hollow mode, same polygon inside)
//
// Each factor can go on the rows, on the columns, or on neither (then the shapes all use
// its default value from the Shape section). The columns can wrap, so 8 profiles fit in
// 2 x 4 as in the paper's figure, with one block of rows per row value.
//
// Every cell shares one camera: dragging any cell turns them all. "Save PNG" (or S) renders
// the table again off-screen at a multiple of screen resolution and writes it to output/.
//
// Look: the same as ScaffoldShellFigures -- white background, light-grey paper faces with
// flat shading, thin dark-grey edges. Every colour is a constant below.
//
// Files:
//   Table.pde     factors, values, cells, layout and labels
//   Geometry.pde  the stacked-frustum shell, solid or hollow
//   Camera.pde    the shared orbit / pan / zoom
//   Render.pde    drawing one cell, and the primitives
//   UI.pde        the ControlP5 sidebar
//   Export.pde    high-resolution PNG

import controlP5.*;

ControlP5 cp5;

// ---------------------------------------------------------------------------
// Palette
// ---------------------------------------------------------------------------

final color CLR_BG         = color(248, 249, 250);   // window, around the figure
final color CLR_PANEL      = color(255);             // figure background
final color CLR_TEXT       = color(33, 37, 41);
final color CLR_TEXT_MUTED = color(140, 145, 150);
final color CLR_WARN       = color(200, 70, 70);

final color CLR_SHELL      = color(240, 240, 240);   // paper faces, outside
final color CLR_INNER      = color(222, 222, 222);   // hollow: inner walls, a step darker
final color CLR_EDGE       = color(70, 70, 70);      // edges
final color CLR_FOLD       = color(150, 150, 150);   // the middle fold line, when it is no corner
final color CLR_FIG_TEXT   = color(20, 20, 20);      // title and labels in the figure
final color CLR_FIG_MUTED  = color(90, 90, 90);      // vectors, headers

final float LIGHT_AMBIENT  = 185;                    // 0..255
final float LIGHT_KEY      = 85;                     // directional, from front left
final float LIGHT_FILL     = 15;                     // directional, from the right

// ---------------------------------------------------------------------------
// Shape (mm). Diameters are CIRCUMSCRIBED diameters: 2 x the distance to a corner.
// ---------------------------------------------------------------------------

float   baseDiameter  = 60;     // the diameter at ratio 1.0
float   shapeHeight   = 60;     // total height; each frustum is half of it
float   smallRatio    = 0.5;
float   largeRatio    = 1.0;
float   wallThickness = 6;      // hollow; measured corner to corner, as ScaffoldShellSnap does
boolean showMidFold   = true;   // the line where the two frustums meet

// Defaults, used by every shape when that factor is not on a table axis
int     defaultSides   = 6;
int     defaultProfile = 2;     // Bifrustum
boolean defaultHollow  = false;

// ---------------------------------------------------------------------------
// Labels
// ---------------------------------------------------------------------------

boolean showTitle      = true;
boolean showSubtitle   = true;   // "[Radius Top, Radius Middle, Radius Bottom]"
String  titleText      = "Binary Morphological Matrix";
boolean showHeaders    = true;   // row and column headers
boolean showCellLabels = true;   // the ratio vector under each shape
boolean showNames      = true;   // the shape's name under the vector
int     letterIndex    = 0;      // 0 = no figure letter
final String[] LETTERS = { "", "a", "b", "c", "d", "e", "f" };

// ---------------------------------------------------------------------------
// View and export
// ---------------------------------------------------------------------------

boolean orthoView     = true;
float   edgeWeight    = 1.0;
int     exportScale   = 3;
boolean transparentBg = false;

// ---------------------------------------------------------------------------
// State
// ---------------------------------------------------------------------------

boolean showUI          = true;
boolean uiReady         = false;
boolean exportRequested = false;
String  statusLine      = "";

final int SIDEBAR_W = 300;
final int GAP       = 16;

PFont fontTitle, fontHeader, fontBody, fontFig, fontFigBold;

void settings() {
  size(1500, 900, P3D);
  pixelDensity(1);
  smooth(8);
}

void setup() {
  surface.setTitle("Design Space Visualisation");
  surface.setResizable(true);

  fontTitle   = createFont("SansSerif.bold", 15, true);
  fontHeader  = createFont("SansSerif.bold", 11, true);
  fontBody    = createFont("SansSerif", 11, true);
  fontFig     = createFont("SansSerif", 40, true);        // drawn smaller; large for sharp exports
  fontFigBold = createFont("SansSerif.bold", 40, true);

  setupUI();
  uiReady = true;
}

void draw() {
  readTextFields();
  TableLayout L = buildLayout(figureAreaX(), figureAreaY(), figureAreaW(), figureAreaH());
  lastLayout = L;

  if (exportRequested) {
    exportRequested = false;
    exportFigure(L);
  }

  renderCellsOnScreen(L);

  background(CLR_BG);
  camera();
  noLights();
  hint(DISABLE_DEPTH_TEST);

  drawFigure(g, L, 1, false);
  drawScreenWarnings(L);

  if (showUI) {
    drawSidebar();
    cp5.draw();
  } else {
    fill(CLR_TEXT_MUTED);
    textFont(fontBody);
    textAlign(LEFT, BOTTOM);
    text("H  show controls", GAP, height - GAP);
  }
  hint(ENABLE_DEPTH_TEST);
}

// The area the figure is fitted into (it keeps its own aspect, centred in it).
int figureAreaX() { return (showUI ? SIDEBAR_W : 0) + GAP; }
int figureAreaY() { return GAP; }
int figureAreaW() { return max(100, width - figureAreaX() - GAP); }
int figureAreaH() { return max(100, height - 2 * GAP); }

// Shown on screen only -- never in an exported figure.
void drawScreenWarnings(TableLayout L) {
  textFont(fontBody);
  textAlign(LEFT, TOP);
  fill(CLR_WARN);
  float y = figureAreaY();
  if (L.cells.isEmpty()) {
    text("No shapes: switch on at least one value for each factor in the table", figureAreaX(), y);
    return;
  }
  if (L.wallLimited) { text("Wall thickness limited to fit in the narrowest shapes", figureAreaX(), y); y += 15; }
  // ScaffoldShellSnap (HollowJoint.pde) wants every slit of the smaller shape's ring lid on
  // the larger one's ring. With one wall thickness for both, the smaller ring's inner slits
  // always fall in the larger one's hole, so it shows such a joint in red.
  if (L.hollowStepped) text("Hollow + stepped: ScaffoldShellSnap marks this joint red (the smaller ring's tabs land in the larger one's hole)", figureAreaX(), y);
}

// ---------------------------------------------------------------------------
// Keys
// ---------------------------------------------------------------------------

void keyPressed() {
  if (typingInTextField()) return;
  if (key == 'h' || key == 'H') {
    showUI = !showUI;
    if (showUI) cp5.show(); else cp5.hide();
  } else if (key == 'r' || key == 'R') {
    resetView();
  } else if (key == 's' || key == 'S') {
    exportRequested = true;
  } else if (key == 'o' || key == 'O') {
    cp5.getController("orthoView").setValue(orthoView ? 0 : 1);
  }
}
