extends Node3D
class_name TrafficManager

# ==================== PHASE 11: DENSE SUDANESE TRAFFIC (TAXIS, BUSES & RAKSHAS) ====================
# - Spawns dense street traffic of Taxis, Buses, Rakshas & Sedans across Khartoum roads & bridges
# - Zombie Pickup Truck ("hilux") is 100% exclusive to the player and never spawned in street AI
# - Multi-lane offset per road edge so streets look lively and busy without blocking lanes

var _nodes: Array = []
var _adj: Array = []
var _edges: Array = []
var _cars: Array[Dictionary] = []
var _safe_house_pos: Vector3 = Vector3(886.0, 0.0, -9.0)
var _mats: Dictionary = {}

func setup(world_data: Dictionary) -> void:
	_nodes = world_data.get("graphNodes", [])
	var gE: Array = world_data.get("graphEdges", [])
	var sh: Dictionary = world_data.get("safeHouse", {"x": 886, "z": -9})
	_safe_house_pos = Vector3(float(sh["x"]) + 20.0, 0.0, float(sh["z"]) + 10.0)

	var n_cnt: int = _nodes.size() >> 1
	_adj.resize(n_cnt)
	for i in range(n_cnt):
		_adj[i] = []

	var ei := 0
	while ei + 3 < gE.size():
		var a := int(gE[ei]); var b := int(gE[ei + 1]); var tier := int(gE[ei + 2]); var is_br := int(gE[ei + 3])
		if is_br != 2:
			var ax := float(_nodes[a * 2]); var az := float(_nodes[a * 2 + 1])
			var bx := float(_nodes[b * 2]); var bz := float(_nodes[b * 2 + 1])
			var slen := sqrt((bx - ax) * (bx - ax) + (bz - az) * (bz - az))
			if slen >= 4.0:
				var lane := 3.6 if tier == 3 else (2.8 if tier == 2 else 2.2)
				_adj[a].append({"to": b, "len": slen, "lane": lane})
				_adj[b].append({"to": a, "len": slen, "lane": lane})
				_edges.append({"a": a, "b": b, "mx": (ax + bx) * 0.5, "mz": (az + bz) * 0.5, "len": slen, "lane": lane})
		ei += 4

	_create_mats()
	var count := 38 if OS.has_feature("mobile") else 64
	var kinds := ["taxi", "bus", "raksha", "taxi", "bus", "raksha", "sedan", "taxi", "raksha", "bus"]
	for i in range(count):
		_spawn_car(kinds[i % kinds.size()], i)

func _mk_m(c: Color, unshaded := false) -> StandardMaterial3D:
	var m := StandardMaterial3D.new()
	m.albedo_color = c
	m.roughness = 0.52
	if unshaded: m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	return m

func _create_mats() -> void:
	_mats["white"]  = _mk_m(Color(0.96, 0.97, 0.99))
	_mats["silver"] = _mk_m(Color(0.78, 0.82, 0.87))
	_mats["dark"]   = _mk_m(Color(0.14, 0.17, 0.22))
	_mats["glass"]  = _mk_m(Color(0.18, 0.28, 0.38))
	_mats["yellow"] = _mk_m(Color(0.98, 0.78, 0.10))
	_mats["red"]    = _mk_m(Color(0.84, 0.16, 0.16))
	_mats["green"]  = _mk_m(Color(0.08, 0.54, 0.26))
	_mats["blue"]   = _mk_m(Color(0.14, 0.40, 0.86))
	_mats["hl"]     = _mk_m(Color(1.0, 0.96, 0.74), true)
	_mats["tl"]     = _mk_m(Color(0.95, 0.18, 0.16), true)

func _add_b(p: Node3D, pos: Vector3, sz: Vector3, mat: Material) -> void:
	var bm := BoxMesh.new(); bm.size = sz
	var mi := MeshInstance3D.new(); mi.mesh = bm; mi.material_override = mat; mi.position = pos
	p.add_child(mi)

func _spawn_car(kind: String, idx: int) -> void:
	var g := Node3D.new()
	add_child(g)
	var spd := 12.5
	var half_l := 2.4

	if kind == "raksha":
		var col: Material = _mats["yellow"] if idx % 2 == 0 else _mats["red"]
		_add_b(g, Vector3(0, 0.68, 0), Vector3(1.36, 0.80, 2.30), col)
		_add_b(g, Vector3(0, 1.42, -0.15), Vector3(1.34, 0.78, 1.90), _mats["dark"])
		_add_b(g, Vector3(0, 0.68, 1.16), Vector3(0.42, 0.20, 0.08), _mats["hl"])
		_add_b(g, Vector3(0, 0.68, -1.16), Vector3(1.00, 0.18, 0.08), _mats["tl"])
		spd = 10.2 + float(idx % 4) * 1.1
		half_l = 1.35
	elif kind == "bus":
		var is_city_bus := (idx % 3 == 0)
		var bw := 2.15 if is_city_bus else 1.92
		var bh := 2.15 if is_city_bus else 1.72
		var bl := 6.60 if is_city_bus else 4.90
		_add_b(g, Vector3(0, bh * 0.5 + 0.25, 0), Vector3(bw, bh, bl), _mats["white"])
		_add_b(g, Vector3(0, bh * 0.45 + 0.25, 0), Vector3(bw + 0.05, 0.28, bl + 0.04), _mats["green"] if idx % 2 == 0 else _mats["blue"])
		_add_b(g, Vector3(0, bh * 0.72 + 0.25, 0.12), Vector3(bw + 0.03, 0.62, bl * 0.84), _mats["glass"])
		_add_b(g, Vector3(0, 0.88, bl * 0.5 + 0.04), Vector3(1.65, 0.22, 0.08), _mats["hl"])
		_add_b(g, Vector3(0, 0.90, -bl * 0.5 - 0.04), Vector3(1.75, 0.22, 0.08), _mats["tl"])
		spd = 11.2 + float(idx % 4) * 1.1
		half_l = bl * 0.52
	elif kind == "taxi":
		_add_b(g, Vector3(0, 0.72, 0), Vector3(1.80, 0.72, 4.25), _mats["yellow"])
		_add_b(g, Vector3(0, 0.74, 0), Vector3(1.83, 0.14, 4.27), _mats["dark"])
		_add_b(g, Vector3(0, 1.36, -0.14), Vector3(1.62, 0.64, 2.10), _mats["yellow"])
		_add_b(g, Vector3(0, 1.36, -0.14), Vector3(1.66, 0.46, 1.85), _mats["glass"])
		_add_b(g, Vector3(0, 0.78, 2.14), Vector3(1.48, 0.20, 0.08), _mats["hl"])
		_add_b(g, Vector3(0, 0.80, -2.14), Vector3(1.58, 0.20, 0.08), _mats["tl"])
		spd = 13.4 + float(idx % 5) * 1.2
		half_l = 2.2
	else:
		var cols := [_mats["white"], _mats["silver"], _mats["blue"], _mats["dark"]]
		var col: Material = cols[idx % cols.size()]
		_add_b(g, Vector3(0, 0.72, 0), Vector3(1.78, 0.70, 4.20), col)
		_add_b(g, Vector3(0, 1.34, -0.14), Vector3(1.60, 0.62, 2.10), col)
		_add_b(g, Vector3(0, 1.34, -0.14), Vector3(1.64, 0.46, 1.85), _mats["glass"])
		_add_b(g, Vector3(0, 0.76, 2.12), Vector3(1.45, 0.20, 0.08), _mats["hl"])
		_add_b(g, Vector3(0, 0.78, -2.12), Vector3(1.55, 0.20, 0.08), _mats["tl"])
		spd = 13.0 + float(idx % 5) * 1.2
		half_l = 2.2

	var lane_spread := ((float(idx % 3) - 1.0) * 1.15)
	var car := {
		"node": g, "from": 0, "to": 1, "t": randf(), "len": 40.0,
		"lane": 2.6 + lane_spread, "lane_spread": lane_spread,
		"base_spd": spd, "spd": spd, "half_l": half_l, "x": 0.0, "z": 0.0, "yaw": 0.0, "tyaw": 0.0
	}
	_relocate_car(car, _safe_house_pos, true)
	_cars.append(car)

func _pick_edge(focus: Vector3, min_d: float, max_d: float) -> Dictionary:
	if _edges.is_empty():
		return {}
	var min2 := min_d * min_d
	var max2 := max_d * max_d
	var tot := _edges.size()
	for _k in range(36):
		var e: Dictionary = _edges[randi() % tot]
		var dx := float(e["mx"]) - focus.x
		var dz := float(e["mz"]) - focus.z
		var d2 := dx * dx + dz * dz
		if d2 >= min2 and d2 <= max2:
			return e
	var best: Dictionary = _edges[0]
	var best_d2 := INF
	for i in range(0, tot, 2):
		var e: Dictionary = _edges[i]
		var dx := float(e["mx"]) - focus.x
		var dz := float(e["mz"]) - focus.z
		var d2 := dx * dx + dz * dz
		if d2 >= min2 and d2 <= max2:
			return e
		if d2 < best_d2 and d2 > 2500.0:
			best_d2 = d2
			best = e
	return best

func _relocate_car(car: Dictionary, focus: Vector3, initial := false) -> void:
	var e := _pick_edge(focus, 45.0 if initial else 95.0, 265.0 if initial else 300.0)
	if e.is_empty(): return
	var rev := randf() < 0.5
	car["from"] = int(e["b"]) if rev else int(e["a"])
	car["to"] = int(e["a"]) if rev else int(e["b"])
	car["len"] = maxf(6.0, float(e["len"]))
	car["lane"] = float(e["lane"]) + float(car.get("lane_spread", 0.0)) * 0.55
	car["t"] = randf() if initial else 0.05
	car["spd"] = float(car["base_spd"]) * 0.75
	_sync_car(car, true, 0.016)

func _sync_car(car: Dictionary, snap := false, dt := 0.016) -> void:
	var fi := int(car["from"]); var ti := int(car["to"])
	var ax := float(_nodes[fi * 2]); var az := float(_nodes[fi * 2 + 1])
	var bx := float(_nodes[ti * 2]); var bz := float(_nodes[ti * 2 + 1])
	var dx := bx - ax; var dz := bz - az
	var slen := maxf(1.0, sqrt(dx * dx + dz * dz))
	var rx := -dz / slen; var rz := dx / slen
	var t := float(car["t"]); var lane := float(car["lane"])
	car["x"] = ax + dx * t + rx * lane
	car["z"] = az + dz * t + rz * lane
	car["tyaw"] = atan2(dx, dz)
	car["yaw"] = float(car["tyaw"]) if snap else lerp_angle(float(car["yaw"]), float(car["tyaw"]), minf(1.0, dt * 9.0))
	var nd: Node3D = car["node"]
	nd.position = Vector3(float(car["x"]), 0.12, float(car["z"]))
	nd.rotation.y = float(car["yaw"])

func tick(delta: float, player_car: PlayerCar) -> void:
	if _edges.is_empty() or not player_car:
		return
	var dt := minf(delta, 0.05)
	var px := player_car.position.x
	var pz := player_car.position.z

	for i in range(_cars.size()):
		var car: Dictionary = _cars[i]
		var cx := float(car["x"]); var cz := float(car["z"])
		if (cx - px) * (cx - px) + (cz - pz) * (cz - pz) > 330.0 * 330.0:
			_relocate_car(car, player_car.position, false)
			continue

		var want_spd := float(car["base_spd"])
		var tyaw := float(car["tyaw"])
		var fx := sin(tyaw); var fz := cos(tyaw)

		var to_px := px - cx; var to_pz := pz - cz
		var ahead_p := to_px * fx + to_pz * fz
		var side_p := absf(to_px * fz - to_pz * fx)
		if ahead_p > -1.0 and ahead_p < 20.0 and side_p < 3.4:
			want_spd = 0.0 if ahead_p < 11.5 else want_spd * 0.40

		if want_spd > 0.0:
			for j in range(_cars.size()):
				if i == j: continue
				var o: Dictionary = _cars[j]
				var ox := float(o["x"]) - cx; var oz := float(o["z"]) - cz
				if ox * ox + oz * oz > 196.0: continue
				var ahead_o := ox * fx + oz * fz
				var side_o := absf(ox * fz - oz * fx)
				if ahead_o > 0.5 and ahead_o < 12.0 and side_o < 2.2:
					want_spd = 0.0 if ahead_o < 6.5 else minf(want_spd, float(o["spd"]) * 0.85)

		var cur_spd := float(car["spd"])
		var rate := 8.5 if want_spd < cur_spd else 4.5
		cur_spd = lerpf(cur_spd, want_spd, minf(1.0, dt * rate))
		car["spd"] = cur_spd
		car["t"] = float(car["t"]) + (cur_spd * dt) / float(car["len"])

		if float(car["t"]) >= 1.0:
			var cur_u := int(car["to"])
			var prev_u := int(car["from"])
			var nbrs: Array = _adj[cur_u]
			if nbrs.is_empty():
				_relocate_car(car, player_car.position, false)
				continue
			var choices := []
			for n in nbrs:
				if int(n["to"]) != prev_u:
					choices.append(n)
			var picked: Dictionary = nbrs[0]
			if choices.size() == 1:
				picked = choices[0]
			elif choices.size() > 1:
				if randf() < 0.72:
					var best_dot := -2.0
					var ux := float(_nodes[cur_u * 2]); var uz := float(_nodes[cur_u * 2 + 1])
					for c in choices:
						var nid := int(c["to"])
						var ndx := float(_nodes[nid * 2]) - ux
						var ndz := float(_nodes[nid * 2 + 1]) - uz
						var nl := maxf(1.0, sqrt(ndx * ndx + ndz * ndz))
						var dot := (ndx / nl) * fx + (ndz / nl) * fz
						if dot > best_dot:
							best_dot = dot; picked = c
				else:
					picked = choices[randi() % choices.size()]
			car["from"] = cur_u
			car["to"] = int(picked["to"])
			car["t"] = 0.0
			car["len"] = maxf(6.0, float(picked["len"]))
			car["lane"] = float(picked["lane"]) + float(car.get("lane_spread", 0.0)) * 0.55

		_sync_car(car, false, dt)

		var vx := px - float(car["x"]); var vz := pz - float(car["z"])
		var dist := sqrt(vx * vx + vz * vz)
		var min_d := float(car["half_l"]) + 1.4
		if dist > 0.01 and dist < min_d:
			var push := (min_d - dist) * 0.55
			player_car.position.x += (vx / dist) * push
			player_car.position.z += (vz / dist) * push
			player_car.speed *= 0.65
			car["spd"] = 0.0
