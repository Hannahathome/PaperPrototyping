// JSON_EXPORT.PDE
// Writes a record of every shape's dimensions and scaffold alongside each export, so a piece
// can be rebuilt later: read the numbers, or load the file back with Load JSON.
//
// The file is the array json_import.pde reads, with its fields (sides, diameter, height,
// label, marker_id, color) plus these:
//
//   name                  how the sidebar names the shape
//   type                  prism, frustum, hollow, cuboid or per-edge
//   copies                how many of it are on the sheets
//   top_perimeter_mm      top and bottom perimeters: what the shape is actually built from.
//   bottom_perimeter_mm   diameter is the top alone, which cannot describe a frustum.
//   top_side_mm           one wall's width at the top and bottom, for reading
//   bottom_side_mm
//   tab_depth_mm          glue tab and flap depths
//   flap_depth_mm
//   wall_thickness_mm     hollow only
//   cuboid_mm             cuboid only: {top_length, top_width, bottom_length, bottom_width}
//   edges_mm              per-edge only: {top: [...], bottom: [...]}
//   tab_depth_cut_mm      only when some tabs had to be cut shorter than tab_depth_mm: the
//                         shortest. Only the sides too narrow or too low are cut.
//   inner_top_side_mm     hollow only: the inner wall as it is cut, however its size was set
//   inner_bottom_side_mm
//   inner_diameter_cut_mm
//   split_strip           true when the strip (both walls of a hollow shape) is cut in halves
//   placed                one entry per copy, where it lies on the sheets:
//     page, page_size           the page of the PDF, and the n of the fold_p<n> cut file
//     x_mm, y_mm                top-left corner of the template's outline on that page
//     width_mm, height_mm       size of that outline
//     rotation_deg
//     lids                      only when the lids are on a page of their own: the same fields
//                               for the lids, and the outer ones are then the strip alone
//   connected_to          only for a shape standing on another one: {shape, shape_number, face,
//                         by_lid, x_mm, y_mm, rotation_deg}. x and y run from the face's centre.
//   scaffold              absent when the shape has no scaffold, otherwise:
//     export                    "exported", or why this shape has no file of its own
//     strut_radius_mm, clearance_mm, wall_flap_length_mm, dual_struts, strut_spacing_mm
//     frame_top_radius_mm, frame_bottom_radius_mm, frame_height_mm   as the .scad builds it;
//     a cuboid has frame_top_length_mm, frame_top_width_mm, frame_bottom_length_mm and
//     frame_bottom_width_mm in place of the two radii
//     rigs                     w, d, h, off_x, off_y, off_z, rotation, preset, cutout_face,
//                               cutout_size
//
// Everything is millimetres. The shape's own numbers are read from ShapeSpec fields, so like
// FrameSCAD.pde they never depend on the export's pixel scale; placement and cut sizes come
// from the layout and are divided back to mm. Load JSON restores the shape and its scaffold, except
// cuboid and per-edge geometry, copies and connections; those are a record only.

// What can be set by hand is written as Float.toString() gives it, the shortest text that
// reads back as the same float, so a loaded shape gets the same scaffold to the last digit.
void jsonPutExact(JSONObject o, String key, float v) {
  o.setDouble(key, Double.parseDouble(Float.toString(v)));
}

// Derived values are for reading, and nothing loads them back. Rounded through text, because
// the preprocessor makes a literal like 10000.0 a float, and float arithmetic here would
// leave 29.600000381469727 in the file.
void jsonPutRounded(JSONObject o, String key, float v) {
  o.setDouble(key, Double.parseDouble(scadNum(v)));
}

JSONArray jsonFloats(float[] values) {
  JSONArray out = new JSONArray();
  for (float v : values) out.append(Double.parseDouble(Float.toString(v)));
  return out;
}

String shapeTypeName(ShapeSpec s) {
  if (s.perEdgeMode) return "per-edge";
  if (s.cuboidMode)  return "cuboid";
  if (s.hollowMode)  return "hollow";
  return s.cylinder.x == s.cylinder.y ? "prism" : "frustum";
}

// The sidebar's diameter for a perimeter: applyToModel()'s conversion, backwards.
float shapeDiameterFromPerimeter(float perim, int sides) {
  return sides == 4 ? perim / 4.0 : perim / (sides * sin(PI / sides));
}

// What only the layout knows: the sizes really cut, and where each copy lies. Loads the shape
// into the globals; exportShapeRecord() puts the selected shape back.
void putLayoutRecord(JSONObject o, ShapeSpec s) {
  loadGlobalsFrom(s);
  setParams(false);
  if (tabLengthCutMM() < s.tabDepth - 0.005) jsonPutRounded(o, "tab_depth_cut_mm", tabLengthCutMM());
  InnerWall inner = innerWallOf();
  if (inner != null && !inner.perEdge) {
    jsonPutRounded(o, "inner_top_side_mm", inner.top[0] / MM_current);
    jsonPutRounded(o, "inner_bottom_side_mm", inner.bot[0] / MM_current);
    jsonPutRounded(o, "inner_diameter_cut_mm", effectiveInnerDiameterMM());
  }

  PVector bbox = getTemplateBBox();   // also leaves the parts' boxes in the _bbox globals
  float lidTop = _bboxLidTopTemp;
  float[] rest = tpGroupBox(_bboxPartsTemp, false), lids = tpGroupBox(_bboxPartsTemp, true);
  JSONArray placed = new JSONArray();
  for (int rep = 0; rep < s.nRep; rep++) {
    boolean apart = lidsApart(s, rep);
    JSONObject p = placementRecord(s, repPage(s, rep), repOffset(s, rep, bbox), apart ? rest : tpUnion(rest, lids));
    if (apart && lids != null) {
      p.setJSONObject("lids", placementRecord(s, repLidPage(s, rep), lidPassOffset(s, rep, lidTop), lids));
    }
    placed.append(p);
  }
  o.setJSONArray("placed", placed);
}

// box is { left, top, w, h } in the copy frame and off the copy's place, both in current px.
JSONObject placementRecord(ShapeSpec s, int page, PVector off, float[] box) {
  float[] r = tpRotatedBox(box[0], box[1], box[2], box[3], s.patRotation, 0, 0);
  JSONObject o = new JSONObject();
  // Numbered like the exported files, which leave empty pages out
  int[] used = usedPages();
  int n = 1;
  for (int i = 0; i < used.length; i++) if (used[i] == constrain(page, 0, pageCount - 1)) n = i + 1;
  o.setInt("page", n);
  o.setString("page_size", PAGE_SIZE_NAMES[pageSizeIdx]);
  jsonPutRounded(o, "x_mm", patX + (off.x + r[0]) / MM_current);
  jsonPutRounded(o, "y_mm", patY + (off.y + r[1]) / MM_current);
  jsonPutRounded(o, "width_mm", r[2] / MM_current);
  jsonPutRounded(o, "height_mm", r[3] / MM_current);
  jsonPutRounded(o, "rotation_deg", s.patRotation);
  return o;
}

JSONObject connectionRecord(Connection c) {
  JSONObject o = new JSONObject();
  o.setString("shape", frameShapeName(c.parentShapeIdx));
  o.setInt("shape_number", c.parentShapeIdx + 1);
  o.setString("face", faceName(c.parentFaceKind, c.parentFaceIndex));
  o.setString("by_lid", c.childFlipped ? "top" : "bottom");
  jsonPutRounded(o, "x_mm", c.posLocal.x);
  jsonPutRounded(o, "y_mm", c.posLocal.y);
  jsonPutRounded(o, "rotation_deg", c.spinDeg);
  return o;
}

JSONObject shapeRecord(FrameExportEntry e) {
  ShapeSpec s = shapes.get(e.shapeIdx);
  JSONObject o = new JSONObject();

  o.setString("name", frameShapeName(e.shapeIdx));
  if (s.label != null && !s.label.isEmpty()) o.setString("label", s.label);
  o.setString("type", shapeTypeName(s));
  o.setInt("sides", s.nSides);
  o.setInt("copies", s.nRep);
  o.setInt("marker_id", s.markerStartIndex);
  o.setString("markers", markerLidsName(s.markerLids));
  if (s.fillColorEnabled) o.setString("color", "#" + hex(s.shapeColor, 6));
  if (s.hollowMode && s.innerTex != null && s.innerTex.fillOn) o.setString("inner_color", "#" + hex(s.innerTex.fill, 6));

  jsonPutExact(o, "height", s.cylinder.z);
  jsonPutRounded(o, "diameter", shapeDiameterFromPerimeter(s.cylinder.x, s.nSides));
  jsonPutExact(o, "top_perimeter_mm", s.cylinder.x);
  jsonPutExact(o, "bottom_perimeter_mm", s.cylinder.y);
  jsonPutRounded(o, "top_side_mm", s.cylinder.x / s.nSides);
  jsonPutRounded(o, "bottom_side_mm", s.cylinder.y / s.nSides);
  jsonPutExact(o, "tab_depth_mm", s.tabDepth);
  jsonPutExact(o, "flap_depth_mm", s.flapDepth);

  if (s.hollowMode) {
    jsonPutExact(o, "wall_thickness_mm", s.wallThickness);
    // Only written when used: the inner diameter then sets the size, not the wall thickness
    if (s.innerSizeByDiameter) jsonPutExact(o, "inner_diameter_mm", s.innerDiameterMM);
    if (s.hollowClosedBottom) o.setBoolean("closed_bottom", true);   // only written when closed
    if (s.enableInnerShape) {
      o.setInt("inner_sides", s.nSidesInner);
      jsonPutExact(o, "inner_rotation_deg", s.innerShapeRotation);
    }
  }
  // Only written when a lid is left off, so older files and readers see nothing new
  if (!s.printBotLid) o.setBoolean("bottom_lid", false);
  if (!s.printTopLid) o.setBoolean("top_lid", false);
  if (s.cuboidMode) {
    JSONObject c = new JSONObject();
    jsonPutExact(c, "top_length", s.uiCubTopLen);
    jsonPutExact(c, "top_width", s.uiCubTopWid);
    jsonPutExact(c, "bottom_length", s.uiCubBotLen);
    jsonPutExact(c, "bottom_width", s.uiCubBotWid);
    o.setJSONObject("cuboid_mm", c);
  }
  if (s.perEdgeMode && s.edgesTop != null && s.edgesBottom != null) {
    JSONObject edges = new JSONObject();
    edges.setJSONArray("top", jsonFloats(s.edgesTop.mm));
    edges.setJSONArray("bottom", jsonFloats(s.edgesBottom.mm));
    o.setJSONObject("edges_mm", edges);
  }

  if (s.splitStrip) o.setBoolean("split_strip", true);
  putLayoutRecord(o, s);
  if (connections != null) for (Connection c : connections) {
    if (c.childShapeIdx == e.shapeIdx && c.parentShapeIdx < shapes.size()) o.setJSONObject("connected_to", connectionRecord(c));
  }

  if (e.wanted) o.setJSONObject("scaffold", scaffoldRecord(s, e));
  return o;
}

JSONObject scaffoldRecord(ShapeSpec s, FrameExportEntry e) {
  FrameSpec f = s.frame;
  JSONObject o = new JSONObject();

  o.setString("export", e.writes ? "exported" : e.status);
  jsonPutExact(o, "strut_radius_mm", f.strutRadius);
  jsonPutExact(o, "clearance_mm", f.clearanceMM);
  jsonPutExact(o, "wall_flap_length_mm", f.flapLength);
  o.setBoolean("dual_struts", f.dualStruts);
  jsonPutExact(o, "strut_spacing_mm", f.strutSpacing);
  o.setJSONObject("snap_fit", snapRecord(f.snap));

  if (frameAvailable(s)) {
    FrameScadParams p = frameScadParamsFor(s);
    if (p.box) {
      jsonPutRounded(o, "frame_top_length_mm", p.topL);
      jsonPutRounded(o, "frame_top_width_mm", p.topW);
      jsonPutRounded(o, "frame_bottom_length_mm", p.botL);
      jsonPutRounded(o, "frame_bottom_width_mm", p.botW);
    } else {
      jsonPutRounded(o, "frame_top_radius_mm", p.topR);
      jsonPutRounded(o, "frame_bottom_radius_mm", p.botR);
    }
    jsonPutRounded(o, "frame_height_mm", p.height);
  }

  JSONArray rigs = new JSONArray();
  for (Rig r : f.rigs) {
    JSONObject j = new JSONObject();
    j.setString("preset", r.preset);
    jsonPutExact(j, "w", r.w);
    jsonPutExact(j, "d", r.d);
    jsonPutExact(j, "h", r.h);
    jsonPutExact(j, "off_x", r.offX);
    jsonPutExact(j, "off_y", r.offY);
    jsonPutExact(j, "off_z", r.offZ);
    jsonPutExact(j, "rotation", r.rot);
    j.setString("cutout_face", RIG_CUT_FACE_NAMES[r.cutoutFace]);
    j.setString("cutout_size", RIG_CUT_SIZE_NAMES[r.cutoutSize]);
    j.setString("hold", RIG_HOLD_NAMES[r.holdMode]);
    rigs.append(j);
  }
  o.setJSONArray("rigs", rigs);
  return o;
}

JSONObject snapRecord(SnapSpec sp) {
  JSONObject o = new JSONObject();
  jsonPutExact(o, "beam_thickness_min_mm", sp.beamTMin);
  jsonPutExact(o, "beam_thickness_max_mm", sp.beamTMax);
  jsonPutExact(o, "beam_width_mm", sp.beamW);
  jsonPutExact(o, "hook_overlap_mm", sp.overlap);
  jsonPutExact(o, "lead_in_deg", sp.leadInDeg);
  jsonPutExact(o, "return_deg", sp.returnDeg);
  jsonPutExact(o, "fit_mm", sp.fit);
  jsonPutExact(o, "hook_clamp_mm", sp.clamp);
  jsonPutExact(o, "allowed_strain_pct", sp.strainPct);
  jsonPutExact(o, "ledge_arm_mm", sp.ledgeArm);
  jsonPutExact(o, "ledge_width_mm", sp.ledgeW);
  jsonPutExact(o, "lip_thickness_mm", sp.lipT);
  jsonPutExact(o, "lip_height_mm", sp.lipH);
  return o;
}

// The order fields appear in. JSONObject keeps them in hash order, which puts a shape's name
// somewhere in the middle of it, and this file is meant to be read as well as loaded.
final String[] RECORD_KEY_ORDER = {
  "name", "label", "type", "sides", "copies",
  "height", "diameter", "top_perimeter_mm", "bottom_perimeter_mm", "top_side_mm", "bottom_side_mm",
  "wall_thickness_mm", "closed_bottom", "inner_diameter_mm", "inner_sides", "inner_rotation_deg",
  "inner_top_side_mm", "inner_bottom_side_mm", "inner_diameter_cut_mm", "cuboid_mm", "top_length", "top_width", "bottom_length", "bottom_width",
  "edges_mm", "top", "bottom", "tab_depth_mm", "tab_depth_cut_mm", "flap_depth_mm", "split_strip", "marker_id", "markers", "color", "inner_color",
  "placed", "page", "page_size", "x_mm", "y_mm", "width_mm", "height_mm", "rotation_deg", "lids",
  "connected_to", "shape", "shape_number", "face", "by_lid",
  "scaffold", "export", "strut_radius_mm", "clearance_mm", "wall_flap_length_mm", "dual_struts",
  "strut_spacing_mm", "frame_top_radius_mm", "frame_bottom_radius_mm",
  "frame_top_length_mm", "frame_top_width_mm", "frame_bottom_length_mm", "frame_bottom_width_mm",
  "frame_height_mm",
  "snap_fit", "beam_thickness_min_mm", "beam_thickness_max_mm", "beam_width_mm",
  "hook_overlap_mm", "lead_in_deg", "return_deg", "fit_mm", "hook_clamp_mm", "allowed_strain_pct",
  "ledge_arm_mm", "ledge_width_mm", "lip_thickness_mm", "lip_height_mm",
  "rigs", "preset", "hold", "w", "d", "h", "off_x", "off_y", "off_z", "rotation",
  "cutout_face", "cutout_size"
};

// A value as JSON text, with object fields in RECORD_KEY_ORDER. A field missing from the list
// still gets written, after the others.
String recordText(Object v, String pad) {
  String in = pad + "  ";
  ArrayList<String> parts = new ArrayList<String>();

  if (v instanceof JSONObject) {
    JSONObject o = (JSONObject) v;
    ArrayList<String> keys = new ArrayList<String>();
    for (String key : RECORD_KEY_ORDER) if (o.hasKey(key)) keys.add(key);
    for (Object key : o.keys()) if (!keys.contains(key)) keys.add((String) key);
    for (String key : keys) parts.add(in + "\"" + key + "\": " + recordText(o.get(key), in));
    return "{\n" + join(parts.toArray(new String[0]), ",\n") + "\n" + pad + "}";
  }
  if (v instanceof JSONArray) {
    JSONArray a = (JSONArray) v;
    if (a.size() == 0) return "[]";
    for (int i = 0; i < a.size(); i++) parts.add(in + recordText(a.get(i), in));
    return "[\n" + join(parts.toArray(new String[0]), ",\n") + "\n" + pad + "]";
  }
  if (v instanceof String) {
    String quoted = new JSONArray().append((String) v).format(-1);  // handles the escaping
    return quoted.substring(1, quoted.length() - 1);
  }
  return String.valueOf(v);
}

// Writes the record for every shape, scaffold or not. Called from exportPlan() and the
// Scaffold tab's Export all button. Returns the path written.
String exportShapeRecord(String baseName, String stamp) {
  JSONArray all = new JSONArray();
  for (FrameExportEntry e : frameExportPlan()) all.append(shapeRecord(e));
  if (shapes != null && selectedShapeIdx < shapes.size()) {
    loadGlobalsFrom(shapes.get(selectedShapeIdx));
    setParams(false);
  }
  String path = "output/" + baseName + "_" + stamp + "_dimensions.json";
  saveStrings(path, new String[] { recordText(all, "") });
  println("[Export] wrote " + path);
  return path;
}
