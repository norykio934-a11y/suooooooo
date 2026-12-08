class_name VehicleInteriorBuilder
extends RefCounted

# ==================== PHASE 7: CUSTOM 3D COCKPIT INTERIORS (GODOT 4.3) ====================
# Calibrated geometrically to actual uploaded .glb dimensions & origins:
# - player.glb (soldier.glb): cm scale -> 0.0092 (1.79m tall, arm reach 0.543m)
# - hilux.glb (zombie_pickup_truck.glb): cm scale -> 0.0105 (4.85m long, faces -Z)
# - amjad.glb (taxi_1.glb): meters -> 0.85 (4.87m long, faces -Z, native steering_5)
# - hiace.glb (japanese_bus_nagoya): meters -> 0.62 (recentered offset + rotated -PI/2 to face -Z)
# - raksha.glb (tuned tuktuk): custom handlebar cockpit + sports exhaust fallback when .glb absent

const CONFIGS := {
	"hilux": {
		"name": "بوكس النجاة (هايلكس)",
		"glb": "res://models/hilux.glb",
		"scale": 0.0105,
		"model_offset": Vector3(0.0, -0.01, 0.0),
		"model_rot_y": PI,
		"steer_type": "wheel",
		"existing_steering_node": "",
		"wheel_nodes": [],
		"seat_pos": Vector3(-0.40, -0.04, 0.14),
		"cam_pos": Vector3(-0.40, 1.48, 0.08),
		"steer_pos": Vector3(-0.40, 1.14, -0.42),
		"steer_tilt_deg": 26.0,
		"steer_radius": 0.19,
		"horn_freqs": [310.0, 390.0],
		"style": "pickup"
	},
	"amjad": {
		"name": "تاكسي الخرطوم",
		"glb": "res://models/amjad.glb",
		"scale": 0.85,
		"model_offset": Vector3(0.0, -0.01, 0.0),
		"model_rot_y": 0.0,
		"steer_type": "wheel",
		"existing_steering_node": "steering_5",
		"wheel_nodes": ["wfl_0", "wfr_13", "wrl_9", "wrr_14"],
		"seat_pos": Vector3(-0.34, -0.40, 0.24),
		"cam_pos": Vector3(-0.34, 1.12, 0.18),
		"steer_pos": Vector3(-0.343, 0.838, -0.229),
		"steer_tilt_deg": 24.0,
		"steer_radius": 0.17,
		"horn_freqs": [420.0, 520.0],
		"style": "taxi"
	},
	"hiace": {
		"name": "باص الخرطوم (ناغويا)",
		"glb": "res://models/hiace.glb",
		"scale": 0.62,
		"model_offset": Vector3(-15.672, 0.011, 40.764),
		"model_rot_y": -PI * 0.5,
		"steer_type": "wheel",
		"existing_steering_node": "",
		"wheel_nodes": [],
		"seat_pos": Vector3(-0.48, -0.08, -2.28),
		"cam_pos": Vector3(-0.48, 1.44, -2.36),
		"steer_pos": Vector3(-0.48, 1.05, -2.84),
		"steer_tilt_deg": 48.0,
		"steer_radius": 0.23,
		"horn_freqs": [185.0, 233.0],
		"style": "bus"
	},
	"raksha": {
		"name": "ركشة سودانية معدّلة (TukTuk)",
		"glb": "res://models/raksha.glb",
		"scale": 1.0,
		"model_offset": Vector3.ZERO,
		"model_rot_y": 0.0,
		"steer_type": "handlebar",
		"existing_steering_node": "",
		"wheel_nodes": [],
		"seat_pos": Vector3(0.0, -0.26, 0.22),
		"cam_pos": Vector3(0.0, 1.26, 0.16),
		"steer_pos": Vector3(0.0, 0.90, -0.34),
		"steer_tilt_deg": 18.0,
		"steer_radius": 0.26,
		"horn_freqs": [680.0, 845.0],
		"style": "tuktuk"
	}
}

static func _mk(col: Color, rough := 0.62, metal := 0.12, em := Color.BLACK, e_pwr := 0.0) -> StandardMaterial3D:
	var m := StandardMaterial3D.new()
	m.albedo_color = col
	m.roughness = rough
	m.metallic = metal
	if e_pwr > 0.0:
		m.emission_enabled = true
		m.emission = em
		m.emission_energy_multiplier = e_pwr
	return m

static func _mesh(parent: Node3D, m: Mesh, mat: Material, pos := Vector3.ZERO, rot_deg := Vector3.ZERO) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	mi.mesh = m
	mi.material_override = mat
	mi.position = pos
	mi.rotation_degrees = rot_deg
	parent.add_child(mi)
	return mi

static func build_interior(cfg: Dictionary, existing_steering: Node3D = null) -> Dictionary:
	var root := Node3D.new()
	root.name = "Interior_" + str(cfg["style"])
	var style: String = str(cfg["style"])
	var s_pos: Vector3 = cfg["steer_pos"]
	var cam_pos: Vector3 = cfg["cam_pos"]

	var mat_dash := _mk(
		Color("#2b2622") if style == "pickup" else (Color("#1b2430") if style == "bus" else Color("#16181d")),
		0.75, 0.15
	)
	var mat_leather := _mk(Color("#121215"), 0.58, 0.06)
	var mat_chrome := _mk(Color("#dbe2ec"), 0.18, 0.90)
	var accent_col := Color("#ffb703") if style == "taxi" else (
		Color("#e63946") if style == "tuktuk" else (
		Color("#c97a2b") if style == "pickup" else Color("#00b4d8"))
	)
	var mat_accent := _mk(accent_col, 0.35, 0.25)
	var mat_dial_bg := _mk(Color("#080c12"), 0.2, 0.1, Color("#0a1c2e"), 0.75)
	var mat_needle := _mk(Color("#ff3b30"), 0.2, 0.0, Color("#ff3b30"), 2.4)

	# Soft warm interior dome light so cockpit gauges & hands stay legible at midnight 00:00
	var cabin_light := OmniLight3D.new()
	cabin_light.position = cam_pos + Vector3(0.0, 0.18, -0.25)
	cabin_light.light_color = Color(1.0, 0.88, 0.68)
	cabin_light.light_energy = 0.55
	cabin_light.omni_range = 2.6
	root.add_child(cabin_light)

	var rig := {
		"root": root,
		"steer_pivot": null,
		"steer_rotator": null,
		"horn_pad": null,
		"left_grip": Marker3D.new(),
		"right_grip": Marker3D.new(),
		"horn_target": Marker3D.new(),
		"speed_needle": null,
		"rpm_needle": null,
		"rosary_pivot": Node3D.new(),
		"gear_stick": Node3D.new(),
		"throttle_grip": null,
		"horn_led": null,
		"cabin_light": cabin_light
	}

	# ==================== 1. TUNED TUKTUK COCKPIT (HANDLEBAR + STEREO + RED HORN BUTTON) ====================
	if style == "tuktuk":
		var dash_b := BoxMesh.new(); dash_b.size = Vector3(1.06, 0.22, 0.34)
		_mesh(root, dash_b, mat_dash, Vector3(0.0, s_pos.y - 0.14, s_pos.z - 0.16), Vector3(-10.0, 0.0, 0.0))

		# Glowing Bluetooth Stereo + Dual Sport Speakers
		var stereo := BoxMesh.new(); stereo.size = Vector3(0.22, 0.072, 0.08)
		_mesh(root, stereo, _mk(Color("#0c121a"), 0.25, 0.2, Color("#00e5ff"), 1.3),
			Vector3(0.27, s_pos.y - 0.11, s_pos.z + 0.01))
		for sx in [-0.42, 0.42]:
			var ring := TorusMesh.new(); ring.inner_radius = 0.052; ring.outer_radius = 0.070
			_mesh(root, ring, mat_accent, Vector3(sx, s_pos.y - 0.13, s_pos.z + 0.02), Vector3(90.0, 0.0, 0.0))
			var cone := CylinderMesh.new(); cone.top_radius = 0.052; cone.bottom_radius = 0.018; cone.height = 0.03
			_mesh(root, cone, mat_leather, Vector3(sx, s_pos.y - 0.13, s_pos.z + 0.01), Vector3(90.0, 0.0, 0.0))

		# Center Circular Speedometer Pod
		var pod := _build_gauge(root, Vector3(0.0, s_pos.y + 0.05, s_pos.z - 0.08), 0.068, mat_chrome, mat_dial_bg, mat_needle)
		rig["speed_needle"] = pod["needle"]

		# Rotating TukTuk Handlebar (Y-axis steering)
		var sp := Node3D.new()
		sp.position = s_pos
		sp.rotation_degrees.x = float(cfg["steer_tilt_deg"])
		root.add_child(sp)
		var hb := Node3D.new()
		sp.add_child(hb)

		var stem := CylinderMesh.new(); stem.top_radius = 0.024; stem.bottom_radius = 0.03; stem.height = 0.28
		_mesh(hb, stem, mat_chrome, Vector3(0.0, -0.14, 0.0))
		var bar := CylinderMesh.new(); bar.top_radius = 0.014; bar.bottom_radius = 0.014; bar.height = 0.56
		_mesh(hb, bar, mat_chrome, Vector3(0.0, 0.0, 0.02), Vector3(0.0, 0.0, 90.0))

		# Left Grip + Switch Housing + Red Protruding Horn Button
		var grip_m := CylinderMesh.new(); grip_m.top_radius = 0.021; grip_m.bottom_radius = 0.021; grip_m.height = 0.13
		_mesh(hb, grip_m, mat_leather, Vector3(-0.23, 0.0, 0.02), Vector3(0.0, 0.0, 90.0))
		var sw_box := BoxMesh.new(); sw_box.size = Vector3(0.045, 0.055, 0.055)
		_mesh(hb, sw_box, mat_dash, Vector3(-0.15, 0.0, 0.02))

		var hbtn_m := CylinderMesh.new(); hbtn_m.top_radius = 0.013; hbtn_m.bottom_radius = 0.015; hbtn_m.height = 0.018
		var horn_btn := _mesh(hb, hbtn_m, _mk(Color("#ff1e38"), 0.25, 0.1, Color("#ff1e38"), 1.0),
			Vector3(-0.15, -0.006, 0.052), Vector3(90.0, 0.0, 0.0))

		# Right Twisting Throttle Grip
		var th := Node3D.new(); th.position = Vector3(0.23, 0.0, 0.02)
		_mesh(th, grip_m, mat_leather, Vector3.ZERO, Vector3(0.0, 0.0, 90.0))
		hb.add_child(th)

		(rig["left_grip"] as Marker3D).position = Vector3(-0.23, 0.015, 0.03)
		(rig["right_grip"] as Marker3D).position = Vector3(0.23, 0.015, 0.03)
		(rig["horn_target"] as Marker3D).position = Vector3(-0.155, 0.005, 0.068)
		hb.add_child(rig["left_grip"]); hb.add_child(rig["right_grip"]); hb.add_child(rig["horn_target"])

		rig["steer_pivot"] = sp; rig["steer_rotator"] = hb; rig["horn_pad"] = horn_btn; rig["throttle_grip"] = th
		_build_mirror_and_rosary(root, rig["rosary_pivot"], Vector3(0.0, cam_pos.y + 0.18, s_pos.z - 0.14), mat_leather, mat_accent, 0.22)
		return rig

	# ==================== 2. STEERING WHEEL COCKPITS (PICKUP / TAXI / BUS) ====================
	var dash_w := 1.72 if style == "bus" else (1.58 if style == "pickup" else 1.38)
	var dash_box := BoxMesh.new(); dash_box.size = Vector3(dash_w, 0.30, 0.46)
	_mesh(root, dash_box, mat_dash, Vector3(0.0, s_pos.y - 0.08, s_pos.z - 0.28))

	# Dual 3D Illuminated Gauges (Speed + RPM)
	var sp_pod := _build_gauge(root, Vector3(s_pos.x - 0.082, s_pos.y + 0.06, s_pos.z - 0.18), 0.068, mat_chrome, mat_dial_bg, mat_needle)
	var rpm_pod := _build_gauge(root, Vector3(s_pos.x + 0.082, s_pos.y + 0.06, s_pos.z - 0.18), 0.068, mat_chrome, mat_dial_bg, mat_needle)
	rig["speed_needle"] = sp_pod["needle"]
	rig["rpm_needle"] = rpm_pod["needle"]

	# Dash Horn Active LED
	var led_m := SphereMesh.new(); led_m.radius = 0.008; led_m.height = 0.016
	rig["horn_led"] = _mesh(root, led_m, _mk(Color("#222222")), Vector3(s_pos.x, s_pos.y + 0.11, s_pos.z - 0.165))

	# AC Vents
	for vx in [-0.52, -0.14, 0.14, 0.52]:
		var vent := BoxMesh.new(); vent.size = Vector3(0.10, 0.06, 0.025)
		_mesh(root, vent, mat_chrome, Vector3(vx, s_pos.y - 0.01, s_pos.z - 0.055))

	# Center Console + Radio + Gear Shifter
	var cx := (s_pos.x + 0.40) if style == "bus" else 0.0
	var cbox := BoxMesh.new(); cbox.size = Vector3(0.26, 0.32, 0.78)
	_mesh(root, cbox, mat_dash, Vector3(cx, s_pos.y - 0.35, s_pos.z + 0.12))
	var rad_m := BoxMesh.new(); rad_m.size = Vector3(0.19, 0.10, 0.022)
	_mesh(root, rad_m, _mk(Color("#0b131e"), 0.2, 0.1, accent_col, 0.9),
		Vector3(cx, s_pos.y - 0.05, s_pos.z - 0.055), Vector3(-12.0, 0.0, 0.0))

	var gstick: Node3D = rig["gear_stick"]
	gstick.position = Vector3(cx, s_pos.y - 0.20, s_pos.z + 0.08)
	var stick_h := 0.44 if style == "bus" else 0.20
	var stick_m := CylinderMesh.new(); stick_m.top_radius = 0.011; stick_m.bottom_radius = 0.014; stick_m.height = stick_h
	_mesh(gstick, stick_m, mat_chrome, Vector3(0.0, stick_h * 0.5, 0.0))
	var knob_m := SphereMesh.new(); knob_m.radius = 0.030; knob_m.height = 0.060
	_mesh(gstick, knob_m, mat_accent, Vector3(0.0, stick_h, 0.0))
	root.add_child(gstick)

	# Vehicle-specific signature interior details
	if style == "taxi":
		var meter := BoxMesh.new(); meter.size = Vector3(0.15, 0.07, 0.08)
		_mesh(root, meter, mat_leather, Vector3(0.06, s_pos.y + 0.12, s_pos.z - 0.22))
		var dig := BoxMesh.new(); dig.size = Vector3(0.12, 0.032, 0.01)
		_mesh(root, dig, _mk(Color("#ff3300"), 0.2, 0.0, Color("#ff3300"), 2.2), Vector3(0.06, s_pos.y + 0.12, s_pos.z - 0.178))
	elif style == "pickup":
		var cb := BoxMesh.new(); cb.size = Vector3(0.17, 0.065, 0.15)
		_mesh(root, cb, mat_leather, Vector3(0.26, s_pos.y + 0.11, s_pos.z - 0.22))
		var cb_led := BoxMesh.new(); cb_led.size = Vector3(0.09, 0.025, 0.01)
		_mesh(root, cb_led, _mk(Color("#00ff66"), 0.2, 0.0, Color("#00ff66"), 1.8), Vector3(0.26, s_pos.y + 0.11, s_pos.z - 0.143))
		var grab := CylinderMesh.new(); grab.top_radius = 0.016; grab.bottom_radius = 0.016; grab.height = 0.38
		_mesh(root, grab, mat_chrome, Vector3(0.42, s_pos.y + 0.02, s_pos.z - 0.04), Vector3(0.0, 0.0, 90.0))
	elif style == "bus":
		var pan := BoxMesh.new(); pan.size = Vector3(0.22, 0.08, 0.13)
		_mesh(root, pan, mat_leather, Vector3(s_pos.x - 0.30, s_pos.y - 0.03, s_pos.z - 0.14))
		var bcols := [Color("#00ff66"), Color("#ff3322"), Color("#ffcc00")]
		for i in range(3):
			var b := BoxMesh.new(); b.size = Vector3(0.032, 0.022, 0.032)
			_mesh(root, b, _mk(bcols[i], 0.3, 0.1, bcols[i], 1.5), Vector3(s_pos.x - 0.36 + i * 0.06, s_pos.y + 0.02, s_pos.z - 0.14))

	# Rearview Mirror + Physics-Swinging Sudanese Rosary
	var mx := (s_pos.x + 0.34) if style == "bus" else 0.0
	_build_mirror_and_rosary(root, rig["rosary_pivot"], Vector3(mx, cam_pos.y + 0.15, s_pos.z - 0.14), mat_leather, mat_accent, 0.32 if style == "bus" else 0.21)

	# Steering Wheel Assembly + Animated Center Horn Pad
	var sp := Node3D.new()
	sp.position = s_pos
	sp.rotation_degrees.x = -float(cfg["steer_tilt_deg"])
	root.add_child(sp)
	var wheel := Node3D.new()
	sp.add_child(wheel)

	var R: float = float(cfg["steer_radius"])
	if existing_steering != null:
		existing_steering.reparent(wheel, false)
		existing_steering.position = Vector3.ZERO
		existing_steering.scale = Vector3.ONE * float(cfg["scale"])
	else:
		var rim := TorusMesh.new(); rim.inner_radius = R - 0.020; rim.outer_radius = R + 0.020
		_mesh(wheel, rim, mat_leather, Vector3.ZERO, Vector3(90.0, 0.0, 0.0))
		for ang in [0.0, 180.0, -90.0]:
			var spoke := BoxMesh.new(); spoke.size = Vector3(R * 0.84, 0.030, 0.020)
			var rad := deg_to_rad(ang)
			_mesh(wheel, spoke, mat_chrome, Vector3(cos(rad) * R * 0.42, sin(rad) * R * 0.42, -0.01), Vector3(0.0, 0.0, ang))

	var pad_m := CylinderMesh.new(); pad_m.top_radius = R * 0.34; pad_m.bottom_radius = R * 0.38; pad_m.height = 0.042
	var horn_pad := _mesh(wheel, pad_m, mat_leather, Vector3(0.0, 0.0, 0.02), Vector3(90.0, 0.0, 0.0))
	var emb := TorusMesh.new(); emb.inner_radius = R * 0.10; emb.outer_radius = R * 0.13
	_mesh(horn_pad, emb, mat_chrome, Vector3(0.0, 0.023, 0.0))

	var col_m := CylinderMesh.new(); col_m.top_radius = 0.042; col_m.bottom_radius = 0.052; col_m.height = 0.32
	_mesh(sp, col_m, mat_dash, Vector3(0.0, 0.0, -0.17), Vector3(90.0, 0.0, 0.0))

	# Hand Grip Targets (9:30 & 2:30) + Center Horn Target
	(rig["left_grip"] as Marker3D).position = Vector3(-R * 0.92, R * 0.25, 0.024)
	(rig["right_grip"] as Marker3D).position = Vector3(R * 0.92, R * 0.25, 0.024)
	(rig["horn_target"] as Marker3D).position = Vector3(0.01, 0.0, 0.054)
	wheel.add_child(rig["left_grip"]); wheel.add_child(rig["right_grip"]); wheel.add_child(rig["horn_target"])

	rig["steer_pivot"] = sp; rig["steer_rotator"] = wheel; rig["horn_pad"] = horn_pad
	# Crystal-clear transparent windshield + A-pillars for HOOD interior camera (pickup & bus)
	var cabin_glass_root := Node3D.new()
	cabin_glass_root.name = "ClearCabinGlassFrame"
	cabin_glass_root.visible = false
	root.add_child(cabin_glass_root)
	if style == "pickup" or style == "bus":
		var mat_clear_glass := StandardMaterial3D.new()
		mat_clear_glass.albedo_color = Color(0.68, 0.86, 0.96, 0.14)
		mat_clear_glass.roughness = 0.06
		mat_clear_glass.metallic = 0.15
		mat_clear_glass.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
		mat_clear_glass.cull_mode = BaseMaterial3D.CULL_DISABLED
		var gw := 1.78 if style == "bus" else 1.56
		var gh := 0.86 if style == "bus" else 0.68
		var gz := s_pos.z - (0.34 if style == "bus" else 0.44)
		var gy := cam_pos.y + 0.06
		var ws_m := BoxMesh.new(); ws_m.size = Vector3(gw, gh, 0.018)
		_mesh(cabin_glass_root, ws_m, mat_clear_glass, Vector3(0.0, gy, gz), Vector3(-16.0 if style == "pickup" else -6.0, 0.0, 0.0))
		var pil_m := BoxMesh.new(); pil_m.size = Vector3(0.075, gh + 0.12, 0.08)
		for px in [-gw * 0.5, gw * 0.5]:
			_mesh(cabin_glass_root, pil_m, mat_dash, Vector3(px, gy, gz + 0.03), Vector3(-16.0 if style == "pickup" else -6.0, 0.0, 0.0))
		var roof_m := BoxMesh.new(); roof_m.size = Vector3(gw + 0.12, 0.08, 0.55)
		_mesh(cabin_glass_root, roof_m, mat_dash, Vector3(0.0, gy + gh * 0.52, gz + 0.24))
		if style == "pickup":
			var hood_m := BoxMesh.new(); hood_m.size = Vector3(1.52, 0.08, 1.35)
			_mesh(cabin_glass_root, hood_m, _mk(Color("#3a4238"), 0.45, 0.35), Vector3(0.0, s_pos.y - 0.04, gz - 0.72), Vector3(4.0, 0.0, 0.0))
	rig["cabin_glass_root"] = cabin_glass_root

	return rig

static func _build_gauge(parent: Node3D, pos: Vector3, radius: float, mat_ring: Material, mat_bg: Material, mat_needle: Material) -> Dictionary:
	var pod := Node3D.new(); pod.position = pos; pod.rotation_degrees.x = -12.0
	parent.add_child(pod)
	var ring := TorusMesh.new(); ring.inner_radius = radius - 0.008; ring.outer_radius = radius
	_mesh(pod, ring, mat_ring, Vector3.ZERO, Vector3(90.0, 0.0, 0.0))
	var face := CylinderMesh.new(); face.top_radius = radius - 0.006; face.bottom_radius = radius - 0.006; face.height = 0.01
	_mesh(pod, face, mat_bg, Vector3(0.0, 0.0, -0.005), Vector3(90.0, 0.0, 0.0))
	var needle := Node3D.new(); needle.position = Vector3(0.0, 0.0, 0.004)
	var nm := BoxMesh.new(); nm.size = Vector3(0.005, radius * 0.78, 0.004)
	_mesh(needle, nm, mat_needle, Vector3(0.0, radius * 0.32, 0.0))
	pod.add_child(needle)
	return {"pod": pod, "needle": needle}

static func _build_mirror_and_rosary(parent: Node3D, rosary_pivot: Node3D, pos: Vector3, mat_frame: Material, mat_accent: Material, width: float) -> void:
	var fm := BoxMesh.new(); fm.size = Vector3(width, 0.062, 0.024)
	_mesh(parent, fm, mat_frame, pos)
	var gl := BoxMesh.new(); gl.size = Vector3(width - 0.02, 0.048, 0.005)
	_mesh(parent, gl, _mk(Color("#aaccdd"), 0.05, 0.98), pos + Vector3(0.0, 0.0, 0.014))

	rosary_pivot.position = pos + Vector3(0.0, -0.032, 0.0)
	var bmat := _mk(Color("#3b1e0a"), 0.35, 0.1)
	var bm := SphereMesh.new(); bm.radius = 0.0075; bm.height = 0.015
	for i in range(11):
		var ang := (float(i) / 10.0 - 0.5) * PI
		_mesh(rosary_pivot, bm, mat_accent if i == 5 else bmat, Vector3(sin(ang) * 0.030, -0.018 - cos(ang) * 0.082, 0.0))
	parent.add_child(rosary_pivot)

# High-detail Tuned TukTuk 3D exterior fallback (with burnt-out sports exhaust!) used until raksha.glb is exported from .skp
static func build_tuned_tuktuk_exterior(parent: Node3D, upg_gold: bool) -> Dictionary:
	var body_col := Color(0.96, 0.78, 0.20) if upg_gold else Color(0.98, 0.76, 0.08)
	var mat_body := _mk(body_col, 0.26, 0.25)
	var mat_red := _mk(Color("#d90429"), 0.30, 0.28)
	var mat_canopy := _mk(Color("#14161c"), 0.80, 0.05)
	var mat_chrome := _mk(Color("#dce3ed"), 0.16, 0.92)
	var mat_burnt := _mk(Color("#3a86ff"), 0.18, 0.95, Color("#7209b7"), 0.45)
	var mat_glass := _mk(Color(0.14, 0.24, 0.34, 0.38), 0.08, 0.35)
	mat_glass.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	var mat_hl := _mk(Color(1.0, 0.97, 0.78), 0.2, 0.0, Color(1.0, 0.94, 0.72), 2.2)
	var mat_tail := _mk(Color(0.92, 0.14, 0.12), 0.2, 0.0, Color(0.95, 0.12, 0.10), 0.9)
	var mat_tire := _mk(Color(0.08, 0.09, 0.11), 0.88, 0.0)

	# Lower Sport Skirt + Curved Nose + Side Panels + Rear Passenger Cabin
	var b1 := BoxMesh.new(); b1.size = Vector3(1.26, 0.42, 2.30)
	_mesh(parent, b1, mat_body, Vector3(0.0, 0.48, 0.05))
	var nose := BoxMesh.new(); nose.size = Vector3(1.14, 0.56, 0.52)
	_mesh(parent, nose, mat_body, Vector3(0.0, 0.72, -0.95), Vector3(14.0, 0.0, 0.0))
	# Red racing stripe & front bumper
	var stripe := BoxMesh.new(); stripe.size = Vector3(1.30, 0.10, 2.26)
	_mesh(parent, stripe, mat_red, Vector3(0.0, 0.58, 0.05))
	var bumper := BoxMesh.new(); bumper.size = Vector3(1.24, 0.12, 0.16)
	_mesh(parent, bumper, mat_chrome, Vector3(0.0, 0.34, -1.24))

	# Rear Passenger Bench + Back Wall + Roof Canopy + Chrome Roll-Cage Pillars
	var back_wall := BoxMesh.new(); back_wall.size = Vector3(1.24, 0.82, 0.12)
	_mesh(parent, back_wall, mat_body, Vector3(0.0, 1.06, 1.14))
	var roof := BoxMesh.new(); roof.size = Vector3(1.28, 0.10, 1.96)
	_mesh(parent, roof, mat_canopy, Vector3(0.0, 1.72, 0.16))
	var spoiler := BoxMesh.new(); spoiler.size = Vector3(1.24, 0.06, 0.24)
	_mesh(parent, spoiler, mat_red, Vector3(0.0, 1.80, 1.08), Vector3(-12.0, 0.0, 0.0))
	for px in [-0.58, 0.58]:
		var fp := CylinderMesh.new(); fp.top_radius = 0.022; fp.bottom_radius = 0.022; fp.height = 0.96
		_mesh(parent, fp, mat_chrome, Vector3(px, 1.24, -0.74), Vector3(12.0, 0.0, 0.0))
		var rp := CylinderMesh.new(); rp.top_radius = 0.022; rp.bottom_radius = 0.022; rp.height = 0.86
		_mesh(parent, rp, mat_chrome, Vector3(px, 1.28, 1.08))

	# Transparent Windshield
	var ws := BoxMesh.new(); ws.size = Vector3(1.12, 0.64, 0.03)
	_mesh(parent, ws, mat_glass, Vector3(0.0, 1.32, -0.78), Vector3(12.0, 0.0, 0.0))

	# Signature AC Sports Burnt-Out Exhaust Pipe on Rear Right!
	var ex_pipe := CylinderMesh.new(); ex_pipe.top_radius = 0.048; ex_pipe.bottom_radius = 0.038; ex_pipe.height = 0.52
	_mesh(parent, ex_pipe, mat_chrome, Vector3(0.56, 0.34, 1.02), Vector3(82.0, -10.0, 0.0))
	var ex_tip := CylinderMesh.new(); ex_tip.top_radius = 0.056; ex_tip.bottom_radius = 0.050; ex_tip.height = 0.14
	_mesh(parent, ex_tip, mat_burnt, Vector3(0.59, 0.37, 1.28), Vector3(82.0, -10.0, 0.0))

	# Headlight + Taillights
	var hl := BoxMesh.new(); hl.size = Vector3(0.36, 0.18, 0.08)
	_mesh(parent, hl, mat_hl, Vector3(0.0, 0.66, -1.22))
	for tx in [-0.44, 0.44]:
		var tl := BoxMesh.new(); tl.size = Vector3(0.24, 0.14, 0.08)
		_mesh(parent, tl, mat_tail, Vector3(tx, 0.64, 1.22))

	# 3 Wheels (1 steerable front + 2 wide rear sport wheels)
	var front_wheels: Array[Node3D] = []
	var all_wheels: Array[Node3D] = []
	var wheel_defs := [
		{"pos": Vector3(0.0, 0.28, -0.96), "rad": 0.28, "front": true},
		{"pos": Vector3(-0.64, 0.28, 0.82), "rad": 0.28, "front": false},
		{"pos": Vector3(0.64, 0.28, 0.82), "rad": 0.28, "front": false}
	]
	for wd in wheel_defs:
		var pivot := Node3D.new(); pivot.position = wd["pos"]; parent.add_child(pivot)
		var spin := Node3D.new(); pivot.add_child(spin)
		var r: float = wd["rad"]
		var tm := CylinderMesh.new(); tm.top_radius = r; tm.bottom_radius = r; tm.height = 0.22; tm.radial_segments = 14
		_mesh(spin, tm, mat_tire, Vector3.ZERO, Vector3(0.0, 0.0, 90.0))
		var rm := CylinderMesh.new(); rm.top_radius = r * 0.58; rm.bottom_radius = r * 0.58; rm.height = 0.24; rm.radial_segments = 10
		_mesh(spin, rm, mat_red, Vector3.ZERO, Vector3(0.0, 0.0, 90.0))
		all_wheels.append(spin)
		if bool(wd["front"]):
			front_wheels.append(pivot)

	return {"front_wheels": front_wheels, "all_wheels": all_wheels, "tail_mat": mat_tail}
