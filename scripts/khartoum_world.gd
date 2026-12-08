extends Node3D
class_name KhartoumWorld

# ==================== NATIVE GODOT 4.3 REAL GREATER KHARTOUM 1:8 WORLD (PHASE 2) ====================
# Upgrades in Phase 2:
# - 512px PBR Diffuse + Tangent-Space Normal Maps on all 5 building styles, asphalt, sidewalks, sand & landmark arches!
# - Interactive East Nile Safe House compound (animated sliding iron gate, courtyard, porch, wardrobe & rest zone)
# - Real-Road Dijkstra GPS Router on the exact 744-node, 812-edge unified Khartoum street & 9-bridge graph
# - 3D Glowing Sky Beacon marking the active GPS destination visibly across the Khartoum skyline

const DATA_PATH := "res://data/khartoum_real_1to8.json"
const CHUNK_SIZE := 420.0
const COLL_CELL := 36.0

var data: Dictionary = {}
var safe_house_pos: Vector3 = Vector3(886.0, 0.0, -9.0)
var bounds: Dictionary = {"minX": -1420.0, "maxX": 1680.0, "minZ": -1470.0, "maxZ": 1880.0}

# Spatial Chunk Streaming
var chunks: Array[Dictionary] = []
var _stream_timer: float = 0.0

# Fast Spatial Physics Data
var _bldg_grid: Dictionary = {} # Vector2i -> Array of [cx, cz, ca, sa, hw, hd]
var _river_segs: Array = []
var _bridge_corrs: Array = []
var _districts: Array = []
var _fuel_stations: Array = []
var _landmarks: Array = []
var _tea_stalls: Array = []

# Real-Road Dijkstra GPS Graph
var _gps_nodes: Array = []
var _gps_adj: Array = []
var _gps_count: int = 0

# Interactive Safe House & 3D GPS Beacon
var safe_gate_open: bool = true
var _safe_gate_mesh: Node3D
var _safe_gate_closed_x: float = 0.0
var _safe_gate_open_x: float = 0.0
var _gps_beacon: Node3D
var _rift_portal: Node3D

var _mats: Dictionary = {}
var _bldg_mesh: ArrayMesh
var _arabic_font: Font

func setup(arabic_font: Font) -> void:
	_arabic_font = arabic_font
	_load_json_data()
	_create_materials()
	_bldg_mesh = _create_single_mat_building_mesh()
	_build_ground_and_rivers()
	_build_spatial_chunks()
	_build_nine_bridges()
	_build_fuel_stations()
	_build_landmarks()
	_build_gps_beacon()
	_build_rift_portal()
	update_streaming(safe_house_pos, true)

func _load_json_data() -> void:
	if not FileAccess.file_exists(DATA_PATH):
		push_error("Missing Khartoum map JSON: " + DATA_PATH)
		return
	var txt := FileAccess.get_file_as_string(DATA_PATH)
	var parsed = JSON.parse_string(txt)
	if typeof(parsed) != TYPE_DICTIONARY:
		push_error("Failed to parse Khartoum map JSON!")
		return
	data = parsed
	if data.has("bounds"):
		bounds = data["bounds"]
	if data.has("safeHouse"):
		var sh: Dictionary = data["safeHouse"]
		safe_house_pos = Vector3(float(sh["x"]), 0.0, float(sh["z"]))
	_districts = data.get("districts", [])
	_fuel_stations = data.get("fuelStations", [])
	_landmarks = data.get("landmarks", [])

	for rv in data.get("rivers", []):
		var pts: Array = rv.get("p", [])
		var hw := float(rv.get("w", 50.0)) * 0.5
		var j := 0
		while j + 3 < pts.size():
			_river_segs.append([float(pts[j]), float(pts[j + 1]), float(pts[j + 2]), float(pts[j + 3]), hw])
			j += 2

	for br in data.get("bridges", []):
		_bridge_corrs.append([
			float(br["x1"]), float(br["z1"]),
			float(br["x2"]), float(br["z2"]),
			float(br.get("w", 24.0)) * 0.5 + 3.5
		])

	# Build unified Dijkstra GPS adjacency graph
	_gps_nodes = data.get("graphNodes", [])
	_gps_count = _gps_nodes.size() >> 1
	_gps_adj.resize(_gps_count)
	for i in range(_gps_count):
		_gps_adj[i] = []
	var gE: Array = data.get("graphEdges", [])
	var ei := 0
	while ei + 3 < gE.size():
		var a := int(gE[ei]); var b := int(gE[ei + 1])
		var ax := float(_gps_nodes[a * 2]); var az := float(_gps_nodes[a * 2 + 1])
		var bx := float(_gps_nodes[b * 2]); var bz := float(_gps_nodes[b * 2 + 1])
		var w := sqrt((bx - ax) * (bx - ax) + (bz - az) * (bz - az))
		_gps_adj[a].append([b, w])
		_gps_adj[b].append([a, w])
		ei += 4

func _mk_mat(tex_path: String, tint := Color.WHITE, uv_scale := Vector3.ONE, roughness := 0.88, unshaded := false, cull_off := false, normal_path := "", normal_scale := 1.0, metallic := 0.0) -> StandardMaterial3D:
	var m := StandardMaterial3D.new()
	m.albedo_color = tint
	m.roughness = roughness
	m.metallic = metallic
	if unshaded:
		m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	if cull_off:
		m.cull_mode = BaseMaterial3D.CULL_DISABLED
	if tex_path != "" and ResourceLoader.exists(tex_path):
		var t := load(tex_path) as Texture2D
		if t:
			m.albedo_texture = t
			m.texture_filter = BaseMaterial3D.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
	if normal_path != "" and ResourceLoader.exists(normal_path):
		var nt := load(normal_path) as Texture2D
		if nt:
			m.normal_enabled = true
			m.normal_texture = nt
			m.normal_scale = normal_scale
	m.uv1_scale = uv_scale
	return m

func _create_materials() -> void:
	_mats["sand"]      = _mk_mat("res://textures/sand.png", Color(0.95, 0.90, 0.80), Vector3(110, 110, 1), 0.96, false, true, "res://textures/sand_n.png", 0.55)
	_mats["plaza"]     = _mk_mat("", Color(0.72, 0.67, 0.59), Vector3.ONE, 0.92, false, true)
	_mats["bank"]      = _mk_mat("", Color(0.69, 0.57, 0.40), Vector3.ONE, 0.95, false, true)
	_mats["water"]     = _mk_mat("", Color(0.08, 0.36, 0.56), Vector3.ONE, 0.18, false, true, "res://textures/sand_n.png", 0.25, 0.25)
	_mats["water"].uv1_scale = Vector3(40, 40, 1)
	_mats["water"].emission_enabled = true
	_mats["water"].emission = Color(0.03, 0.14, 0.25)
	_mats["water"].emission_energy_multiplier = 0.32
	_mats["tuti"]      = _mk_mat("", Color(0.18, 0.44, 0.20), Vector3.ONE, 0.92, false, true)
	_mats["sidewalk"]  = _mk_mat("res://textures/sidewalk.png", Color(0.96, 0.94, 0.90), Vector3.ONE, 0.88, false, true, "res://textures/sidewalk_n.png", 0.85)
	_mats["asphalt_s"] = _mk_mat("res://textures/asphalt.png", Color(0.86, 0.88, 0.90), Vector3.ONE, 0.88, false, true, "res://textures/asphalt_n.png", 0.70)
	_mats["asphalt_p"] = _mk_mat("res://textures/asphalt.png", Color(0.93, 0.94, 0.96), Vector3.ONE, 0.86, false, true, "res://textures/asphalt_n.png", 0.70)
	_mats["asphalt_t"] = _mk_mat("res://textures/asphalt.png", Color(1.0, 1.0, 1.0), Vector3.ONE, 0.84, false, true, "res://textures/asphalt_n.png", 0.75)
	_mats["cap"]       = _mk_mat("", Color(0.28, 0.29, 0.31), Vector3.ONE, 0.90, false, true)
	_mats["median"]    = _mk_mat("res://textures/median.png", Color.WHITE, Vector3.ONE, 0.84, false, true)

	# 5 Single-Material 512px PBR Sudanese Building Atlases with Normal Maps!
	_mats["b0"] = _mk_mat("res://textures/bldg_tower.png",  Color(0.96, 0.98, 1.0),  Vector3.ONE, 0.32, false, false, "res://textures/bldg_tower_n.png",  1.0, 0.35)
	_mats["b1"] = _mk_mat("res://textures/bldg_apt.png",    Color(0.98, 0.96, 0.92), Vector3.ONE, 0.84, false, false, "res://textures/bldg_apt_n.png",    1.1, 0.04)
	_mats["b2"] = _mk_mat("res://textures/bldg_omd.png",    Color(0.98, 0.93, 0.87), Vector3.ONE, 0.90, false, false, "res://textures/bldg_omd_n.png",    1.2, 0.02)
	_mats["b3"] = _mk_mat("res://textures/bldg_market.png", Color(0.99, 0.96, 0.91), Vector3.ONE, 0.84, false, false, "res://textures/bldg_market_n.png", 1.1, 0.05)
	_mats["b4"] = _mk_mat("res://textures/bldg_villa.png",  Color(0.99, 0.98, 0.95), Vector3.ONE, 0.82, false, false, "res://textures/bldg_villa_n.png",  1.1, 0.04)

	# Landmark Arches with Normal Maps + Emissive Details for Bloom
	_mats["arch_w"] = _mk_mat("res://textures/arch_white.png",  Color.WHITE, Vector3(2, 1, 1), 0.82, false, false, "res://textures/arch_n.png", 1.15)
	_mats["arch_r"] = _mk_mat("res://textures/arch_red.png",    Color.WHITE, Vector3(2, 1, 1), 0.86, false, false, "res://textures/arch_n.png", 1.15)
	_mats["arch_y"] = _mk_mat("res://textures/arch_yellow.png", Color.WHITE, Vector3(2, 1, 1), 0.86, false, false, "res://textures/arch_n.png", 1.15)
	_mats["white"]  = _mk_mat("", Color(0.96, 0.95, 0.92), Vector3.ONE, 0.85)
	_mats["cream"]  = _mk_mat("", Color(0.92, 0.87, 0.78), Vector3.ONE, 0.88)
	_mats["steel"]  = _mk_mat("", Color(0.32, 0.37, 0.44), Vector3.ONE, 0.48, false, false, "", 1.0, 0.45)
	_mats["dark"]   = _mk_mat("", Color(0.14, 0.17, 0.22), Vector3.ONE, 0.65)
	_mats["gold"]   = _mk_mat("", Color(0.94, 0.74, 0.16), Vector3.ONE, 0.28, false, false, "", 1.0, 0.65)
	_mats["blue"]   = _mk_mat("", Color(0.08, 0.33, 0.56), Vector3.ONE, 0.55)
	_mats["olive"]  = _mk_mat("", Color(0.18, 0.42, 0.30), Vector3.ONE, 0.72)
	_mats["green"]  = _mk_mat("", Color(0.10, 0.52, 0.25), Vector3.ONE, 0.72)
	_mats["red"]    = _mk_mat("", Color(0.74, 0.16, 0.16), Vector3.ONE, 0.72)
	_mats["silver"] = _mk_mat("", Color(0.84, 0.88, 0.93), Vector3.ONE, 0.28, false, false, "", 1.0, 0.60)
	_mats["trunk"]  = _mk_mat("", Color(0.36, 0.25, 0.16), Vector3.ONE, 0.95)
	_mats["leaf"]   = _mk_mat("", Color(0.13, 0.42, 0.17), Vector3.ONE, 0.88)
	_mats["bulb"]   = _mk_mat("", Color(1.0, 0.95, 0.62),  Vector3.ONE, 0.50, true)
	_mats["bulb"].emission_enabled = true; _mats["bulb"].emission = Color(1.0, 0.86, 0.42); _mats["bulb"].emission_energy_multiplier = 1.6
	_mats["flood"]  = _mk_mat("", Color(1.0, 0.98, 0.90),  Vector3.ONE, 0.50, true)
	_mats["flood"].emission_enabled = true; _mats["flood"].emission = Color(1.0, 0.96, 0.82); _mats["flood"].emission_energy_multiplier = 1.8
	_mats["ring_g"] = _mk_mat("", Color(0.28, 0.88, 0.46), Vector3.ONE, 0.50, true, true)
	_mats["beacon"] = _mk_mat("", Color(0.96, 0.25, 0.88, 0.42), Vector3.ONE, 0.50, true, true)
	_mats["beacon"].transparency = BaseMaterial3D.TRANSPARENCY_ALPHA

func _add_quad(st: SurfaceTool, p0: Vector3, p1: Vector3, p2: Vector3, p3: Vector3, u0: Vector2, u1: Vector2, u2: Vector2, u3: Vector2, n: Vector3) -> void:
	st.set_normal(n)
	if (p1 - p0).cross(p2 - p0).dot(n) < 0.0:
		st.set_uv(u0); st.add_vertex(p0)
		st.set_uv(u1); st.add_vertex(p1)
		st.set_uv(u2); st.add_vertex(p2)
		st.set_uv(u0); st.add_vertex(p0)
		st.set_uv(u2); st.add_vertex(p2)
		st.set_uv(u3); st.add_vertex(p3)
	else:
		st.set_uv(u0); st.add_vertex(p0)
		st.set_uv(u2); st.add_vertex(p2)
		st.set_uv(u1); st.add_vertex(p1)
		st.set_uv(u0); st.add_vertex(p0)
		st.set_uv(u3); st.add_vertex(p3)
		st.set_uv(u2); st.add_vertex(p2)

func _create_single_mat_building_mesh() -> ArrayMesh:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var h := 0.5
	_add_quad(st, Vector3(-h, h, -h), Vector3(h, h, -h), Vector3(h, h, h), Vector3(-h, h, h),
		Vector2(0.02, 0.01), Vector2(0.98, 0.01), Vector2(0.98, 0.11), Vector2(0.02, 0.11), Vector3.UP)
	_add_quad(st, Vector3(-h, h, h), Vector3(h, h, h), Vector3(h, -h, h), Vector3(-h, -h, h),
		Vector2(0.0, 0.125), Vector2(1.0, 0.125), Vector2(1.0, 0.995), Vector2(0.0, 0.995), Vector3(0, 0, 1))
	_add_quad(st, Vector3(h, h, -h), Vector3(-h, h, -h), Vector3(-h, -h, -h), Vector3(h, -h, -h),
		Vector2(0.0, 0.125), Vector2(1.0, 0.125), Vector2(1.0, 0.995), Vector2(0.0, 0.995), Vector3(0, 0, -1))
	_add_quad(st, Vector3(h, h, h), Vector3(h, h, -h), Vector3(h, -h, -h), Vector3(h, -h, h),
		Vector2(0.0, 0.125), Vector2(1.0, 0.125), Vector2(1.0, 0.995), Vector2(0.0, 0.995), Vector3(1, 0, 0))
	_add_quad(st, Vector3(-h, h, -h), Vector3(-h, h, h), Vector3(-h, -h, h), Vector3(-h, -h, -h),
		Vector2(0.0, 0.125), Vector2(1.0, 0.125), Vector2(1.0, 0.995), Vector2(0.0, 0.995), Vector3(-1, 0, 0))
	st.generate_tangents()
	return st.commit()

func _build_ribbon_mesh(segments: Array, y_level: float, width_val: float, use_seg_width := false, v_repeat := 0.085) -> ArrayMesh:
	if segments.is_empty():
		return null
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var added := 0
	for s in segments:
		var ax: float = float(s[0]); var az: float = float(s[1])
		var bx: float = float(s[2]); var bz: float = float(s[3])
		var dx := bx - ax; var dz := bz - az
		var seg_len := sqrt(dx * dx + dz * dz)
		if seg_len < 0.25: continue
		var ux := dx / seg_len; var uz := dz / seg_len
		var nx := -uz; var nz := ux
		var w := float(s[4]) if use_seg_width else width_val
		var hw := w * 0.5
		var ext := minf(hw * 0.36, 2.6)
		var x0 := ax - ux * ext; var z0 := az - uz * ext
		var x1 := bx + ux * ext; var z1 := bz + uz * ext
		var v_len := (seg_len + ext * 2.0) * v_repeat
		_add_quad(st,
			Vector3(x0 - nx * hw, y_level, z0 - nz * hw),
			Vector3(x0 + nx * hw, y_level, z0 + nz * hw),
			Vector3(x1 + nx * hw, y_level, z1 + nz * hw),
			Vector3(x1 - nx * hw, y_level, z1 - nz * hw),
			Vector2(0.0, 0.0), Vector2(1.0, 0.0), Vector2(1.0, v_len), Vector2(0.0, v_len), Vector3.UP)
		added += 1
	if added == 0:
		return null
	st.generate_tangents()
	return st.commit()

func _build_ground_and_rivers() -> void:
	var g_mesh := PlaneMesh.new(); g_mesh.size = Vector2(4600.0, 4800.0)
	var g_node := MeshInstance3D.new(); g_node.mesh = g_mesh; g_node.material_override = _mats["sand"]
	g_node.position = Vector3(130.0, -0.34, 200.0); add_child(g_node)

	var plazas := [
		[-90.0, -110.0, 320.0, 260.0], [158.0, -151.0, 220.0, 190.0],
		[-4.0, -736.0, 300.0, 260.0], [-641.0, -735.0, 300.0, 270.0],
		[107.0, 654.0, 240.0, 200.0], [508.0, 452.0, 240.0, 200.0]
	]
	for pl in plazas:
		var pm := PlaneMesh.new(); pm.size = Vector2(pl[2], pl[3])
		var pn := MeshInstance3D.new(); pn.mesh = pm; pn.material_override = _mats["plaza"]
		pn.position = Vector3(pl[0], -0.24, pl[1]); add_child(pn)

	var bank_segs := []
	var water_segs := []
	for r in _river_segs:
		bank_segs.append([r[0], r[1], r[2], r[3], float(r[4]) * 2.0 + 16.0])
		water_segs.append([r[0], r[1], r[2], r[3], float(r[4]) * 2.0])

	var b_geo := _build_ribbon_mesh(bank_segs, -0.26, 0.0, true, 0.02)
	if b_geo:
		var bn := MeshInstance3D.new(); bn.mesh = b_geo; bn.material_override = _mats["bank"]; add_child(bn)
	var w_geo := _build_ribbon_mesh(water_segs, -0.20, 0.0, true, 0.02)
	if w_geo:
		var wn := MeshInstance3D.new(); wn.mesh = w_geo; wn.material_override = _mats["water"]; add_child(wn)

	var tuti_flat: Array = data.get("tuti", [])
	if tuti_flat.size() >= 6:
		var poly := PackedVector2Array()
		var i := 0
		while i + 1 < tuti_flat.size():
			poly.append(Vector2(float(tuti_flat[i]), float(tuti_flat[i + 1])))
			i += 2
		var idx := Geometry2D.triangulate_polygon(poly)
		if idx.size() >= 3:
			var st := SurfaceTool.new()
			st.begin(Mesh.PRIMITIVE_TRIANGLES); st.set_normal(Vector3.UP)
			var k := 0
			while k + 2 < idx.size():
				var a := Vector3(poly[idx[k]].x, -0.12, poly[idx[k]].y)
				var b := Vector3(poly[idx[k + 1]].x, -0.12, poly[idx[k + 1]].y)
				var c := Vector3(poly[idx[k + 2]].x, -0.12, poly[idx[k + 2]].y)
				if (b - a).cross(c - a).y < 0.0:
					st.add_vertex(a); st.add_vertex(b); st.add_vertex(c)
				else:
					st.add_vertex(a); st.add_vertex(c); st.add_vertex(b)
				k += 3
			var tn := MeshInstance3D.new(); tn.mesh = st.commit(); tn.material_override = _mats["tuti"]; add_child(tn)

func _register_bldg_collider(cx: float, cz: float, rot: float, bw: float, bd: float) -> void:
	var ca := cos(rot); var sa := sin(rot)
	var rec := [cx, cz, ca, sa, bw * 0.5, bd * 0.5]
	var r := sqrt(bw * bw + bd * bd) * 0.5
	var gx0 := int(floor((cx - r) / COLL_CELL)); var gx1 := int(floor((cx + r) / COLL_CELL))
	var gz0 := int(floor((cz - r) / COLL_CELL)); var gz1 := int(floor((cz + r) / COLL_CELL))
	for gx in range(gx0, gx1 + 1):
		for gz in range(gz0, gz1 + 1):
			var key := Vector2i(gx, gz)
			if not _bldg_grid.has(key): _bldg_grid[key] = []
			_bldg_grid[key].append(rec)

func _build_spatial_chunks() -> void:
	var chunk_map: Dictionary = {}
	var get_bucket := func(x: float, z: float) -> Dictionary:
		var key := Vector2i(int(floor(x / CHUNK_SIZE)), int(floor(z / CHUNK_SIZE)))
		if not chunk_map.has(key):
			chunk_map[key] = {
				"cx": (float(key.x) + 0.5) * CHUNK_SIZE, "cz": (float(key.y) + 0.5) * CHUNK_SIZE,
				"r_sec": [], "r_pri": [], "r_trk": [], "r_sw": [],
				"j_sec": [], "j_pri": [], "j_trk": [],
				"b0": [], "b1": [], "b2": [], "b3": [], "b4": [],
				"neem": [], "palm": [], "lamps": [], "parked": [], "stalls": []
			}
		return chunk_map[key]

	var gN: Array = data.get("graphNodes", [])
	var gE: Array = data.get("graphEdges", [])
	var n_nodes: int = gN.size() >> 1
	var node_max_tier := PackedByteArray(); node_max_tier.resize(n_nodes)
	var node_on_br := PackedByteArray(); node_on_br.resize(n_nodes)

	var ei := 0
	while ei + 3 < gE.size():
		var a := int(gE[ei]); var b := int(gE[ei + 1]); var tier := int(gE[ei + 2]); var is_br := int(gE[ei + 3])
		if tier > node_max_tier[a]: node_max_tier[a] = tier
		if tier > node_max_tier[b]: node_max_tier[b] = tier
		if is_br == 1: node_on_br[a] = 1; node_on_br[b] = 1
		var ax := float(gN[a * 2]); var az := float(gN[a * 2 + 1])
		var bx := float(gN[b * 2]); var bz := float(gN[b * 2 + 1])
		var bkt: Dictionary = get_bucket.call((ax + bx) * 0.5, (az + bz) * 0.5)
		var seg := [ax, az, bx, bz, 20.0 if tier == 3 else (17.0 if tier == 2 else 14.0), is_br]
		if tier == 3: bkt["r_trk"].append(seg)
		elif tier == 2: bkt["r_pri"].append(seg)
		else: bkt["r_sec"].append(seg)
		if is_br == 0: bkt["r_sw"].append(seg)
		ei += 4

	for u in range(n_nodes):
		var t: int = int(node_max_tier[u])
		if t == 0 or node_on_br[u] == 1: continue
		var ux := float(gN[u * 2]); var uz := float(gN[u * 2 + 1])
		var bkt: Dictionary = get_bucket.call(ux, uz)
		if t == 3: bkt["j_trk"].append(Vector2(ux, uz))
		elif t == 2: bkt["j_pri"].append(Vector2(ux, uz))
		else: bkt["j_sec"].append(Vector2(ux, uz))

	var B: Array = data.get("buildings", [])
	var bi := 0
	while bi + 6 < B.size():
		var bx := float(B[bi]); var bz := float(B[bi + 1]); var rot := float(B[bi + 2]) * 0.01
		var bw := float(B[bi + 3]); var bh := float(B[bi + 4]); var bd := float(B[bi + 5]); var st := int(B[bi + 6])
		var bkt: Dictionary = get_bucket.call(bx, bz)
		bkt["b%d" % clampi(st, 0, 4)].append([bx, bz, rot, bw, bh, bd])
		_register_bldg_collider(bx, bz, rot, bw * 0.92, bd * 0.92)
		bi += 7

	var T: Array = data.get("trees", [])
	var ti := 0
	while ti + 3 < T.size():
		var tx := float(T[ti]); var tz := float(T[ti + 1]); var sc := float(T[ti + 2]) * 0.1; var kind := int(T[ti + 3])
		var bkt: Dictionary = get_bucket.call(tx, tz)
		if kind == 1: bkt["palm"].append([tx, tz, sc])
		else: bkt["neem"].append([tx, tz, sc])
		ti += 4

	var L: Array = data.get("lamps", [])
	var li := 0
	while li + 2 < L.size():
		get_bucket.call(float(L[li]), float(L[li + 1]))["lamps"].append(Vector2(float(L[li]), float(L[li + 1])))
		li += 3

	var PK: Array = data.get("parkedCars", [])
	var pi := 0
	while pi + 3 < PK.size():
		get_bucket.call(float(PK[pi]), float(PK[pi + 1]))["parked"].append([float(PK[pi]), float(PK[pi + 1]), float(PK[pi + 2]) * 0.01, int(PK[pi + 3])])
		pi += 4

	var ST: Array = data.get("stalls", [])
	var si := 0
	while si + 3 < ST.size():
		var sx := float(ST[si]); var sz := float(ST[si + 1]); var srot := float(ST[si + 2]) * 0.01; var skind := int(ST[si + 3])
		get_bucket.call(sx, sz)["stalls"].append([sx, sz, srot, skind])
		if skind == 0:
			_tea_stalls.append(Vector2(sx, sz))
		si += 4

	var disc_mesh := CylinderMesh.new(); disc_mesh.top_radius = 1.0; disc_mesh.bottom_radius = 1.0; disc_mesh.height = 0.04; disc_mesh.radial_segments = 12
	var unit_box := BoxMesh.new(); unit_box.size = Vector3.ONE
	var neem_trunk := CylinderMesh.new(); neem_trunk.top_radius = 0.18; neem_trunk.bottom_radius = 0.28; neem_trunk.height = 3.2; neem_trunk.radial_segments = 6
	var neem_crown := SphereMesh.new(); neem_crown.radius = 1.85; neem_crown.height = 3.1; neem_crown.radial_segments = 8; neem_crown.rings = 4
	var palm_trunk := CylinderMesh.new(); palm_trunk.top_radius = 0.18; palm_trunk.bottom_radius = 0.30; palm_trunk.height = 6.2; palm_trunk.radial_segments = 6
	var palm_leaf := CylinderMesh.new(); palm_leaf.top_radius = 0.12; palm_leaf.bottom_radius = 2.05; palm_leaf.height = 1.5; palm_leaf.radial_segments = 7
	var pole_mesh := CylinderMesh.new(); pole_mesh.top_radius = 0.13; pole_mesh.bottom_radius = 0.20; pole_mesh.height = 7.2; pole_mesh.radial_segments = 6
	var bulb_mesh := SphereMesh.new(); bulb_mesh.radius = 0.34; bulb_mesh.height = 0.68; bulb_mesh.radial_segments = 6; bulb_mesh.rings = 4

	for key in chunk_map.keys():
		var b: Dictionary = chunk_map[key]
		var node := Node3D.new()
		node.name = "Chunk_%d_%d" % [key.x, key.y]
		add_child(node)

		var r_sw: Array = b["r_sw"]; var r_sec: Array = b["r_sec"]; var r_pri: Array = b["r_pri"]; var r_trk: Array = b["r_trk"]
		var sw_geo := _build_ribbon_mesh(r_sw, -0.02, 0.0, true, 0.08)
		if sw_geo:
			var sw_n := MeshInstance3D.new(); sw_n.mesh = sw_geo; sw_n.material_override = _mats["sidewalk"]; node.add_child(sw_n)

		var sec_geo := _build_ribbon_mesh(r_sec, 0.04, 10.0, false, 0.085)
		if sec_geo:
			var n := MeshInstance3D.new(); n.mesh = sec_geo; n.material_override = _mats["asphalt_s"]; node.add_child(n)
		_add_disc_multimesh(node, disc_mesh, b["j_sec"], 5.05, 0.025, _mats["cap"])

		var pri_geo := _build_ribbon_mesh(r_pri, 0.07, 12.6, false, 0.085)
		if pri_geo:
			var n := MeshInstance3D.new(); n.mesh = pri_geo; n.material_override = _mats["asphalt_p"]; node.add_child(n)
		_add_disc_multimesh(node, disc_mesh, b["j_pri"], 6.35, 0.055, _mats["cap"])

		var trk_geo := _build_ribbon_mesh(r_trk, 0.10, 15.2, false, 0.085)
		if trk_geo:
			var n := MeshInstance3D.new(); n.mesh = trk_geo; n.material_override = _mats["asphalt_t"]; node.add_child(n)
			var non_br_trk := []
			for s in r_trk:
				if int(s[5]) == 0: non_br_trk.append(s)
			var med_geo := _build_ribbon_mesh(non_br_trk, 0.128, 1.05, false, 0.14)
			if med_geo:
				var mn := MeshInstance3D.new(); mn.mesh = med_geo; mn.material_override = _mats["median"]; node.add_child(mn)
		_add_disc_multimesh(node, disc_mesh, b["j_trk"], 7.65, 0.085, _mats["cap"])

		for sk in ["b0", "b1", "b2", "b3", "b4"]:
			var blist: Array = b[sk]
			if blist.is_empty(): continue
			var mm := MultiMesh.new(); mm.transform_format = MultiMesh.TRANSFORM_3D; mm.mesh = _bldg_mesh; mm.instance_count = blist.size()
			for i in range(blist.size()):
				var rec: Array = blist[i]
				var basis := Basis(Vector3.UP, float(rec[2])) * Basis.from_scale(Vector3(float(rec[3]), float(rec[4]), float(rec[5])))
				mm.set_instance_transform(i, Transform3D(basis, Vector3(float(rec[0]), float(rec[4]) * 0.5, float(rec[1]))))
			var mmi := MultiMeshInstance3D.new(); mmi.multimesh = mm; mmi.material_override = _mats[sk]; node.add_child(mmi)

		var neems: Array = b["neem"]
		if not neems.is_empty():
			var mm_t := MultiMesh.new(); mm_t.transform_format = MultiMesh.TRANSFORM_3D; mm_t.mesh = neem_trunk; mm_t.instance_count = neems.size()
			var mm_c := MultiMesh.new(); mm_c.transform_format = MultiMesh.TRANSFORM_3D; mm_c.mesh = neem_crown; mm_c.instance_count = neems.size()
			for i in range(neems.size()):
				var r: Array = neems[i]; var sc := float(r[2])
				mm_t.set_instance_transform(i, Transform3D(Basis.from_scale(Vector3(sc, sc, sc)), Vector3(float(r[0]), 1.6 * sc, float(r[1]))))
				mm_c.set_instance_transform(i, Transform3D(Basis.from_scale(Vector3(sc, sc * 0.88, sc)), Vector3(float(r[0]), 4.1 * sc, float(r[1]))))
			var it := MultiMeshInstance3D.new(); it.multimesh = mm_t; it.material_override = _mats["trunk"]; node.add_child(it)
			var ic := MultiMeshInstance3D.new(); ic.multimesh = mm_c; ic.material_override = _mats["leaf"]; node.add_child(ic)

		var palms: Array = b["palm"]
		if not palms.is_empty():
			var mm_t := MultiMesh.new(); mm_t.transform_format = MultiMesh.TRANSFORM_3D; mm_t.mesh = palm_trunk; mm_t.instance_count = palms.size()
			var mm_l := MultiMesh.new(); mm_l.transform_format = MultiMesh.TRANSFORM_3D; mm_l.mesh = palm_leaf; mm_l.instance_count = palms.size()
			for i in range(palms.size()):
				var r: Array = palms[i]; var sc := float(r[2])
				mm_t.set_instance_transform(i, Transform3D(Basis.from_scale(Vector3(sc, sc, sc)), Vector3(float(r[0]), 3.1 * sc, float(r[1]))))
				mm_l.set_instance_transform(i, Transform3D(Basis.from_scale(Vector3(sc, sc, sc)), Vector3(float(r[0]), 6.4 * sc, float(r[1]))))
			var it := MultiMeshInstance3D.new(); it.multimesh = mm_t; it.material_override = _mats["trunk"]; node.add_child(it)
			var il := MultiMeshInstance3D.new(); il.multimesh = mm_l; il.material_override = _mats["tuti"]; node.add_child(il)

		var lamps: Array = b["lamps"]
		if not lamps.is_empty():
			var mm_p := MultiMesh.new(); mm_p.transform_format = MultiMesh.TRANSFORM_3D; mm_p.mesh = pole_mesh; mm_p.instance_count = lamps.size()
			var mm_b := MultiMesh.new(); mm_b.transform_format = MultiMesh.TRANSFORM_3D; mm_b.mesh = bulb_mesh; mm_b.instance_count = lamps.size()
			for i in range(lamps.size()):
				var p: Vector2 = lamps[i]
				mm_p.set_instance_transform(i, Transform3D(Basis.IDENTITY, Vector3(p.x, 3.6, p.y)))
				mm_b.set_instance_transform(i, Transform3D(Basis.IDENTITY, Vector3(p.x, 7.25, p.y)))
			var ip := MultiMeshInstance3D.new(); ip.multimesh = mm_p; ip.material_override = _mats["dark"]; node.add_child(ip)
			var ib := MultiMeshInstance3D.new(); ib.multimesh = mm_b; ib.material_override = _mats["bulb"]; node.add_child(ib)

		var pks: Array = b["parked"]
		if not pks.is_empty():
			var mm_b := MultiMesh.new(); mm_b.transform_format = MultiMesh.TRANSFORM_3D; mm_b.mesh = unit_box; mm_b.instance_count = pks.size()
			var mm_c := MultiMesh.new(); mm_c.transform_format = MultiMesh.TRANSFORM_3D; mm_c.mesh = unit_box; mm_c.instance_count = pks.size()
			for i in range(pks.size()):
				var r: Array = pks[i]; var is_rak := int(r[3]) == 3
				var cw := 1.35 if is_rak else 1.82; var cl := 2.30 if is_rak else (4.60 if int(r[3]) == 1 else 4.10); var ch := 1.15 if is_rak else 0.78
				var rot := Basis(Vector3.UP, float(r[2]))
				mm_b.set_instance_transform(i, Transform3D(rot * Basis.from_scale(Vector3(cw, ch, cl)), Vector3(float(r[0]), ch * 0.5 + 0.16, float(r[1]))))
				mm_c.set_instance_transform(i, Transform3D(rot * Basis.from_scale(Vector3(cw * 0.88, 0.56, cl * 0.56)), Vector3(float(r[0]), ch + 0.42, float(r[1]))))
			var ib := MultiMeshInstance3D.new(); ib.multimesh = mm_b; ib.material_override = _mats["white"]; node.add_child(ib)
			var ic := MultiMeshInstance3D.new(); ic.multimesh = mm_c; ic.material_override = _mats["dark"]; node.add_child(ic)

		# Authentic Sudanese Tea Lady Stalls (ستات شاي) & Bus Stop Shelters (مواقف مواصلات)
		var stalls: Array = b["stalls"]
		for st_rec in stalls:
			var sg := Node3D.new()
			sg.position = Vector3(float(st_rec[0]), 0.0, float(st_rec[1]))
			sg.rotation.y = float(st_rec[2])
			node.add_child(sg)
			if int(st_rec[3]) == 0:
				_add_cyl(sg, Vector3(0.0, 1.25, 0.0), 0.06, 0.06, 2.5, _mats["steel"], 5)
				_add_cyl(sg, Vector3(0.0, 2.55, 0.0), 0.10, 1.65, 0.65, _mats["red"], 7)
				_add_box(sg, Vector3(0.35, 0.38, 0.0), Vector3(1.1, 0.75, 0.7), _mats["cream"])
				_add_box(sg, Vector3(-0.6, 0.22, 0.55), Vector3(0.42, 0.44, 0.42), _mats["red"])
				_add_box(sg, Vector3(-0.6, 0.22, -0.55), Vector3(0.42, 0.44, 0.42), _mats["red"])
			else:
				_add_box(sg, Vector3(-0.8, 1.25, 0.0), Vector3(0.18, 2.5, 4.4), _mats["blue"])
				_add_box(sg, Vector3(0.0, 2.55, 0.0), Vector3(2.1, 0.16, 4.8), _mats["gold"])
				_add_box(sg, Vector3(-0.4, 0.25, 0.0), Vector3(0.55, 0.5, 3.6), _mats["cream"])

		chunks.append({"node": node, "cx": b["cx"], "cz": b["cz"], "radius": 440.0})

func _add_disc_multimesh(parent: Node3D, disc_mesh: Mesh, coords: Array, rad: float, y_level: float, mat: Material) -> void:
	if coords.is_empty(): return
	var mm := MultiMesh.new(); mm.transform_format = MultiMesh.TRANSFORM_3D; mm.mesh = disc_mesh; mm.instance_count = coords.size()
	var sc := Basis.from_scale(Vector3(rad, 1.0, rad))
	for i in range(coords.size()):
		var p: Vector2 = coords[i]
		mm.set_instance_transform(i, Transform3D(sc, Vector3(p.x, y_level, p.y)))
	var mmi := MultiMeshInstance3D.new(); mmi.multimesh = mm; mmi.material_override = mat; parent.add_child(mmi)

func _add_box(parent: Node3D, pos: Vector3, sz: Vector3, mat: Material) -> MeshInstance3D:
	var bm := BoxMesh.new(); bm.size = sz
	var mi := MeshInstance3D.new(); mi.mesh = bm; mi.material_override = mat; mi.position = pos; parent.add_child(mi)
	return mi

func _add_cyl(parent: Node3D, pos: Vector3, top_r: float, bot_r: float, h: float, mat: Material, segs := 10) -> MeshInstance3D:
	var cm := CylinderMesh.new(); cm.top_radius = top_r; cm.bottom_radius = bot_r; cm.height = h; cm.radial_segments = segs
	var mi := MeshInstance3D.new(); mi.mesh = cm; mi.material_override = mat; mi.position = pos; parent.add_child(mi)
	return mi

func _add_dome(parent: Node3D, pos: Vector3, rad: float, mat: Material) -> MeshInstance3D:
	var sm := SphereMesh.new(); sm.radius = rad; sm.height = rad * 1.15; sm.is_hemisphere = true; sm.radial_segments = 12; sm.rings = 6
	var mi := MeshInstance3D.new(); mi.mesh = sm; mi.material_override = mat; mi.position = pos; parent.add_child(mi)
	return mi

func _add_sign3d(parent: Node3D, pos: Vector3, text: String, col := Color(1.0, 0.92, 0.45), fsize := 48) -> void:
	var lbl := Label3D.new()
	lbl.text = text; lbl.font = _arabic_font; lbl.font_size = fsize; lbl.pixel_size = 0.032
	lbl.modulate = col; lbl.outline_size = 10; lbl.outline_modulate = Color(0.04, 0.07, 0.14, 0.95)
	lbl.billboard = BaseMaterial3D.BILLBOARD_FIXED_Y; lbl.position = pos; parent.add_child(lbl)

func _build_nine_bridges() -> void:
	for br in data.get("bridges", []):
		var x1 := float(br["x1"]); var z1 := float(br["z1"]); var x2 := float(br["x2"]); var z2 := float(br["z2"])
		var bw := float(br.get("w", 24.0)); var style := str(br.get("style", "beam")); var bname := str(br.get("n", "كبري"))
		var dx := x2 - x1; var dz := z2 - z1; var blen := sqrt(dx * dx + dz * dz)
		var mx := (x1 + x2) * 0.5; var mz := (z1 + z2) * 0.5
		var bg := Node3D.new(); bg.position = Vector3(mx, 0.0, mz); bg.rotation.y = atan2(dx, dz); add_child(bg)

		_add_box(bg, Vector3(0.0, -0.09, 0.0), Vector3(bw, 0.48, blen + 16.0), _mats["asphalt_t"])
		var med := PlaneMesh.new(); med.size = Vector2(0.95, blen + 8.0)
		var mn := MeshInstance3D.new(); mn.mesh = med; mn.material_override = _mats["median"]; mn.position = Vector3(0.0, 0.165, 0.0); bg.add_child(mn)
		var hw := bw * 0.5 - 0.5
		for ox in [-hw, hw]:
			_add_box(bg, Vector3(ox, 0.85, 0.0), Vector3(0.5, 1.35, blen + 6.0), _mats["steel"])
		if style == "cable" or style == "suspension":
			var th := 28.0 if style == "suspension" else 24.0
			for pz in [-blen * 0.24, blen * 0.24]:
				for ox in [-hw, hw]: _add_box(bg, Vector3(ox, th * 0.5, pz), Vector3(1.5, th, 1.8), _mats["white"])
				_add_box(bg, Vector3(0.0, th - 1.5, pz), Vector3(bw + 1.2, 1.8, 1.6), _mats["gold"] if style == "suspension" else _mats["blue"])
			for ox in [-hw, hw]: _add_box(bg, Vector3(ox, th * 0.62, 0.0), Vector3(0.24, 0.24, blen * 0.82), _mats["gold"])
		elif style == "truss":
			for ox in [-hw, hw]:
				var pz := -blen * 0.44
				while pz <= blen * 0.44:
					_add_box(bg, Vector3(ox, 3.1, pz), Vector3(0.6, 6.2, 0.6), _mats["steel"]); pz += 18.0
				_add_box(bg, Vector3(ox, 6.2, 0.0), Vector3(0.65, 0.65, blen * 0.88), _mats["steel"])
			var cpz := -blen * 0.42
			while cpz <= blen * 0.42:
				_add_box(bg, Vector3(0.0, 6.2, cpz), Vector3(bw, 0.5, 0.5), _mats["gold"]); cpz += 22.0
		else:
			var pz := -blen * 0.42
			while pz <= blen * 0.42:
				for ox in [-hw, hw]:
					_add_cyl(bg, Vector3(ox, 2.7, pz), 0.16, 0.20, 5.4, _mats["steel"], 6)
					_add_cyl(bg, Vector3(ox, 5.5, pz), 0.30, 0.30, 0.5, _mats["bulb"], 6)
				pz += 24.0
		_add_sign3d(bg, Vector3(0.0, 8.8, 0.0), bname, Color(1.0, 0.92, 0.45), 54)
		chunks.append({"node": bg, "cx": mx, "cz": mz, "radius": 680.0})

func _build_fuel_stations() -> void:
	for fs in _fuel_stations:
		var fx := float(fs["x"]); var fz := float(fs["z"]); var fr := float(fs.get("r", 0.0))
		var is_bashair := str(fs.get("b", "")) == "bashair"
		var fg := Node3D.new(); fg.position = Vector3(fx, 0.0, fz); fg.rotation.y = fr; add_child(fg)
		var pad := PlaneMesh.new(); pad.size = Vector2(24.0, 28.0)
		var pn := MeshInstance3D.new(); pn.mesh = pad; pn.material_override = _mats["plaza"]; pn.position = Vector3(0.0, 0.03, 0.0); fg.add_child(pn)
		_add_box(fg, Vector3(0.0, 5.8, 0.0), Vector3(14.0, 0.75, 18.0), _mats["green"] if is_bashair else _mats["blue"])
		_add_box(fg, Vector3(0.0, 5.3, 0.0), Vector3(14.3, 0.45, 18.3), _mats["gold"] if is_bashair else _mats["red"])
		for p in [Vector2(-5.5, -6.5), Vector2(5.5, -6.5), Vector2(-5.5, 6.5), Vector2(5.5, 6.5)]:
			_add_cyl(fg, Vector3(p.x, 2.8, p.y), 0.35, 0.40, 5.6, _mats["white"], 8)
		for pz in [-4.0, 4.0]:
			_add_box(fg, Vector3(0.0, 0.95, pz), Vector3(1.1, 1.9, 0.85), _mats["gold"] if is_bashair else _mats["red"])
		_add_box(fg, Vector3(-8.5, 2.0, 0.0), Vector3(5.5, 4.0, 14.0), _mats["white"])
		var ring := CylinderMesh.new(); ring.top_radius = 4.2; ring.bottom_radius = 4.2; ring.height = 0.05; ring.radial_segments = 16
		var rn := MeshInstance3D.new(); rn.mesh = ring; rn.material_override = _mats["ring_g"]; rn.position = Vector3(4.5, 0.08, 0.0); fg.add_child(rn)
		_add_sign3d(fg, Vector3(0.0, 8.2, 0.0), str(fs.get("n", "طلمبة وقود")), Color(0.55, 1.0, 0.65), 44)
		chunks.append({"node": fg, "cx": fx, "cz": fz, "radius": 480.0})

func _add_lm_chunk(cx: float, cz: float, radius := 700.0) -> Node3D:
	var n := Node3D.new(); add_child(n)
	chunks.append({"node": n, "cx": cx, "cz": cz, "radius": radius})
	return n

func _build_landmarks() -> void:
	# 1. Burj Al-Fateh
	var g := _add_lm_chunk(-367.0, -235.0, 1100.0)
	_add_cyl(g, Vector3(-367.0, 3.0, -235.0), 14.0, 16.0, 6.0, _mats["white"], 16)
	var egg := SphereMesh.new(); egg.radius = 14.0; egg.height = 28.0; egg.radial_segments = 16; egg.rings = 10
	var en := MeshInstance3D.new(); en.mesh = egg; en.material_override = _mats["b0"]
	en.scale = Vector3(0.95, 2.95, 0.72); en.position = Vector3(-367.0, 35.0, -235.0); g.add_child(en)
	var spine := TorusMesh.new(); spine.inner_radius = 13.6; spine.outer_radius = 14.8
	var sn := MeshInstance3D.new(); sn.mesh = spine; sn.material_override = _mats["gold"]
	sn.rotation.x = PI * 0.5; sn.scale = Vector3(0.95, 0.72, 2.95); sn.position = Vector3(-367.0, 35.0, -235.0); g.add_child(sn)
	_add_sign3d(g, Vector3(-367.0, 16.0, -214.0), "برج الفاتح — المقرن", Color(1.0, 0.92, 0.45), 56)
	_register_bldg_collider(-367.0, -235.0, 0.0, 28.0, 24.0)

	# 2. Republican Palace
	g = _add_lm_chunk(-51.0, -121.0, 820.0)
	_add_box(g, Vector3(-51.0, 6.0, -121.0), Vector3(36.0, 12.0, 20.0), _mats["arch_w"])
	_add_box(g, Vector3(-51.0, 12.4, -121.0), Vector3(38.0, 1.0, 22.0), _mats["white"])
	_add_dome(g, Vector3(-51.0, 12.6, -121.0), 6.8, _mats["gold"])
	_add_box(g, Vector3(-71.0, 5.0, -121.0), Vector3(10.0, 10.0, 26.0), _mats["arch_w"])
	_add_box(g, Vector3(-31.0, 5.0, -121.0), Vector3(10.0, 10.0, 26.0), _mats["arch_w"])
	_add_sign3d(g, Vector3(-51.0, 21.0, -121.0), "القصر الجمهوري — الخرطوم", Color(1.0, 0.92, 0.45), 52)
	_register_bldg_collider(-51.0, -121.0, 0.0, 52.0, 26.0)

	# 3. University of Khartoum
	g = _add_lm_chunk(158.0, -151.0, 780.0)
	_add_box(g, Vector3(158.0, 5.5, -151.0), Vector3(38.0, 11.0, 22.0), _mats["arch_r"])
	_add_box(g, Vector3(158.0, 11.4, -151.0), Vector3(40.0, 1.2, 24.0), _mats["cream"])
	_add_box(g, Vector3(158.0, 10.5, -151.0), Vector3(6.4, 21.0, 6.4), _mats["arch_r"])
	_add_cyl(g, Vector3(158.0, 23.0, -151.0), 0.2, 4.4, 4.2, _mats["gold"], 4)
	_add_sign3d(g, Vector3(158.0, 26.5, -151.0), "جامعة الخرطوم — 1902م", Color(1.0, 0.92, 0.45), 50)
	_register_bldg_collider(158.0, -151.0, 0.0, 40.0, 24.0)

	# 4. Souq Al-Arabi & Grand Mosque
	g = _add_lm_chunk(-118.0, -90.0, 780.0)
	_add_box(g, Vector3(-118.0, 4.5, -90.0), Vector3(26.0, 9.0, 22.0), _mats["arch_w"])
	_add_dome(g, Vector3(-118.0, 9.0, -90.0), 6.5, _mats["olive"])
	for dp in [Vector2(-109, -98), Vector2(-127, -98), Vector2(-109, -82), Vector2(-127, -82)]:
		_add_dome(g, Vector3(dp.x, 9.0, dp.y), 2.5, _mats["olive"])
	for mx in [-103.0, -133.0]:
		_add_cyl(g, Vector3(mx, 13.5, -99.0), 1.1, 1.5, 27.0, _mats["cream"], 8)
		_add_cyl(g, Vector3(mx, 28.5, -99.0), 0.1, 1.4, 3.4, _mats["olive"], 8)
	_add_sign3d(g, Vector3(-118.0, 20.0, -90.0), "السوق العربي والمسجد الكبير", Color(1.0, 0.92, 0.45), 50)
	_register_bldg_collider(-118.0, -90.0, 0.0, 28.0, 24.0)

	# 5. Bahri Grand Mosque & Central Station Arches
	g = _add_lm_chunk(-4.0, -736.0, 860.0)
	_add_box(g, Vector3(7.0, 4.75, -736.0), Vector3(22.0, 9.5, 24.0), _mats["arch_w"])
	_add_dome(g, Vector3(7.0, 9.5, -736.0), 6.2, _mats["olive"])
	for mz in [-746.0, -726.0]:
		_add_cyl(g, Vector3(18.0, 13.0, mz), 1.0, 1.35, 26.0, _mats["white"], 8)
		_add_cyl(g, Vector3(18.0, 27.5, mz), 0.1, 1.3, 3.2, _mats["olive"], 8)
	_add_box(g, Vector3(-16.0, 3.75, -736.0), Vector3(20.0, 7.5, 26.0), _mats["arch_y"])
	_add_box(g, Vector3(-16.0, 7.8, -736.0), Vector3(21.0, 0.9, 27.0), _mats["cream"])
	_add_sign3d(g, Vector3(-4.0, 19.5, -736.0), "جامع بحري الكبير والمحطة الوسطى", Color(1.0, 0.92, 0.45), 52)
	_register_bldg_collider(-4.0, -736.0, 0.0, 46.0, 28.0)

	# 6. Afra Mall
	g = _add_lm_chunk(508.0, 452.0, 780.0)
	_add_box(g, Vector3(508.0, 7.0, 452.0), Vector3(40.0, 14.0, 24.0), _mats["b0"])
	_add_box(g, Vector3(508.0, 14.5, 452.0), Vector3(42.0, 2.2, 26.0), _mats["arch_y"])
	_add_box(g, Vector3(508.0, 4.25, 466.0), Vector3(16.0, 8.5, 6.0), _mats["arch_w"])
	_add_sign3d(g, Vector3(508.0, 19.5, 452.0), "عفراء مول — الرياض", Color(1.0, 0.92, 0.45), 50)
	_register_bldg_collider(508.0, 452.0, 0.0, 42.0, 28.0)

	# 7. Khartoum Airport
	g = _add_lm_chunk(244.0, 76.0, 920.0)
	var rw := PlaneMesh.new(); rw.size = Vector2(24.0, 165.0)
	var rwn := MeshInstance3D.new(); rwn.mesh = rw; rwn.material_override = _mats["asphalt_t"]
	rwn.position = Vector3(270.0, 0.08, 76.0); rwn.rotation.y = 0.18; g.add_child(rwn)
	_add_box(g, Vector3(222.0, 4.5, 76.0), Vector3(24.0, 9.0, 44.0), _mats["white"])
	_add_cyl(g, Vector3(224.0, 12.0, 46.0), 2.8, 3.6, 24.0, _mats["white"], 10)
	_add_cyl(g, Vector3(224.0, 25.0, 46.0), 4.8, 3.4, 4.2, _mats["b0"], 10)
	var fuse := _add_cyl(g, Vector3(248.0, 3.2, 74.0), 1.8, 1.8, 22.0, _mats["white"], 10)
	fuse.rotation.x = PI * 0.5
	_add_box(g, Vector3(248.0, 2.8, 74.0), Vector3(22.0, 0.45, 4.2), _mats["silver"])
	_add_box(g, Vector3(248.0, 5.4, 83.0), Vector3(0.5, 5.2, 3.5), _mats["blue"])
	_add_sign3d(g, Vector3(224.0, 31.0, 46.0), "مطار الخرطوم الدولي", Color(0.55, 0.90, 1.0), 54)
	_register_bldg_collider(222.0, 76.0, 0.0, 25.0, 46.0)

	# 8. Green Square
	g = _add_lm_chunk(252.0, 390.0, 760.0)
	var lawn := PlaneMesh.new(); lawn.size = Vector2(86.0, 72.0)
	var ln := MeshInstance3D.new(); ln.mesh = lawn; ln.material_override = _mats["tuti"]; ln.position = Vector3(252.0, 0.02, 390.0); g.add_child(ln)
	_add_cyl(g, Vector3(252.0, 8.0, 390.0), 0.3, 4.5, 16.0, _mats["gold"], 6)
	_add_sign3d(g, Vector3(252.0, 19.0, 390.0), "الساحة الخضراء — الخرطوم", Color(0.55, 1.0, 0.65), 50)
	_register_bldg_collider(252.0, 390.0, 0.0, 9.0, 9.0)

	# 9. Khartoum Land Port
	g = _add_lm_chunk(107.0, 654.0, 760.0)
	_add_box(g, Vector3(107.0, 3.75, 654.0), Vector3(36.0, 7.5, 22.0), _mats["cream"])
	_add_box(g, Vector3(107.0, 7.8, 654.0), Vector3(44.0, 0.8, 28.0), _mats["blue"])
	_add_sign3d(g, Vector3(107.0, 13.0, 654.0), "الميناء البري — الخرطوم", Color(0.55, 0.90, 1.0), 50)
	_register_bldg_collider(107.0, 654.0, 0.0, 38.0, 24.0)

	# 10. Omdurman Mahdi Dome
	g = _add_lm_chunk(-641.0, -735.0, 860.0)
	_add_box(g, Vector3(-641.0, 4.0, -735.0), Vector3(18.0, 8.0, 18.0), _mats["arch_w"])
	_add_cyl(g, Vector3(-641.0, 16.0, -735.0), 0.3, 7.2, 16.0, _mats["silver"], 12)
	_add_cyl(g, Vector3(-641.0, 25.5, -735.0), 0.2, 0.35, 3.5, _mats["gold"], 6)
	_add_sign3d(g, Vector3(-641.0, 29.0, -735.0), "قبة الإمام المهدي — أم درمان", Color(1.0, 0.92, 0.45), 52)
	_register_bldg_collider(-641.0, -735.0, 0.0, 19.0, 19.0)

	# 11 & 12. Stadiums
	_build_stadium(-761.0, -599.0, _mats["red"],  "إستاد المريخ — القلعة الحمراء")
	_build_stadium(-793.0, -772.0, _mats["blue"], "إستاد الهلال — الجوهرة الزرقاء")

	# 13. PHASE 2 INTERACTIVE EAST NILE SAFE HOUSE COMPOUND (حوش ومنزل حي النصر — شرق النيل!)
	_build_interactive_safehouse()

func _build_interactive_safehouse() -> void:
	var sx := safe_house_pos.x
	var sz := safe_house_pos.z
	var g := _add_lm_chunk(sx + 22.0, sz + 10.0, 760.0)

	# Courtyard Tiled Floor
	var yard := PlaneMesh.new(); yard.size = Vector2(28.0, 24.0)
	var yn := MeshInstance3D.new(); yn.mesh = yard; yn.material_override = _mats["plaza"]
	yn.position = Vector3(sx + 24.0, 0.03, sz + 10.0); g.add_child(yn)

	# Main Villa House on East side of courtyard (X: sx+25..sx+37, Z: sz+2..sz+18)
	_add_box(g, Vector3(sx + 31.0, 3.6, sz + 10.0), Vector3(12.0, 7.2, 16.0), _mats["b4"])
	# Shaded Sudanese Porch / Veranda (برندة المنزل) facing the courtyard
	_add_box(g, Vector3(sx + 23.0, 3.4, sz + 10.0), Vector3(4.2, 0.35, 11.0), _mats["cream"])
	for pz in [sz + 5.2, sz + 14.8]:
		_add_cyl(g, Vector3(sx + 21.2, 1.7, pz), 0.16, 0.20, 3.4, _mats["white"], 8)
	# Glowing green porch interaction ring (Wardrobe & Rest Trigger!)
	var ring := CylinderMesh.new(); ring.top_radius = 2.0; ring.bottom_radius = 2.0; ring.height = 0.05; ring.radial_segments = 16
	var rn := MeshInstance3D.new(); rn.mesh = ring; rn.material_override = _mats["ring_g"]
	rn.position = Vector3(sx + 22.8, 0.07, sz + 10.0); g.add_child(rn)
	_add_sign3d(g, Vector3(sx + 22.8, 4.4, sz + 10.0), "مدخل المنزل (ملابس / نوم)", Color(0.55, 1.0, 0.65), 34)

	# White Sudanese Perimeter Walls (North, South, East + West with wide car gate!)
	_add_box(g, Vector3(sx + 24.0, 1.6, sz - 2.0),  Vector3(28.0, 3.2, 0.6), _mats["white"]) # North wall
	_add_box(g, Vector3(sx + 24.0, 1.6, sz + 22.0), Vector3(28.0, 3.2, 0.6), _mats["white"]) # South wall
	_add_box(g, Vector3(sx + 38.0, 1.6, sz + 10.0), Vector3(0.6, 3.2, 24.0), _mats["white"]) # East wall
	_add_box(g, Vector3(sx + 10.0, 1.6, sz + 1.5),  Vector3(0.7, 3.2, 7.2),  _mats["white"]) # West wall N
	_add_box(g, Vector3(sx + 10.0, 1.6, sz + 18.5), Vector3(0.7, 3.2, 7.2),  _mats["white"]) # West wall S
	# Gate Pillars + Overhead Arch
	_add_box(g, Vector3(sx + 10.0, 2.2, sz + 5.2),  Vector3(1.1, 4.4, 1.1), _mats["cream"])
	_add_box(g, Vector3(sx + 10.0, 2.2, sz + 14.8), Vector3(1.1, 4.4, 1.1), _mats["cream"])
	_add_box(g, Vector3(sx + 10.0, 4.4, sz + 10.0), Vector3(1.1, 0.7, 10.8), _mats["gold"])

	# Animated Sliding Sudanese Green Iron Gate!
	_safe_gate_mesh = _add_box(g, Vector3(sx + 10.0, 1.5, sz + 10.0), Vector3(0.32, 3.0, 8.6), _mats["green"])
	_safe_gate_closed_x = sz + 10.0
	_safe_gate_open_x = sz + 18.2
	_safe_gate_mesh.position.z = _safe_gate_open_x if safe_gate_open else _safe_gate_closed_x
	_add_sign3d(g, Vector3(sx + 10.0, 6.2, sz + 10.0), "منزلك الآمن — حي النصر (شرق النيل)", Color(0.55, 1.0, 0.65), 44)

	# Register Solid House & Perimeter Wall Colliders (leaving open doorway at West Gate!)
	_register_bldg_collider(sx + 31.0, sz + 10.0, 0.0, 12.0, 16.0)
	_register_bldg_collider(sx + 24.0, sz - 2.0,  0.0, 28.0, 1.0)
	_register_bldg_collider(sx + 24.0, sz + 22.0, 0.0, 28.0, 1.0)
	_register_bldg_collider(sx + 38.0, sz + 10.0, 0.0, 1.0, 24.0)
	_register_bldg_collider(sx + 10.0, sz + 1.5,  0.0, 1.0, 7.2)
	_register_bldg_collider(sx + 10.0, sz + 18.5, 0.0, 1.0, 7.2)

func toggle_safe_gate() -> bool:
	safe_gate_open = not safe_gate_open
	return safe_gate_open

func get_safehouse_gate_pos() -> Vector3:
	return Vector3(safe_house_pos.x + 10.0, 0.0, safe_house_pos.z + 10.0)

func get_safehouse_porch_pos() -> Vector3:
	return Vector3(safe_house_pos.x + 22.8, 0.0, safe_house_pos.z + 10.0)

func _build_stadium(cx: float, cz: float, stand_mat: Material, title: String) -> void:
	var g := _add_lm_chunk(cx, cz, 900.0)
	var pitch := PlaneMesh.new(); pitch.size = Vector2(54.0, 36.0)
	var pn := MeshInstance3D.new(); pn.mesh = pitch; pn.material_override = _mats["tuti"]; pn.position = Vector3(cx, 0.05, cz); g.add_child(pn)
	_add_box(g, Vector3(cx, 5.25, cz - 22.0), Vector3(58.0, 10.5, 7.0), stand_mat)
	_add_box(g, Vector3(cx, 5.25, cz + 22.0), Vector3(58.0, 10.5, 7.0), stand_mat)
	_add_box(g, Vector3(cx - 31.0, 5.25, cz), Vector3(7.0, 10.5, 46.0), stand_mat)
	_add_box(g, Vector3(cx + 31.0, 5.25, cz), Vector3(7.0, 10.5, 46.0), stand_mat)
	for off in [Vector2(-31, -22), Vector2(31, -22), Vector2(-31, 22), Vector2(31, 22)]:
		_add_cyl(g, Vector3(cx + off.x, 14.0, cz + off.y), 0.45, 0.72, 28.0, _mats["steel"], 6)
		_add_box(g, Vector3(cx + off.x * 0.94, 28.2, cz + off.y * 0.94), Vector3(5.2, 2.6, 1.6), _mats["flood"])
	_add_sign3d(g, Vector3(cx, 18.0, cz), title, Color(1.0, 0.92, 0.45), 52)
	_register_bldg_collider(cx, cz - 22.0, 0.0, 58.0, 7.5)
	_register_bldg_collider(cx, cz + 22.0, 0.0, 58.0, 7.5)
	_register_bldg_collider(cx - 31.0, cz, 0.0, 7.5, 46.0)
	_register_bldg_collider(cx + 31.0, cz, 0.0, 7.5, 46.0)

# ==================== 3D GPS DESTINATION SKY BEACON ====================
func _build_gps_beacon() -> void:
	_gps_beacon = Node3D.new()
	_gps_beacon.visible = false
	add_child(_gps_beacon)
	_add_cyl(_gps_beacon, Vector3(0.0, 75.0, 0.0), 1.4, 2.8, 150.0, _mats["beacon"], 10)
	var ring := CylinderMesh.new(); ring.top_radius = 4.6; ring.bottom_radius = 4.6; ring.height = 0.12; ring.radial_segments = 18
	var rn := MeshInstance3D.new(); rn.mesh = ring; rn.material_override = _mats["beacon"]; rn.position = Vector3(0.0, 0.14, 0.0); _gps_beacon.add_child(rn)

func set_gps_beacon(pos: Vector3) -> void:
	if _gps_beacon:
		_gps_beacon.position = Vector3(pos.x, 0.0, pos.z)
		_gps_beacon.visible = true

func clear_gps_beacon() -> void:
	if _gps_beacon:
		_gps_beacon.visible = false

# ==================== FAST REAL-ROAD DIJKSTRA GPS ROUTER ====================
func _nearest_gps_node(x: float, z: float) -> int:
	var best := 0
	var best_d2 := INF
	for i in range(_gps_count):
		var dx := float(_gps_nodes[i * 2]) - x
		var dz := float(_gps_nodes[i * 2 + 1]) - z
		var d2 := dx * dx + dz * dz
		if d2 < best_d2:
			best_d2 = d2; best = i
	return best

func compute_gps_route(start_pos: Vector3, end_pos: Vector3) -> Dictionary:
	if _gps_count <= 0:
		return {"points": PackedVector2Array(), "distance": 0}
	var s_idx := _nearest_gps_node(start_pos.x, start_pos.z)
	var e_idx := _nearest_gps_node(end_pos.x, end_pos.z)

	var dist := PackedFloat32Array(); dist.resize(_gps_count); dist.fill(INF)
	var prev := PackedInt32Array(); prev.resize(_gps_count); prev.fill(-1)
	var vis := PackedByteArray(); vis.resize(_gps_count)
	dist[s_idx] = 0.0

	# Binary min-heap in parallel arrays (zero-GC, < 1.5ms on Android!)
	var h_node: Array[int] = [s_idx]
	var h_dist: Array[float] = [0.0]

	while not h_node.is_empty():
		var u: int = h_node[0]
		var last_n: int = int(h_node.pop_back())
		var last_d: float = float(h_dist.pop_back())
		if not h_node.is_empty():
			var idx := 0
			var sz := h_node.size()
			while true:
				var l := (idx << 1) + 1
				if l >= sz: break
				var r := l + 1
				var sm := r if (r < sz and h_dist[r] < h_dist[l]) else l
				if last_d <= h_dist[sm]: break
				h_node[idx] = h_node[sm]; h_dist[idx] = h_dist[sm]
				idx = sm
			h_node[idx] = last_n; h_dist[idx] = last_d

		if vis[u] == 1: continue
		vis[u] = 1
		if u == e_idx: break

		var nbrs: Array = _gps_adj[u]
		for e in nbrs:
			var v := int(e[0])
			var nd := dist[u] + float(e[1])
			if nd < dist[v]:
				dist[v] = nd
				prev[v] = u
				var ci := h_node.size()
				h_node.append(v); h_dist.append(nd)
				while ci > 0:
					var pi := (ci - 1) >> 1
					if h_dist[pi] <= nd: break
					h_node[ci] = h_node[pi]; h_dist[ci] = h_dist[pi]
					ci = pi
				h_node[ci] = v; h_dist[ci] = nd

	var pts := PackedVector2Array()
	pts.append(Vector2(start_pos.x, start_pos.z))
	if dist[e_idx] < INF:
		var chain: Array[Vector2] = []
		var cur := e_idx
		while cur != -1:
			chain.append(Vector2(float(_gps_nodes[cur * 2]), float(_gps_nodes[cur * 2 + 1])))
			cur = prev[cur]
		chain.reverse()
		for p in chain:
			pts.append(p)
	pts.append(Vector2(end_pos.x, end_pos.z))

	var total_len := 0.0
	for i in range(1, pts.size()):
		total_len += pts[i - 1].distance_to(pts[i])
	return {"points": pts, "distance": int(round(total_len))}

# ==================== FAST SPATIAL CHUNK STREAMING & ANIMATIONS ====================
func update_streaming(focus_pos: Vector3, force := false) -> void:
	var is_mobile := OS.has_feature("mobile")
	var mult := 0.86 if is_mobile else 1.45
	for c in chunks:
		var r := float(c["radius"]) * mult
		var dx := focus_pos.x - float(c["cx"])
		var dz := focus_pos.z - float(c["cz"])
		var vis := (dx * dx + dz * dz) <= (r * r)
		var nd: Node3D = c["node"]
		if force or nd.visible != vis:
			nd.visible = vis

func tick_streaming(delta: float, focus_pos: Vector3) -> void:
	_stream_timer += delta
	if _stream_timer >= 0.20:
		_stream_timer = 0.0
		update_streaming(focus_pos, false)
	if _safe_gate_mesh:
		var target_z := _safe_gate_open_x if safe_gate_open else _safe_gate_closed_x
		_safe_gate_mesh.position.z = lerpf(_safe_gate_mesh.position.z, target_z, minf(1.0, delta * 5.0))
	if _gps_beacon and _gps_beacon.visible:
		_gps_beacon.rotate_y(delta * 1.4)
	if _rift_portal and _rift_portal.visible:
		_rift_portal.rotate_y(delta * 0.65)
		_rift_portal.rotate_z(delta * 0.25)

# ==================== FAST O(1) SPATIAL HASH COLLISION SOLVER ====================
func _pt_seg_closest(px: float, pz: float, ax: float, az: float, bx: float, bz: float) -> Vector2:
	var dx := bx - ax; var dz := bz - az
	var den := dx * dx + dz * dz
	var t := clampf(((px - ax) * dx + (pz - az) * dz) / den, 0.0, 1.0) if den > 1e-5 else 0.0
	return Vector2(ax + dx * t, az + dz * t)

func _is_on_bridge(x: float, z: float) -> bool:
	for br in _bridge_corrs:
		var ax := float(br[0]); var az := float(br[1]); var bx := float(br[2]); var bz := float(br[3])
		# Extend bridge corridor 22m past both endpoints so entry/exit ramps never clip river/side walls!
		var vx := bx - ax; var vz := bz - az
		var vlen := sqrt(vx * vx + vz * vz)
		if vlen > 0.001:
			var ux := vx / vlen; var uz := vz / vlen
			ax -= ux * 22.0; az -= uz * 22.0
			bx += ux * 22.0; bz += uz * 22.0
		var c := _pt_seg_closest(x, z, ax, az, bx, bz)
		var dx := x - c.x; var dz := z - c.y
		var hw := float(br[4]) + 3.2
		if dx * dx + dz * dz <= hw * hw:
			return true
	return false

func resolve_horizontal(x: float, z: float, radius := 1.35) -> Dictionary:
	var rx := clampf(x, float(bounds["minX"]) + 14.0, float(bounds["maxX"]) - 14.0)
	var rz := clampf(z, float(bounds["minZ"]) + 14.0, float(bounds["maxZ"]) - 14.0)
	var hit := false

	if not _is_on_bridge(rx, rz):
		for rv in _river_segs:
			var c := _pt_seg_closest(rx, rz, float(rv[0]), float(rv[1]), float(rv[2]), float(rv[3]))
			var vx := rx - c.x; var vz := rz - c.y
			# Slight 1.8m forgiveness on river shoreline so road/bridge edges feel natural and smooth
			var min_r := maxf(2.0, float(rv[4]) - 1.8 + radius * 0.75)
			var d2 := vx * vx + vz * vz
			if d2 < min_r * min_r:
				var dist := sqrt(d2)
				if dist > 0.001:
					var push := min_r - dist
					rx += (vx / dist) * push; rz += (vz / dist) * push
				else:
					rx += min_r
				hit = true

	# Closed Safe House Gate barrier
	if not safe_gate_open:
		var gx_w := safe_house_pos.x + 10.0
		var gz_w := safe_house_pos.z + 10.0
		if absf(rx - gx_w) < 0.7 + radius and absf(rz - gz_w) < 4.5 + radius:
			rx = gx_w - (0.7 + radius) if rx < gx_w else gx_w + (0.7 + radius)
			hit = true

	var gx := int(floor(rx / COLL_CELL)); var gz := int(floor(rz / COLL_CELL))
	for ox in range(-1, 2):
		for oz in range(-1, 2):
			var cell = _bldg_grid.get(Vector2i(gx + ox, gz + oz))
			if cell == null: continue
			for rec in cell:
				var bx := float(rec[0]); var bz := float(rec[1])
				var ca := float(rec[2]); var sa := float(rec[3])
				var hw := float(rec[4]); var hd := float(rec[5])
				var dx := rx - bx; var dz := rz - bz
				var max_r := hw + hd + radius + 1.0
				if dx * dx + dz * dz > max_r * max_r: continue
				var lx := dx * ca - dz * sa
				var lz := dx * sa + dz * ca
				var clx := clampf(lx, -hw, hw); var clz := clampf(lz, -hd, hd)
				var px := lx - clx; var pz := lz - clz
				var d2 := px * px + pz * pz
				if d2 >= radius * radius: continue
				var plx := 0.0; var plz := 0.0
				var dist := sqrt(d2)
				if dist > 0.0001:
					var push := radius - dist
					plx = (px / dist) * push; plz = (pz / dist) * push
				else:
					var pen_x := hw - absf(lx) + radius; var pen_z := hd - absf(lz) + radius
					if pen_x < pen_z: plx = pen_x if lx >= 0.0 else -pen_x
					else: plz = pen_z if lz >= 0.0 else -pen_z
				rx += plx * ca + plz * sa
				rz += -plx * sa + plz * ca
				hit = true

	return {"x": rx, "z": rz, "hit": hit}

func get_district_name(x: float, z: float) -> String:
	var best_name := "ولاية الخرطوم"
	var best_d2 := INF
	for d in _districts:
		var dx := x - float(d["x"]); var dz := z - float(d["z"])
		var d2 := dx * dx + dz * dz
		if d2 < best_d2:
			best_d2 = d2; best_name = str(d["n"])
	return best_name

func check_fuel_station(x: float, z: float) -> String:
	for fs in _fuel_stations:
		var dx := x - float(fs["x"]); var dz := z - float(fs["z"])
		if dx * dx + dz * dz <= 225.0:
			return str(fs.get("n", "طلمبة وقود"))
	return ""

func is_near_tea_stall(x: float, z: float) -> bool:
	for p in _tea_stalls:
		var v: Vector2 = p
		var dx := x - v.x; var dz := z - v.y
		if dx * dx + dz * dz <= 64.0:
			return true
	return false

func _build_rift_portal() -> void:
	_rift_portal = Node3D.new()
	_rift_portal.position = Vector3(-367.0, 92.0, -235.0)
	add_child(_rift_portal)
	var m_ring := StandardMaterial3D.new()
	m_ring.albedo_color = Color(0.95, 0.14, 0.16, 0.85)
	m_ring.emission_enabled = true
	m_ring.emission = Color(1.0, 0.12, 0.14)
	m_ring.emission_energy_multiplier = 2.4
	m_ring.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	var tor := TorusMesh.new(); tor.inner_radius = 18.0; tor.outer_radius = 23.0
	var tn := MeshInstance3D.new(); tn.mesh = tor; tn.material_override = m_ring; tn.rotation.x = PI * 0.42
	var m_core := StandardMaterial3D.new()
	m_core.albedo_color = Color(0.18, 0.02, 0.04)
	m_core.emission_enabled = true; m_core.emission = Color(0.55, 0.04, 0.08); m_core.emission_energy_multiplier = 1.2
	var core := SphereMesh.new(); core.radius = 10.5; core.height = 21.0
	var cn := MeshInstance3D.new(); cn.mesh = core; cn.material_override = m_core
	_rift_portal.add_child(tn); _rift_portal.add_child(cn)

func set_rift_visible(show_rift: bool) -> void:
	if _rift_portal:
		_rift_portal.visible = show_rift

func is_inside_safehouse(x: float, z: float) -> bool:
	var sx := safe_house_pos.x
	var sz := safe_house_pos.z
	return x >= sx + 9.5 and x <= sx + 38.5 and z >= sz - 2.5 and z <= sz + 22.5
