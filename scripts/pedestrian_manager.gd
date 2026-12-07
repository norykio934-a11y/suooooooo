extends Node3D
class_name PedestrianManager

# Animated Sudanese pedestrians (Jalabiya + Emama, Colorful Thobe, Casual) walking strictly on
# non-bridge Khartoum sidewalks around the player with zero-GC object pooling!

var _nodes: Array = []
var _adj: Array = []
var _walk_edges: Array = []
var _peds: Array[Dictionary] = []
var _mats: Dictionary = {}
var _anim_t: float = 0.0

func setup(world_data: Dictionary) -> void:
	_nodes = world_data.get("graphNodes", [])
	var gE: Array = world_data.get("graphEdges", [])
	var n_cnt: int = _nodes.size() >> 1
	_adj.resize(n_cnt)
	for i in range(n_cnt): _adj[i] = []

	var ei := 0
	while ei + 3 < gE.size():
		var a := int(gE[ei]); var b := int(gE[ei + 1]); var tier := int(gE[ei + 2]); var is_br := int(gE[ei + 3])
		if is_br == 0:
			var ax := float(_nodes[a * 2]); var az := float(_nodes[a * 2 + 1])
			var bx := float(_nodes[b * 2]); var bz := float(_nodes[b * 2 + 1])
			var slen := sqrt((bx - ax) * (bx - ax) + (bz - az) * (bz - az))
			if slen >= 6.0:
				var side := 8.8 if tier == 3 else (7.4 if tier == 2 else 6.0)
				_adj[a].append({"to": b, "len": slen, "side": side})
				_adj[b].append({"to": a, "len": slen, "side": side})
				_walk_edges.append({"a": a, "b": b, "mx": (ax + bx) * 0.5, "mz": (az + bz) * 0.5, "len": slen, "side": side})
		ei += 4

	var mk := func(c: Color) -> StandardMaterial3D:
		var m := StandardMaterial3D.new(); m.albedo_color = c; m.roughness = 0.88; return m
	_mats["skin1"]  = mk.call(Color(0.40, 0.24, 0.14))
	_mats["skin2"]  = mk.call(Color(0.28, 0.16, 0.09))
	_mats["jalab"]  = mk.call(Color(0.97, 0.96, 0.92))
	_mats["th1"]    = mk.call(Color(0.86, 0.16, 0.34))
	_mats["th2"]    = mk.call(Color(0.08, 0.52, 0.82))
	_mats["th3"]    = mk.call(Color(0.88, 0.52, 0.10))
	_mats["th4"]    = mk.call(Color(0.48, 0.24, 0.86))
	_mats["shirt1"] = mk.call(Color(0.14, 0.44, 0.28))
	_mats["shirt2"] = mk.call(Color(0.20, 0.38, 0.72))
	_mats["jeans"]  = mk.call(Color(0.14, 0.22, 0.34))
	_mats["dark"]   = mk.call(Color(0.12, 0.13, 0.15))

	var sh: Dictionary = world_data.get("safeHouse", {"x": 886, "z": -9})
	var init_pos := Vector3(float(sh["x"]), 0.0, float(sh["z"]))
	var count := 12 if OS.has_feature("mobile") else 22
	for i in range(count):
		_spawn_ped(i, init_pos)

func _add_b(p: Node3D, pos: Vector3, sz: Vector3, mat: Material) -> MeshInstance3D:
	var bm := BoxMesh.new(); bm.size = sz
	var mi := MeshInstance3D.new(); mi.mesh = bm; mi.material_override = mat; mi.position = pos; p.add_child(mi)
	return mi

func _add_c(p: Node3D, pos: Vector3, r1: float, r2: float, h: float, mat: Material) -> void:
	var cm := CylinderMesh.new(); cm.top_radius = r1; cm.bottom_radius = r2; cm.height = h; cm.radial_segments = 7
	var mi := MeshInstance3D.new(); mi.mesh = cm; mi.material_override = mat; mi.position = pos; p.add_child(mi)

func _spawn_ped(idx: int, init_pos: Vector3) -> void:
	var g := Node3D.new()
	add_child(g)
	var style := idx % 3
	var skin: Material = _mats["skin1"] if idx % 2 == 0 else _mats["skin2"]
	var hm := SphereMesh.new(); hm.radius = 0.17; hm.height = 0.34; hm.radial_segments = 7; hm.rings = 4
	var hn := MeshInstance3D.new(); hn.mesh = hm; hn.material_override = skin; hn.position = Vector3(0.0, 1.56, 0.0); g.add_child(hn)

	var leg_l: MeshInstance3D
	var leg_r: MeshInstance3D
	if style == 0:
		# Sudanese Jalabiya + Emama
		_add_c(g, Vector3(0.0, 1.69, 0.0), 0.21, 0.20, 0.15, _mats["jalab"])
		_add_c(g, Vector3(0.0, 0.88, 0.0), 0.22, 0.30, 1.06, _mats["jalab"])
		leg_l = _add_b(g, Vector3(-0.09, 0.20, 0.0), Vector3(0.12, 0.40, 0.14), _mats["dark"])
		leg_r = _add_b(g, Vector3(0.09, 0.20, 0.0), Vector3(0.12, 0.40, 0.14), _mats["dark"])
	elif style == 1:
		# Colorful Sudanese Thobe
		var tm: Material = _mats["th%d" % ((idx % 4) + 1)]
		var hood := MeshInstance3D.new(); hood.mesh = hm; hood.scale = Vector3(1.18, 1.15, 1.18); hood.material_override = tm; hood.position = Vector3(0.0, 1.59, -0.02); g.add_child(hood)
		_add_c(g, Vector3(0.0, 0.88, 0.0), 0.22, 0.32, 1.12, tm)
		leg_l = _add_b(g, Vector3(-0.08, 0.18, 0.0), Vector3(0.12, 0.36, 0.14), _mats["dark"])
		leg_r = _add_b(g, Vector3(0.08, 0.18, 0.0), Vector3(0.12, 0.36, 0.14), _mats["dark"])
	else:
		_add_b(g, Vector3(0.0, 1.06, 0.0), Vector3(0.42, 0.62, 0.24), _mats["shirt1"] if idx % 2 == 0 else _mats["shirt2"])
		leg_l = _add_b(g, Vector3(-0.11, 0.36, 0.0), Vector3(0.14, 0.72, 0.16), _mats["jeans"])
		leg_r = _add_b(g, Vector3(0.11, 0.36, 0.0), Vector3(0.14, 0.72, 0.16), _mats["jeans"])

	var ped := {
		"node": g, "leg_l": leg_l, "leg_r": leg_r, "from": 0, "to": 1, "t": randf(),
		"len": 40.0, "side": 7.4, "sign": 1.0 if idx % 2 == 0 else -1.0,
		"spd": 1.45 + float(idx % 4) * 0.22, "phase": randf() * TAU, "x": 0.0, "z": 0.0
	}
	_relocate_ped(ped, init_pos, true)
	_peds.append(ped)

func _pick_edge(focus: Vector3, min_d: float, max_d: float) -> Dictionary:
	if _walk_edges.is_empty(): return {}
	var min2 := min_d * min_d; var max2 := max_d * max_d
	var tot := _walk_edges.size()
	for _k in range(28):
		var e: Dictionary = _walk_edges[randi() % tot]
		var dx := float(e["mx"]) - focus.x; var dz := float(e["mz"]) - focus.z
		var d2 := dx * dx + dz * dz
		if d2 >= min2 and d2 <= max2: return e
	return _walk_edges[randi() % tot]

func _relocate_ped(ped: Dictionary, focus: Vector3, initial := false) -> void:
	var e := _pick_edge(focus, 26.0 if initial else 65.0, 140.0 if initial else 175.0)
	if e.is_empty(): return
	var rev := randf() < 0.5
	ped["from"] = int(e["b"]) if rev else int(e["a"])
	ped["to"] = int(e["a"]) if rev else int(e["b"])
	ped["len"] = maxf(6.0, float(e["len"]))
	ped["side"] = float(e["side"])
	ped["t"] = randf()
	_sync_ped(ped)

func _sync_ped(ped: Dictionary) -> void:
	var fi := int(ped["from"]); var ti := int(ped["to"])
	var ax := float(_nodes[fi * 2]); var az := float(_nodes[fi * 2 + 1])
	var bx := float(_nodes[ti * 2]); var bz := float(_nodes[ti * 2 + 1])
	var dx := bx - ax; var dz := bz - az
	var slen := maxf(1.0, sqrt(dx * dx + dz * dz))
	var rx := -dz / slen; var rz := dx / slen
	var off := float(ped["side"]) * float(ped["sign"])
	var t := float(ped["t"])
	ped["x"] = ax + dx * t + rx * off
	ped["z"] = az + dz * t + rz * off
	var nd: Node3D = ped["node"]
	nd.position = Vector3(float(ped["x"]), 0.0, float(ped["z"]))
	nd.rotation.y = atan2(dx, dz)
	var sw := sin(_anim_t * 7.2 + float(ped["phase"])) * 0.45
	var ll: MeshInstance3D = ped["leg_l"]; var lr: MeshInstance3D = ped["leg_r"]
	ll.rotation.x = sw; lr.rotation.x = -sw

func tick(delta: float, focus_pos: Vector3) -> void:
	if _walk_edges.is_empty(): return
	var dt := minf(delta, 0.05)
	_anim_t += dt
	for ped in _peds:
		var dx := float(ped["x"]) - focus_pos.x; var dz := float(ped["z"]) - focus_pos.z
		if dx * dx + dz * dz > 190.0 * 190.0:
			_relocate_ped(ped, focus_pos, false)
			continue
		ped["t"] = float(ped["t"]) + (float(ped["spd"]) * dt) / float(ped["len"])
		if float(ped["t"]) >= 1.0:
			var cur_u := int(ped["to"]); var prev_u := int(ped["from"])
			var nbrs: Array = _adj[cur_u]
			if nbrs.is_empty():
				_relocate_ped(ped, focus_pos, false)
				continue
			var choices := []
			for n in nbrs:
				if int(n["to"]) != prev_u: choices.append(n)
			var picked: Dictionary = choices[randi() % choices.size()] if not choices.is_empty() else nbrs[0]
			ped["from"] = cur_u; ped["to"] = int(picked["to"]); ped["t"] = 0.0
			ped["len"] = maxf(6.0, float(picked["len"])); ped["side"] = float(picked["side"])
		_sync_ped(ped)
