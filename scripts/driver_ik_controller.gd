class_name DriverIKController
extends Node

# ==================== PHASE 7: SOLDIER 2-BONE IK DRIVER + HORN HAND ANIMATION ====================
# Drives the exact QuickRigCharacter3 skeleton from player.glb (soldier.glb):
# - Both hands lock onto steering wheel rim (or TukTuk handlebar grips) as steering turns
# - Holding Horn lifts right hand in a smooth arc to press the center Horn Pad (cars)
#   or slides left hand to press the red handlebar horn button (TukTuk)
# - Synthesizes vehicle-specific dual-tone horn sound live via AudioStreamGenerator

var skeleton: Skeleton3D
var bones := {}
var rest_rotations := {}
var horn_blend: float = 0.0
var is_horn_pressed_now: bool = false

var _horn_player: AudioStreamPlayer
var _horn_playback: AudioStreamGeneratorPlayback
var _phase_a: float = 0.0
var _phase_b: float = 0.0

func setup(soldier_root: Node3D) -> void:
	skeleton = _find_skeleton(soldier_root)
	bones.clear()
	rest_rotations.clear()
	horn_blend = 0.0
	is_horn_pressed_now = false

	if _horn_player == null:
		_setup_horn_audio()

	if skeleton == null:
		return

	var map := {
		"hips": "QuickRigCharacter3_Hips_00",
		"spine2": "QuickRigCharacter3_Spine2_011",
		"head": "QuickRigCharacter3_Head_021",
		"l_arm": "QuickRigCharacter3_LeftArm_013",
		"l_forearm": "QuickRigCharacter3_LeftForeArm_014",
		"l_hand": "QuickRigCharacter3_LeftHand_015",
		"r_arm": "QuickRigCharacter3_RightArm_017",
		"r_forearm": "QuickRigCharacter3_RightForeArm_018",
		"r_hand": "QuickRigCharacter3_RightHand_019",
		"l_upleg": "QuickRigCharacter3_LeftUpLeg_01",
		"l_leg": "QuickRigCharacter3_LeftLeg_02",
		"r_upleg": "QuickRigCharacter3_RightUpLeg_05",
		"r_leg": "QuickRigCharacter3_RightLeg_06"
	}
	for k in map:
		var idx := skeleton.find_bone(map[k])
		if idx != -1:
			bones[k] = idx
			rest_rotations[k] = skeleton.get_bone_rest(idx).basis.get_rotation_quaternion()

	_apply_seated_pose()

func _find_skeleton(n: Node) -> Skeleton3D:
	if n == null:
		return null
	if n is Skeleton3D:
		return n
	for c in n.get_children():
		var r := _find_skeleton(c)
		if r != null:
			return r
	return null

func set_first_person(is_fpp: bool) -> void:
	if skeleton != null and is_instance_valid(skeleton) and bones.has("head"):
		skeleton.set_bone_pose_scale(bones["head"], Vector3.ONE * (0.001 if is_fpp else 1.0))

func _apply_seated_pose() -> void:
	_rot_rest("l_upleg", Vector3(0.0, 0.0, 1.35))
	_rot_rest("l_leg", Vector3(0.0, 0.0, -1.25))
	_rot_rest("r_upleg", Vector3(0.0, 0.0, -1.35))
	_rot_rest("r_leg", Vector3(0.0, 0.0, 1.25))

func _rot_rest(k: String, euler_rad: Vector3) -> void:
	if skeleton != null and is_instance_valid(skeleton) and bones.has(k):
		skeleton.set_bone_pose_rotation(bones[k], (rest_rotations[k] as Quaternion) * Quaternion.from_euler(euler_rad))

func _setup_horn_audio() -> void:
	_horn_player = AudioStreamPlayer.new()
	var gen := AudioStreamGenerator.new()
	gen.mix_rate = 22050.0
	gen.buffer_length = 0.08
	_horn_player.stream = gen
	_horn_player.volume_db = -7.0
	add_child(_horn_player)
	_horn_player.play()
	_horn_playback = _horn_player.get_stream_playback() as AudioStreamGeneratorPlayback

func stop_horn_audio() -> void:
	is_horn_pressed_now = false
	horn_blend = 0.0
	_fill_horn(false, [420.0, 520.0])

func _fill_horn(active: bool, freqs: Array) -> void:
	if _horn_playback == null:
		return
	var frames := _horn_playback.get_frames_available()
	if frames <= 0:
		return
	var ia := float(freqs[0]) / 22050.0
	var ib := float(freqs[1]) / 22050.0
	for i in range(frames):
		if active:
			_phase_a = fmod(_phase_a + ia, 1.0)
			_phase_b = fmod(_phase_b + ib, 1.0)
			var s := (sin(_phase_a * TAU) + 0.45 * sin(_phase_a * TAU * 2.0)
				+ sin(_phase_b * TAU) + 0.35 * sin(_phase_b * TAU * 2.0)) * 0.22
			_horn_playback.push_frame(Vector2(s, s))
		else:
			_horn_playback.push_frame(Vector2.ZERO)

func update_driver(dt: float, rig: Dictionary, cfg: Dictionary, steer_val: float, speed_kmh: float, rpm_norm: float, gas: float, is_honking: bool) -> void:
	if rig.is_empty() or cfg.is_empty():
		return

	var is_tuktuk: bool = (str(cfg["steer_type"]) == "handlebar")
	var rot: Node3D = rig["steer_rotator"]
	if rot == null or not is_instance_valid(rot):
		return

	# 1. Rotate Steering Wheel (Z) or TukTuk Handlebar (Y) + Throttle Grip
	if is_tuktuk:
		rot.rotation.y = lerpf(rot.rotation.y, steer_val * deg_to_rad(36.0), minf(1.0, dt * 12.0))
		var th: Node3D = rig["throttle_grip"]
		if th != null and is_instance_valid(th):
			th.rotation.x = lerpf(th.rotation.x, -gas * 0.55, minf(1.0, dt * 12.0))
	else:
		rot.rotation.z = lerpf(rot.rotation.z, steer_val * deg_to_rad(215.0), minf(1.0, dt * 12.0))

	# 2. Smooth Hand Transition to Horn + Depress Horn Pad + Synthesized Horn Audio
	horn_blend = lerpf(horn_blend, 1.0 if is_honking else 0.0, minf(1.0, dt * 15.0))
	var pressed := horn_blend > 0.72
	is_horn_pressed_now = pressed

	var pad: Node3D = rig["horn_pad"]
	if pad != null and is_instance_valid(pad):
		if is_tuktuk:
			pad.position.z = lerpf(pad.position.z, 0.044 if pressed else 0.052, minf(1.0, dt * 24.0))
		else:
			pad.position.z = lerpf(pad.position.z, 0.008 if pressed else 0.020, minf(1.0, dt * 24.0))

	_fill_horn(pressed, cfg["horn_freqs"])

	var horn_led: MeshInstance3D = rig["horn_led"]
	if horn_led != null and is_instance_valid(horn_led):
		var lm := horn_led.material_override as StandardMaterial3D
		if lm != null:
			lm.emission_enabled = pressed
			lm.emission = Color("#ffcc00")
			lm.emission_energy_multiplier = 2.2 if pressed else 0.0

	# 3. Live 3D Speed/RPM Needles + Physics-Swinging Sudanese Rosary
	var sp_n: Node3D = rig["speed_needle"]
	if sp_n != null and is_instance_valid(sp_n):
		var max_s := 90.0 if is_tuktuk else (120.0 if str(cfg["style"]) == "bus" else 200.0)
		sp_n.rotation_degrees.z = lerpf(135.0, -135.0, clampf(speed_kmh / max_s, 0.0, 1.0))
	var rpm_n: Node3D = rig["rpm_needle"]
	if rpm_n != null and is_instance_valid(rpm_n):
		rpm_n.rotation_degrees.z = lerpf(135.0, -135.0, clampf(rpm_norm, 0.0, 1.0))

	var ros: Node3D = rig["rosary_pivot"]
	if ros != null and is_instance_valid(ros):
		ros.rotation.z = lerpf(ros.rotation.z, -steer_val * 0.45 + sin(Time.get_ticks_msec() * 0.004) * 0.04, minf(1.0, dt * 6.0))

	if skeleton == null or not is_instance_valid(skeleton) or not bones.has("hips"):
		return

	if not is_tuktuk:
		_rot_rest("spine2", Vector3(0.0, 0.0, -horn_blend * 0.06))

	# 4. Analytical 2-Bone IK in Skeleton Local Space
	var skel_inv := skeleton.global_transform.affine_inverse()
	var l_grip: Marker3D = rig["left_grip"]
	var r_grip: Marker3D = rig["right_grip"]
	var h_mark: Marker3D = rig["horn_target"]
	if not (is_instance_valid(l_grip) and is_instance_valid(r_grip) and is_instance_valid(h_mark)):
		return

	var l_t := skel_inv * l_grip.global_position
	var r_t := skel_inv * r_grip.global_position
	var h_p := skel_inv * h_mark.global_position
	var sc_inv := 1.0 / maxf(skeleton.global_transform.basis.get_scale().x, 0.0005)

	if is_tuktuk:
		# Left hand presses red horn button on handlebar
		l_t = l_t.lerp(h_p, horn_blend)
	else:
		# Right hand arcs cleanly over wheel rim to press center horn pad
		r_t = r_t.lerp(h_p, horn_blend)
		r_t.y += sin(horn_blend * PI) * 0.075 * sc_inv

	var hips := skeleton.get_bone_global_pose(bones["hips"]).origin
	_solve_ik("l_arm", "l_forearm", "l_hand", l_t, hips + Vector3(-0.45, -0.15, 0.1) * sc_inv)
	_solve_ik("r_arm", "r_forearm", "r_hand", r_t, hips + Vector3(0.45, -0.15, 0.1) * sc_inv)

func _solve_ik(ku: String, kl: String, kh: String, target: Vector3, pole: Vector3) -> void:
	if not (bones.has(ku) and bones.has(kl) and bones.has(kh)):
		return
	var ui: int = bones[ku]; var li: int = bones[kl]; var hi: int = bones[kh]
	skeleton.set_bone_pose_rotation(ui, rest_rotations[ku] as Quaternion)
	skeleton.set_bone_pose_rotation(li, rest_rotations[kl] as Quaternion)

	var A := skeleton.get_bone_global_pose(ui).origin
	var B := skeleton.get_bone_global_pose(li).origin
	var C := skeleton.get_bone_global_pose(hi).origin
	var L1 := A.distance_to(B)
	var L2 := B.distance_to(C)
	if L1 < 0.001 or L2 < 0.001:
		return

	var to_t := target - A
	var dist := clampf(to_t.length(), absf(L1 - L2) + 0.01, L1 + L2 - 0.01)
	var dir := to_t.normalized()
	var pv := pole - A
	pv -= dir * pv.dot(dir)
	pv = pv.normalized() if pv.length_squared() > 0.0001 else Vector3.DOWN

	var ca := clampf((L1 * L1 + dist * dist - L2 * L2) / (2.0 * L1 * dist), -1.0, 1.0)
	var elbow := A + dir * (L1 * ca) + pv * (L1 * sqrt(maxf(0.0, 1.0 - ca * ca)))
	_aim_bone(ui, li, elbow)
	_aim_bone(li, hi, target)

func _aim_bone(b_idx: int, c_idx: int, desired: Vector3) -> void:
	var bgp := skeleton.get_bone_global_pose(b_idx)
	var cgp := skeleton.get_bone_global_pose(c_idx)
	var fdir := (cgp.origin - bgp.origin).normalized()
	var tdir := (desired - bgp.origin).normalized()
	if fdir.length_squared() < 0.0001 or tdir.length_squared() < 0.0001:
		return
	var new_gb := Basis(Quaternion(fdir, tdir)) * bgp.basis
	var pidx := skeleton.get_bone_parent(b_idx)
	var pb := skeleton.get_bone_global_pose(pidx).basis if pidx != -1 else Basis.IDENTITY
	skeleton.set_bone_pose_rotation(b_idx, (pb.inverse() * new_gb).get_rotation_quaternion())
