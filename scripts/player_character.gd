extends Node3D
class_name PlayerCharacter

# ==================== NATIVE GODOT 4.3 ON-FOOT SUDANESE CHARACTER CONTROLLER ====================
# - Walk, Sprint, Jump anywhere in Khartoum, inside Souq Al-Arabi, bridges & your Safe House!
# - 3 Switchable Sudanese Outfits (Jalabiya + Emama, Khartoum Casual, Midnight Tactical)
# - Automatic .glb drop-in support (res://models/player.glb)
# - Smooth 3rd-person orbiting camera (Touch Drag Look + Mouse + Gamepad Right Stick)

var world: KhartoumWorld
var camera: Camera3D
var active: bool = false

var outfit_index: int = 0
var outfit_names := ["جلابية وعمة سودانية", "كاجوال الخرطوم", "زي تكتيكي ليلي"]

var cam_yaw: float = 0.0
var cam_pitch: float = -0.22
var char_yaw: float = 0.0
var vel_y: float = 0.0
var on_ground: bool = true
var anim_phase: float = 0.0
var _step_t: float = 0.0

# Touch inputs pushed from GameHUD
var touch_move: Vector2 = Vector2.ZERO # x = right, y = forward (+1 up)
var touch_sprint: bool = false
var touch_jump: bool = false

var _rig: Node3D
var _arm_l: Node3D
var _arm_r: Node3D
var _leg_l: Node3D
var _leg_r: Node3D
var weapon_mount: Node3D
var aiming_timer: float = 0.0
var _step_sfx: AudioStreamPlayer
var _cam_smooth: Vector3 = Vector3.ZERO

func setup(w: KhartoumWorld, cam: Camera3D) -> void:
	world = w
	camera = cam
	_rig = Node3D.new()
	add_child(_rig)

	_step_sfx = AudioStreamPlayer.new()
	if ResourceLoader.exists("res://audio/footstep.wav"):
		_step_sfx.stream = load("res://audio/footstep.wav")
		_step_sfx.volume_db = -12.0
		add_child(_step_sfx)

	_rebuild_outfit()
	visible = false

func activate_at(pos: Vector3, yaw: float) -> void:
	position = Vector3(pos.x, 0.06, pos.z)
	cam_yaw = yaw
	char_yaw = yaw
	cam_pitch = -0.22
	vel_y = 0.0
	on_ground = true
	active = true
	visible = true
	var back := Vector3(sin(cam_yaw), 0.0, cos(cam_yaw))
	_cam_smooth = position + back * 4.2 + Vector3(0.0, 2.2, 0.0)

func deactivate() -> void:
	active = false
	visible = false
	touch_move = Vector2.ZERO
	touch_sprint = false
	touch_jump = false

func cycle_outfit() -> String:
	outfit_index = (outfit_index + 1) % outfit_names.size()
	_rebuild_outfit()
	return outfit_names[outfit_index]

func add_look_delta(dx: float, dy: float) -> void:
	cam_yaw -= dx * 0.0055
	cam_pitch = clampf(cam_pitch - dy * 0.0045, -0.78, 0.42)

func _mk_m(c: Color, rough := 0.85) -> StandardMaterial3D:
	var m := StandardMaterial3D.new()
	m.albedo_color = c
	m.roughness = rough
	return m

func _add_b(p: Node3D, pos: Vector3, sz: Vector3, mat: Material) -> MeshInstance3D:
	var bm := BoxMesh.new(); bm.size = sz
	var mi := MeshInstance3D.new(); mi.mesh = bm; mi.material_override = mat; mi.position = pos
	p.add_child(mi)
	return mi

func _add_c(p: Node3D, pos: Vector3, r1: float, r2: float, h: float, mat: Material, segs := 10) -> MeshInstance3D:
	var cm := CylinderMesh.new(); cm.top_radius = r1; cm.bottom_radius = r2; cm.height = h; cm.radial_segments = segs
	var mi := MeshInstance3D.new(); mi.mesh = cm; mi.material_override = mat; mi.position = pos
	p.add_child(mi)
	return mi

func _rebuild_outfit() -> void:
	for c in _rig.get_children():
		c.queue_free()
	_arm_l = null; _arm_r = null; _leg_l = null; _leg_r = null

	if ResourceLoader.exists("res://models/player.glb"):
		var packed := load("res://models/player.glb") as PackedScene
		if packed:
			_rig.add_child(packed.instantiate())
			return

	var skin := _mk_m(Color(0.36, 0.22, 0.13), 0.78)
	var hair := _mk_m(Color(0.08, 0.07, 0.07), 0.92)
	var white := _mk_m(Color(0.97, 0.96, 0.93), 0.85)
	var gold := _mk_m(Color(0.90, 0.72, 0.22), 0.45)
	var jeans := _mk_m(Color(0.14, 0.24, 0.38), 0.88)
	var shirt := _mk_m(Color(0.12, 0.48, 0.32), 0.82)
	var tac_dark := _mk_m(Color(0.13, 0.15, 0.19), 0.78)
	var tac_vest := _mk_m(Color(0.24, 0.28, 0.22), 0.85)
	var shoe := _mk_m(Color(0.10, 0.10, 0.12), 0.72)

	# Head + Facial Detail
	var head_m := SphereMesh.new(); head_m.radius = 0.17; head_m.height = 0.34; head_m.radial_segments = 10; head_m.rings = 6
	var head := MeshInstance3D.new(); head.mesh = head_m; head.material_override = skin; head.position = Vector3(0.0, 1.62, 0.0)
	_rig.add_child(head)

	var top_mat: Material = white
	var leg_mat: Material = white
	if outfit_index == 0:
		# Classic Sudanese Jalabiya + Emama + Tagia!
		_add_c(_rig, Vector3(0.0, 1.76, 0.0), 0.21, 0.20, 0.16, white, 10)
		_add_c(_rig, Vector3(0.0, 1.68, 0.0), 0.19, 0.19, 0.04, gold, 10)
		_add_c(_rig, Vector3(0.0, 0.92, 0.0), 0.23, 0.31, 1.08, white, 10)
		_add_b(_rig, Vector3(0.0, 1.36, -0.20), Vector3(0.08, 0.22, 0.04), gold)
		top_mat = white
		leg_mat = white
	elif outfit_index == 1:
		# Modern Khartoum Casual
		_add_c(_rig, Vector3(0.0, 1.72, 0.02), 0.17, 0.17, 0.09, hair, 8)
		_add_b(_rig, Vector3(0.0, 1.12, 0.0), Vector3(0.46, 0.64, 0.26), shirt)
		top_mat = shirt
		leg_mat = jeans
	else:
		# Midnight Khartoum Tactical
		_add_c(_rig, Vector3(0.0, 1.72, 0.02), 0.17, 0.17, 0.09, hair, 8)
		_add_b(_rig, Vector3(0.0, 1.12, 0.0), Vector3(0.46, 0.64, 0.26), tac_dark)
		_add_b(_rig, Vector3(0.0, 1.14, 0.0), Vector3(0.49, 0.44, 0.30), tac_vest)
		top_mat = tac_dark
		leg_mat = tac_dark

	# Articulated Arms
	_arm_l = Node3D.new(); _arm_l.position = Vector3(-0.30, 1.38, 0.0); _rig.add_child(_arm_l)
	_add_b(_arm_l, Vector3(0.0, -0.24, 0.0), Vector3(0.14, 0.50, 0.14), top_mat)
	_add_b(_arm_l, Vector3(0.0, -0.52, 0.0), Vector3(0.12, 0.14, 0.12), skin)

	_arm_r = Node3D.new(); _arm_r.position = Vector3(0.30, 1.38, 0.0); _rig.add_child(_arm_r)
	_add_b(_arm_r, Vector3(0.0, -0.24, 0.0), Vector3(0.14, 0.50, 0.14), top_mat)
	_add_b(_arm_r, Vector3(0.0, -0.52, 0.0), Vector3(0.12, 0.14, 0.12), skin)
	weapon_mount = Node3D.new()
	weapon_mount.position = Vector3(0.0, -0.52, -0.14)
	_arm_r.add_child(weapon_mount)

	# Articulated Legs
	_leg_l = Node3D.new(); _leg_l.position = Vector3(-0.12, 0.76, 0.0); _rig.add_child(_leg_l)
	_add_b(_leg_l, Vector3(0.0, -0.34, 0.0), Vector3(0.16, 0.64, 0.18), leg_mat)
	_add_b(_leg_l, Vector3(0.0, -0.68, -0.04), Vector3(0.16, 0.12, 0.26), shoe)

	_leg_r = Node3D.new(); _leg_r.position = Vector3(0.12, 0.76, 0.0); _rig.add_child(_leg_r)
	_add_b(_leg_r, Vector3(0.0, -0.34, 0.0), Vector3(0.16, 0.64, 0.18), leg_mat)
	_add_b(_leg_r, Vector3(0.0, -0.68, -0.04), Vector3(0.16, 0.12, 0.26), shoe)

func _physics_process(delta: float) -> void:
	if not active:
		return
	var dt := minf(delta, 0.05)

	# Gather Movement (Touch Joystick + Keyboard + Gamepad)
	var move := touch_move
	if Input.is_key_pressed(KEY_W) or Input.is_key_pressed(KEY_UP): move.y += 1.0
	if Input.is_key_pressed(KEY_S) or Input.is_key_pressed(KEY_DOWN): move.y -= 1.0
	if Input.is_key_pressed(KEY_D) or Input.is_key_pressed(KEY_RIGHT): move.x += 1.0
	if Input.is_key_pressed(KEY_A) or Input.is_key_pressed(KEY_LEFT): move.x -= 1.0
	if Input.is_key_pressed(KEY_Q): cam_yaw += 2.2 * dt
	if Input.is_key_pressed(KEY_E): cam_yaw -= 2.2 * dt

	var gpx := Input.get_joy_axis(0, JOY_AXIS_LEFT_X)
	var gpy := -Input.get_joy_axis(0, JOY_AXIS_LEFT_Y)
	if absf(gpx) > 0.15: move.x = gpx
	if absf(gpy) > 0.15: move.y = gpy
	var gprx := Input.get_joy_axis(0, JOY_AXIS_RIGHT_X)
	var gpry := Input.get_joy_axis(0, JOY_AXIS_RIGHT_Y)
	if absf(gprx) > 0.15: cam_yaw -= gprx * 2.6 * dt
	if absf(gpry) > 0.15: cam_pitch = clampf(cam_pitch - gpry * 1.8 * dt, -0.78, 0.42)

	var sprinting := touch_sprint or Input.is_key_pressed(KEY_SHIFT)
	var want_jump := touch_jump or Input.is_key_pressed(KEY_SPACE)
	touch_jump = false

	if move.length() > 1.0:
		move = move.normalized()

	var fwd := Vector3(-sin(cam_yaw), 0.0, -cos(cam_yaw))
	var right := Vector3(cos(cam_yaw), 0.0, -sin(cam_yaw))
	var world_dir := fwd * move.y + right * move.x
	var move_mag := world_dir.length()
	var spd := 8.8 if sprinting else 4.8

	if move_mag > 0.05:
		var nx := position.x + world_dir.x * spd * dt
		var nz := position.z + world_dir.z * spd * dt
		if world:
			var res := world.resolve_horizontal(nx, nz, 0.55)
			nx = float(res["x"]); nz = float(res["z"])
		position.x = nx; position.z = nz
		var target_yaw := atan2(-world_dir.x, -world_dir.z)
		char_yaw = lerp_angle(char_yaw, target_yaw, minf(1.0, dt * 12.0))
		anim_phase += dt * (11.5 if sprinting else 7.4)
		_step_t += dt * (1.7 if sprinting else 1.1)
		if on_ground and _step_t >= 0.48:
			_step_t = 0.0
			if _step_sfx and _step_sfx.stream:
				_step_sfx.pitch_scale = randf_range(0.88, 1.14)
				_step_sfx.play()
	else:
		anim_phase = lerpf(anim_phase, 0.0, minf(1.0, dt * 8.0))

	# Jump & Gravity
	if want_jump and on_ground:
		vel_y = 6.6
		on_ground = false
	vel_y -= 18.0 * dt
	position.y += vel_y * dt
	if position.y <= 0.06:
		position.y = 0.06
		vel_y = 0.0
		on_ground = true

	_rig.rotation.y = char_yaw

	if aiming_timer > 0.0:
		aiming_timer = maxf(0.0, aiming_timer - dt)
		char_yaw = lerp_angle(char_yaw, cam_yaw, minf(1.0, dt * 18.0))
		_rig.rotation.y = char_yaw

	# Limb Swing Animation + Weapon Aiming Pose
	if _arm_l and _leg_l:
		var amp := (0.72 if sprinting else 0.45) if move_mag > 0.05 else 0.0
		var sw := sin(anim_phase) * amp
		_leg_l.rotation.x = sw; _leg_r.rotation.x = -sw
		_arm_l.rotation.x = -sw * 0.8
		if aiming_timer > 0.0:
			_arm_r.rotation.x = lerpf(_arm_r.rotation.x, 1.48, minf(1.0, dt * 20.0))
		else:
			_arm_r.rotation.x = lerpf(_arm_r.rotation.x, sw * 0.8, minf(1.0, dt * 12.0))

	# Smooth Over-the-Shoulder 3rd-Person Camera!
	if camera:
		var cam_dist := 4.4
		var cp := cos(cam_pitch)
		var sp := sin(cam_pitch)
		var off := Vector3(sin(cam_yaw) * cp * cam_dist, 1.75 - sp * cam_dist * 0.85, cos(cam_yaw) * cp * cam_dist)
		var want_pos := position + off + right * 0.45
		want_pos.y = maxf(0.85, want_pos.y)
		_cam_smooth = _cam_smooth.lerp(want_pos, minf(1.0, dt * 11.0))
		camera.global_position = _cam_smooth
		camera.look_at(position + Vector3(0.0, 1.48, 0.0) + fwd * 2.5, Vector3.UP)
		camera.fov = lerpf(camera.fov, 76.0 if (sprinting and move_mag > 0.1) else 70.0, minf(1.0, dt * 6.0))
