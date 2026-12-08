extends Node3D
class_name PlayerCar

# ==================== NATIVE GODOT 4.3 SUDANESE VEHICLE CONTROLLER (PHASE 2) ====================
# 4 Iconic Sudanese Vehicles: Toyota Hilux, Amjad Minibus, Hiace Minibus, Raksha + Auto .glb drop-in!
# Phase 2 Additions: Rear-tire drift & nitro smoke (CPUParticles3D), glowing brake lights,
# tire drift screech SFX, car door SFX, and seamless Active/Parked mode for On-Foot exploration!

signal fuel_station_visited(station_name: String)
signal horn_honked()

enum CamMode { CHASE = 0, HOOD = 1, DRONE = 2 }

var world: KhartoumWorld
var camera: Camera3D
var is_player_driving: bool = true

var vehicle_index: int = 0
var vehicle_specs := [
	{"id": "hilux",  "name": "بوكس تويوتا هايلكس", "max_spd": 39.0, "accel": 22.0, "turn": 2.35, "half_w": 1.05, "half_l": 2.45, "glb": "res://models/hilux.glb"},
	{"id": "amjad",  "name": "أمجاد الخرطوم",       "max_spd": 33.0, "accel": 19.0, "turn": 2.55, "half_w": 0.92, "half_l": 2.15, "glb": "res://models/amjad.glb"},
	{"id": "hiace",  "name": "حافلة هايس الخرطوم",  "max_spd": 32.0, "accel": 17.0, "turn": 2.05, "half_w": 1.08, "half_l": 2.55, "glb": "res://models/hiace.glb"},
	{"id": "raksha", "name": "ركشة سودانية سريعة",  "max_spd": 29.0, "accel": 24.0, "turn": 3.15, "half_w": 0.78, "half_l": 1.35, "glb": "res://models/raksha.glb"}
]

var speed: float = 0.0
var steer_angle: float = 0.0
var heading: float = 0.0
var nitro: float = 100.0
var fuel: float = 100.0
var upg_turbo: bool = false
var upg_nitro2x: bool = false
var upg_gold: bool = false
var cam_mode: int = CamMode.CHASE
var _drone_angle: float = 0.0
var _fuel_cooldown: float = 0.0

var touch_throttle: float = 0.0
var touch_brake: float = 0.0
var touch_steer: float = 0.0
var touch_drift: bool = false
var touch_nitro: bool = false

var _chassis_pivot: Node3D
var _front_wheels: Array[Node3D] = []
var _all_wheels: Array[Node3D] = []
var _tail_mat: StandardMaterial3D
var _headlights: SpotLight3D
var _smoke_l: CPUParticles3D
var _smoke_r: CPUParticles3D
var _engine_sfx: AudioStreamPlayer
var _horn_sfx: AudioStreamPlayer
var _drift_sfx: AudioStreamPlayer
var _door_sfx: AudioStreamPlayer
var _cam_pos_smooth: Vector3 = Vector3.ZERO
var _cam_look_smooth: Vector3 = Vector3.ZERO

func setup(w: KhartoumWorld, cam: Camera3D) -> void:
	world = w
	camera = cam
	_chassis_pivot = Node3D.new()
	add_child(_chassis_pivot)

	_headlights = SpotLight3D.new()
	_headlights.light_color = Color(1.0, 0.96, 0.84)
	_headlights.light_energy = 0.0
	_headlights.spot_range = 46.0
	_headlights.spot_angle = 46.0
	_headlights.position = Vector3(0.0, 1.05, -2.2)
	add_child(_headlights)

	# Rear Tire Drift & Nitro Dust Smoke (CPUParticles3D -> 100% GL Compatibility Safe!)
	_smoke_l = _create_smoke_emitter(Vector3(-0.92, 0.25, 1.55))
	_smoke_r = _create_smoke_emitter(Vector3(0.92, 0.25, 1.55))
	add_child(_smoke_l)
	add_child(_smoke_r)

	# Native Audio Suite
	_engine_sfx = _mk_sfx("res://audio/engine_loop.wav", -14.0, true)
	if _engine_sfx: _engine_sfx.play()
	_horn_sfx = _mk_sfx("res://audio/horn.wav", -6.0, false)
	_drift_sfx = _mk_sfx("res://audio/drift.wav", -12.0, true)
	_door_sfx = _mk_sfx("res://audio/door.wav", -5.0, false)

	_rebuild_vehicle_mesh()
	teleport_to(world.safe_house_pos + Vector3(-4.0, 0.0, 1.0), PI * 0.5)

func _mk_sfx(path: String, vol_db: float, looping: bool) -> AudioStreamPlayer:
	if not ResourceLoader.exists(path):
		return null
	var p := AudioStreamPlayer.new()
	var s: Resource = load(path)
	if looping and s is AudioStreamWAV:
		s.loop_mode = AudioStreamWAV.LOOP_FORWARD
	p.stream = s
	p.volume_db = vol_db
	add_child(p)
	return p

func _create_smoke_emitter(pos: Vector3) -> CPUParticles3D:
	var p := CPUParticles3D.new()
	p.position = pos
	p.emitting = false
	p.amount = 14
	p.lifetime = 0.55
	p.direction = Vector3(0.0, 0.45, 1.0)
	p.spread = 32.0
	p.gravity = Vector3(0.0, 1.8, 0.0)
	p.initial_velocity_min = 1.6
	p.initial_velocity_max = 3.8
	p.scale_amount_min = 0.45
	p.scale_amount_max = 1.35
	var sm := SphereMesh.new(); sm.radius = 0.35; sm.height = 0.7; sm.radial_segments = 6; sm.rings = 4
	var mat := StandardMaterial3D.new()
	mat.albedo_color = Color(0.84, 0.78, 0.68, 0.55)
	mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	sm.material = mat
	p.mesh = sm
	return p

func set_driving_active(driving: bool) -> void:
	is_player_driving = driving
	if _door_sfx: _door_sfx.play()
	if not driving:
		touch_throttle = 0.0; touch_brake = 0.0; touch_steer = 0.0; touch_drift = false; touch_nitro = false
		if _smoke_l: _smoke_l.emitting = false
		if _smoke_r: _smoke_r.emitting = false
		if _drift_sfx and _drift_sfx.playing: _drift_sfx.stop()
		if _engine_sfx: _engine_sfx.volume_db = -26.0
	else:
		if _engine_sfx: _engine_sfx.volume_db = -14.0
		var fwd := Vector3(-sin(heading), 0.0, -cos(heading))
		_cam_pos_smooth = position - fwd * 9.0 + Vector3(0.0, 3.8, 0.0)
		_cam_look_smooth = position + fwd * 8.0 + Vector3(0.0, 1.4, 0.0)

func get_exit_position() -> Vector3:
	var left_dir := Vector3(-cos(heading), 0.0, sin(heading))
	var p := position + left_dir * 2.4
	if world:
		var res := world.resolve_horizontal(p.x, p.z, 0.6)
		p.x = float(res["x"]); p.z = float(res["z"])
	return p

func get_vehicle_name() -> String:
	return str(vehicle_specs[vehicle_index]["name"])

func get_speed_kmh() -> int:
	return int(round(absf(speed) * 3.6))

func cycle_vehicle() -> String:
	vehicle_index = (vehicle_index + 1) % vehicle_specs.size()
	_rebuild_vehicle_mesh()
	return get_vehicle_name()

func cycle_camera() -> String:
	cam_mode = (cam_mode + 1) % 3
	if cam_mode == CamMode.CHASE: return "كاميرا: خلف السيارة"
	if cam_mode == CamMode.HOOD: return "كاميرا: منظور داخلي (كابينة)"
	return "كاميرا: درون سينمائي"

func set_night_lights(is_night: bool) -> void:
	if _headlights:
		_headlights.light_energy = 6.0 if is_night else 0.0

func apply_upgrades(turbo: bool, nitro2x: bool, gold_paint: bool) -> void:
	var rebuild := (gold_paint != upg_gold)
	upg_turbo = turbo
	upg_nitro2x = nitro2x
	upg_gold = gold_paint
	if rebuild:
		_rebuild_vehicle_mesh()

func play_horn() -> void:
	horn_honked.emit()
	if _horn_sfx and _horn_sfx.stream:
		_horn_sfx.pitch_scale = randf_range(0.95, 1.05)
		_horn_sfx.play()

func teleport_to(pos: Vector3, yaw: float) -> void:
	position = Vector3(pos.x, 0.14, pos.z)
	heading = yaw
	rotation.y = heading
	speed = 0.0; steer_angle = 0.0
	var fwd := Vector3(-sin(heading), 0.0, -cos(heading))
	_cam_pos_smooth = position - fwd * 9.5 + Vector3(0.0, 4.2, 0.0)
	_cam_look_smooth = position + fwd * 6.0 + Vector3(0.0, 1.4, 0.0)
	if world:
		world.update_streaming(position, true)

func _mk_cmat(col: Color, rough := 0.38, met := 0.22, unshaded := false) -> StandardMaterial3D:
	var m := StandardMaterial3D.new()
	m.albedo_color = col; m.roughness = rough; m.metallic = met
	if unshaded: m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	return m

func _add_part(parent: Node3D, pos: Vector3, sz: Vector3, mat: Material) -> MeshInstance3D:
	var bm := BoxMesh.new(); bm.size = sz
	var mi := MeshInstance3D.new(); mi.mesh = bm; mi.material_override = mat; mi.position = pos
	parent.add_child(mi)
	return mi

func _add_wheel(parent: Node3D, pos: Vector3, rad := 0.38, is_front := false) -> void:
	var pivot := Node3D.new(); pivot.position = pos; parent.add_child(pivot)
	var spin := Node3D.new(); pivot.add_child(spin)
	var cm := CylinderMesh.new(); cm.top_radius = rad; cm.bottom_radius = rad; cm.height = 0.28; cm.radial_segments = 12
	var tire := MeshInstance3D.new(); tire.mesh = cm; tire.rotation.z = PI * 0.5
	tire.material_override = _mk_cmat(Color(0.08, 0.09, 0.11), 0.88, 0.0)
	var rim_m := CylinderMesh.new(); rim_m.top_radius = rad * 0.58; rim_m.bottom_radius = rad * 0.58; rim_m.height = 0.30; rim_m.radial_segments = 8
	var rim := MeshInstance3D.new(); rim.mesh = rim_m; rim.rotation.z = PI * 0.5
	rim.material_override = _mk_cmat(Color(0.82, 0.85, 0.90), 0.26, 0.72)
	spin.add_child(tire); spin.add_child(rim)
	_all_wheels.append(spin)
	if is_front: _front_wheels.append(pivot)

func _rebuild_vehicle_mesh() -> void:
	for c in _chassis_pivot.get_children():
		c.queue_free()
	_front_wheels.clear(); _all_wheels.clear()

	var spec: Dictionary = vehicle_specs[vehicle_index]
	var glb_path := str(spec["glb"])
	if ResourceLoader.exists(glb_path):
		var packed := load(glb_path) as PackedScene
		if packed:
			_chassis_pivot.add_child(packed.instantiate())
			return

	var id := str(spec["id"])
	var white := _mk_cmat(Color(0.96, 0.78, 0.22), 0.22, 0.72) if upg_gold else _mk_cmat(Color(0.95, 0.96, 0.98), 0.28, 0.18)
	var stripe_r := _mk_cmat(Color(0.68, 0.14, 0.14), 0.36, 0.12)
	var stripe_g := _mk_cmat(Color(0.08, 0.48, 0.24), 0.36, 0.12)
	var stripe_b := _mk_cmat(Color(0.10, 0.36, 0.74), 0.36, 0.12)
	var yellow := _mk_cmat(Color(0.96, 0.78, 0.12), 0.32, 0.12)
	var dark := _mk_cmat(Color(0.12, 0.14, 0.18), 0.75, 0.1)
	var chrome := _mk_cmat(Color(0.84, 0.87, 0.92), 0.20, 0.78)
	var glass := _mk_cmat(Color(0.14, 0.22, 0.32), 0.10, 0.40)
	var hl_m := _mk_cmat(Color(1.0, 0.97, 0.78), 0.2, 0.0, true)
	hl_m.emission_enabled = true; hl_m.emission = Color(1.0, 0.94, 0.72); hl_m.emission_energy_multiplier = 1.8
	_tail_mat = _mk_cmat(Color(0.92, 0.14, 0.12), 0.2, 0.0, true)
	_tail_mat.emission_enabled = true; _tail_mat.emission = Color(0.95, 0.12, 0.10); _tail_mat.emission_energy_multiplier = 0.8

	if id == "hilux":
		_add_part(_chassis_pivot, Vector3(0.0, 0.78, 0.0), Vector3(1.90, 0.76, 4.80), white)
		_add_part(_chassis_pivot, Vector3(0.0, 0.80, 0.0), Vector3(1.93, 0.16, 4.72), stripe_r)
		_add_part(_chassis_pivot, Vector3(0.0, 1.48, -0.35), Vector3(1.76, 0.74, 2.05), white)
		_add_part(_chassis_pivot, Vector3(0.0, 1.50, -0.35), Vector3(1.80, 0.52, 1.72), glass)
		_add_part(_chassis_pivot, Vector3(0.0, 1.22, 1.38), Vector3(1.66, 0.14, 1.85), dark)
		_add_part(_chassis_pivot, Vector3(0.0, 0.68, -2.42), Vector3(1.72, 0.32, 0.12), chrome)
		_add_part(_chassis_pivot, Vector3(0.0, 0.62, 2.42), Vector3(1.86, 0.26, 0.12), chrome)
		_add_part(_chassis_pivot, Vector3(-0.66, 0.86, -2.43), Vector3(0.42, 0.22, 0.08), hl_m)
		_add_part(_chassis_pivot, Vector3(0.66, 0.86, -2.43), Vector3(0.42, 0.22, 0.08), hl_m)
		_add_part(_chassis_pivot, Vector3(-0.70, 0.88, 2.43), Vector3(0.36, 0.22, 0.08), _tail_mat)
		_add_part(_chassis_pivot, Vector3(0.70, 0.88, 2.43), Vector3(0.36, 0.22, 0.08), _tail_mat)
		_add_wheel(_chassis_pivot, Vector3(-0.96, 0.38, -1.52), 0.38, true)
		_add_wheel(_chassis_pivot, Vector3(0.96, 0.38, -1.52), 0.38, true)
		_add_wheel(_chassis_pivot, Vector3(-0.96, 0.38, 1.48), 0.38, false)
		_add_wheel(_chassis_pivot, Vector3(0.96, 0.38, 1.48), 0.38, false)
	elif id == "amjad":
		# Iconic Sudanese Amjad Minivan (أمجاد بيضاء بشريط أزرق وشنطة سقف!)
		_add_part(_chassis_pivot, Vector3(0.0, 1.05, 0.0), Vector3(1.68, 1.48, 3.85), white)
		_add_part(_chassis_pivot, Vector3(0.0, 0.92, 0.0), Vector3(1.72, 0.22, 3.88), stripe_b)
		_add_part(_chassis_pivot, Vector3(0.0, 1.38, -0.08), Vector3(1.71, 0.56, 3.30), glass)
		_add_part(_chassis_pivot, Vector3(0.0, 1.84, 0.22), Vector3(1.36, 0.12, 2.25), chrome)
		_add_part(_chassis_pivot, Vector3(-0.56, 0.72, -1.94), Vector3(0.38, 0.20, 0.08), hl_m)
		_add_part(_chassis_pivot, Vector3(0.56, 0.72, -1.94), Vector3(0.38, 0.20, 0.08), hl_m)
		_add_part(_chassis_pivot, Vector3(-0.62, 0.76, 1.94), Vector3(0.34, 0.22, 0.08), _tail_mat)
		_add_part(_chassis_pivot, Vector3(0.62, 0.76, 1.94), Vector3(0.34, 0.22, 0.08), _tail_mat)
		_add_wheel(_chassis_pivot, Vector3(-0.84, 0.34, -1.25), 0.34, true)
		_add_wheel(_chassis_pivot, Vector3(0.84, 0.34, -1.25), 0.34, true)
		_add_wheel(_chassis_pivot, Vector3(-0.84, 0.34, 1.25), 0.34, false)
		_add_wheel(_chassis_pivot, Vector3(0.84, 0.34, 1.25), 0.34, false)
	elif id == "hiace":
		_add_part(_chassis_pivot, Vector3(0.0, 1.22, 0.0), Vector3(1.94, 1.72, 4.95), white)
		_add_part(_chassis_pivot, Vector3(0.0, 1.06, 0.0), Vector3(1.98, 0.28, 4.98), stripe_g)
		_add_part(_chassis_pivot, Vector3(0.0, 1.62, -0.10), Vector3(1.97, 0.62, 4.35), glass)
		_add_part(_chassis_pivot, Vector3(0.0, 2.15, 0.35), Vector3(1.55, 0.14, 3.20), dark)
		_add_part(_chassis_pivot, Vector3(-0.66, 0.84, -2.49), Vector3(0.44, 0.24, 0.08), hl_m)
		_add_part(_chassis_pivot, Vector3(0.66, 0.84, -2.49), Vector3(0.44, 0.24, 0.08), hl_m)
		_add_part(_chassis_pivot, Vector3(0.0, 0.88, 2.49), Vector3(1.78, 0.24, 0.08), _tail_mat)
		_add_wheel(_chassis_pivot, Vector3(-0.98, 0.38, -1.55), 0.38, true)
		_add_wheel(_chassis_pivot, Vector3(0.98, 0.38, -1.55), 0.38, true)
		_add_wheel(_chassis_pivot, Vector3(-0.98, 0.38, 1.55), 0.38, false)
		_add_wheel(_chassis_pivot, Vector3(0.98, 0.38, 1.55), 0.38, false)
	else:
		_add_part(_chassis_pivot, Vector3(0.0, 0.68, 0.0), Vector3(1.38, 0.80, 2.40), yellow)
		_add_part(_chassis_pivot, Vector3(0.0, 1.44, 0.16), Vector3(1.36, 0.82, 1.98), dark)
		_add_part(_chassis_pivot, Vector3(0.0, 1.32, -0.92), Vector3(1.24, 0.56, 0.14), glass)
		_add_part(_chassis_pivot, Vector3(0.0, 0.70, -1.21), Vector3(0.46, 0.22, 0.08), hl_m)
		_add_part(_chassis_pivot, Vector3(0.0, 0.70, 1.21), Vector3(1.10, 0.18, 0.08), _tail_mat)
		_add_wheel(_chassis_pivot, Vector3(0.0, 0.28, -0.98), 0.28, true)
		_add_wheel(_chassis_pivot, Vector3(-0.68, 0.28, 0.84), 0.28, false)
		_add_wheel(_chassis_pivot, Vector3(0.68, 0.28, 0.84), 0.28, false)

func _physics_process(delta: float) -> void:
	var dt := minf(delta, 0.05)
	if _fuel_cooldown > 0.0:
		_fuel_cooldown -= dt

	if not is_player_driving:
		# Smoothly decelerate parked car to a complete halt
		if absf(speed) > 0.05:
			speed = move_toward(speed, 0.0, 16.0 * dt)
			var fwd_p := Vector3(-sin(heading), 0.0, -cos(heading))
			position.x += fwd_p.x * speed * dt
			position.z += fwd_p.z * speed * dt
		if _engine_sfx and _engine_sfx.playing:
			_engine_sfx.pitch_scale = lerpf(_engine_sfx.pitch_scale, 0.72, dt * 4.0)
		return

	var thr := touch_throttle
	var brk := touch_brake
	var str_in := touch_steer
	var drift := touch_drift
	var use_nitro := touch_nitro

	if Input.is_key_pressed(KEY_W) or Input.is_key_pressed(KEY_UP): thr = 1.0
	if Input.is_key_pressed(KEY_S) or Input.is_key_pressed(KEY_DOWN): brk = 1.0
	if Input.is_key_pressed(KEY_A) or Input.is_key_pressed(KEY_LEFT): str_in = 1.0
	if Input.is_key_pressed(KEY_D) or Input.is_key_pressed(KEY_RIGHT): str_in = -1.0
	if Input.is_key_pressed(KEY_SPACE): drift = true
	if Input.is_key_pressed(KEY_SHIFT): use_nitro = true
	if Input.is_key_pressed(KEY_H): play_horn()

	var gp_x := Input.get_joy_axis(0, JOY_AXIS_LEFT_X)
	if absf(gp_x) > 0.14: str_in = clampf(-gp_x, -1.0, 1.0)
	var gp_r2 := Input.get_joy_axis(0, JOY_AXIS_TRIGGER_RIGHT)
	if gp_r2 > 0.12: thr = maxf(thr, gp_r2)
	var gp_l2 := Input.get_joy_axis(0, JOY_AXIS_TRIGGER_LEFT)
	if gp_l2 > 0.12: brk = maxf(brk, gp_l2)

	var spec: Dictionary = vehicle_specs[vehicle_index]
	var max_spd := float(spec["max_spd"]) * (1.24 if upg_turbo else 1.0)
	var accel := float(spec["accel"]) * (1.28 if upg_turbo else 1.0)
	var turn_rate := float(spec["turn"])

	var nitro_active := use_nitro and nitro > 4.0 and thr > 0.2
	if nitro_active:
		max_spd *= 1.38; accel *= 1.65
		nitro = maxf(0.0, nitro - (15.0 if upg_nitro2x else 28.0) * dt)
	else:
		nitro = minf(100.0, nitro + (16.0 if upg_nitro2x else 10.0) * dt)

	if thr > 0.05:
		speed += accel * thr * dt
	elif brk > 0.05:
		if speed > 0.8: speed = maxf(0.0, speed - accel * 2.1 * brk * dt)
		else: speed -= accel * 0.72 * brk * dt
	else:
		speed = move_toward(speed, 0.0, 8.5 * dt)

	var is_drifting := drift and absf(speed) > 6.5 and absf(steer_angle) > 0.25
	if drift and absf(speed) > 4.0:
		speed = move_toward(speed, 0.0, 6.2 * dt)
		turn_rate *= 1.35

	speed = clampf(speed, -12.0, max_spd)
	steer_angle = lerpf(steer_angle, str_in, minf(1.0, dt * 10.0))

	if absf(speed) > 0.25:
		var spd_factor := clampf(absf(speed) / 7.5, 0.25, 1.0)
		var dir_sign := 1.0 if speed >= 0.0 else -1.0
		heading += steer_angle * turn_rate * spd_factor * dir_sign * dt

	var fwd := Vector3(-sin(heading), 0.0, -cos(heading))
	var nx := position.x + fwd.x * speed * dt
	var nz := position.z + fwd.z * speed * dt

	if world:
		var res := world.resolve_horizontal(nx, nz, float(spec["half_w"]) + 0.35)
		nx = float(res["x"]); nz = float(res["z"])
		if bool(res["hit"]): speed *= 0.62
		if _fuel_cooldown <= 0.0:
			var st := world.check_fuel_station(nx, nz)
			if st != "":
				_fuel_cooldown = 12.0; fuel = 100.0; nitro = 100.0
				fuel_station_visited.emit(st)

	position.x = nx; position.z = nz; position.y = 0.14
	rotation.y = heading

	# Drift & Nitro Smoke Particles + Tire Screech SFX + Bright Brake Lights!
	var emit_smoke := is_drifting or nitro_active
	if _smoke_l: _smoke_l.emitting = emit_smoke
	if _smoke_r: _smoke_r.emitting = emit_smoke
	if _drift_sfx:
		if is_drifting and not _drift_sfx.playing: _drift_sfx.play()
		elif not is_drifting and _drift_sfx.playing: _drift_sfx.stop()
	if _tail_mat:
		_tail_mat.emission_energy_multiplier = 2.8 if (brk > 0.1 or drift) else 0.75

	var want_roll := -steer_angle * clampf(absf(speed) / 22.0, 0.0, 1.0) * (0.12 if drift else 0.065)
	var want_pitch := (0.045 if (thr > 0.1 and speed > 0.0) else (-0.06 if (brk > 0.1 and speed > 1.0) else 0.0))
	_chassis_pivot.rotation.z = lerpf(_chassis_pivot.rotation.z, want_roll, minf(1.0, dt * 8.0))
	_chassis_pivot.rotation.x = lerpf(_chassis_pivot.rotation.x, want_pitch, minf(1.0, dt * 8.0))
	for fw in _front_wheels: fw.rotation.y = steer_angle * 0.48
	for wh in _all_wheels: wh.rotate_x(-speed * dt * 2.5)

	if _engine_sfx and _engine_sfx.playing:
		_engine_sfx.pitch_scale = lerpf(_engine_sfx.pitch_scale, 0.78 + absf(speed) * 0.042 + (0.22 if nitro_active else 0.0), dt * 6.0)

	_update_camera(dt, fwd, nitro_active)

func _update_camera(dt: float, fwd: Vector3, nitro_active: bool) -> void:
	if not camera: return
	var want_pos: Vector3
	var want_look: Vector3
	var want_fov := 70.0

	if cam_mode == CamMode.CHASE:
		var dist := 9.2 + clampf(absf(speed) * 0.08, 0.0, 2.8)
		want_pos = position - fwd * dist + Vector3(0.0, 3.85, 0.0)
		want_look = position + fwd * 8.5 + Vector3(0.0, 1.45, 0.0)
		want_fov = 78.0 if nitro_active else (68.0 + clampf(absf(speed) * 0.22, 0.0, 8.0))
	elif cam_mode == CamMode.HOOD:
		want_pos = position + fwd * 0.45 + Vector3(0.0, 1.72, 0.0)
		want_look = position + fwd * 22.0 + Vector3(0.0, 1.45, 0.0)
		want_fov = 76.0
	else:
		_drone_angle += dt * 0.35
		want_pos = position + Vector3(cos(_drone_angle) * 24.0, 13.5, sin(_drone_angle) * 24.0)
		want_look = position + Vector3(0.0, 1.8, 0.0)
		want_fov = 62.0

	var k := 1.0 if cam_mode == CamMode.HOOD else minf(1.0, dt * 8.5)
	_cam_pos_smooth = _cam_pos_smooth.lerp(want_pos, k)
	_cam_look_smooth = _cam_look_smooth.lerp(want_look, minf(1.0, dt * 11.0))
	camera.global_position = _cam_pos_smooth
	camera.look_at(_cam_look_smooth, Vector3.UP)
	camera.fov = lerpf(camera.fov, want_fov, minf(1.0, dt * 6.0))
