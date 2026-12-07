extends Node3D
class_name EchoesManager

# ==================== PHASE 4: MIDNIGHT ECHOES & KUSHITE RIFT BOSS WAVE AI ====================
signal echo_killed(reward: int, is_boss: bool, is_roadkill: bool, total_kills: int)
signal player_damaged(dmg: float, from_boss: bool)
signal wave_changed(wave_num: int, is_boss_wave: bool)
signal boss_hp_changed(boss_name: String, hp: float, max_hp: float, visible_now: bool)

var active_survival: bool = false
var wave: int = 0
var kills: int = 0
var echoes: Array[Dictionary] = []

var _world: KhartoumWorld
var _mats: Dictionary = {}
var _roar_sfx: AudioStreamPlayer
var _siren_sfx: AudioStreamPlayer
var _wave_delay: float = 0.0
var _anim_t: float = 0.0

func setup(world: KhartoumWorld) -> void:
	_world = world
	_create_mats()
	_roar_sfx = _mk_sfx("res://audio/echo_roar.wav", -6.0)
	_siren_sfx = _mk_sfx("res://audio/siren.wav", -8.0)

func _mk_sfx(path: String, vol: float) -> AudioStreamPlayer:
	if not ResourceLoader.exists(path): return null
	var p := AudioStreamPlayer.new()
	p.stream = load(path); p.volume_db = vol; add_child(p)
	return p

func _create_mats() -> void:
	var mk := func(c: Color, em := Color.BLACK, em_e := 0.0) -> StandardMaterial3D:
		var m := StandardMaterial3D.new()
		m.albedo_color = c; m.roughness = 0.78
		if em_e > 0.0:
			m.emission_enabled = true; m.emission = em; m.emission_energy_multiplier = em_e
		return m
	_mats["shadow"]   = mk.call(Color(0.06, 0.05, 0.09), Color(0.25, 0.03, 0.06), 0.35)
	_mats["stalker"]  = mk.call(Color(0.11, 0.06, 0.07), Color(0.45, 0.14, 0.04), 0.45)
	_mats["boss"]     = mk.call(Color(0.09, 0.04, 0.06), Color(0.55, 0.05, 0.08), 0.75)
	_mats["eye_red"]  = mk.call(Color(1.0, 0.12, 0.12),  Color(1.0, 0.12, 0.12), 3.2)
	_mats["eye_gold"] = mk.call(Color(1.0, 0.76, 0.15),  Color(1.0, 0.76, 0.15), 2.8)
	_mats["flash"]    = mk.call(Color(1.0, 0.85, 0.85),  Color(1.0, 0.40, 0.40), 2.2)

func start_survival(focus_pos: Vector3) -> void:
	clear_all()
	active_survival = true
	wave = 0
	kills = 0
	_wave_delay = 1.2
	_spawn_next_wave(focus_pos)

func stop_survival() -> void:
	active_survival = false
	clear_all()
	boss_hp_changed.emit("", 0.0, 1.0, false)

func clear_all() -> void:
	for e in echoes:
		var nd: Node3D = e["node"]
		if is_instance_valid(nd): nd.queue_free()
	echoes.clear()
	boss_hp_changed.emit("", 0.0, 1.0, false)

func _add_b(p: Node3D, pos: Vector3, sz: Vector3, mat: Material) -> MeshInstance3D:
	var bm := BoxMesh.new(); bm.size = sz
	var mi := MeshInstance3D.new(); mi.mesh = bm; mi.material_override = mat; mi.position = pos; p.add_child(mi)
	return mi

func _spawn_echo(kind: String, pos: Vector3) -> void:
	var g := Node3D.new()
	g.position = Vector3(pos.x, 0.06, pos.z)
	add_child(g)

	var body_mat: Material = _mats["shadow"]
	var eye_mat: Material = _mats["eye_red"]
	var hp := 75.0 + float(wave) * 14.0
	var spd := 4.4 + float(wave) * 0.22
	var dmg := 12.0 + float(wave) * 1.5
	var sc := 1.0
	var reward := 120
	var hit_r := 0.85
	var hit_h := 2.0
	var is_boss := false

	if kind == "stalker":
		body_mat = _mats["stalker"]; eye_mat = _mats["eye_gold"]
		hp = 55.0 + float(wave) * 10.0
		spd = 6.6 + float(wave) * 0.28
		dmg = 10.0 + float(wave) * 1.2
		sc = 0.90; reward = 150; hit_r = 0.80; hit_h = 1.7
	elif kind == "boss":
		body_mat = _mats["boss"]; eye_mat = _mats["eye_gold"]
		hp = 420.0 + float(wave) * 95.0
		spd = 3.8 + float(wave) * 0.14
		dmg = 24.0 + float(wave) * 2.0
		sc = 1.85; reward = 650; hit_r = 1.55; hit_h = 3.6
		is_boss = true

	var body := _add_b(g, Vector3(0.0, 1.05 * sc, 0.0), Vector3(0.62 * sc, 1.15 * sc, 0.36 * sc), body_mat)
	var head := _add_b(g, Vector3(0.0, 1.78 * sc, 0.0), Vector3(0.40 * sc, 0.40 * sc, 0.40 * sc), body_mat)
	_add_b(head, Vector3(-0.10 * sc, 0.04 * sc, -0.21 * sc), Vector3(0.09 * sc, 0.06 * sc, 0.04 * sc), eye_mat)
	_add_b(head, Vector3(0.10 * sc, 0.04 * sc, -0.21 * sc), Vector3(0.09 * sc, 0.06 * sc, 0.04 * sc), eye_mat)
	var arm_l := _add_b(g, Vector3(-0.44 * sc, 1.15 * sc, -0.22 * sc), Vector3(0.18 * sc, 0.22 * sc, 0.72 * sc), body_mat)
	var arm_r := _add_b(g, Vector3(0.44 * sc, 1.15 * sc, -0.22 * sc), Vector3(0.18 * sc, 0.22 * sc, 0.72 * sc), body_mat)
	if is_boss:
		# Glowing Kushite Gold Crown Horns on Rift Boss!
		_add_b(head, Vector3(-0.18 * sc, 0.28 * sc, 0.0), Vector3(0.09 * sc, 0.35 * sc, 0.09 * sc), eye_mat)
		_add_b(head, Vector3(0.18 * sc, 0.28 * sc, 0.0), Vector3(0.09 * sc, 0.35 * sc, 0.09 * sc), eye_mat)

	echoes.append({
		"node": g, "body": body, "body_mat": body_mat, "arm_l": arm_l, "arm_r": arm_r,
		"kind": kind, "is_boss": is_boss, "hp": hp, "max_hp": hp, "spd": spd, "dmg": dmg,
		"reward": reward, "hit_r": hit_r, "hit_h": hit_h, "atk_cd": 0.6, "flash_t": 0.0,
		"phase": randf() * TAU, "dead": false
	})

func _spawn_next_wave(focus_pos: Vector3) -> void:
	wave += 1
	var is_boss_wave := (wave % 3 == 0)
	var max_mobile := 10 if OS.has_feature("mobile") else 16
	var count := mini(max_mobile, 4 + wave * 2)
	for i in range(count):
		var ang := (TAU * float(i) / float(count)) + randf_range(-0.25, 0.25)
		var dist := randf_range(34.0, 58.0)
		var sp := Vector3(focus_pos.x + cos(ang) * dist, 0.0, focus_pos.z + sin(ang) * dist)
		if _world:
			var res := _world.resolve_horizontal(sp.x, sp.z, 1.0)
			sp.x = float(res["x"]); sp.z = float(res["z"])
		var kind := "stalker" if (i % 3 == 0 and wave >= 2) else "shadow"
		_spawn_echo(kind, sp)

	if is_boss_wave:
		var bang := randf() * TAU
		var bp := Vector3(focus_pos.x + cos(bang) * 44.0, 0.0, focus_pos.z + sin(bang) * 44.0)
		if _world:
			var bres := _world.resolve_horizontal(bp.x, bp.z, 1.8)
			bp.x = float(bres["x"]); bp.z = float(bres["z"])
		_spawn_echo("boss", bp)
		boss_hp_changed.emit("حارس الصدع الكوشي — الموجة %d" % wave, echoes[-1]["hp"], echoes[-1]["max_hp"], true)

	if _siren_sfx: _siren_sfx.play()
	wave_changed.emit(wave, is_boss_wave)

# Ray-cylinder hit test for gunfire (returns Dictionary {hit, point, killed, is_boss})
func try_shoot_ray(origin: Vector3, dir: Vector3, max_dist: float, damage: float) -> Dictionary:
	var best_idx := -1
	var best_t := max_dist
	var best_pt := origin + dir * max_dist

	for i in range(echoes.size()):
		var e: Dictionary = echoes[i]
		if bool(e["dead"]): continue
		var nd: Node3D = e["node"]
		var center := nd.position + Vector3(0.0, float(e["hit_h"]) * 0.52, 0.0)
		var to_c := center - origin
		var t := to_c.dot(dir)
		if t < 0.4 or t > best_t: continue
		var closest := origin + dir * t
		var dx := closest.x - center.x
		var dz := closest.z - center.z
		var dy := absf(closest.y - center.y)
		var hr := float(e["hit_r"])
		if dx * dx + dz * dz <= hr * hr and dy <= float(e["hit_h"]) * 0.56:
			best_t = t
			best_idx = i
			best_pt = closest

	if best_idx == -1:
		return {"hit": false, "point": best_pt, "killed": false, "is_boss": false}

	var target: Dictionary = echoes[best_idx]
	target["hp"] = float(target["hp"]) - damage
	target["flash_t"] = 0.12
	var body_mi: MeshInstance3D = target["body"]
	body_mi.material_override = _mats["flash"]

	var killed := false
	var is_boss := bool(target["is_boss"])
	if float(target["hp"]) <= 0.0:
		killed = true
		_kill_echo(target, false)
	elif is_boss:
		boss_hp_changed.emit("حارس الصدع الكوشي — الموجة %d" % wave, float(target["hp"]), float(target["max_hp"]), true)

	return {"hit": true, "point": best_pt, "killed": killed, "is_boss": is_boss}

func _kill_echo(e: Dictionary, is_roadkill: bool) -> void:
	if bool(e["dead"]): return
	e["dead"] = true
	var nd: Node3D = e["node"]
	if is_instance_valid(nd): nd.queue_free()
	kills += 1
	var is_boss := bool(e["is_boss"])
	if is_boss:
		boss_hp_changed.emit("", 0.0, 1.0, false)
	if _roar_sfx and randf() < 0.45: _roar_sfx.play()
	echo_killed.emit(int(e["reward"]), is_boss, is_roadkill, kills)

func tick(delta: float, focus_pos: Vector3, player_car: PlayerCar, is_driving: bool) -> void:
	if not active_survival:
		return
	var dt := minf(delta, 0.05)
	_anim_t += dt

	# Clean dead entries
	var alive_count := 0
	for i in range(echoes.size() - 1, -1, -1):
		if bool(echoes[i]["dead"]):
			echoes.remove_at(i)
		else:
			alive_count += 1

	if alive_count == 0:
		_wave_delay -= dt
		if _wave_delay <= 0.0:
			_wave_delay = 3.5
			_spawn_next_wave(focus_pos)
		return

	var player_safe := _world != null and _world.is_inside_safehouse(focus_pos.x, focus_pos.z)
	var car_spd := absf(player_car.speed) if (is_driving and player_car) else 0.0

	for e in echoes:
		if bool(e["dead"]): continue
		var nd: Node3D = e["node"]

		# Hit flash restore
		if float(e["flash_t"]) > 0.0:
			e["flash_t"] = float(e["flash_t"]) - dt
			if float(e["flash_t"]) <= 0.0:
				var body_mi: MeshInstance3D = e["body"]
				body_mi.material_override = e["body_mat"]

		if float(e["atk_cd"]) > 0.0:
			e["atk_cd"] = float(e["atk_cd"]) - dt

		var dx := focus_pos.x - nd.position.x
		var dz := focus_pos.z - nd.position.z
		var dist := sqrt(dx * dx + dz * dz)

		# Relocate stragglers if player drove far across Khartoum!
		if dist > 115.0:
			var ang := randf() * TAU
			var rp := Vector3(focus_pos.x + cos(ang) * 46.0, 0.06, focus_pos.z + sin(ang) * 46.0)
			if _world:
				var rr := _world.resolve_horizontal(rp.x, rp.z, 1.0)
				rp.x = float(rr["x"]); rp.z = float(rr["z"])
			nd.position = rp
			continue

		# Vehicle Roadkill Check!
		if is_driving and car_spd >= 7.5 and dist <= float(e["hit_r"]) + 1.85:
			if bool(e["is_boss"]):
				e["hp"] = float(e["hp"]) - car_spd * 6.5
				e["flash_t"] = 0.16
				var body_mi: MeshInstance3D = e["body"]
				body_mi.material_override = _mats["flash"]
				nd.position.x -= (dx / maxf(0.1, dist)) * 6.5
				nd.position.z -= (dz / maxf(0.1, dist)) * 6.5
				if float(e["hp"]) <= 0.0:
					_kill_echo(e, true)
				else:
					boss_hp_changed.emit("حارس الصدع الكوشي — الموجة %d" % wave, float(e["hp"]), float(e["max_hp"]), true)
			else:
				_kill_echo(e, true)
			continue

		# Move toward player (blocked from entering Safe House Sanctuary!)
		if dist > 1.75 and not player_safe:
			var ux := dx / dist; var uz := dz / dist
			var nx := nd.position.x + ux * float(e["spd"]) * dt
			var nz := nd.position.z + uz * float(e["spd"]) * dt
			if _world:
				if not _world.is_inside_safehouse(nx, nz):
					var rr := _world.resolve_horizontal(nx, nz, float(e["hit_r"]) * 0.7)
					nd.position.x = float(rr["x"]); nd.position.z = float(rr["z"])
			else:
				nd.position.x = nx; nd.position.z = nz
			nd.rotation.y = atan2(-ux, -uz)
		elif not player_safe and dist <= 2.3 and float(e["atk_cd"]) <= 0.0:
			e["atk_cd"] = 1.15
			var dmg := float(e["dmg"]) * (0.42 if is_driving else 1.0)
			player_damaged.emit(dmg, bool(e["is_boss"]))
			if _roar_sfx: _roar_sfx.play()

		# Eerie Floating/Stalking Arm Bob
		var bob := sin(_anim_t * 6.5 + float(e["phase"])) * 0.25
		var al: MeshInstance3D = e["arm_l"]; var ar: MeshInstance3D = e["arm_r"]
		al.rotation.x = bob; ar.rotation.x = -bob
