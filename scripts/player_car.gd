extends Node3D
class_name PlayerCar

# ==================== NATIVE GODOT 4.3 SUDANESE VEHICLE CONTROLLER (PHASE 7) ====================
# - Real 3D .glb vehicles (Zombie Pickup, Khartoum Taxi, Nagoya Bus, Tuned TukTuk)
# - Custom 3D Cockpit Interiors for every vehicle (Gauges, Rosary, Stereo, Taxi Meter, CB Radio, Bus Switches)
# - Live 2-Bone Analytical IK Driver (player.glb / Soldier) gripping steering wheel & handlebar
# - Real Hand-to-Horn Press Animation + Vehicle-Specific Horn Audio + Free-Look Cabin Camera

signal fuel_station_visited(station_name: String)
signal horn_honked()

enum CamMode { CHASE = 0, HOOD = 1, DRONE = 2 }

var world: KhartoumWorld
var camera: Camera3D
var is_player_driving: bool = true

var vehicle_index: int = 0
var vehicle_specs := [
	{"id": "hilux",  "name": "بوكس النجاة (هايلكس)",         "max_spd": 42.0, "accel": 25.0, "turn": 3.05, "half_w": 1.08, "half_l": 2.45, "glb": "res://models/hilux.glb"},
	{"id": "amjad",  "name": "تاكسي الخرطوم",                "max_spd": 38.0, "accel": 23.0, "turn": 3.20, "half_w": 0.96, "half_l": 2.40, "glb": "res://models/amjad.glb"},
	{"id": "hiace",  "name": "باص الخرطوم (ناغويا)",         "max_spd": 34.0, "accel": 19.5, "turn": 2.65, "half_w": 1.12, "half_l": 3.30, "glb": "res://models/hiace.glb"},
	{"id": "raksha", "name": "ركشة سودانية معدّلة (TukTuk)", "max_spd": 32.0, "accel": 28.0, "turn": 3.75, "half_w": 0.76, "half_l": 1.35, "glb": "res://models/raksha.glb"}
]

var speed: float = 0.0
var steer_angle: float = 0.0
var heading: float = 0.0
var nitro: float = 100.0
var fuel: float = 100.0
var current_gear: int = 1
var rpm_norm: float = 0.15
var upg_turbo: bool = false
var upg_nitro2x: bool = false
var upg_gold: bool = false
var cam_mode: int = CamMode.CHASE
var _drone_angle: float = 0.0
var _fuel_cooldown: float = 0.0
var _prev_gear: int = 1
var _was_nitro: bool = false
var _was_honking: bool = false
var _horn_pulse_timer: float = 0.0

var touch_throttle: float = 0.0
var touch_brake: float = 0.0
var touch_steer: float = 0.0
var touch_drift: bool = false
var touch_nitro: bool = false
var touch_horn: bool = false
var cabin_look_yaw: float = 0.0
var cabin_look_pitch: float = 0.0

var _chassis_pivot: Node3D
var _front_wheels: Array[Node3D] = []
var _all_wheels: Array[Node3D] = []
var _tail_mat: StandardMaterial3D
var _headlights: SpotLight3D
var _smoke_l: CPUParticles3D
var _smoke_r: CPUParticles3D
var _engine_sfx: AudioStreamPlayer
var _rev_sfx: AudioStreamPlayer
var _turbo_sfx: AudioStreamPlayer
var _horn_sfx: AudioStreamPlayer
var _drift_sfx: AudioStreamPlayer
var _door_sfx: AudioStreamPlayer
var _cam_pos_smooth: Vector3 = Vector3.ZERO
var _cam_look_smooth: Vector3 = Vector3.ZERO

# Phase 7: 3D Interior + Driver IK
var _interior_rig: Dictionary = {}
var _active_cfg: Dictionary = {}
var _driver_ik: DriverIKController
var _driver_node: Node3D
var _exterior_model: Node3D

func setup(w: KhartoumWorld, cam: Camera3D) -> void:
	world = w
	camera = cam
	_chassis_pivot = Node3D.new()
	add_child(_chassis_pivot)

	_driver_ik = DriverIKController.new()
	add_child(_driver_ik)

	_headlights = SpotLight3D.new()
	_headlights.light_color = Color(1.0, 0.96, 0.84)
	_headlights.light_energy = 0.0
	_headlights.spot_range = 46.0
	_headlights.spot_angle = 46.0
	_headlights.position = Vector3(0.0, 1.05, -2.2)
	add_child(_headlights)

	_smoke_l = _create_smoke_emitter(Vector3(-0.92, 0.25, 1.55))
	_smoke_r = _create_smoke_emitter(Vector3(0.92, 0.25, 1.55))
	add_child(_smoke_l)
	add_child(_smoke_r)

	_engine_sfx = _mk_sfx("res://audio/engine_loop.wav", -10.0, true)
	_rev_sfx = _mk_sfx("res://audio/engine_rev.wav", -30.0, true)
	_turbo_sfx = _mk_sfx("res://audio/turbo_whoosh.wav", -6.0, false)
	_horn_sfx = _mk_sfx("res://audio/horn.wav", -8.0, false)
	_drift_sfx = _mk_sfx("res://audio/drift.wav", -8.0, true)
	_door_sfx = _mk_sfx("res://audio/door.wav", -4.0, false)

	_rebuild_vehicle_mesh()
	teleport_to(world.safe_house_pos + Vector3(-4.0, 0.0, 1.0), PI * 0.5)

func _mk_sfx(path: String, vol_db: float, looping: bool) -> AudioStreamPlayer:
	if not ResourceLoader.exists(path):
		return null
	var p := AudioStreamPlayer.new()
	var s: Resource = load(path)
	if looping and s is AudioStreamWAV:
		(s as AudioStreamWAV).loop_mode = AudioStreamWAV.LOOP_FORWARD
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
	var changed := (driving != is_player_driving)
	is_player_driving = driving
	if _driver_node != null and is_instance_valid(_driver_node):
		_driver_node.visible = driving
	if changed and _door_sfx:
		_door_sfx.play()
	if not driving:
		touch_throttle = 0.0; touch_brake = 0.0; touch_steer = 0.0; touch_drift = false; touch_nitro = false; touch_horn = false
		_horn_pulse_timer = 0.0
		if _driver_ik: _driver_ik.stop_horn_audio()
		if _smoke_l: _smoke_l.emitting = false
		if _smoke_r: _smoke_r.emitting = false
		if _drift_sfx and _drift_sfx.playing: _drift_sfx.stop()
		if _engine_sfx and _engine_sfx.playing: _engine_sfx.stop()
		if _rev_sfx and _rev_sfx.playing: _rev_sfx.stop()
		if camera: camera.near = 0.35
	else:
		if _engine_sfx and not _engine_sfx.playing:
			_engine_sfx.volume_db = -10.0
			_engine_sfx.play()
		if _rev_sfx and not _rev_sfx.playing:
			_rev_sfx.volume_db = -28.0
			_rev_sfx.play()
		var fwd := Vector3(-sin(heading), 0.0, -cos(heading))
		_cam_pos_smooth = position - fwd * 9.0 + Vector3(0.0, 3.8, 0.0)
		_cam_look_smooth = position + fwd * 8.0 + Vector3(0.0, 1.4, 0.0)

func add_cabin_look_delta(dx: float, dy: float) -> void:
	if cam_mode != CamMode.HOOD:
		return
	cabin_look_yaw = clampf(cabin_look_yaw - dx * 0.0045, -1.05, 1.05)
	cabin_look_pitch = clampf(cabin_look_pitch - dy * 0.0038, -0.40, 0.35)

func get_exit_position() -> Vector3:
	var left_dir := Vector3(-cos(heading), 0.0, sin(heading))
	var right_dir := -left_dir
	var back_dir := Vector3(sin(heading), 0.0, cos(heading))
	var candidates := [
		position + left_dir * 2.5,
		position + right_dir * 2.5,
		position + back_dir * 3.4,
		position - back_dir * 3.4
	]
	if not world:
		return candidates[0]
	for cand in candidates:
		var res := world.resolve_horizontal(cand.x, cand.z, 0.55)
		if not bool(res["hit"]):
			return Vector3(float(res["x"]), 0.0, float(res["z"]))
	var fallback := world.resolve_horizontal(candidates[0].x, candidates[0].z, 0.55)
	return Vector3(float(fallback["x"]), 0.0, float(fallback["z"]))

func get_vehicle_name() -> String:
	return str(vehicle_specs[vehicle_index]["name"])

func get_speed_kmh() -> int:
	return int(round(absf(speed) * 3.6))

func get_gear_label() -> String:
	if speed < -0.5: return "R"
	if absf(speed) < 0.4: return "N"
	return str(current_gear)

func cycle_vehicle() -> String:
	vehicle_index = (vehicle_index + 1) % vehicle_specs.size()
	cabin_look_yaw = 0.0
	cabin_look_pitch = 0.0
	_rebuild_vehicle_mesh()
	return get_vehicle_name()

func cycle_camera() -> String:
	cam_mode = (cam_mode + 1) % 3
	cabin_look_yaw = 0.0
	cabin_look_pitch = 0.0
	if _driver_ik != null:
		_driver_ik.set_first_person(cam_mode == CamMode.HOOD)
	_sync_hood_glass_visibility()
	if cam_mode == CamMode.CHASE: return "كاميرا: خلف السيارة"
	if cam_mode == CamMode.HOOD: return "كاميرا: منظور داخلي (كابينة 3D)"
	return "كاميرا: درون سينمائي"

func set_night_lights(is_night: bool) -> void:
	if _headlights:
		_headlights.light_energy = 6.0 if is_night else 0.0
	if _interior_rig.has("cabin_light") and _interior_rig["cabin_light"] != null:
		(_interior_rig["cabin_light"] as OmniLight3D).light_energy = 0.85 if is_night else 0.35

func apply_upgrades(turbo: bool, nitro2x: bool, gold_paint: bool) -> void:
	var rebuild := (gold_paint != upg_gold)
	upg_turbo = turbo
	upg_nitro2x = nitro2x
	upg_gold = gold_paint
	if rebuild:
		_rebuild_vehicle_mesh()

func play_horn() -> void:
	# Triggered by single-tap or keyboard; pulses the hand-to-horn IK animation smoothly!
	_horn_pulse_timer = maxf(_horn_pulse_timer, 0.38)
	horn_honked.emit()

func teleport_to(pos: Vector3, yaw: float) -> void:
	position = Vector3(pos.x, 0.06, pos.z)
	heading = yaw
	rotation.y = heading
	speed = 0.0; steer_angle = 0.0; current_gear = 1; _prev_gear = 1
	var fwd := Vector3(-sin(heading), 0.0, -cos(heading))
	_cam_pos_smooth = position - fwd * 9.5 + Vector3(0.0, 4.2, 0.0)
	_cam_look_smooth = position + fwd * 6.0 + Vector3(0.0, 1.4, 0.0)
	if world:
		world.update_streaming(position, true)

func _rebuild_vehicle_mesh() -> void:
	for c in _chassis_pivot.get_children():
		c.queue_free()
	_front_wheels.clear(); _all_wheels.clear()
	_tail_mat = null
	_interior_rig.clear()
	_driver_node = null
	_exterior_model = null

	var spec: Dictionary = vehicle_specs[vehicle_index]
	var vid := str(spec["id"])
	_active_cfg = VehicleInteriorBuilder.CONFIGS[vid]

	var existing_steering: Node3D = null
	var glb_path := str(_active_cfg["glb"])

	if ResourceLoader.exists(glb_path):
		var packed := load(glb_path) as PackedScene
		if packed != null:
			var model_pivot := Node3D.new()
			model_pivot.name = "ModelPivot_" + vid
			model_pivot.scale = Vector3.ONE * float(_active_cfg["scale"])
			model_pivot.rotation.y = float(_active_cfg["model_rot_y"])
			var inst := packed.instantiate() as Node3D
			inst.position = _active_cfg["model_offset"]
			model_pivot.add_child(inst)
			_chassis_pivot.add_child(model_pivot)
			_exterior_model = model_pivot

			# Bind native steering wheel node if present (e.g., steering_5 in Taxi 1)
			var steer_node_name := str(_active_cfg["existing_steering_node"])
			if steer_node_name != "":
				existing_steering = inst.find_child(steer_node_name, true, false) as Node3D

			# Bind separated wheels if present (Taxi 1)
			var w_names: Array = _active_cfg["wheel_nodes"]
			for wn in w_names:
				var wobj := inst.find_child(str(wn), true, false) as Node3D
				if wobj != null:
					_all_wheels.append(wobj)
					if str(wn).begins_with("wf"):
						_front_wheels.append(wobj)
	else:
		# High-detail Tuned TukTuk exterior (with burnt-out sports exhaust!) used when raksha.glb isn't exported yet
		var tt := VehicleInteriorBuilder.build_tuned_tuktuk_exterior(_chassis_pivot, upg_gold)
		_front_wheels.assign(tt["front_wheels"])
		_all_wheels.assign(tt["all_wheels"])
		_tail_mat = tt["tail_mat"] as StandardMaterial3D

	# Attach custom 3D interior cockpit (gauges, rosary, steering/handlebar, horn pad, vehicle gadgets)
	_interior_rig = VehicleInteriorBuilder.build_interior(_active_cfg, existing_steering)
	_chassis_pivot.add_child(_interior_rig["root"])

	# Seat real Soldier 3D character inside the cockpit for IK steering & horn hand animation!
	if ResourceLoader.exists("res://models/player.glb"):
		var p_packed := load("res://models/player.glb") as PackedScene
		if p_packed != null:
			_driver_node = p_packed.instantiate() as Node3D
			_driver_node.name = "CockpitDriverSoldier"
			_driver_node.scale = Vector3.ONE * 0.0092
			_driver_node.position = _active_cfg["seat_pos"]
			_driver_node.rotation.y = PI
			_driver_node.visible = is_player_driving
			_chassis_pivot.add_child(_driver_node)
			if _driver_ik != null:
				_driver_ik.setup(_driver_node)
				_driver_ik.set_first_person(cam_mode == CamMode.HOOD)
	_sync_hood_glass_visibility()

func _sync_hood_glass_visibility() -> void:
	var is_hood := (cam_mode == CamMode.HOOD)
	var vid := str(vehicle_specs[vehicle_index]["id"])
	var hide_opaque_shell := is_hood and (vid == "hilux" or vid == "hiace")
	if _exterior_model != null and is_instance_valid(_exterior_model):
		_exterior_model.visible = not hide_opaque_shell
	if _interior_rig.has("cabin_glass_root") and _interior_rig["cabin_glass_root"] != null:
		(_interior_rig["cabin_glass_root"] as Node3D).visible = hide_opaque_shell

func _physics_process(delta: float) -> void:
	var dt := minf(delta, 0.05)
	if _fuel_cooldown > 0.0:
		_fuel_cooldown -= dt
	if _horn_pulse_timer > 0.0:
		_horn_pulse_timer = maxf(0.0, _horn_pulse_timer - dt)

	if not is_player_driving:
		if absf(speed) > 0.05:
			speed = move_toward(speed, 0.0, 18.0 * dt)
			var fwd_p := Vector3(-sin(heading), 0.0, -cos(heading))
			position.x += fwd_p.x * speed * dt
			position.z += fwd_p.z * speed * dt
		return

	var thr := touch_throttle
	var brk := touch_brake
	var str_in := touch_steer
	var drift := touch_drift
	var use_nitro := touch_nitro
	var is_honking := touch_horn or (_horn_pulse_timer > 0.0) or Input.is_key_pressed(KEY_H)

	if Input.is_key_pressed(KEY_W) or Input.is_key_pressed(KEY_UP): thr = 1.0
	if Input.is_key_pressed(KEY_S) or Input.is_key_pressed(KEY_DOWN): brk = 1.0
	if Input.is_key_pressed(KEY_A) or Input.is_key_pressed(KEY_LEFT): str_in = 1.0
	if Input.is_key_pressed(KEY_D) or Input.is_key_pressed(KEY_RIGHT): str_in = -1.0
	if Input.is_key_pressed(KEY_SPACE): drift = true
	if Input.is_key_pressed(KEY_SHIFT): use_nitro = true

	var gp_x := Input.get_joy_axis(0, JOY_AXIS_LEFT_X)
	if absf(gp_x) > 0.14: str_in = clampf(-gp_x, -1.0, 1.0)
	var gp_r2 := Input.get_joy_axis(0, JOY_AXIS_TRIGGER_RIGHT)
	if gp_r2 > 0.12: thr = maxf(thr, gp_r2)
	var gp_l2 := Input.get_joy_axis(0, JOY_AXIS_TRIGGER_LEFT)
	if gp_l2 > 0.12: brk = maxf(brk, gp_l2)

	if is_honking and not _was_honking:
		horn_honked.emit()
	_was_honking = is_honking

	var spec: Dictionary = vehicle_specs[vehicle_index]
	var max_spd := float(spec["max_spd"]) * (1.24 if upg_turbo else 1.0)
	var accel := float(spec["accel"]) * (1.28 if upg_turbo else 1.0)
	var turn_rate := float(spec["turn"])

	var nitro_active := use_nitro and nitro > 4.0 and thr > 0.15
	if nitro_active and not _was_nitro and _turbo_sfx:
		_turbo_sfx.pitch_scale = 1.12
		_turbo_sfx.play()
	_was_nitro = nitro_active

	if nitro_active:
		max_spd *= 1.38; accel *= 1.75
		nitro = maxf(0.0, nitro - (15.0 if upg_nitro2x else 28.0) * dt)
	else:
		nitro = minf(100.0, nitro + (16.0 if upg_nitro2x else 10.0) * dt)

	if thr > 0.05:
		speed += accel * thr * dt
	elif brk > 0.05:
		if speed > 0.8: speed = maxf(0.0, speed - accel * 2.4 * brk * dt)
		else: speed -= accel * 0.85 * brk * dt
	else:
		speed = move_toward(speed, 0.0, 9.5 * dt)

	var is_drifting := drift and absf(speed) > 6.0 and absf(steer_angle) > 0.20
	if drift and absf(speed) > 4.0:
		speed = move_toward(speed, 0.0, 5.8 * dt)
		turn_rate *= 1.38

	speed = clampf(speed, -14.0, max_spd)
	var steer_lerp := 20.0 if absf(str_in) > 0.05 else 15.0
	steer_angle = lerpf(steer_angle, str_in, minf(1.0, dt * steer_lerp))

	if absf(speed) > 0.18:
		var spd_factor := clampf(absf(speed) / 4.5, 0.48, 1.0)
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

	position.x = nx; position.z = nz; position.y = 0.06
	rotation.y = heading

	var spd_ratio := clampf(absf(speed) / maxf(1.0, max_spd), 0.0, 1.0)
	current_gear = clampi(int(floor(spd_ratio * 4.8)) + 1, 1, 5)
	if current_gear > _prev_gear and thr > 0.2 and _turbo_sfx and upg_turbo:
		_turbo_sfx.pitch_scale = randf_range(0.92, 1.08)
		_turbo_sfx.play()
	_prev_gear = current_gear

	var gear_span := 1.0 / 5.0
	var gear_prog := clampf((spd_ratio - float(current_gear - 1) * gear_span) / gear_span, 0.0, 1.0)
	var target_rpm := clampf(0.16 + gear_prog * 0.72 + thr * 0.22 + (0.18 if nitro_active else 0.0), 0.14, 1.05)
	rpm_norm = lerpf(rpm_norm, target_rpm, minf(1.0, dt * 11.0))

	if _engine_sfx and _engine_sfx.playing:
		var base_pitch := 0.85 if vehicle_index != 3 else 1.25
		_engine_sfx.pitch_scale = lerpf(_engine_sfx.pitch_scale, base_pitch + rpm_norm * 0.95, minf(1.0, dt * 10.0))
		var target_eng_db := -5.0 if thr > 0.1 else -11.5
		_engine_sfx.volume_db = lerpf(_engine_sfx.volume_db, target_eng_db, minf(1.0, dt * 9.0))
	if _rev_sfx and _rev_sfx.playing:
		var rev_pitch := (0.78 if vehicle_index != 3 else 1.15) + rpm_norm * 1.12 + (0.20 if nitro_active else 0.0)
		_rev_sfx.pitch_scale = lerpf(_rev_sfx.pitch_scale, rev_pitch, minf(1.0, dt * 12.0))
		var target_rev_db := (-2.0 if nitro_active else -4.5) if thr > 0.1 else -28.0
		_rev_sfx.volume_db = lerpf(_rev_sfx.volume_db, target_rev_db, minf(1.0, dt * 11.0))

	var emit_smoke := is_drifting or nitro_active
	if _smoke_l: _smoke_l.emitting = emit_smoke
	if _smoke_r: _smoke_r.emitting = emit_smoke
	if _drift_sfx:
		if is_drifting and not _drift_sfx.playing: _drift_sfx.play()
		elif not is_drifting and _drift_sfx.playing: _drift_sfx.stop()
	if _tail_mat:
		_tail_mat.emission_energy_multiplier = 2.8 if (brk > 0.1 or drift) else 0.75

	var want_roll := -steer_angle * clampf(absf(speed) / 20.0, 0.0, 1.0) * (0.12 if drift else 0.068)
	var want_pitch := (0.048 if (thr > 0.1 and speed > 0.0) else (-0.062 if (brk > 0.1 and speed > 1.0) else 0.0))
	_chassis_pivot.rotation.z = lerpf(_chassis_pivot.rotation.z, want_roll, minf(1.0, dt * 9.0))
	_chassis_pivot.rotation.x = lerpf(_chassis_pivot.rotation.x, want_pitch, minf(1.0, dt * 9.0))

	for fw in _front_wheels:
		if is_instance_valid(fw): fw.rotation.y = steer_angle * 0.48
	for wh in _all_wheels:
		if is_instance_valid(wh): wh.rotate_x(-speed * dt * 2.5)

	# Update 3D Cockpit Interior + Soldier 2-Bone IK Hands + Horn Animation
	if _driver_ik != null and not _interior_rig.is_empty():
		_driver_ik.set_first_person(cam_mode == CamMode.HOOD)
		_driver_ik.update_driver(dt, _interior_rig, _active_cfg, steer_angle, absf(speed) * 3.6, rpm_norm, thr, is_honking)

	# Smoothly recenter cabin look-around when driving forward
	if absf(speed) > 2.0:
		cabin_look_yaw = lerpf(cabin_look_yaw, 0.0, minf(1.0, dt * 1.4))
		cabin_look_pitch = lerpf(cabin_look_pitch, 0.0, minf(1.0, dt * 1.4))

	_update_camera(dt, fwd, nitro_active)

func _update_camera(dt: float, fwd: Vector3, nitro_active: bool) -> void:
	if not camera:
		return

	if cam_mode == CamMode.HOOD:
		# True 3D First-Person Cockpit Camera (sees 3D dashboard, steering wheel/handlebar, Soldier hands & road!)
		camera.near = 0.03
		var cam_local: Vector3 = _active_cfg.get("cam_pos", Vector3(-0.35, 1.30, 0.15))
		var eye_world := _chassis_pivot.to_global(cam_local)
		camera.global_position = eye_world

		var base_basis := _chassis_pivot.global_transform.basis
		var look_basis := base_basis * Basis(Vector3.UP, cabin_look_yaw) * Basis(Vector3.RIGHT, cabin_look_pitch) * Basis(Vector3.BACK, steer_angle * 0.035)
		camera.global_transform.basis = look_basis.orthonormalized()
		camera.fov = lerpf(camera.fov, 82.0 if nitro_active else 76.0, minf(1.0, dt * 7.0))
		return

	camera.near = 0.35
	var want_pos: Vector3
	var want_look: Vector3
	var want_fov := 70.0

	if cam_mode == CamMode.CHASE:
		var dist := (11.5 if vehicle_index == 2 else 9.2) + clampf(absf(speed) * 0.08, 0.0, 2.8)
		want_pos = position - fwd * dist + Vector3(0.0, 4.1 if vehicle_index == 2 else 3.85, 0.0)
		want_look = position + fwd * 8.5 + Vector3(0.0, 1.45, 0.0)
		want_fov = 79.0 if nitro_active else (68.0 + clampf(absf(speed) * 0.22, 0.0, 8.5))
	else:
		_drone_angle += dt * 0.35
		want_pos = position + Vector3(cos(_drone_angle) * 24.0, 13.5, sin(_drone_angle) * 24.0)
		want_look = position + Vector3(0.0, 1.8, 0.0)
		want_fov = 62.0

	_cam_pos_smooth = _cam_pos_smooth.lerp(want_pos, minf(1.0, dt * 9.5))
	_cam_look_smooth = _cam_look_smooth.lerp(want_look, minf(1.0, dt * 12.0))
	camera.global_position = _cam_pos_smooth
	camera.look_at(_cam_look_smooth, Vector3.UP)
	camera.fov = lerpf(camera.fov, want_fov, minf(1.0, dt * 6.0))
