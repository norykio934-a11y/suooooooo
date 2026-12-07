extends Node3D
class_name CombatManager

# ==================== PHASE 4: WEAPONS, BULLET TRACERS, RELOAD & PLAYER VITALS ====================
signal vitals_changed(hp: float, armor: float, medkits: int)
signal ammo_changed(wpn_name: String, mag: int, reserve: int, reloading: bool)
signal hit_confirmed(killed: bool)
signal player_died()
signal toast_requested(msg: String)

var hp: float = 100.0
var max_hp: float = 100.0
var armor: float = 100.0
var max_armor: float = 100.0
var medkits: int = 3
var dead: bool = false

var weapons := [
	{"id": "pistol",  "name": "مسدس صحراوي",   "owned": true,  "dmg": 34.0, "rate": 0.28, "mag": 12, "mag_max": 12, "res": 96,  "pellets": 1, "spread": 0.012, "range": 95.0,  "glb": "res://models/deagle.glb"},
	{"id": "akm",     "name": "كلاش الخرطوم",  "owned": false, "dmg": 30.0, "rate": 0.11, "mag": 30, "mag_max": 30, "res": 180, "pellets": 1, "spread": 0.022, "range": 125.0, "glb": "res://models/akm.glb"},
	{"id": "shotgun", "name": "شوتقن الخرطوم", "owned": false, "dmg": 26.0, "rate": 0.65, "mag": 6,  "mag_max": 6,  "res": 42,  "pellets": 5, "spread": 0.068, "range": 48.0,  "glb": "res://models/shotgun.glb"}
]
var wpn_idx: int = 0
var _fire_cd: float = 0.0
var _reload_t: float = 0.0
var _muzzle_t: float = 0.0

var _char: PlayerCharacter
var _camera: Camera3D
var _echoes: EchoesManager
var _wpn_visual: Node3D
var _muzzle_mesh: MeshInstance3D
var _tracers: Array[Dictionary] = []
var _tracer_mat: StandardMaterial3D

var _sfx_akm: AudioStreamPlayer
var _sfx_shot: AudioStreamPlayer
var _sfx_rel: AudioStreamPlayer
var _sfx_hit: AudioStreamPlayer

func setup(pchar: PlayerCharacter, cam: Camera3D, echoes_mgr: EchoesManager) -> void:
	_char = pchar
	_camera = cam
	_echoes = echoes_mgr

	_sfx_akm = _mk_sfx("res://audio/shot_akm.wav", -6.0)
	_sfx_shot = _mk_sfx("res://audio/shot_shotgun.wav", -5.0)
	_sfx_rel = _mk_sfx("res://audio/reload.wav", -7.0)
	_sfx_hit = _mk_sfx("res://audio/hit.wav", -6.0)

	_tracer_mat = StandardMaterial3D.new()
	_tracer_mat.albedo_color = Color(1.0, 0.90, 0.35)
	_tracer_mat.emission_enabled = true
	_tracer_mat.emission = Color(1.0, 0.78, 0.20)
	_tracer_mat.emission_energy_multiplier = 2.6
	_tracer_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED

	_rebuild_weapon_mesh()
	_emit_all()

func _mk_sfx(path: String, vol: float) -> AudioStreamPlayer:
	if not ResourceLoader.exists(path): return null
	var p := AudioStreamPlayer.new()
	p.stream = load(path); p.volume_db = vol; add_child(p)
	return p

func reset_for_mode(is_survival: bool) -> void:
	dead = false
	hp = max_hp
	armor = max_armor
	medkits = 3
	_reload_t = 0.0
	if is_survival:
		weapons[0]["owned"] = true
		weapons[1]["owned"] = true
		weapons[2]["owned"] = true
		wpn_idx = 1 # Start Survival with AKM-47 equipped!
	else:
		wpn_idx = 0
	for w in weapons:
		w["mag"] = w["mag_max"]
		w["res"] = int(w["mag_max"]) * 6
	_rebuild_weapon_mesh()
	_emit_all()

func unlock_weapon(wpn_id: String) -> void:
	for i in range(weapons.size()):
		if str(weapons[i]["id"]) == wpn_id:
			weapons[i]["owned"] = true
			weapons[i]["mag"] = weapons[i]["mag_max"]
			weapons[i]["res"] = int(weapons[i]["mag_max"]) * 6
			wpn_idx = i
			_rebuild_weapon_mesh()
			_emit_all()
			return

func add_medkit(cnt := 1) -> void:
	medkits = mini(9, medkits + cnt)
	_emit_all()

func use_medkit() -> void:
	if dead: return
	if hp >= max_hp and armor >= max_armor:
		toast_requested.emit("صحتك ودرعك ممتلئان 100% بالفعل!")
		return
	if medkits <= 0:
		toast_requested.emit("نفدت حقائب الإسعاف! اشترِ من بنكك أو ارتح في منزلك.")
		return
	medkits -= 1
	hp = minf(max_hp, hp + 55.0)
	armor = minf(max_armor, armor + 35.0)
	toast_requested.emit("تم استخدام حقيبة إسعاف (+55 صحة)")
	_emit_all()

func full_heal() -> void:
	hp = max_hp; armor = max_armor; dead = false
	_emit_all()

func apply_damage(dmg: float) -> void:
	if dead: return
	var rem := dmg
	if armor > 0.0:
		var ab := minf(armor, rem * 0.65)
		armor -= ab
		rem -= ab
	hp = maxf(0.0, hp - rem)
	_emit_all()
	if hp <= 0.0:
		dead = true
		player_died.emit()

func cycle_weapon() -> String:
	var owned_list: Array[int] = []
	for i in range(weapons.size()):
		if bool(weapons[i]["owned"]):
			owned_list.append(i)
	if owned_list.size() <= 1:
		return str(weapons[wpn_idx]["name"])
	var pos := owned_list.find(wpn_idx)
	wpn_idx = owned_list[(pos + 1) % owned_list.size()]
	_reload_t = 0.0
	_rebuild_weapon_mesh()
	_emit_all()
	return str(weapons[wpn_idx]["name"])

func start_reload() -> void:
	if _reload_t > 0.0 or dead: return
	var w: Dictionary = weapons[wpn_idx]
	if int(w["mag"]) >= int(w["mag_max"]) or int(w["res"]) <= 0:
		return
	_reload_t = 1.25
	if _sfx_rel: _sfx_rel.play()
	_emit_all()

func try_fire() -> void:
	if dead or _fire_cd > 0.0 or _reload_t > 0.0 or not _char or not _char.active:
		return
	var w: Dictionary = weapons[wpn_idx]
	if int(w["mag"]) <= 0:
		start_reload()
		return

	w["mag"] = int(w["mag"]) - 1
	_fire_cd = float(w["rate"])
	_char.aiming_timer = 0.75

	# Muzzle flash & SFX
	_muzzle_t = 0.055
	if _muzzle_mesh: _muzzle_mesh.visible = true
	if str(w["id"]) == "shotgun":
		if _sfx_shot: _sfx_shot.pitch_scale = randf_range(0.94, 1.06); _sfx_shot.play()
	else:
		if _sfx_akm: _sfx_akm.pitch_scale = randf_range(0.92, 1.08); _sfx_akm.play()

	# Raycast from camera center toward crosshair aim point!
	var cam_origin := _camera.global_position
	var cam_fwd := -_camera.global_transform.basis.z.normalized()
	var muzzle_origin := _char.global_position + Vector3(0.0, 1.42, 0.0) + cam_fwd * 0.65
	var any_hit := false
	var any_kill := false

	for _p in range(int(w["pellets"])):
		var sp := float(w["spread"])
		var dir := (cam_fwd + Vector3(randf_range(-sp, sp), randf_range(-sp, sp), randf_range(-sp, sp))).normalized()
		var hit_pt := cam_origin + dir * float(w["range"])
		if _echoes:
			var res := _echoes.try_shoot_ray(cam_origin, dir, float(w["range"]), float(w["dmg"]))
			hit_pt = res["point"]
			if bool(res["hit"]):
				any_hit = true
				if bool(res["killed"]): any_kill = true
		_spawn_tracer(muzzle_origin, hit_pt)

	if any_hit:
		if _sfx_hit: _sfx_hit.play()
		hit_confirmed.emit(any_kill)
	_emit_all()

func _spawn_tracer(from_p: Vector3, to_p: Vector3) -> void:
	var seg := to_p - from_p
	var seg_len := minf(seg.length(), 75.0)
	if seg_len < 0.5: return
	var mid := from_p + seg.normalized() * (seg_len * 0.5)
	var bm := BoxMesh.new(); bm.size = Vector3(0.045, 0.045, seg_len)
	var mi := MeshInstance3D.new(); mi.mesh = bm; mi.material_override = _tracer_mat
	add_child(mi)
	mi.global_position = mid
	mi.look_at(to_p, Vector3.UP)
	_tracers.append({"node": mi, "t": 0.06})

func _rebuild_weapon_mesh() -> void:
	if _wpn_visual and is_instance_valid(_wpn_visual):
		_wpn_visual.queue_free()
	_wpn_visual = null; _muzzle_mesh = null
	if not _char or not _char.weapon_mount:
		return

	_wpn_visual = Node3D.new()
	_char.weapon_mount.add_child(_wpn_visual)

	var w: Dictionary = weapons[wpn_idx]
	var glb := str(w["glb"])
	if ResourceLoader.exists(glb):
		var pk := load(glb) as PackedScene
		if pk:
			_wpn_visual.add_child(pk.instantiate())
	else:
		var m_gun := StandardMaterial3D.new(); m_gun.albedo_color = Color(0.14, 0.16, 0.20); m_gun.metallic = 0.65; m_gun.roughness = 0.35
		var m_wood := StandardMaterial3D.new(); m_wood.albedo_color = Color(0.45, 0.26, 0.14); m_wood.roughness = 0.80
		var id := str(w["id"])
		var b_len := 0.34 if id == "pistol" else (0.78 if id == "akm" else 0.72)
		var b_bm := BoxMesh.new(); b_bm.size = Vector3(0.07, 0.09, b_len)
		var b_mi := MeshInstance3D.new(); b_mi.mesh = b_bm; b_mi.material_override = m_gun; b_mi.position = Vector3(0.0, 0.0, -b_len * 0.35)
		_wpn_visual.add_child(b_mi)
		if id == "akm" or id == "shotgun":
			var s_bm := BoxMesh.new(); s_bm.size = Vector3(0.06, 0.10, 0.24)
			var s_mi := MeshInstance3D.new(); s_mi.mesh = s_bm; s_mi.material_override = m_wood; s_mi.position = Vector3(0.0, -0.02, 0.16)
			_wpn_visual.add_child(s_mi)

	# Glowing Muzzle Flash Sphere
	var mf := SphereMesh.new(); mf.radius = 0.14; mf.height = 0.28
	_muzzle_mesh = MeshInstance3D.new(); _muzzle_mesh.mesh = mf; _muzzle_mesh.material_override = _tracer_mat
	_muzzle_mesh.position = Vector3(0.0, 0.02, -0.62)
	_muzzle_mesh.visible = false
	_wpn_visual.add_child(_muzzle_mesh)

func _emit_all() -> void:
	var w: Dictionary = weapons[wpn_idx]
	vitals_changed.emit(hp, armor, medkits)
	ammo_changed.emit(str(w["name"]), int(w["mag"]), int(w["res"]), _reload_t > 0.0)

func tick(delta: float, want_fire: bool) -> void:
	var dt := minf(delta, 0.05)
	if _fire_cd > 0.0: _fire_cd -= dt

	if _muzzle_t > 0.0:
		_muzzle_t -= dt
		if _muzzle_t <= 0.0 and _muzzle_mesh:
			_muzzle_mesh.visible = false

	if _reload_t > 0.0:
		_reload_t -= dt
		if _reload_t <= 0.0:
			var w: Dictionary = weapons[wpn_idx]
			var need := int(w["mag_max"]) - int(w["mag"])
			var take := mini(need, int(w["res"]))
			w["mag"] = int(w["mag"]) + take
			w["res"] = int(w["res"]) - take
			_emit_all()

	for i in range(_tracers.size() - 1, -1, -1):
		_tracers[i]["t"] = float(_tracers[i]["t"]) - dt
		if float(_tracers[i]["t"]) <= 0.0:
			var nd: Node3D = _tracers[i]["node"]
			if is_instance_valid(nd): nd.queue_free()
			_tracers.remove_at(i)

	if want_fire:
		try_fire()
