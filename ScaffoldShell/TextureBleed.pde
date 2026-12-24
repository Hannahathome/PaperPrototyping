// TEXTUREBLEED.PDE - Print bleed for textures
//
// Bleed is a safety margin for cutting: a cut a hair outside the line should still land on
// picture, not on white paper. It must not change the picture itself, so with bleed on:
//
//   * every panel and lid is textured EXACTLY as with bleed off -- same corners, same
//     texture coordinates -- and
//   * a strip textureBleedMM wide is added OUTSIDE the cut edges only, filled with the image
//     mirrored at the edge: a point 1 mm outside the line shows what is 1 mm inside it, so
//     lines and patterns run on across the cut instead of stopping or smearing.
//
// Folds between panels get no bleed: there the next panel's own picture starts, and bleed
// would paint over it. The cut edges are the strip's top and bottom, its two ends (and the
// ends of each half of a split strip), and every lid's outline. Under a tab or flap the bleed
// is printed too, which does no harm: it is folded out of sight.
//
// The panel helper works in the panel's own (s, t) parameters, the ones the renderers already
// use: s runs 0..1 across the panel, t 0..1 from its bottom edge to its top, position is the
// bilinear blend of the corners, and the texture coordinate is linear in s and t. Bleed just
// carries (s, t) past 0 and 1 for position, and folds them back for the texture.

float textureBleedPx() {
  return textureBleed ? textureBleedMM * MM_current : 0;
}

// 0..1 folded back into itself at both ends: -0.1 -> 0.1, 1.1 -> 0.9.
float bleedMirror01(float x) {
  return x < 0 ? -x : (x > 1 ? 2 - x : x);
}

// Bleed around one panel. Corners are in the panel's local frame (BL, BR on its bottom edge,
// t = 0; TL, TR on its top, t = 1) and go through T when it is given, else through pg's own
// matrix. Texture coordinates (image pixels): u = lerp(uA, uB, s), v = lerp(vA, vB, t), as the
// panel itself is textured. The four flags say which edges are cut edges.
void drawPanelBleed(PGraphics pg, PImage img, Affine T,
                    float xBL, float yBL, float xBR, float yBR,
                    float xTL, float yTL, float xTR, float yTR,
                    float uA, float uB, float vA, float vB,
                    boolean left, boolean right, boolean bottom, boolean top) {
  float bl = textureBleedPx();
  if (bl <= 0 || img == null || !(left || right || bottom || top)) return;

  float wAvg = (dist(xBL, yBL, xBR, yBR) + dist(xTL, yTL, xTR, yTR)) / 2;
  float hgt  = dist((xBL + xBR) / 2, (yBL + yBR) / 2, (xTL + xTR) / 2, (yTL + yTR) / 2);
  if (wAvg < 1e-3 || hgt < 1e-3) return;
  float ds = bl / wAvg, dt = bl / hgt;

  // The 3 x 3 grid around the panel, minus its middle (the panel itself). A zero-width band
  // is skipped, so an edge without a flag gets nothing.
  float[] sCut = { left ? -ds : 0, 0, 1, right ? 1 + ds : 1 };
  float[] tCut = { bottom ? -dt : 0, 0, 1, top ? 1 + dt : 1 };

  pg.pushStyle();
  pg.noStroke();
  pg.textureMode(IMAGE);
  pg.textureWrap(CLAMP);
  pg.beginShape(TRIANGLES);
  pg.texture(img);
  for (int a = 0; a < 3; a++) {
    for (int c = 0; c < 3; c++) {
      if (a == 1 && c == 1) continue;
      float s0 = sCut[a], s1 = sCut[a + 1], t0 = tCut[c], t1 = tCut[c + 1];
      if (s1 - s0 <= 1e-6 || t1 - t0 <= 1e-6) continue;
      float[][] st = { { s0, t0 }, { s1, t0 }, { s1, t1 }, { s0, t1 } };
      PVector[] p = new PVector[4];
      float[] u = new float[4], v = new float[4];
      for (int k = 0; k < 4; k++) {
        float s = st[k][0], t = st[k][1];
        float lx = bilerp(xBL, xBR, xTL, xTR, s, t);
        float ly = bilerp(yBL, yBR, yTL, yTR, s, t);
        p[k] = (T != null) ? T.apply(lx, ly) : new PVector(lx, ly);
        u[k] = lerp(uA, uB, bleedMirror01(s));
        v[k] = lerp(vA, vB, bleedMirror01(t));
      }
      pg.vertex(p[0].x, p[0].y, u[0], v[0]);
      pg.vertex(p[1].x, p[1].y, u[1], v[1]);
      pg.vertex(p[2].x, p[2].y, u[2], v[2]);
      pg.vertex(p[0].x, p[0].y, u[0], v[0]);
      pg.vertex(p[2].x, p[2].y, u[2], v[2]);
      pg.vertex(p[3].x, p[3].y, u[3], v[3]);
    }
  }
  pg.endShape();
  pg.popStyle();
}

// Bleed around a lid drawn as a fan about its centre (the origin of pg's current frame): the
// polygon V, its texture coordinates an affine map of position, u = cu + k * x and
// v = cv + k * y (the lid renderers scale the image about its centre). Each edge's wedge is
// carried out past the rim by the radial factor that puts it bleed beyond that edge, and the
// texture is read back at the mirrored factor, inside the rim.
void drawPolygonLidBleed(PGraphics pg, PImage img, PVector[] V, float cu, float cv, float k) {
  float bl = textureBleedPx();
  int n = (V == null) ? 0 : V.length;
  if (bl <= 0 || img == null || n < 3) return;

  pg.pushStyle();
  pg.noStroke();
  pg.textureMode(IMAGE);
  pg.textureWrap(CLAMP);
  pg.beginShape(TRIANGLES);
  pg.texture(img);
  for (int i = 0; i < n; i++) {
    PVector A = V[i], B = V[(i + 1) % n];
    // The edge's distance from the centre (its apothem), so the ring is bleed wide here.
    PVector e = PVector.sub(B, A);
    float ap = abs(A.x * e.y - A.y * e.x) / max(1e-6, e.mag());
    if (ap < 1e-3) continue;
    float r1 = 1 + bl / ap;          // outer edge of the bleed
    float rm = 1 - bl / ap;          // where it reads the texture back from
    float[] xs = { A.x, B.x, B.x * r1, A.x * r1 };
    float[] ys = { A.y, B.y, B.y * r1, A.y * r1 };
    float[] us = { cu + k * A.x, cu + k * B.x, cu + k * B.x * rm, cu + k * A.x * rm };
    float[] vs = { cv + k * A.y, cv + k * B.y, cv + k * B.y * rm, cv + k * A.y * rm };
    pg.vertex(xs[0], ys[0], us[0], vs[0]);
    pg.vertex(xs[1], ys[1], us[1], vs[1]);
    pg.vertex(xs[2], ys[2], us[2], vs[2]);
    pg.vertex(xs[0], ys[0], us[0], vs[0]);
    pg.vertex(xs[2], ys[2], us[2], vs[2]);
    pg.vertex(xs[3], ys[3], us[3], vs[3]);
  }
  pg.endShape();
  pg.popStyle();
}

// --- Solid colour -------------------------------------------------------------------
// A solid fill needs no mirroring: the panel or lid is simply filled that much further out
// past its cut edges. The caller sets fill() and noStroke(); these draw into g.

// A panel, its corners as in drawPanelBleed(), carried out past the flagged edges.
void fillPanelWithBleed(float xBL, float yBL, float xBR, float yBR,
                        float xTL, float yTL, float xTR, float yTR,
                        boolean left, boolean right, boolean bottom, boolean top) {
  float bl = textureBleedPx();
  float wAvg = (dist(xBL, yBL, xBR, yBR) + dist(xTL, yTL, xTR, yTR)) / 2;
  float hgt  = dist((xBL + xBR) / 2, (yBL + yBR) / 2, (xTL + xTR) / 2, (yTL + yTR) / 2);
  float ds = (bl > 0 && wAvg > 1e-3) ? bl / wAvg : 0;
  float dt = (bl > 0 && hgt > 1e-3) ? bl / hgt : 0;
  float s0 = left ? -ds : 0, s1 = right ? 1 + ds : 1;
  float t0 = bottom ? -dt : 0, t1 = top ? 1 + dt : 1;
  beginShape();
  vertex(bilerp(xBL, xBR, xTL, xTR, s0, t0), bilerp(yBL, yBR, yTL, yTR, s0, t0));
  vertex(bilerp(xBL, xBR, xTL, xTR, s1, t0), bilerp(yBL, yBR, yTL, yTR, s1, t0));
  vertex(bilerp(xBL, xBR, xTL, xTR, s1, t1), bilerp(yBL, yBR, yTL, yTR, s1, t1));
  vertex(bilerp(xBL, xBR, xTL, xTR, s0, t1), bilerp(yBL, yBR, yTL, yTR, s0, t1));
  endShape(CLOSE);
}

// A lid polygon about the origin, plus the ring past its outline, edge by edge as in
// drawPolygonLidBleed().
void fillPolygonWithBleed(PVector[] V) {
  int n = V.length;
  beginShape();
  for (PVector p : V) vertex(p.x, p.y);
  endShape(CLOSE);
  float bl = textureBleedPx();
  if (bl <= 0) return;
  for (int i = 0; i < n; i++) {
    PVector A = V[i], B = V[(i + 1) % n];
    PVector e = PVector.sub(B, A);
    float ap = abs(A.x * e.y - A.y * e.x) / max(1e-6, e.mag());
    if (ap < 1e-3) continue;
    float r = 1 + bl / ap;
    beginShape();
    vertex(A.x, A.y);
    vertex(B.x, B.y);
    vertex(B.x * r, B.y * r);
    vertex(A.x * r, A.y * r);
    endShape(CLOSE);
  }
}

// A rectangular lid (a cuboid's), 0..w by 0..h in pg's current frame, textured as
// u = uOff + uScale * x / w, v = vOff + vScale * y / h. Its edges are straight lines, so the
// mirrored strips are exact; this is the panel helper with all four edges cut.
void drawRectLidBleed(PGraphics pg, PImage img, float w, float h,
                      float uOff, float uScale, float vOff, float vScale) {
  drawPanelBleed(pg, img, null, 0, 0, w, 0, 0, h, w, h,
                 uOff, uOff + uScale, vOff, vOff + vScale, true, true, true, true);
}
