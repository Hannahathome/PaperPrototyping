// EXPORT.PDE - High-resolution PNG of the table
//
// Renders every cell again off-screen at exportScale x its on-screen size, with the same
// camera, and lays the figure out at the same scale, so the PNG frames exactly what is on
// screen -- just sharper. Writes output/designspace_<stamp>.png. On-screen warnings are
// never included. Runs from draw(), where the GL context is current.

void exportFigure(TableLayout L) {
  if (L.cells.isEmpty()) {
    statusLine = "Nothing to save: the table is empty";
    return;
  }
  float k = max(1, exportScale);
  int cw = max(4, round(L.cellW * k));
  int ch = max(4, round((L.cellH - L.labelH) * k));

  ArrayList<PImage> imgs = new ArrayList<PImage>();
  PGraphics b = createGraphics(cw, ch, P3D);
  b.smooth(8);
  for (Cell c : L.cells) {
    renderCell(b, c, L, k, transparentBg);
    imgs.add(b.get());
  }
  b.dispose();

  int w = round(L.w * k), h = round(L.h * k);
  PGraphics t = createGraphics(w, h, JAVA2D);
  t.beginDraw();
  t.clear();
  drawFigureWith(t, L, k, true, imgs);
  t.endDraw();

  String file = "output/designspace_" + timestamp() + ".png";
  t.save(sketchPath(file));
  statusLine = "Saved " + file + "  (" + w + " x " + h + ")";
  println("[Export] " + statusLine);
}

String timestamp() {
  return nf(year(), 4) + nf(month(), 2) + nf(day(), 2) + "_"
       + nf(hour(), 2) + nf(minute(), 2) + nf(second(), 2);
}
