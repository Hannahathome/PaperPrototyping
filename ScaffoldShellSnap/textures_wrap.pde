// TEXTURES_WRAP.PDE - Drawing the whole-surface wrap
//
// All the maths lives in WrapFrame.pde; this file only turns it into triangles. Three
// consumers, one frame:
//
//   flat pattern + PDF   drawWrapWall() / drawWrapLidsOnPlan()
//   3D preview           drawWrapPrismFaces3D() / drawWrapCap3D()
//
// The wall reuses the existing strip renderers with the rim band selected, so there is one
// implementation of the trapezoid walk rather than two that can drift.

// ---------------------------------------------------------------------------
// Wall
// ---------------------------------------------------------------------------

// The strip renderer counts its rows from the model's BOTTOM edge, so the band is handed
// over descending: row 0 samples the bottom rim, row 1 the top rim.
void drawWrapWall(PGraphics pg) {
  drawWrapWall_Range(pg, 0, max(3, nSides));
}

void drawWrapWall_Range(PGraphics pg, int panelStart, int panelEnd) {
  if (!wrapActive()) return;
  final float[][] uEnds = wrapPanelEndsU();
  drawTriangleStripTexture_Uniform_Range(pg, wrapImg, panelStart, panelEnd,
                                         wrapImgVFrac(wrapTBottomRim()),
                                         wrapImgVFrac(wrapTTopRim()),
                                         uEnds[0], uEnds[1]);
}

// ---------------------------------------------------------------------------
// Caps, flat pattern
// ---------------------------------------------------------------------------

// One cap's mesh, drawn about the ORIGIN in the lid's own plane. The caller has already
// translated to the lid's centroid and applied the piece's rotation.
//
// printedMirror is the bottom lid. A bottom lid is flipped over when it is folded onto the
// form, so walking its printed rim clockwise walks the assembled model anticlockwise, and s
// has to run backwards to match - a flip is not something a rotation can undo. Reversing s
// inside each edge is not enough: the edges themselves have to come in the opposite order,
// or every printed edge sits beside the wrong neighbour. Which printed edge ends up against
// which wall panel is NOT fixed, and does not need to be: a regular n-gon mates in n
// rotational positions, so the builder simply turns the lid until the picture lines up.
void drawWrapCapToPG(PGraphics pg, boolean isTop, boolean printedMirror) {
  if (wrapImg == null || !wrapFrameAvailable() || wrapCapHidden(isTop)) return;

  final int n = max(3, nSides);
  final int density = max(2, tessellationDensity);   // full density: the radial squeeze bands at low counts
  final float[][] sEnds = wrapPanelEndsS();
  final PVector[] V = wrapCapVertsPx(isTop);
  final float tRim  = isTop ? wrapTTopRim() : wrapTBottomRim();
  final float tPole = wrapTPole(isTop);

  pg.pushStyle();
  pg.noStroke();
  pg.textureMode(IMAGE);
  pg.textureWrap(CLAMP);
  pg.hint(ENABLE_TEXTURE_MIPMAPS);

  // A hollow shape's lid is a ring. Its hole is drawn the print bleed smaller, so a cut that
  // lands a little off still meets printed paper.
  final PVector[] hole = lidIsRing(isTop) ? wrapHoleVertsPx(isTop, textureBleedPx()) : null;

  pg.beginShape(TRIANGLES);
  pg.texture(wrapImg);

  if (hole != null) wrapRingVertices(pg, V, hole, printedMirror, sEnds, tPole, tRim, density, false, 0);

  for (int i = 0; i < n; i++) {
    PVector A = V[i], B = V[(i + 1) % n];
    float[] sAB = wrapCapEdgeS(i, printedMirror, sEnds);
    float sA = sAB[0], sB = sAB[1];

    for (int ring = 0; ring < density && hole == null; ring++) {
      float r0 = (float) ring / density;          // 0 = centre, 1 = rim
      float r1 = (float) (ring + 1) / density;
      float t0 = lerp(tPole, tRim, r0);
      float t1 = lerp(tPole, tRim, r1);

      for (int arc = 0; arc < density; arc++) {
        float a0 = (float) arc / density;         // along edge i, vertex i -> vertex i+1
        float a1 = (float) (arc + 1) / density;

        // Rim point at each arc fraction, then pulled in to the ring's radius.
        float ex0 = lerp(A.x, B.x, a0), ey0 = lerp(A.y, B.y, a0);
        float ex1 = lerp(A.x, B.x, a1), ey1 = lerp(A.y, B.y, a1);

        float x00 = ex0 * r0, y00 = ey0 * r0;
        float x10 = ex1 * r0, y10 = ey1 * r0;
        float x01 = ex0 * r1, y01 = ey0 * r1;
        float x11 = ex1 * r1, y11 = ey1 * r1;

        float s0 = lerp(sA, sB, a0);
        float s1 = lerp(sA, sB, a1);

        PVector uv00 = wrapUV(s0, t0, wrapImg);
        PVector uv10 = wrapUV(s1, t0, wrapImg);
        PVector uv01 = wrapUV(s0, t1, wrapImg);
        PVector uv11 = wrapUV(s1, t1, wrapImg);

        pg.vertex(x00, y00, uv00.x, uv00.y);
        pg.vertex(x10, y10, uv10.x, uv10.y);
        pg.vertex(x01, y01, uv01.x, uv01.y);

        pg.vertex(x10, y10, uv10.x, uv10.y);
        pg.vertex(x11, y11, uv11.x, uv11.y);
        pg.vertex(x01, y01, uv01.x, uv01.y);
      }
    }

    // Bleed past the rim (TextureBleed.pde): the mesh carried on outward by the factor that
    // puts it the bleed beyond this edge, reading the image back from as far inside it.
    float bl = textureBleedPx();
    PVector e = PVector.sub(B, A);
    float ap = abs(A.x * e.y - A.y * e.x) / max(1e-6, e.mag());
    if (bl > 0 && ap > 1e-3) {
      float rOut = 1 + bl / ap;
      float tIn  = lerp(tPole, tRim, max(0, 1 - bl / ap));
      for (int arc = 0; arc < density; arc++) {
        float a0 = (float) arc / density;
        float a1 = (float) (arc + 1) / density;
        float ex0 = lerp(A.x, B.x, a0), ey0 = lerp(A.y, B.y, a0);
        float ex1 = lerp(A.x, B.x, a1), ey1 = lerp(A.y, B.y, a1);
        float s0 = lerp(sA, sB, a0);
        float s1 = lerp(sA, sB, a1);
        PVector uvR0 = wrapUV(s0, tRim, wrapImg), uvR1 = wrapUV(s1, tRim, wrapImg);
        PVector uvO0 = wrapUV(s0, tIn, wrapImg),  uvO1 = wrapUV(s1, tIn, wrapImg);
        pg.vertex(ex0, ey0, uvR0.x, uvR0.y);
        pg.vertex(ex1, ey1, uvR1.x, uvR1.y);
        pg.vertex(ex1 * rOut, ey1 * rOut, uvO1.x, uvO1.y);
        pg.vertex(ex0, ey0, uvR0.x, uvR0.y);
        pg.vertex(ex1 * rOut, ey1 * rOut, uvO1.x, uvO1.y);
        pg.vertex(ex0 * rOut, ey0 * rOut, uvO0.x, uvO0.y);
      }
    }
  }

  pg.endShape();
  pg.popStyle();
}

// s at each end of a cap edge, walking vertex i -> vertex i+1. See drawWrapCapToPG for the
// mirror.
float[] wrapCapEdgeS(int edge, boolean printedMirror, float[][] sEnds) {
  int n = sEnds[0].length;
  if (printedMirror) {
    int panel = n - 1 - edge;
    return new float[]{ sEnds[1][panel], sEnds[0][panel] };
  }
  return new float[]{ sEnds[0][edge], sEnds[1][edge] };
}

// Places both lid pieces exactly where drawPlan() puts their outlines, then draws the cap
// mesh inside each. Mirrors texturedLidsUniform() - if that placement ever changes, this
// has to change with it.
void drawWrapLidsOnPlan(PGraphics pg) {
  if (!wrapActive() || sidebar == null || !partLids()) return;

  float stripHeight = getStripHeight();
  if (splitStrip && nSides >= 4) {
    float splitSpacingLid = stripHeight + tabDepth_px * 2 + 10 * MM_current;
    stripHeight = splitSpacingLid + stripHeight;
  }
  PVector lidBaseDim = getPolygonLidDimensions(nSides, cellBaseL_px, tabDepth_px);
  PVector lidTopDim  = getPolygonLidDimensions(nSides, cellTopL_px, tabDepth_px);
  float extraLidSpace = max(0, lidTopDim.y - lidBaseDim.y);
  float lidSpacing = max(stripHeight * LID_SPACING_MARGIN,
                         stripHeight + tabDepth_px + extraLidSpace + 2 * MM_current);

  // Bottom lid
  if (sidebar.bottomLidEnabled && printBotLid && canTexture(pg)) {
    PVector c = lidCentroidInPiecePx(false);
    pg.pushMatrix();
    pg.translate((uiLidOffsetX + uiBotLidOffsetX) * MM_current,
                 lidSpacing + (uiLidOffsetY + uiBotLidOffsetY) * MM_current);
    pg.translate(lidBaseDim.x / 2, lidBaseDim.y / 2);
    pg.rotate(radians(uiBotLidRotation));
    pg.translate(-lidBaseDim.x / 2, -lidBaseDim.y / 2);
    pg.translate(c.x, c.y);
    drawWrapCapToPG(pg, false, true);
    pg.popMatrix();
  }

  // Top lid
  if (sidebar.topLidEnabled && printTopLid && canTexture(pg)) {
    PVector c = lidCentroidInPiecePx(true);
    pg.pushMatrix();
    pg.translate((uiLidOffsetX + uiTopLidOffsetX) * MM_current,
                 lidSpacing + (uiLidOffsetY + uiTopLidOffsetY) * MM_current);
    pg.translate(lidBaseDim.x, lidBaseDim.y - lidTopDim.y);
    pg.translate(lidTopDim.x / 2, lidTopDim.y / 2);
    pg.rotate(radians(uiTopLidRotation));
    pg.translate(-lidTopDim.x / 2, -lidTopDim.y / 2);
    pg.translate(c.x, c.y);
    drawWrapCapToPG(pg, true, false);
    pg.popMatrix();
  }
}

// ---------------------------------------------------------------------------
// 3D preview
// ---------------------------------------------------------------------------

// Wall panels. Subdivided rather than emitted as one quad per panel: Processing splits a
// quad into two triangles, and on a frustum's trapezoid that diagonal shows as a crease in
// the artwork.
void drawWrapPrismFaces3D(PGraphics pg, PVector[] topVerts, PVector[] botVerts) {
  if (!wrapActive() || topVerts == null || botVerts == null) return;

  final int n = min(topVerts.length, botVerts.length);
  final int density = max(2, tessellationDensity / 2);
  final float[][] sEnds = wrapPanelEndsS();
  final float tBot = wrapTBottomRim(), tTop = wrapTTopRim();

  pg.pushStyle();
  pg.noStroke();
  pg.noTint();
  pg.textureMode(IMAGE);
  pg.textureWrap(CLAMP);
  pg.hint(ENABLE_TEXTURE_MIPMAPS);

  pg.beginShape(TRIANGLES);
  pg.texture(wrapImg);

  for (int i = 0; i < n; i++) {
    int next = (i + 1) % n;
    PVector BL = botVerts[i], BR = botVerts[next];
    PVector TL = topVerts[i], TR = topVerts[next];

    for (int row = 0; row < density; row++) {
      float f0 = (float) row / density;           // 0 = bottom rim
      float f1 = (float) (row + 1) / density;
      float t0 = lerp(tBot, tTop, f0);
      float t1 = lerp(tBot, tTop, f1);

      for (int col = 0; col < density; col++) {
        float a0 = (float) col / density;
        float a1 = (float) (col + 1) / density;

        PVector p00 = wrapQuadPoint(BL, BR, TL, TR, a0, f0);
        PVector p10 = wrapQuadPoint(BL, BR, TL, TR, a1, f0);
        PVector p01 = wrapQuadPoint(BL, BR, TL, TR, a0, f1);
        PVector p11 = wrapQuadPoint(BL, BR, TL, TR, a1, f1);

        float s0 = lerp(sEnds[0][i], sEnds[1][i], a0);
        float s1 = lerp(sEnds[0][i], sEnds[1][i], a1);

        PVector uv00 = wrapUV(s0, t0, wrapImg);
        PVector uv10 = wrapUV(s1, t0, wrapImg);
        PVector uv01 = wrapUV(s0, t1, wrapImg);
        PVector uv11 = wrapUV(s1, t1, wrapImg);

        pg.vertex(p00.x, p00.y, p00.z, uv00.x, uv00.y);
        pg.vertex(p10.x, p10.y, p10.z, uv10.x, uv10.y);
        pg.vertex(p01.x, p01.y, p01.z, uv01.x, uv01.y);

        pg.vertex(p10.x, p10.y, p10.z, uv10.x, uv10.y);
        pg.vertex(p11.x, p11.y, p11.z, uv11.x, uv11.y);
        pg.vertex(p01.x, p01.y, p01.z, uv01.x, uv01.y);
      }
    }
  }

  pg.endShape();
  pg.popStyle();
}

// Bilinear point on a wall panel. a runs left to right, f runs bottom rim to top rim.
PVector wrapQuadPoint(PVector BL, PVector BR, PVector TL, PVector TR, float a, float f) {
  PVector b = PVector.lerp(BL, BR, a);
  PVector t = PVector.lerp(TL, TR, a);
  return PVector.lerp(b, t, f);
}

// One cap in 3D. No mirror here: verts already ARE the assembled polygon, so edge i is wall
// panel i and s runs forwards. The mirror belongs to the printed piece alone.
void drawWrapCap3D(PGraphics pg, PVector[] verts, boolean isTop) {
  if (!wrapActive() || verts == null || verts.length < 3 || wrapCapHidden(isTop)) return;

  final int n = verts.length;
  final int density = max(2, tessellationDensity / 2);
  final float[][] sEnds = wrapPanelEndsS();
  final float tRim  = isTop ? wrapTTopRim() : wrapTBottomRim();
  final float tPole = wrapTPole(isTop);
  final float y = verts[0].y;
  // A hollow shape's lid is a ring round the inner wall's rim.
  final PVector[] inner = lidIsRing(isTop) ? getPolygonVerticesInner(isTop) : null;

  pg.pushStyle();
  pg.noStroke();
  pg.noTint();
  pg.textureMode(IMAGE);
  pg.textureWrap(CLAMP);
  pg.hint(ENABLE_TEXTURE_MIPMAPS);

  pg.beginShape(TRIANGLES);
  pg.texture(wrapImg);

  if (inner != null) {
    // The cap's plane is (x, z) here; the ring works in a plane's (x, y).
    PVector[] rim = new PVector[n], hole = new PVector[inner.length];
    for (int i = 0; i < n; i++) rim[i] = new PVector(verts[i].x, verts[i].z);
    for (int i = 0; i < inner.length; i++) hole[i] = new PVector(inner[i].x, inner[i].z);
    wrapRingVertices(pg, rim, hole, false, sEnds, tPole, tRim, density * 2, true, y);
    pg.endShape();
    pg.popStyle();
    return;
  }

  for (int i = 0; i < n; i++) {
    PVector A = verts[i], B = verts[(i + 1) % n];

    for (int ring = 0; ring < density; ring++) {
      float r0 = (float) ring / density;
      float r1 = (float) (ring + 1) / density;
      float t0 = lerp(tPole, tRim, r0);
      float t1 = lerp(tPole, tRim, r1);

      for (int arc = 0; arc < density; arc++) {
        float a0 = (float) arc / density;
        float a1 = (float) (arc + 1) / density;

        float ex0 = lerp(A.x, B.x, a0), ez0 = lerp(A.z, B.z, a0);
        float ex1 = lerp(A.x, B.x, a1), ez1 = lerp(A.z, B.z, a1);

        float s0 = lerp(sEnds[0][i], sEnds[1][i], a0);
        float s1 = lerp(sEnds[0][i], sEnds[1][i], a1);

        PVector uv00 = wrapUV(s0, t0, wrapImg);
        PVector uv10 = wrapUV(s1, t0, wrapImg);
        PVector uv01 = wrapUV(s0, t1, wrapImg);
        PVector uv11 = wrapUV(s1, t1, wrapImg);

        pg.vertex(ex0 * r0, y, ez0 * r0, uv00.x, uv00.y);
        pg.vertex(ex1 * r0, y, ez1 * r0, uv10.x, uv10.y);
        pg.vertex(ex0 * r1, y, ez0 * r1, uv01.x, uv01.y);

        pg.vertex(ex1 * r0, y, ez1 * r0, uv10.x, uv10.y);
        pg.vertex(ex1 * r1, y, ez1 * r1, uv11.x, uv11.y);
        pg.vertex(ex0 * r1, y, ez0 * r1, uv01.x, uv01.y);
      }
    }
  }

  pg.endShape();
  pg.popStyle();
}

// ---------------------------------------------------------------------------
// Hollow shapes: the caps are rings
// ---------------------------------------------------------------------------
//
// A donut lid takes the same (s, t) as a whole lid at every point it still has, so the
// picture runs over the rim exactly as it does on a solid shape; the middle of it falls in
// the hole and is cut away. The ring is meshed from donutRingTriangles(), each triangle cut
// into small ones, and each vertex looks its (s, t) up from where it lies: in which edge's
// sector, and how far out towards the rim.

// The hole in the loaded shape's printed lid (px, about the lid's centre), shrunk by
// shrinkPx all round. Null when there is no hole to speak of.
PVector[] wrapHoleVertsPx(boolean isTop, float shrinkPx) {
  int n = innerSideCount();
  float edge = innerEdgePx(isTop);
  float ap = (edge / 2.0) / tan(PI / n);
  if (edge <= 0 || ap <= shrinkPx) return null;
  float rot = innerShapeOn() ? holePageRotation(innerShapeRotation, isTop) : 0;
  return regularPolygonMM(n, edge * (ap - shrinkPx) / ap, rot);   // works in any unit
}

// The ring between rim V and hole H (both about the cap's centre, in the cap's plane), emitted
// as textured TRIANGLES inside the caller's beginShape(). Built like the whole-lid mesh: edge
// by edge, out along the rays from the centre, so every point takes the (s, t) the whole lid
// gives it and the image's seam runs straight down a ray. Each ray starts where it leaves the
// hole; the hole's own corners get a ray of their own, so its outline is followed exactly.
// Plane (x, y) goes to the page as (x, y), or in 3D to (x, y3, y).
void wrapRingVertices(PGraphics pg, PVector[] V, PVector[] H, boolean printedMirror,
                      float[][] sEnds, float tPole, float tRim, int k, boolean in3D, float y3) {
  int n = V.length;
  k = max(2, k);
  for (int i = 0; i < n; i++) {
    PVector A = V[i], B = V[(i + 1) % n];
    float[] sAB = wrapCapEdgeS(i, printedMirror, sEnds);
    float cAB = A.x * B.y - A.y * B.x;

    FloatList arcs = new FloatList();
    for (int j = 0; j <= k; j++) arcs.append((float) j / k);
    for (PVector h : H) {
      float cAP = A.x * h.y - A.y * h.x, cPB = h.x * B.y - h.y * B.x;
      if (cAP * cAB <= 0 || cPB * cAB <= 0) continue;   // not strictly inside this edge's sector
      arcs.append(cAP / (cAP + cPB));
    }
    arcs.sort();

    for (int j = 0; j + 1 < arcs.size(); j++) {
      float a0 = arcs.get(j), a1 = arcs.get(j + 1);
      if (a1 - a0 < 1e-6) continue;
      PVector Q0 = PVector.lerp(A, B, a0), Q1 = PVector.lerp(A, B, a1);
      float h0 = wrapRayHoleR(Q0, H), h1 = wrapRayHoleR(Q1, H);
      float s0 = lerp(sAB[0], sAB[1], a0), s1 = lerp(sAB[0], sAB[1], a1);
      for (int ring = 0; ring < k; ring++) {
        float f0 = (float) ring / k, f1 = (float) (ring + 1) / k;
        float r00 = lerp(h0, 1, f0), r01 = lerp(h0, 1, f1);   // along the ray at a0
        float r10 = lerp(h1, 1, f0), r11 = lerp(h1, 1, f1);   // along the ray at a1
        wrapRingVertex(pg, Q0, r00, s0, tPole, tRim, in3D, y3);
        wrapRingVertex(pg, Q1, r10, s1, tPole, tRim, in3D, y3);
        wrapRingVertex(pg, Q0, r01, s0, tPole, tRim, in3D, y3);
        wrapRingVertex(pg, Q1, r10, s1, tPole, tRim, in3D, y3);
        wrapRingVertex(pg, Q1, r11, s1, tPole, tRim, in3D, y3);
        wrapRingVertex(pg, Q0, r01, s0, tPole, tRim, in3D, y3);
      }
    }
  }
}

void wrapRingVertex(PGraphics pg, PVector Q, float r, float s, float tPole, float tRim, boolean in3D, float y3) {
  PVector uv = wrapUV(s, lerp(tPole, tRim, r), wrapImg);
  if (in3D) pg.vertex(Q.x * r, y3, Q.y * r, uv.x, uv.y);
  else      pg.vertex(Q.x * r, Q.y * r, uv.x, uv.y);
}

// How far out along the ray from the centre to rim point Q the hole ends, as a fraction of
// the way to Q. The hole is convex and holds the centre, so the ray leaves it once.
float wrapRayHoleR(PVector Q, PVector[] H) {
  float best = 0;
  for (int i = 0; i < H.length; i++) {
    PVector C = H[i], D = H[(i + 1) % H.length];
    float ex = D.x - C.x, ey = D.y - C.y;
    float den = Q.x * ey - Q.y * ex;                       // cross(Q, E)
    if (abs(den) < 1e-9) continue;
    float u = (C.x * ey - C.y * ex) / den;                 // cross(C, E) / cross(Q, E)
    float w = (C.x * Q.y - C.y * Q.x) / den;               // cross(C, Q) / cross(Q, E)
    if (u > 0 && w >= -1e-4 && w <= 1 + 1e-4) best = max(best, u);
  }
  return constrain(best, 0, 1);
}
