// DIMENSIONS.PDE - The parameter overlay: dimension lines and labels on the panels
//
// Toggled by showDimensions ("Dimensions" in the View section, or D). Drawn into each panel's
// own buffer after the 3D scene, so it shows on screen and is part of every exported PNG.
//
//   a  Shell              height, top and bottom diameter, and the number of sides
//   b  Scaffold           strut radius, clearance, wall flap, and each component's size
//   c  Shell + scaffold   the shell's dimensions, the component sizes, and the clearance
//
// Each dimension starts from two points on the model -- the corner that sits furthest right
// for the height, the two ends of a diameter along the corner direction that reads most
// nearly level -- projected through the panel's own camera with screenX()/screenY() while
// the 3D view is still set up. The dimension line is then pushed out on screen, square to
// itself, until it clears the whole shell, as in a drawing, so it never runs across the
// model however the view is turned. Everything is drawn flat on top.
//
// Diameters are circumscribed (corner to corner), as everywhere in this tool. With an odd
// number of sides there is no opposite corner, so that end sits on the circumscribed circle.

final color CLR_DIM       = color(60, 60, 60);         // dimension and extension lines
final color CLR_DIM_LABEL = color(255, 255, 255, 225); // backing behind a label

final float DIM_GAP_PX = 14;   // dimension line to the shell's outline, at 1x

// A dimension: the line itself, the extension lines' starting points, and the label.
class DimLine {
  PVector a, b;            // the dimension line's ends, panel pixels
  PVector extA0, extB0;    // where each extension line starts, on the model
  String label;
  boolean alongLine;       // label turned to run along the line (the height)
  PVector out;             // the side the line was pushed to; the label goes there too
}

// A label pointing at one place on the model.
class Leader {
  PVector at;
  String label;
}

void drawDimensions(PGraphics pg, int kind, ShellGeometry sg, FrameGeometry fg, float k) {
  // 1. Project, while the panel's 3D camera is still in place.
  ArrayList<DimLine> dims = new ArrayList<DimLine>();
  ArrayList<Leader> leaders = new ArrayList<Leader>();
  if (kind != PANEL_SCAFFOLD) addShellDimensions(pg, sg, dims, k);
  if (kind != PANEL_SHELL && fg.valid && showRigBoxes) addRigLeaders(pg, fg, leaders);

  ArrayList<String> legend = new ArrayList<String>();
  if (kind != PANEL_SCAFFOLD) legend.add("n = " + sg.n + " sides");
  if (kind == PANEL_SCAFFOLD) {
    legend.add("Strut radius " + fmtMM(strutRadius) + " mm");
    legend.add("Wall flap " + fmtMM(wallFlapLength) + " mm");
  }
  if (kind != PANEL_SHELL) legend.add("Clearance " + fmtMM(clearance) + " mm");

  // 2. Draw flat: the default camera maps z = 0 one to one onto the buffer's pixels.
  pg.pushStyle();
  pg.hint(DISABLE_DEPTH_TEST);
  pg.noLights();
  pg.camera();
  pg.perspective();
  // The large font is for exports; scaled down to screen size, its full stop disappears.
  pg.textFont(k > 1.5 ? fontDim : fontBody);
  pg.textSize(11 * k);

  for (DimLine d : dims) drawDimLine(pg, d, k);
  for (Leader l : leaders) drawLeader(pg, l, k);
  drawLegend(pg, legend, k);

  pg.hint(ENABLE_DEPTH_TEST);
  pg.popStyle();
}

// ---------------------------------------------------------------------------
// Laying the dimensions out
// ---------------------------------------------------------------------------

void addShellDimensions(PGraphics pg, ShellGeometry s, ArrayList<DimLine> dims, float k) {
  float rBot = bottomDiameter / 2, rTop = topDiameter / 2;
  float zb = -shellHeight / 2, zt = shellHeight / 2;

  // The shell's outline on screen: every dimension line has to clear it.
  PVector[] outline = new PVector[2 * s.n];
  for (int i = 0; i < s.n; i++) {
    outline[i]       = projFS(pg, s.bot[i]);
    outline[s.n + i] = projFS(pg, s.top[i]);
  }

  // Height: a vertical line in the model, through the corner that sits furthest right, pushed
  // right. Measured on the wider of the two radii, so it stays vertical on a frustum.
  int right = 0;
  for (int i = 1; i < s.n; i++) if (outline[i].x > outline[right].x) right = i;
  PVector u = horizontalDir(s.bot[right]);
  float rMax = max(rBot, rTop);
  DimLine h = pushedDim(projFS(pg, along(u, rMax, zb)), projFS(pg, along(u, rMax, zt)),
                        new PVector(1, 0), outline, DIM_GAP_PX * k);
  h.extA0 = outline[right];
  h.extB0 = outline[s.n + right];
  h.label = "h " + fmtMM(shellHeight) + " mm";
  h.alongLine = true;
  dims.add(h);

  // Diameters: corner to corner across each lid, pushed up for the top and down for the bottom.
  PVector level = mostLevelCornerDir(pg, s);
  PVector t0 = projFS(pg, along(level, rTop, zt)), t1 = projFS(pg, along(level, -rTop, zt));
  DimLine top = pushedDim(t0, t1, new PVector(0, -1), outline, DIM_GAP_PX * k);
  top.extA0 = t0;
  top.extB0 = t1;
  top.label = "Ø top " + fmtMM(topDiameter) + " mm";
  dims.add(top);

  PVector b0 = projFS(pg, along(level, rBot, zb)), b1 = projFS(pg, along(level, -rBot, zb));
  DimLine bot = pushedDim(b0, b1, new PVector(0, 1), outline, DIM_GAP_PX * k);
  bot.extA0 = b0;
  bot.extB0 = b1;
  bot.label = "Ø bottom " + fmtMM(bottomDiameter) + " mm";
  dims.add(bot);
}

// The segment a-b moved square to itself, toward `toward`, until every outline point is
// behind it, then a gap further.
DimLine pushedDim(PVector a, PVector b, PVector toward, PVector[] outline, float gap) {
  PVector t = PVector.sub(b, a);
  if (t.mag() < 1e-3) t = new PVector(toward.y, -toward.x);
  t.normalize();
  PVector n = new PVector(-t.y, t.x);
  if (n.dot(toward) < 0) n.mult(-1);
  float reach = 0;
  for (PVector p : outline) reach = max(reach, PVector.sub(p, a).dot(n));
  float off = reach + gap;
  DimLine d = new DimLine();
  d.a = PVector.add(a, PVector.mult(n, off));
  d.b = PVector.add(b, PVector.mult(n, off));
  d.out = n;
  return d;
}

// Of the directions to the shell's corners, the one whose diameter spans furthest across the
// screen -- so the diameter line is seen as nearly flat on as it can be.
PVector mostLevelCornerDir(PGraphics pg, ShellGeometry s) {
  PVector best = horizontalDir(s.top[0]);
  float bestSpan = -1;
  for (int i = 0; i < s.n; i++) {
    PVector u = horizontalDir(s.top[i]);
    float span = abs(projFS(pg, along(u, 1, 0)).x - projFS(pg, along(u, -1, 0)).x);
    if (span > bestSpan) { bestSpan = span; best = u; }
  }
  return best;
}

void addRigLeaders(PGraphics pg, FrameGeometry g, ArrayList<Leader> leaders) {
  for (int i = 0; i < g.rigBoxes.size() && i < rigs.size(); i++) {
    float[] b = g.rigBoxes.get(i);   // {cx, cy, cz, w, d, h, rot}
    Rig r = rigs.get(i);
    Leader l = new Leader();
    l.at = projFS(pg, new PVector(b[0], b[1], b[2] + b[5] / 2));
    l.label = (r.preset.equals("Custom") ? "" : r.preset + "  ")
            + fmtMM(b[3]) + " × " + fmtMM(b[4]) + " × " + fmtMM(b[5]) + " mm";
    leaders.add(l);
  }
}

PVector horizontalDir(PVector fs) {
  PVector u = new PVector(fs.x, fs.y, 0);
  if (u.mag() < 1e-6) return new PVector(1, 0, 0);
  return u.normalize();
}

PVector along(PVector u, float r, float z) {
  return new PVector(u.x * r, u.y * r, z);
}

// A frame-space point on the panel, in the panel's pixels.
PVector projFS(PGraphics pg, PVector fs) {
  PVector p = toP(fs);
  return new PVector(pg.screenX(p.x, p.y, p.z), pg.screenY(p.x, p.y, p.z));
}

// ---------------------------------------------------------------------------
// Drawing them, flat
// ---------------------------------------------------------------------------

void drawDimLine(PGraphics pg, DimLine d, float k) {
  pg.stroke(CLR_DIM);
  pg.strokeWeight(0.75 * k);
  pg.noFill();
  extensionLine(pg, d.extA0, d, 4 * k);
  extensionLine(pg, d.extB0, d, 4 * k);
  pg.line(d.a.x, d.a.y, d.b.x, d.b.y);
  arrowhead(pg, d.b, d.a, k);
  arrowhead(pg, d.a, d.b, k);

  PVector mid = PVector.add(d.a, d.b).mult(0.5);
  PVector at = PVector.add(mid, PVector.mult(d.out, 6 * k));
  if (d.alongLine) {
    // Turned to read along the line, bottom to top, so it takes no room across the panel.
    float ang = atan2(d.b.y - d.a.y, d.b.x - d.a.x);
    pg.pushMatrix();
    pg.translate(at.x, at.y);
    pg.rotate(ang);
    labelAt(pg, d.label, 0, 0, CENTER, d.out.dot(new PVector(-sin(ang), cos(ang))) > 0 ? TOP : BOTTOM, k);
    pg.popMatrix();
  } else {
    labelAt(pg, d.label, at.x, at.y, CENTER, d.out.y < 0 ? BOTTOM : TOP, k);
  }
}

// From a point on the model to a little past the dimension line, square to it.
void extensionLine(PGraphics pg, PVector from, DimLine d, float overshoot) {
  PVector t = PVector.sub(d.b, d.a);
  if (t.mag() < 1e-3) return;
  t.normalize();
  PVector foot = PVector.add(d.a, PVector.mult(t, PVector.sub(from, d.a).dot(t)));
  PVector dir = PVector.sub(foot, from);
  float len = dir.mag();
  if (len < 0.5) return;
  dir.div(len);
  pg.line(from.x, from.y, foot.x + dir.x * overshoot, foot.y + dir.y * overshoot);
}

// A filled arrowhead at tip, pointing away from tail.
void arrowhead(PGraphics pg, PVector tail, PVector tip, float k) {
  PVector dir = PVector.sub(tip, tail);
  if (dir.mag() < 1e-3) return;
  dir.normalize();
  PVector side = new PVector(-dir.y, dir.x);
  float len = 6 * k, half = 2.2 * k;
  pg.pushStyle();
  pg.noStroke();
  pg.fill(CLR_DIM);
  pg.triangle(tip.x, tip.y,
              tip.x - dir.x * len + side.x * half, tip.y - dir.y * len + side.y * half,
              tip.x - dir.x * len - side.x * half, tip.y - dir.y * len - side.y * half);
  pg.popStyle();
}

// A leader: a short angled line up and away from the height dimension (which is on the
// right), then the label -- unless that would leave the panel, in which case to the right.
void drawLeader(PGraphics pg, Leader l, float k) {
  float w = pg.textWidth(l.label);
  float dir = (l.at.x - 29 * k - w < 14 * k) ? 1 : -1;
  PVector knee = new PVector(l.at.x + dir * 18 * k, l.at.y - 22 * k);
  pg.stroke(CLR_ACCENT);
  pg.strokeWeight(0.75 * k);
  pg.line(l.at.x, l.at.y, knee.x, knee.y);
  pg.line(knee.x, knee.y, knee.x + dir * 8 * k, knee.y);
  pg.noStroke();
  pg.fill(CLR_ACCENT);
  pg.ellipse(l.at.x, l.at.y, 3.5 * k, 3.5 * k);
  labelAt(pg, l.label, knee.x + dir * 11 * k, knee.y, dir > 0 ? LEFT : RIGHT, CENTER, k);
}

// Text on a white backing, so it stays readable over the model.
void labelAt(PGraphics pg, String s, float x, float y, int alignX, int alignY, float k) {
  float w = pg.textWidth(s), h = 11 * k;
  float pad = 2.5 * k;
  float left = alignX == LEFT ? x : alignX == RIGHT ? x - w : x - w / 2;
  float top  = alignY == TOP ? y : alignY == BOTTOM ? y - h : y - h / 2;
  pg.noStroke();
  pg.fill(CLR_DIM_LABEL);
  pg.rect(left - pad, top - pad, w + 2 * pad, h + 2 * pad, 2 * k);
  pg.fill(CLR_TEXT);
  pg.textAlign(LEFT, TOP);
  pg.text(s, round(left), round(top - 1.5 * k));   // whole pixels, or a full stop can vanish
}

// The panel's parameters that have no line to sit on, bottom left, above the letter tag.
void drawLegend(PGraphics pg, ArrayList<String> lines, float k) {
  if (lines.isEmpty()) return;
  float m = 14 * k;
  float bottom = pg.height - m - (showLabels ? 30 * k : 0);
  float lineH = 16 * k;
  for (int i = 0; i < lines.size(); i++) {
    float y = bottom - (lines.size() - i) * lineH;
    labelAt(pg, lines.get(i), m + 2.5 * k, y, LEFT, TOP, k);
  }
}

// Millimetres as a figure would print them: whole numbers bare, otherwise one decimal, and
// always a decimal point -- nf() would follow the machine's locale and print a comma.
String fmtMM(float v) {
  float r = round(v * 10) / 10.0;
  if (abs(r - round(r)) < 0.001) return str(round(r));
  return String.format(java.util.Locale.US, "%.1f", r);
}
