extends Node3D
class_name TrafficManager

# ==================== NATIVE GODOT 4.3 100%-ON-ASPHALT SUDANESE AI TRAFFIC ====================
# Reads the exact same unified 744-node, 812-edge Khartoum road graph that renders the asphalt!
# Spawns Sudanese Hiace minibuses, Hilux pickups, Rakshas, Yellow Taxis & Sedans driving in right-hand
# lanes across all 9 Nile bridges, braking politely for the player with zero off-road shortcuts!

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
		if is_br != 2: # Keep public AI out of private SafeHouse driveway
			var ax := float(_nodes[a * 2]); var az := float(_nodes[a * 2 + 1])
			var bx := float(_nodes[b * 2]); var bz := float(_nodes[b * 2 + 1])
			var slen := sqrt((bx - ax) * (bx - ax) + (bz - az) * (bz - az))
			if slen >= 4.0:
				var lane := 3.4 if tier == 3 else (2.7 if tier == 2 else 2.1)
				_adj[a].append({"to": b, "len": slen, "lane": lane})
				_adj[b].append({"to": a, "len": slen, "lane": lane})
				_edges.append({"a": a, "b": b, "mx": (ax + bx) * 0.5, "mz": (az + bz) * 0.5, "len": slen, "lane": lane})
		ei += 4

	_create_mats()
	var count := 16 if OS.has_feature("mobile") else 26
	var kinds := ["hiace", "hilux", "raksha", "taxi", "sedan", "hiace", "raksha", "taxi"]
	for i in range(count):
		_spawn_car(kinds[i % kinds.size()], i)

func _mk_m(c: Color, unshaded := false) -> StandardMaterial3D:
	var m := StandardMaterial3D.new()
	m.albedo_color = c
	m.roughness = 0.55
	if unshaded: m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	return m

func _create_mats() -> void:
	_mats["white"]  = _mk_m(Color(0.95, 0.96, 0.98))
	_mats["silver"] = _mk_m(Color(0.76, 0.80, 0.85))
	_mats["dark"]   = _mk_m(Color(0.14, 0.17, 0.22))
	_mats["glass"]  = _mk_m(Color(0.20, 0.28, 0.36))
	_mats["yellow"] = _mk_m(Color(0.96, 0.78, 0.12))
	_mats["red"]    = _mk_m(Color(0.82, 0.16, 0.16))
	_mats["green"]  = _mk_m(Color(0.10, 0.52, 0.24))
	_mats["blue"]   = _mk_m(Color(0.16, 0.38, 0.84))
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

	# Local +Z is forward for atan2(dx, dz) alignment
	if kind == "raksha":
		var col: Material = _mats["yellow"] if idx % 2 == 0 else _mats["red"]
		_add_b(g, Vector3(0, 0.68, 0), Vector3(1.36, 0.80, 2.30), col)
		_add_b(g, Vector3(0, 1.42, -0.15), Vector3(1.34, 0.78, 1.90), _mats["dark"])
		_add_b(g, Vector3(0, 0.68, 1.16), Vector3(0.42, 0.20, 0.08), _mats["hl"])
		_add_b(g, Vector3(0, 0.68, -1.16), Vector3(1.00, 0.18, 0.08), _mats["tl"])
		spd = 9.5 + float(idx % 3) * 1.1
		half_l = 1.35
	elif kind == "hiace":
		_add_b(g, Vector3(0, 1.20, 0), Vector3(1.90, 1.70, 4.85), _mats["white"])
		_add_b(g, Vector3(0, 1.04, 0), Vector3(1.94, 0.26, 4.88), _mats["green"] if idx % 2 == 0 else _mats["red"])
		_add_b(g, Vector3(0, 1.60, 0.1), Vector3(1.93, 0.58, 4.20), _mats["glass"])
		_add_b(g, Vector3(0, 0.85, 2.44), Vector3(1.55, 0.22, 0.08), _mats["hl"])
		_add_b(g, Vector3(0, 0.88, -2.44), Vector3(1.65, 0.22, 0.08), _mats["tl"])
		spd = 11.8 + float(idx % 4) * 1.2
		half_l = 2.6
	elif kind == "hilux":
		_add_b(g, Vector3(0, 0.80, 0), Vector3(1.88, 0.78, 4.75), _mats["white"] if idx % 2 == 0 else _mats["silver"])
		_add_b(g, Vector3(0, 1.50, 0.35), Vector3(1.76, 0.72, 2.00), _mats["white"])
		_add_b(g, Vector3(0, 1.50, 0.38), Vector3(1.80, 0.50, 1.70), _mats["glass"])
		_add_b(g, Vector3(0, 0.86, 2.39), Vector3(1.55, 0.22, 0.08), _mats["hl"])
		_add_b(g, Vector3(0, 0.88, -2.39), Vector3(1.65, 0.22, 0.08), _mats["tl"])
		spd = 13.5 + float(idx % 4) * 1.3
		half_l = 2.5
	else:
		var cols := [_mats["yellow"], _mats["white"], _mats["silver"], _mats["blue"], _mats["dark"]]
		var col: Material = _mats["yellow"] if kind == "taxi" else cols[idx % cols.size()]
		_add_b(g, Vector3(0, 0.72, 0), Vector3(1.78, 0.70, 4.20), col)
		_add_b(g, Vector3(0, 1.34, -0.14), Vector3(1.60, 0.62, 2.10), col)
		_add_b(g, Vector3(0, 1.34, -0.14), Vector3(1.64, 0.46, 1.85), _mats["glass"])
		_add_b(g, Vector3(0, 0.76, 2.12), Vector3(1.45, 0.20, 0.08), _mats["hl"])
		_add_b(g, Vector3(0, 0.78, -2.12), Vector3(1.55, 0.20, 0.08), _mats["tl"])
		spd = 12.6 + float(idx % 5) * 1.1
		half_l = 2.2

	var car := {
		"node": g, "from": 0, "to": 1, "t": randf(), "len": 40.0, "lane": 2.6,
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
	for _k in range(30):
		var e: Dictionary = _edges[randi() % tot]
		var dx := float(e["mx"]) - focus.x
		var dz := float(e["mz"]) - focus.z
		var d2 := dx * dx + dz * dz
		if d2 >= min2 and d2 <= max2:
			return e
	var best: Dictionary = _edges[0]
	var best_d2 := INF
	for i in range(0, tot, 3):
		var e: Dictionary = _edges[i]
		var dx := float(e["mx"]) - focus.x
		var dz := float(e["mz"]) - focus.z
		var d2 := dx * dx + dz * dz
		if d2 >= min2 and d2 <= max2:
			return e
		if d2 < best_d2 and d2 > 3600.0:
			best_d2 = d2
			best = e
	return best

func _relocate_car(car: Dictionary, focus: Vector3, initial := false) -> void:
	var e := _pick_edge(focus, 70.0 if initial else 105.0, 250.0 if initial else 285.0)
	if e.is_empty(): return
	var rev := randf() < 0.5
	car["from"] = int(e["b"]) if rev else int(e["a"])
	car["to"] = int(e["a"]) if rev else int(e["b"])
	car["len"] = maxf(6.0, float(e["len"]))
	car["lane"] = float(e["lane"])
	car["t"] = randf() if initial else 0.05
	car["spd"] = float(car["base_spd"]) * 0.7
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
		if (cx - px) * (cx - px) + (cz - pz) * (cz - pz) > 315.0 * 315.0:
			_relocate_car(car, player_car.position, false)
			continue

		var want_spd := float(car["base_spd"])
		var tyaw := float(car["tyaw"])
		var fx := sin(tyaw); var fz := cos(tyaw)

		# Wide polite braking cone for player car
		var to_px := px - cx; var to_pz := pz - cz
		var ahead_p := to_px * fx + to_pz * fz
		var side_p := absf(to_px * fz - to_pz * fx)
		if ahead_p > -1.0 and ahead_p < 22.0 and side_p < 3.8:
			want_spd = 0.0 if ahead_p < 12.5 else want_spd * 0.35

		# Check other AI cars ahead
		if want_spd > 0.0:
			for j in range(_cars.size()):
				if i == j: continue
				var o: Dictionary = _cars[j]
				var ox := float(o["x"]) - cx; var oz := float(o["z"]) - cz
				if ox * ox + oz * oz > 225.0: continue
				var ahead_o := ox * fx + oz * fz
				var side_o := absf(ox * fz - oz * fx)
				if ahead_o > 0.5 and ahead_o < 14.0 and side_o < 2.5:
					want_spd = 0.0 if ahead_o < 7.5 else minf(want_spd, float(o["spd"]) * 0.8)

		var cur_spd := float(car["spd"])
		var rate := 8.5 if want_spd < cur_spd else 4.2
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
			car["lane"] = float(picked["lane"])

		_sync_car(car, false, dt)

		# Gentle bump separation if player collides with AI car
		var vx := px - float(car["x"]); var vz := pz - float(car["z"])
		var dist := sqrt(vx * vx + vz * vz)
		var min_d := float(car["half_l"]) + 1.5
		if dist > 0.01 and dist < min_d:
			var push := (min_d - dist) * 0.55
			player_car.position.x += (vx / dist) * push
			player_car.position.z += (vz / dist) * push
			player_car.speed *= 0.65
			car["spd"] = 0.0
