extends CanvasLayer
class_name GameHUD

# ==================== PHASE 6: PRO MULTI-TOUCH DRIVING & COMBAT HUD ====================
# - True Global Multi-Touch Input Router in `_input(event)` (ZERO dropped touches, instant left+right thumb!)
# - Real Sculpted Metallic Gas & Brake Pedals + Circular Drift/Nitro Boost + Analog Speedometer/Gear Dial
# - Optional Interactive 360° Touch Steering Wheel (toggleable live: Arrows ◀▶ <-> Steering Wheel 🎡)
# - Clean Slim Top Action Ribbon so 85%+ of the screen showcases the 3D Khartoum graphics!

signal time_cycle_pressed()
signal toggle_vehicle_pressed()
signal fast_travel_selected(pos: Vector3, yaw: float, label: String)
signal gps_waypoint_requested(world_pos: Vector3)
signal gps_clear_requested()
signal safehouse_action_pressed(action_id: String)
signal tea_stall_pressed()
signal summon_car_pressed()
signal pause_pressed()
signal reload_pressed()
signal switch_weapon_pressed()
signal heal_pressed()
signal armory_buy_pressed(item_id: String, cost: int)
signal steer_mode_changed(use_wheel: bool)

# ==================== REAL SCULPTED METALLIC PEDAL / ARROW / CIRCLE CONTROLS ====================
class GraphicPad extends Control:
	var kind: String = "gas" # "gas", "brake", "left", "right", "drift", "nitro", "sprint", "jump", "fire"
	var label_txt: String = ""
	var is_held: bool = false
	var just_pressed: bool = false
	var _font: Font = null

	func _init(k: String, lbl: String, f: Font) -> void:
		kind = k; label_txt = lbl; _font = f
		mouse_filter = Control.MOUSE_FILTER_IGNORE # Driven directly by GameHUD global multi-touch router!

	func set_held(down: bool) -> void:
		if down and not is_held:
			just_pressed = true
		if is_held != down:
			is_held = down
			queue_redraw()

	func _draw() -> void:
		var s := size
		var c := s * 0.5
		if kind == "gas":
			# Sculpted Tall Metallic Accelerator Pedal with Horizontal Tread Bars!
			var inset := 5.0 if is_held else 0.0
			var r := Rect2(Vector2(6.0, 4.0 + inset), Vector2(s.x - 12.0, s.y - 8.0 - inset))
			draw_rect(r, Color(0.14, 0.20, 0.16, 0.88) if not is_held else Color(0.12, 0.52, 0.26, 0.94), true)
			draw_rect(r, Color(0.32, 0.96, 0.52, 0.96) if is_held else Color(0.75, 0.82, 0.86, 0.88), false, 3.0)
			# Metallic tread grooves
			var gy := r.position.y + 14.0
			while gy < r.end.y - 26.0:
				draw_rect(Rect2(Vector2(r.position.x + 10.0, gy), Vector2(r.size.x - 20.0, 5.0)), Color(0.82, 0.88, 0.92, 0.55 if not is_held else 0.85), true)
				gy += 13.0
			if _font:
				draw_string(_font, Vector2(0.0, r.end.y - 8.0), "بنزين", HORIZONTAL_ALIGNMENT_CENTER, s.x, 15, Color(0.55, 1.0, 0.68) if is_held else Color.WHITE)
		elif kind == "brake":
			# Sculpted Wide Red-Trimmed Brake Pedal!
			var inset := 5.0 if is_held else 0.0
			var r := Rect2(Vector2(4.0, 12.0 + inset), Vector2(s.x - 8.0, s.y - 18.0 - inset))
			draw_rect(r, Color(0.22, 0.12, 0.13, 0.88) if not is_held else Color(0.70, 0.14, 0.16, 0.94), true)
			draw_rect(r, Color(1.0, 0.36, 0.36, 0.96) if is_held else Color(0.86, 0.45, 0.45, 0.88), false, 3.0)
			var gy := r.position.y + 12.0
			while gy < r.end.y - 24.0:
				draw_rect(Rect2(Vector2(r.position.x + 10.0, gy), Vector2(r.size.x - 20.0, 5.0)), Color(0.95, 0.72, 0.72, 0.50 if not is_held else 0.85), true)
				gy += 12.0
			if _font:
				draw_string(_font, Vector2(0.0, r.end.y - 7.0), "فرامل", HORIZONTAL_ALIGNMENT_CENTER, s.x, 15, Color(1.0, 0.75, 0.75) if is_held else Color.WHITE)
		elif kind == "left" or kind == "right":
			# Sleek Glass Directional Steering Pad with Crisp Chevron Arrow!
			var rad := minf(s.x, s.y) * 0.46
			draw_circle(c, rad, Color(0.92, 0.72, 0.18, 0.34) if is_held else Color(0.05, 0.08, 0.14, 0.72))
			draw_arc(c, rad, 0.0, TAU, 32, Color(1.0, 0.90, 0.35, 0.98) if is_held else Color(0.92, 0.72, 0.20, 0.78), 3.0 if is_held else 2.2)
			var dir_x := -1.0 if kind == "left" else 1.0
			var pts := PackedVector2Array([
				c + Vector2(dir_x * 20.0, 0.0),
				c + Vector2(-dir_x * 12.0, -18.0),
				c + Vector2(-dir_x * 6.0, 0.0),
				c + Vector2(-dir_x * 12.0, 18.0)
			])
			draw_colored_polygon(pts, Color(1.0, 0.94, 0.45) if is_held else Color(0.96, 0.97, 1.0, 0.92))
		elif kind == "horn":
			# Sculpted Tactile Golden Horn Button with Vector Trumpet & Animated Sound Waves!
			var rad := minf(s.x, s.y) * 0.46
			var bg := Color(0.62, 0.42, 0.06, 0.92) if is_held else Color(0.14, 0.11, 0.06, 0.84)
			var ring := Color(1.0, 0.95, 0.55) if is_held else Color(0.98, 0.78, 0.22, 0.95)
			draw_circle(c, rad + (3.0 if is_held else 0.0), Color(1.0, 0.80, 0.18, 0.24 if is_held else 0.08))
			draw_circle(c, rad, bg)
			draw_arc(c, rad, 0.0, TAU, 32, ring, 3.4 if is_held else 2.4)
			draw_arc(c, rad * 0.84, -PI * 0.82, -PI * 0.18, 16, Color(1.0, 1.0, 1.0, 0.22), 2.0)
			# Vector Horn Trumpet Icon
			var ic := Color(1.0, 0.98, 0.78) if is_held else Color(0.98, 0.84, 0.34)
			var bell := PackedVector2Array([
				c + Vector2(-12.0, -4.0),
				c + Vector2(6.0, -14.0),
				c + Vector2(6.0, 6.0),
				c + Vector2(-12.0, 0.0)
			])
			draw_colored_polygon(bell, ic)
			draw_circle(c + Vector2(-13.0, -2.0), 4.5, ic)
			if is_held:
				draw_arc(c + Vector2(8.0, -4.0), 8.0, -0.7, 0.7, 10, Color(1.0, 0.95, 0.45), 2.4)
				draw_arc(c + Vector2(8.0, -4.0), 14.0, -0.8, 0.8, 12, Color(1.0, 0.85, 0.25, 0.75), 2.0)
			if _font:
				draw_string(_font, Vector2(0.0, c.y + rad * 0.64), "بوري", HORIZONTAL_ALIGNMENT_CENTER, s.x, 12, Color.WHITE)
		else:
			# Upgraded Pro Circular Tactical Action Button (Double-Ring Glow + Top Specular Highlight!)
			var rad := minf(s.x, s.y) * 0.46
			var bg := Color(0.08, 0.14, 0.22, 0.82)
			var ring := Color(0.92, 0.72, 0.20, 0.90)
			if kind == "nitro": bg = Color(0.04, 0.26, 0.50, 0.88); ring = Color(0.32, 0.90, 1.0)
			elif kind == "drift": bg = Color(0.46, 0.20, 0.05, 0.88); ring = Color(1.0, 0.72, 0.20)
			elif kind == "fire": bg = Color(0.70, 0.08, 0.12, 0.92); ring = Color(1.0, 0.44, 0.44)
			elif kind == "jump": bg = Color(0.07, 0.42, 0.22, 0.88); ring = Color(0.36, 0.98, 0.58)
			elif kind == "sprint": bg = Color(0.08, 0.30, 0.54, 0.88); ring = Color(0.44, 0.86, 1.0)
			if is_held:
				bg = bg.lightened(0.28)
			draw_circle(c, rad + (3.0 if is_held else 1.0), Color(ring.r, ring.g, ring.b, 0.22 if is_held else 0.08))
			draw_circle(c, rad, bg)
			draw_arc(c, rad, 0.0, TAU, 32, Color.WHITE if is_held else ring, 3.4 if is_held else 2.4)
			draw_arc(c, rad * 0.84, -PI * 0.82, -PI * 0.18, 16, Color(1.0, 1.0, 1.0, 0.22), 2.0)
			if _font:
				draw_string(_font, Vector2(0.0, c.y + 6.0), label_txt, HORIZONTAL_ALIGNMENT_CENTER, s.x, 15 if kind != "fire" else 19, Color.WHITE)

# ==================== REAL INTERACTIVE 360° TOUCH STEERING WHEEL ====================
class TouchSteeringWheel extends Control:
	var steer_value: float = 0.0 # +1 left, -1 right (matches PlayerCar!)
	var visual_angle: float = 0.0
	var is_grabbed: bool = false
	var _grab_start_x: float = 0.0

	func _init() -> void:
		custom_minimum_size = Vector2(184, 184)
		mouse_filter = Control.MOUSE_FILTER_IGNORE

	func begin_grab(global_pt: Vector2) -> void:
		is_grabbed = true
		_grab_start_x = global_pt.x
		update_drag(global_pt)

	func update_drag(global_pt: Vector2) -> void:
		var local_c := get_global_rect().get_center()
		# Blend direct wheel-center offset + drag delta so both tapping left/right rim AND rotating feel effortless!
		var dx := global_pt.x - local_c.x
		steer_value = clampf(-dx / 62.0, -1.0, 1.0)
		visual_angle = -steer_value * 1.45
		queue_redraw()

	func end_grab() -> void:
		is_grabbed = false

	func tick_return(dt: float) -> void:
		if not is_grabbed and absf(steer_value) > 0.005:
			steer_value = lerpf(steer_value, 0.0, minf(1.0, dt * 14.0))
			visual_angle = -steer_value * 1.45
			queue_redraw()

	func _draw() -> void:
		var c := size * 0.5
		var r := minf(size.x, size.y) * 0.43
		# Subtle dark glass halo behind wheel
		draw_circle(c, r + 9.0, Color(0.03, 0.05, 0.09, 0.42))
		# Outer leather rim
		draw_arc(c, r, 0.0, TAU, 40, Color(0.11, 0.12, 0.15, 0.96), 15.0)
		draw_arc(c, r, 0.0, TAU, 40, Color(0.96, 0.78, 0.24, 0.95) if is_grabbed else Color(0.55, 0.58, 0.64, 0.72), 2.5)
		# Top red racing center marker on the wheel rim (rotates with wheel!)
		var top_dir := Vector2(sin(visual_angle), -cos(visual_angle))
		draw_circle(c + top_dir * r, 5.5, Color(0.98, 0.24, 0.18))
		# 3 Metallic Spokes
		for a_off in [PI * 0.5, -PI * 0.5, PI]:
			var sp_dir := Vector2(sin(visual_angle + a_off), -cos(visual_angle + a_off))
			draw_line(c + sp_dir * 20.0, c + sp_dir * (r - 6.0), Color(0.22, 0.24, 0.28, 0.96), 10.0)
		# Center Horn Boss with Gold Trim
		draw_circle(c, 24.0, Color(0.14, 0.16, 0.20, 0.98))
		draw_arc(c, 24.0, 0.0, TAU, 24, Color(0.94, 0.74, 0.20, 0.95), 2.5)

# ==================== ANALOG RACING SPEEDOMETER & GEAR ARC ====================
class SpeedoDial extends Control:
	var kmh: int = 0
	var gear_txt: String = "N"
	var nitro_pct: float = 100.0
	var rpm_val: float = 0.15
	var _font: Font = null

	func _init(f: Font) -> void:
		_font = f
		custom_minimum_size = Vector2(118, 118)
		mouse_filter = Control.MOUSE_FILTER_IGNORE

	func _draw() -> void:
		var c := size * 0.5
		var r := 48.0
		draw_circle(c, r + 5.0, Color(0.03, 0.06, 0.11, 0.76))
		# RPM outer arc (135° -> 405°)
		var a0 := deg_to_rad(140.0)
		var span := deg_to_rad(260.0)
		draw_arc(c, r, a0, a0 + span, 28, Color(0.22, 0.26, 0.34, 0.75), 6.0)
		var rpm_col := Color(0.98, 0.28, 0.22) if rpm_val > 0.82 else Color(0.96, 0.78, 0.22)
		draw_arc(c, r, a0, a0 + span * clampf(rpm_val, 0.04, 1.0), 24, rpm_col, 6.0)
		# Inner cyan nitro arc
		draw_arc(c, r - 9.0, a0, a0 + span * clampf(nitro_pct / 100.0, 0.0, 1.0), 20, Color(0.24, 0.84, 1.0, 0.88), 3.5)
		if _font:
			draw_string(_font, Vector2(0.0, c.y + 4.0), str(kmh), HORIZONTAL_ALIGNMENT_CENTER, size.x, 26, Color.WHITE)
			draw_string(_font, Vector2(0.0, c.y + 21.0), "كم/س", HORIZONTAL_ALIGNMENT_CENTER, size.x, 11, Color(0.75, 0.82, 0.90))
			draw_string(_font, Vector2(0.0, c.y + 39.0), "G" + gear_txt, HORIZONTAL_ALIGNMENT_CENTER, size.x, 14, Color(0.45, 0.96, 0.60))

class VirtualJoystick extends Control:
	var value: Vector2 = Vector2.ZERO
	var _knob_pos: Vector2 = Vector2.ZERO
	var _radius: float = 54.0

	func _init() -> void:
		custom_minimum_size = Vector2(154, 154)
		mouse_filter = Control.MOUSE_FILTER_IGNORE

	func update_global(global_pt: Vector2) -> void:
		var local_c := get_global_rect().get_center()
		var d := global_pt - local_c
		if d.length() > _radius:
			d = d.normalized() * _radius
		_knob_pos = d
		value = Vector2(d.x / _radius, -d.y / _radius)
		queue_redraw()

	func reset() -> void:
		_knob_pos = Vector2.ZERO; value = Vector2.ZERO
		queue_redraw()

	func _draw() -> void:
		var c := size * 0.5
		draw_circle(c, _radius + 8.0, Color(0.05, 0.09, 0.15, 0.65))
		draw_arc(c, _radius + 8.0, 0.0, TAU, 28, Color(0.92, 0.72, 0.20, 0.85), 2.5)
		draw_circle(c + _knob_pos, 26.0, Color(0.96, 0.76, 0.20, 0.92))
		draw_arc(c + _knob_pos, 26.0, 0.0, TAU, 20, Color.WHITE, 2.0)

class CockpitWheelOverlay extends Control:
	var steer_val: float = 0.0
	func _init() -> void:
		mouse_filter = Control.MOUSE_FILTER_IGNORE
	func _draw() -> void:
		var cx := size.x * 0.5
		var cy := size.y - 42.0
		var r := 102.0
		draw_rect(Rect2(Vector2(0, size.y - 54), Vector2(size.x, 54)), Color(0.06, 0.07, 0.09, 0.88), true)
		var c := Vector2(cx, cy)
		var ang := -steer_val * 1.15
		draw_arc(c, r, 0.0, TAU, 36, Color(0.12, 0.13, 0.16, 0.96), 16.0)
		draw_arc(c, r, 0.0, TAU, 36, Color(0.28, 0.30, 0.34, 0.85), 3.0)
		for a_off in [0.0, 2.2, -2.2]:
			var dir := Vector2(sin(ang + a_off), -cos(ang + a_off))
			draw_line(c + dir * 24.0, c + dir * (r - 6.0), Color(0.18, 0.20, 0.24, 0.96), 11.0)
		draw_circle(c, 28.0, Color(0.14, 0.16, 0.20, 0.98))
		draw_arc(c, 28.0, 0.0, TAU, 20, Color(0.92, 0.72, 0.20, 0.9), 2.5)

var _world: KhartoumWorld
var _car: PlayerCar
var _char: PlayerCharacter
var _life: KhartoumLifeManager
var _phone: EchoPhoneUI
var _font: Font

var _minimap: KhartoumMinimap
var _full_map: KhartoumFullMap
var _map_modal: PanelContainer
var _ft_panel: PanelContainer
var _cockpit_wheel: CockpitWheelOverlay
var _speedo: SpeedoDial

var _lbl_district: Label
var _lbl_fps: Label
var _lbl_veh: Label
var _lbl_clock_cash: Label
var _lbl_gps: Label
var _lbl_ammo: Label
var _lbl_wave: Label
var _lbl_toast: Label
var _toast_t: float = 0.0
var _hp_bar: ProgressBar
var _armor_bar: ProgressBar
var _boss_wrap: PanelContainer
var _boss_lbl: Label
var _boss_bar: ProgressBar
var _crosshair: Control
var _crosshair_hit_t: float = 0.0
var _click_sfx: AudioStreamPlayer

var _drive_root: Control
var _foot_root: Control
var _arrow_steer_box: HBoxContainer
var _steer_wheel: TouchSteeringWheel
var _use_wheel: bool = false
var _btn_steer_hud: Button

var _btn_left: GraphicPad
var _btn_right: GraphicPad
var _btn_gas: GraphicPad
var _btn_brake: GraphicPad
var _btn_drift: GraphicPad
var _btn_nitro: GraphicPad
var _btn_horn: GraphicPad

var _joy: VirtualJoystick
var _btn_sprint: GraphicPad
var _btn_jump: GraphicPad
var _btn_fire: GraphicPad

var _btn_enter_exit: Button
var _context_box: HBoxContainer
var _btn_ctx_gate: Button
var _btn_ctx_outfit: Button
var _btn_ctx_sleep: Button
var _btn_ctx_tea: Button

# True Multi-Touch Global Finger Assignment Map: finger_id (int) -> String tag ("left","right","wheel","gas","brake","drift","nitro","joy","look","sprint","jump","fire")
var _touch_map: Dictionary = {}
var _look_last: Vector2 = Vector2.ZERO

func setup(world: KhartoumWorld, car: PlayerCar, pchar: PlayerCharacter, life: KhartoumLifeManager, arabic_font: Font, init_use_wheel: bool = false, story_mgr: StoryQuestManager = null) -> void:
	_world = world
	_car = car
	_char = pchar
	_life = life
	_font = arabic_font
	_use_wheel = init_use_wheel

	_click_sfx = AudioStreamPlayer.new()
	if ResourceLoader.exists("res://audio/click.wav"):
		_click_sfx.stream = load("res://audio/click.wav")
		_click_sfx.volume_db = -8.0
		add_child(_click_sfx)

	var root := Control.new()
	root.set_anchors_preset(Control.PRESET_FULL_RECT)
	root.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var theme := Theme.new(); theme.default_font = _font; theme.default_font_size = 16
	root.theme = theme
	add_child(root)

	# 0. Cockpit Wheel Overlay (HOOD camera)
	_cockpit_wheel = CockpitWheelOverlay.new()
	_cockpit_wheel.set_anchors_preset(Control.PRESET_FULL_RECT)
	_cockpit_wheel.visible = false
	root.add_child(_cockpit_wheel)

	# 1. TOP-LEFT COMPACT RADAR + HP/ARMOR
	var radar_box := _make_card(Color(0.04, 0.07, 0.12, 0.80), Color(0.92, 0.72, 0.20, 0.75), 10)
	radar_box.position = Vector2(14, 12)
	radar_box.custom_minimum_size = Vector2(204, 146)
	root.add_child(radar_box)

	var rv := VBoxContainer.new(); rv.add_theme_constant_override("separation", 3); radar_box.add_child(rv)
	_lbl_district = Label.new()
	_lbl_district.text = "حي النصر • شرق النيل"
	_lbl_district.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_lbl_district.add_theme_font_size_override("font_size", 13)
	_lbl_district.add_theme_color_override("font_color", Color(1.0, 0.92, 0.45))
	rv.add_child(_lbl_district)

	_minimap = KhartoumMinimap.new()
	_minimap.custom_minimum_size = Vector2(188, 102)
	_minimap.setup(_world.data)
	_minimap.minimap_clicked.connect(toggle_full_map)
	rv.add_child(_minimap)

	var v_row := HBoxContainer.new(); v_row.add_theme_constant_override("separation", 5); rv.add_child(v_row)
	_hp_bar = _make_bar(Color(0.88, 0.18, 0.20))
	_armor_bar = _make_bar(Color(0.20, 0.66, 0.96))
	v_row.add_child(_hp_bar); v_row.add_child(_armor_bar)

	# 2. SLIM TOP-CENTER STATUS PILL (FPS • Vehicle • Clock • Cash)
	var top_bar := _make_card(Color(0.04, 0.07, 0.12, 0.76), Color(0.92, 0.72, 0.20, 0.62), 12)
	top_bar.anchor_left = 0.5; top_bar.anchor_right = 0.5
	top_bar.offset_left = -245; top_bar.offset_right = 245
	top_bar.offset_top = 10; top_bar.offset_bottom = 48
	root.add_child(top_bar)

	var th := HBoxContainer.new(); th.alignment = BoxContainer.ALIGNMENT_CENTER; th.add_theme_constant_override("separation", 14); top_bar.add_child(th)
	_lbl_fps = Label.new(); _lbl_fps.text = "60 FPS"; _lbl_fps.add_theme_font_size_override("font_size", 14)
	_lbl_fps.add_theme_color_override("font_color", Color(0.32, 0.94, 0.52)); th.add_child(_lbl_fps)
	_lbl_veh = Label.new(); _lbl_veh.text = _car.get_vehicle_name(); _lbl_veh.add_theme_font_size_override("font_size", 14)
	_lbl_veh.add_theme_color_override("font_color", Color(1.0, 0.94, 0.72)); th.add_child(_lbl_veh)
	_lbl_clock_cash = Label.new(); _lbl_clock_cash.text = "15:15 • 1200 ج.س"; _lbl_clock_cash.add_theme_font_size_override("font_size", 14)
	_lbl_clock_cash.add_theme_color_override("font_color", Color(0.45, 1.0, 0.58)); th.add_child(_lbl_clock_cash)

	# 3. SLEEK GLASS TOP-RIGHT ICON BAR (2 balanced rows — crisp icons & generous tap targets!)
	var top_right := VBoxContainer.new()
	top_right.anchor_left = 1.0; top_right.anchor_right = 1.0
	top_right.offset_left = -356; top_right.offset_right = -12
	top_right.offset_top = 10; top_right.offset_bottom = 96
	top_right.add_theme_constant_override("separation", 6)
	root.add_child(top_right)

	var tr1 := HBoxContainer.new(); tr1.add_theme_constant_override("separation", 6); top_right.add_child(tr1)
	tr1.add_child(_make_pill("📱 تلفون", Color(0.07, 0.48, 0.26, 0.94), func(): _play_click(); toggle_phone()))
	tr1.add_child(_make_pill("🗺 خريطة", Color(0.44, 0.14, 0.56, 0.94), func(): _play_click(); toggle_full_map()))
	tr1.add_child(_make_pill("📖 قرآن/FM", Color(0.08, 0.36, 0.44, 0.94), func():
		_play_click()
		if _life:
			var nxt := (_life.radio_index + 1) % _life.radio_stations.size()
			_life.set_radio_station(nxt, true)
	))
	tr1.add_child(_make_pill("☰ قائمة", Color(0.15, 0.18, 0.25, 0.94), func(): _play_click(); pause_pressed.emit()))

	var tr2 := HBoxContainer.new(); tr2.add_theme_constant_override("separation", 6); top_right.add_child(tr2)
	tr2.add_child(_make_pill("🚗 مركبة", Color(0.54, 0.30, 0.08, 0.92), func():
		_play_click()
		var vn := _car.cycle_vehicle()
		if _car.is_player_driving: _lbl_veh.text = vn
		show_toast("المركبة: " + vn)
	))
	tr2.add_child(_make_pill("🎥 كاميرا", Color(0.14, 0.24, 0.38, 0.92), func():
		_play_click()
		if _car.is_player_driving: show_toast(_car.cycle_camera())
		else: show_toast("اسحب يمين الشاشة لتدوير الكاميرا")
	))
	_btn_steer_hud = _make_pill("🎡 دركسيون" if _use_wheel else "◀▶ أسهم", Color(0.24, 0.16, 0.38, 0.92), func():
		_play_click()
		set_steering_wheel_mode(not _use_wheel)
		steer_mode_changed.emit(_use_wheel)
		show_toast("وضع التحكم: دركسيون تفاعلي 🎡" if _use_wheel else "وضع التحكم: أسهم سريعة ◀ ▶")
	)
	tr2.add_child(_btn_steer_hud)
	var b_adhan_q := _make_pill("🕌 أذان", Color(0.36, 0.24, 0.06, 0.92), func():
		_play_click()
		if _life:
			if _life.adhan_playing: _life.stop_adhan()
			else: _life.trigger_adhan("نداء الخرطوم")
	)
	tr2.add_child(b_adhan_q)

	# GPS Distance Pill & Toast
	_lbl_gps = Label.new()
	_lbl_gps.anchor_left = 0.5; _lbl_gps.anchor_right = 0.5
	_lbl_gps.offset_left = -190; _lbl_gps.offset_right = 190
	_lbl_gps.offset_top = 52; _lbl_gps.offset_bottom = 78
	_lbl_gps.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_lbl_gps.add_theme_font_size_override("font_size", 14)
	_lbl_gps.add_theme_color_override("font_color", Color(0.98, 0.55, 0.95))
	_lbl_gps.visible = false
	root.add_child(_lbl_gps)

	_lbl_toast = Label.new()
	_lbl_toast.anchor_left = 0.5; _lbl_toast.anchor_right = 0.5
	_lbl_toast.offset_left = -290; _lbl_toast.offset_right = 290
	_lbl_toast.offset_top = 80; _lbl_toast.offset_bottom = 114
	_lbl_toast.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_lbl_toast.add_theme_font_size_override("font_size", 17)
	_lbl_toast.add_theme_color_override("font_color", Color(1.0, 0.94, 0.45))
	_lbl_toast.visible = false
	root.add_child(_lbl_toast)



	# 5. DRIVING CONTROLS ROOT (Arrows OR Interactive Touch Steering Wheel + Sculpted Pedals + Speedo!)
	_drive_root = Control.new()
	_drive_root.set_anchors_preset(Control.PRESET_FULL_RECT)
	_drive_root.mouse_filter = Control.MOUSE_FILTER_IGNORE
	root.add_child(_drive_root)

	# Option A: Fast Ergonomic Left/Right Steering Arrows
	_arrow_steer_box = HBoxContainer.new()
	_arrow_steer_box.anchor_top = 1.0; _arrow_steer_box.anchor_bottom = 1.0
	_arrow_steer_box.offset_left = 20; _arrow_steer_box.offset_right = 266
	_arrow_steer_box.offset_top = -132; _arrow_steer_box.offset_bottom = -20
	_arrow_steer_box.add_theme_constant_override("separation", 18)
	_drive_root.add_child(_arrow_steer_box)

	_btn_left = GraphicPad.new("left", "", _font)
	_btn_left.custom_minimum_size = Vector2(114, 112); _arrow_steer_box.add_child(_btn_left)
	_btn_right = GraphicPad.new("right", "", _font)
	_btn_right.custom_minimum_size = Vector2(114, 112); _arrow_steer_box.add_child(_btn_right)

	# Option B: Real Interactive 360° Touch Steering Wheel!
	_steer_wheel = TouchSteeringWheel.new()
	_steer_wheel.anchor_top = 1.0; _steer_wheel.anchor_bottom = 1.0
	_steer_wheel.offset_left = 24; _steer_wheel.offset_right = 208
	_steer_wheel.offset_top = -200; _steer_wheel.offset_bottom = -16
	_drive_root.add_child(_steer_wheel)

	# Sculpted Tactile Multi-Touch Horn Button (Hold to press car horn with 3D hand IK!)
	_btn_horn = GraphicPad.new("horn", "بوري", _font)
	_btn_horn.anchor_top = 1.0; _btn_horn.anchor_bottom = 1.0
	_btn_horn.offset_left = 24; _btn_horn.offset_right = 102
	_btn_horn.offset_top = -290; _btn_horn.offset_bottom = -212
	_drive_root.add_child(_btn_horn)

	# Analog Racing Speedometer Dial (Bottom-Right beside Pedals!)
	_speedo = SpeedoDial.new(_font)
	_speedo.anchor_left = 1.0; _speedo.anchor_right = 1.0
	_speedo.anchor_top = 1.0; _speedo.anchor_bottom = 1.0
	_speedo.offset_left = -352; _speedo.offset_right = -234
	_speedo.offset_top = -134; _speedo.offset_bottom = -16
	_drive_root.add_child(_speedo)

	# Sculpted Metallic Pedals + Drift & Nitro Circles (Bottom-Right)
	_btn_drift = GraphicPad.new("drift", "تفحيط", _font)
	_btn_drift.anchor_left = 1.0; _btn_drift.anchor_right = 1.0
	_btn_drift.anchor_top = 1.0; _btn_drift.anchor_bottom = 1.0
	_btn_drift.offset_left = -222; _btn_drift.offset_right = -142
	_btn_drift.offset_top = -224; _btn_drift.offset_bottom = -144
	_drive_root.add_child(_btn_drift)

	_btn_nitro = GraphicPad.new("nitro", "نيترو", _font)
	_btn_nitro.anchor_left = 1.0; _btn_nitro.anchor_right = 1.0
	_btn_nitro.anchor_top = 1.0; _btn_nitro.anchor_bottom = 1.0
	_btn_nitro.offset_left = -126; _btn_nitro.offset_right = -46
	_btn_nitro.offset_top = -224; _btn_nitro.offset_bottom = -144
	_drive_root.add_child(_btn_nitro)

	_btn_brake = GraphicPad.new("brake", "فرامل", _font)
	_btn_brake.anchor_left = 1.0; _btn_brake.anchor_right = 1.0
	_btn_brake.anchor_top = 1.0; _btn_brake.anchor_bottom = 1.0
	_btn_brake.offset_left = -222; _btn_brake.offset_right = -122
	_btn_brake.offset_top = -126; _btn_brake.offset_bottom = -18
	_drive_root.add_child(_btn_brake)

	_btn_gas = GraphicPad.new("gas", "بنزين", _font)
	_btn_gas.anchor_left = 1.0; _btn_gas.anchor_right = 1.0
	_btn_gas.anchor_top = 1.0; _btn_gas.anchor_bottom = 1.0
	_btn_gas.offset_left = -112; _btn_gas.offset_right = -18
	_btn_gas.offset_top = -138; _btn_gas.offset_bottom = -16
	_drive_root.add_child(_btn_gas)

	set_steering_wheel_mode(_use_wheel)

	# 6. ON-FOOT CONTROLS ROOT
	_foot_root = Control.new()
	_foot_root.set_anchors_preset(Control.PRESET_FULL_RECT)
	_foot_root.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_foot_root.visible = false
	root.add_child(_foot_root)

	_joy = VirtualJoystick.new()
	_joy.anchor_top = 1.0; _joy.anchor_bottom = 1.0
	_joy.offset_left = 24; _joy.offset_right = 178
	_joy.offset_top = -178; _joy.offset_bottom = -24
	_foot_root.add_child(_joy)

	var foot_top := HBoxContainer.new()
	foot_top.anchor_left = 1.0; foot_top.anchor_right = 1.0
	foot_top.anchor_top = 1.0; foot_top.anchor_bottom = 1.0
	foot_top.offset_left = -306; foot_top.offset_right = -18
	foot_top.offset_top = -222; foot_top.offset_bottom = -180
	foot_top.add_theme_constant_override("separation", 8)
	_foot_root.add_child(foot_top)

	var b_wpn := _make_action_btn("سلاح", Color(0.34, 0.24, 0.12, 0.90), func(): switch_weapon_pressed.emit())
	b_wpn.size_flags_horizontal = Control.SIZE_EXPAND_FILL; foot_top.add_child(b_wpn)
	var b_rel := _make_action_btn("تعمير", Color(0.20, 0.28, 0.42, 0.90), func(): reload_pressed.emit())
	b_rel.size_flags_horizontal = Control.SIZE_EXPAND_FILL; foot_top.add_child(b_rel)
	var b_med := _make_action_btn("إسعاف +", Color(0.08, 0.48, 0.28, 0.90), func(): heal_pressed.emit())
	b_med.size_flags_horizontal = Control.SIZE_EXPAND_FILL; foot_top.add_child(b_med)

	_btn_sprint = GraphicPad.new("sprint", "جري", _font)
	_btn_sprint.anchor_left = 1.0; _btn_sprint.anchor_right = 1.0
	_btn_sprint.anchor_top = 1.0; _btn_sprint.anchor_bottom = 1.0
	_btn_sprint.offset_left = -302; _btn_sprint.offset_right = -218
	_btn_sprint.offset_top = -114; _btn_sprint.offset_bottom = -30
	_foot_root.add_child(_btn_sprint)

	_btn_jump = GraphicPad.new("jump", "قفز", _font)
	_btn_jump.anchor_left = 1.0; _btn_jump.anchor_right = 1.0
	_btn_jump.anchor_top = 1.0; _btn_jump.anchor_bottom = 1.0
	_btn_jump.offset_left = -210; _btn_jump.offset_right = -126
	_btn_jump.offset_top = -114; _btn_jump.offset_bottom = -30
	_foot_root.add_child(_btn_jump)

	_btn_fire = GraphicPad.new("fire", "إطلاق", _font)
	_btn_fire.anchor_left = 1.0; _btn_fire.anchor_right = 1.0
	_btn_fire.anchor_top = 1.0; _btn_fire.anchor_bottom = 1.0
	_btn_fire.offset_left = -120; _btn_fire.offset_right = -18
	_btn_fire.offset_top = -128; _btn_fire.offset_bottom = -26
	_foot_root.add_child(_btn_fire)

	_lbl_ammo = Label.new()
	_lbl_ammo.anchor_left = 1.0; _lbl_ammo.anchor_right = 1.0
	_lbl_ammo.anchor_top = 1.0; _lbl_ammo.anchor_bottom = 1.0
	_lbl_ammo.offset_left = -306; _lbl_ammo.offset_right = -18
	_lbl_ammo.offset_top = -254; _lbl_ammo.offset_bottom = -224
	_lbl_ammo.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_lbl_ammo.add_theme_font_size_override("font_size", 15)
	_lbl_ammo.add_theme_color_override("font_color", Color(1.0, 0.92, 0.45))
	_foot_root.add_child(_lbl_ammo)

	_crosshair = Control.new()
	_crosshair.anchor_left = 0.5; _crosshair.anchor_right = 0.5
	_crosshair.anchor_top = 0.5; _crosshair.anchor_bottom = 0.5
	_crosshair.offset_left = -16; _crosshair.offset_right = 16
	_crosshair.offset_top = -16; _crosshair.offset_bottom = 16
	_crosshair.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_crosshair.draw.connect(_draw_crosshair)
	_foot_root.add_child(_crosshair)

	_lbl_wave = Label.new()
	_lbl_wave.position = Vector2(16, 166)
	_lbl_wave.add_theme_font_size_override("font_size", 14)
	_lbl_wave.add_theme_color_override("font_color", Color(1.0, 0.48, 0.48))
	_lbl_wave.visible = false
	root.add_child(_lbl_wave)

	_boss_wrap = _make_card(Color(0.16, 0.04, 0.06, 0.90), Color(0.95, 0.24, 0.24, 0.95), 10)
	_boss_wrap.anchor_left = 0.5; _boss_wrap.anchor_right = 0.5
	_boss_wrap.offset_left = -220; _boss_wrap.offset_right = 220
	_boss_wrap.offset_top = 118; _boss_wrap.offset_bottom = 172
	_boss_wrap.visible = false
	root.add_child(_boss_wrap)
	var bv := VBoxContainer.new(); bv.add_theme_constant_override("separation", 4); _boss_wrap.add_child(bv)
	_boss_lbl = Label.new(); _boss_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_boss_lbl.add_theme_font_size_override("font_size", 14); _boss_lbl.add_theme_color_override("font_color", Color(1.0, 0.86, 0.35))
	bv.add_child(_boss_lbl)
	_boss_bar = _make_bar(Color(0.92, 0.16, 0.18)); _boss_bar.custom_minimum_size = Vector2(0, 12); bv.add_child(_boss_bar)

	# 6B. TOP-LAYER CENTER-BOTTOM CONTEXT BAR (Enter/Exit + SafeHouse + Tea Stall — always clickable!)
	_context_box = HBoxContainer.new()
	_context_box.anchor_left = 0.5; _context_box.anchor_right = 0.5
	_context_box.anchor_top = 1.0; _context_box.anchor_bottom = 1.0
	_context_box.offset_left = -240; _context_box.offset_right = 240
	_context_box.offset_top = -74; _context_box.offset_bottom = -20
	_context_box.alignment = BoxContainer.ALIGNMENT_CENTER
	_context_box.add_theme_constant_override("separation", 10)
	root.add_child(_context_box)

	_btn_enter_exit = _make_action_btn("نزول 🚶", Color(0.08, 0.52, 0.30, 0.96), func():
		_play_click(); toggle_vehicle_pressed.emit()
	)
	_btn_enter_exit.custom_minimum_size = Vector2(132, 48)
	_context_box.add_child(_btn_enter_exit)

	_btn_ctx_gate = _make_action_btn("🚪 البوابة", Color(0.56, 0.38, 0.08, 0.95), func(): _play_click(); safehouse_action_pressed.emit("gate"))
	_btn_ctx_gate.visible = false; _context_box.add_child(_btn_ctx_gate)
	_btn_ctx_outfit = _make_action_btn("👳 تغيير اللبس", Color(0.16, 0.36, 0.66, 0.95), func(): _play_click(); safehouse_action_pressed.emit("outfit"))
	_btn_ctx_outfit.visible = false; _context_box.add_child(_btn_ctx_outfit)
	_btn_ctx_sleep = _make_action_btn("🌙 نوم للصباح", Color(0.28, 0.18, 0.50, 0.95), func(): _play_click(); safehouse_action_pressed.emit("sleep"))
	_btn_ctx_sleep.visible = false; _context_box.add_child(_btn_ctx_sleep)
	_btn_ctx_tea = _make_action_btn("☕ شاي وجبنة", Color(0.64, 0.26, 0.08, 0.96), func(): _play_click(); tea_stall_pressed.emit())
	_btn_ctx_tea.visible = false; _context_box.add_child(_btn_ctx_tea)

	# 7. MODALS (Full Map + Fast Travel + Khartoum Smartphone)
	_build_full_map_modal(root)
	_build_fast_travel_panel(root)
	_phone = EchoPhoneUI.new()
	root.add_child(_phone)
	_phone.setup(_life, _font, story_mgr)
	_phone.landmark_fast_travel.connect(func(pos: Vector3, yaw: float, lbl: String): fast_travel_selected.emit(pos, yaw, lbl))
	_phone.landmark_gps.connect(func(pos: Vector3, _lbl: String): gps_waypoint_requested.emit(pos))
	_phone.summon_car_pressed.connect(func(): summon_car_pressed.emit())
	_phone.armory_buy_pressed.connect(func(item_id: String, cost: int): armory_buy_pressed.emit(item_id, cost))

# ==================== GLOBAL MULTI-TOUCH ROUTER (INSTANT RESPONSE, ZERO DROPPED TOUCHES!) ====================
func _is_modal_open() -> bool:
	return (_map_modal != null and _map_modal.visible) or (_ft_panel != null and _ft_panel.visible) or (_phone != null and _phone.visible)

func _hit_pad(ctrl: Control, pt: Vector2, pad := 16.0) -> bool:
	return ctrl != null and ctrl.is_visible_in_tree() and ctrl.get_global_rect().grow(pad).has_point(pt)

func _release_finger(fid: int) -> void:
	if not _touch_map.has(fid):
		return
	var tag: String = str(_touch_map[fid])
	_touch_map.erase(fid)
	match tag:
		"left": _btn_left.set_held(false)
		"right": _btn_right.set_held(false)
		"wheel": _steer_wheel.end_grab()
		"gas": _btn_gas.set_held(false)
		"brake": _btn_brake.set_held(false)
		"drift": _btn_drift.set_held(false)
		"nitro": _btn_nitro.set_held(false)
		"horn": _btn_horn.set_held(false)
		"joy": _joy.reset()
		"sprint": _btn_sprint.set_held(false)
		"jump": _btn_jump.set_held(false)
		"fire": _btn_fire.set_held(false)

func clear_all_touches() -> void:
	for fid in _touch_map.keys().duplicate():
		_release_finger(int(fid))

func _input(event: InputEvent) -> void:
	if not visible or _is_modal_open() or not _car or not _char:
		return

	if event is InputEventScreenTouch:
		var fid: int = event.index
		var pt: Vector2 = event.position
		if event.pressed:
			# Let bottom context buttons (Enter/Exit car, Gate, Outfit, Sleep, Tea) receive taps first!
			if _hit_pad(_btn_enter_exit, pt, 8.0) or _hit_pad(_btn_ctx_gate, pt, 6.0) or _hit_pad(_btn_ctx_outfit, pt, 6.0) or _hit_pad(_btn_ctx_sleep, pt, 6.0) or _hit_pad(_btn_ctx_tea, pt, 6.0):
				return
			if _car.is_player_driving:
				if _use_wheel and _hit_pad(_steer_wheel, pt, 22.0):
					_touch_map[fid] = "wheel"; _steer_wheel.begin_grab(pt); return
				if not _use_wheel and _hit_pad(_btn_left, pt, 16.0):
					_touch_map[fid] = "left"; _btn_left.set_held(true); return
				if not _use_wheel and _hit_pad(_btn_right, pt, 16.0):
					_touch_map[fid] = "right"; _btn_right.set_held(true); return
				if _hit_pad(_btn_gas, pt, 18.0):
					_touch_map[fid] = "gas"; _btn_gas.set_held(true); return
				if _hit_pad(_btn_brake, pt, 16.0):
					_touch_map[fid] = "brake"; _btn_brake.set_held(true); return
				if _hit_pad(_btn_drift, pt, 14.0):
					_touch_map[fid] = "drift"; _btn_drift.set_held(true); return
				if _hit_pad(_btn_nitro, pt, 14.0):
					_touch_map[fid] = "nitro"; _btn_nitro.set_held(true); return
				if _hit_pad(_btn_horn, pt, 16.0):
					_touch_map[fid] = "horn"; _btn_horn.set_held(true); return
				# Drag upper-center viewport in 3D Cockpit mode to look around inside the cabin!
				if _car.cam_mode == PlayerCar.CamMode.HOOD and pt.y > 110.0 and pt.y < get_viewport().get_visible_rect().size.y - 220.0:
					_touch_map[fid] = "cabin_look"; _look_last = pt; return
			else:
				if _hit_pad(_joy, pt, 24.0):
					_touch_map[fid] = "joy"; _joy.update_global(pt); return
				if _hit_pad(_btn_fire, pt, 16.0):
					_touch_map[fid] = "fire"; _btn_fire.set_held(true); return
				if _hit_pad(_btn_jump, pt, 14.0):
					_touch_map[fid] = "jump"; _btn_jump.set_held(true); return
				if _hit_pad(_btn_sprint, pt, 14.0):
					_touch_map[fid] = "sprint"; _btn_sprint.set_held(true); return
				# Right-half touch drag looks around when on foot (ignoring top toolbar area y < 110)
				if pt.x > get_viewport().get_visible_rect().size.x * 0.42 and pt.y > 110.0:
					_touch_map[fid] = "look"; _look_last = pt; return
		else:
			_release_finger(fid)

	elif event is InputEventScreenDrag:
		var fid: int = event.index
		if not _touch_map.has(fid):
			return
		var tag: String = str(_touch_map[fid])
		var pt: Vector2 = event.position
		if tag == "wheel":
			_steer_wheel.update_drag(pt)
		elif tag == "left" and not _use_wheel and _hit_pad(_btn_right, pt, 10.0):
			# Instant thumb-slide from Left arrow to Right arrow without lifting!
			_btn_left.set_held(false); _touch_map[fid] = "right"; _btn_right.set_held(true)
		elif tag == "right" and not _use_wheel and _hit_pad(_btn_left, pt, 10.0):
			_btn_right.set_held(false); _touch_map[fid] = "left"; _btn_left.set_held(true)
		elif tag == "joy":
			_joy.update_global(pt)
		elif tag == "look" and _char.active:
			var d := pt - _look_last
			_look_last = pt
			_char.add_look_delta(d.x, d.y)
		elif tag == "cabin_look" and _car.is_player_driving:
			var dc := pt - _look_last
			_look_last = pt
			_car.add_cabin_look_delta(dc.x, dc.y)

func set_steering_wheel_mode(use_wheel: bool) -> void:
	_use_wheel = use_wheel
	clear_all_touches()
	if _arrow_steer_box: _arrow_steer_box.visible = not _use_wheel
	if _steer_wheel: _steer_wheel.visible = _use_wheel
	if _btn_steer_hud: _btn_steer_hud.text = "🎡 دركسيون" if _use_wheel else "◀▶ أسهم"

func _build_full_map_modal(root: Control) -> void:
	_map_modal = _make_card(Color(0.04, 0.07, 0.12, 0.96), Color(0.92, 0.72, 0.20, 0.95), 14)
	_map_modal.anchor_left = 0.06; _map_modal.anchor_right = 0.94
	_map_modal.anchor_top = 0.06; _map_modal.anchor_bottom = 0.94
	_map_modal.visible = false
	root.add_child(_map_modal)

	var vb := VBoxContainer.new(); vb.add_theme_constant_override("separation", 8); _map_modal.add_child(vb)
	var hdr := HBoxContainer.new(); hdr.add_theme_constant_override("separation", 8); vb.add_child(hdr)
	var ttl := Label.new()
	ttl.text = "خريطة الخرطوم الأصلية 1:8 — اضغط أي مكان لتحديد مسار GPS"
	ttl.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	ttl.add_theme_font_size_override("font_size", 16)
	ttl.add_theme_color_override("font_color", Color(1.0, 0.92, 0.45))
	hdr.add_child(ttl)
	hdr.add_child(_make_action_btn("تكبير +", Color(0.14, 0.24, 0.36, 0.94), func(): _full_map.zoom_by(1.30)))
	hdr.add_child(_make_action_btn("تصغير -", Color(0.14, 0.24, 0.36, 0.94), func(): _full_map.zoom_by(0.76)))
	hdr.add_child(_make_action_btn("إلغاء GPS", Color(0.45, 0.16, 0.42, 0.94), func(): _play_click(); gps_clear_requested.emit()))
	hdr.add_child(_make_action_btn("إغلاق ✕", Color(0.62, 0.14, 0.16, 0.94), func(): _play_click(); _map_modal.visible = false))

	_full_map = KhartoumFullMap.new()
	_full_map.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_full_map.size_flags_vertical = Control.SIZE_EXPAND_FILL
	_full_map.setup(_world.data, _font)
	_full_map.waypoint_picked.connect(func(wp: Vector3): _play_click(); gps_waypoint_requested.emit(wp))
	vb.add_child(_full_map)

func toggle_phone(tab_name := "") -> void:
	clear_all_touches()
	_ft_panel.visible = false
	_map_modal.visible = false
	if _phone.visible and tab_name == "":
		_phone.visible = false
	else:
		_phone.open_tab(tab_name)

func toggle_full_map() -> void:
	clear_all_touches()
	_ft_panel.visible = false
	if _phone: _phone.visible = false
	_map_modal.visible = not _map_modal.visible
	if _map_modal.visible:
		var pos := _car.position if _car.is_player_driving else _char.position
		_full_map.center_on(pos)

func sync_gps_visuals(route: PackedVector2Array, wp: Vector3, active: bool, dist_m: int) -> void:
	_minimap.set_gps(route, wp, active)
	_full_map.set_gps(route, wp, active)
	if active:
		_lbl_gps.text = "مسار GPS نشط — المسافة: %d متر" % dist_m
		_lbl_gps.visible = true
	else:
		_lbl_gps.visible = false

func set_driving_mode(driving: bool) -> void:
	clear_all_touches()
	_drive_root.visible = driving
	_foot_root.visible = not driving
	if driving:
		_lbl_veh.text = _car.get_vehicle_name()
		_btn_enter_exit.text = "نزول 🚶"
		_btn_enter_exit.visible = true
		_btn_ctx_gate.visible = false
		_btn_ctx_outfit.visible = false
		_btn_ctx_sleep.visible = false
	else:
		_lbl_veh.text = "على الأقدام • " + _char.outfit_names[_char.outfit_index]
		_btn_enter_exit.text = "ركوب 🚗"

func _build_fast_travel_panel(root: Control) -> void:
	_ft_panel = _make_card(Color(0.05, 0.08, 0.14, 0.95), Color(0.92, 0.72, 0.20, 0.95), 16)
	_ft_panel.anchor_left = 0.5; _ft_panel.anchor_right = 0.5
	_ft_panel.anchor_top = 0.5; _ft_panel.anchor_bottom = 0.5
	_ft_panel.offset_left = -330; _ft_panel.offset_right = 330
	_ft_panel.offset_top = -230; _ft_panel.offset_bottom = 230
	_ft_panel.visible = false
	root.add_child(_ft_panel)

	var vb := VBoxContainer.new(); vb.add_theme_constant_override("separation", 10); _ft_panel.add_child(vb)
	var hdr := HBoxContainer.new(); vb.add_child(hdr)
	var title := Label.new()
	title.text = "الانتقال السريع — خريطة الخرطوم الأصلية 1:8"
	title.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	title.add_theme_font_size_override("font_size", 18)
	title.add_theme_color_override("font_color", Color(1.0, 0.92, 0.45))
	hdr.add_child(title)
	hdr.add_child(_make_action_btn("إغلاق ✕", Color(0.62, 0.14, 0.16, 0.92), func(): _play_click(); _ft_panel.visible = false))

	var sc := ScrollContainer.new(); sc.size_flags_vertical = Control.SIZE_EXPAND_FILL; vb.add_child(sc)
	var grid := GridContainer.new(); grid.columns = 2; grid.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	grid.add_theme_constant_override("h_separation", 10); grid.add_theme_constant_override("v_separation", 8)
	sc.add_child(grid)

	var hubs := [
		["منزلك الآمن — شرق النيل", Vector3(882, 0, 1), PI * 0.5],
		["القصر الجمهوري — وسط الخرطوم", Vector3(-51, 0, -98), PI * 0.5],
		["برج الفاتح والمقرن", Vector3(-355, 0, -212), -1.2],
		["السوق العربي والمسجد الكبير", Vector3(-118, 0, -68), 0.0],
		["جامعة الخرطوم", Vector3(158, 0, -130), PI],
		["مطار الخرطوم الدولي", Vector3(204, 0, 76), PI * 0.5],
		["الساحة الخضراء", Vector3(252, 0, 344), 0.0],
		["الميناء البري — الصحافة", Vector3(107, 0, 628), 0.0],
		["عفراء مول وحي الرياض", Vector3(508, 0, 424), 0.0],
		["جزيرة توتي", Vector3(-395, 0, -356), 0.0],
		["جامع بحري والمحطة الوسطى", Vector3(-4, 0, -708), 0.0],
		["أم درمان وقبة المهدي", Vector3(-618, 0, -718), PI * 0.5],
		["إستاد المريخ (أم درمان)", Vector3(-718, 0, -599), PI * 0.5],
		["إستاد الهلال (أم درمان)", Vector3(-752, 0, -772), PI * 0.5],
		["كبري الحلفايا — كرري", Vector3(-52, 0, -1258), PI * 0.5],
		["الكلاكلة — طريق جبل أولياء", Vector3(-655, 0, 1565), 0.0]
	]
	for h in hubs:
		var lbl: String = h[0]; var pos: Vector3 = h[1]; var yaw: float = h[2]
		var b := _make_action_btn(lbl, Color(0.11, 0.17, 0.26, 0.94), func():
			_play_click(); _ft_panel.visible = false
			fast_travel_selected.emit(pos, yaw, lbl)
		)
		b.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		grid.add_child(b)

func _make_card(bg: Color, border: Color, radius := 14) -> PanelContainer:
	var pc := PanelContainer.new()
	var sb := StyleBoxFlat.new(); sb.bg_color = bg; sb.border_color = border
	sb.set_border_width_all(2); sb.set_corner_radius_all(radius); sb.set_content_margin_all(8)
	sb.shadow_color = Color(0.0, 0.0, 0.0, 0.45); sb.shadow_size = 8
	pc.add_theme_stylebox_override("panel", sb)
	return pc

func _make_pill(txt: String, bg: Color, cb: Callable) -> Button:
	var b := Button.new(); b.text = txt; b.custom_minimum_size = Vector2(0, 38)
	b.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	var sb := StyleBoxFlat.new(); sb.bg_color = bg; sb.border_color = Color(0.96, 0.78, 0.24, 0.82)
	sb.border_width_bottom = 3; sb.border_width_top = 1; sb.border_width_left = 1; sb.border_width_right = 1
	sb.set_corner_radius_all(15); sb.set_content_margin_all(6)
	sb.shadow_color = Color(0.0, 0.0, 0.0, 0.35); sb.shadow_size = 4
	b.add_theme_stylebox_override("normal", sb)
	var sbh: StyleBoxFlat = sb.duplicate() as StyleBoxFlat; sbh.bg_color = bg.lightened(0.20); sbh.border_color = Color(1.0, 0.94, 0.55)
	b.add_theme_stylebox_override("hover", sbh); b.add_theme_stylebox_override("pressed", sbh)
	b.add_theme_font_size_override("font_size", 13); b.add_theme_color_override("font_color", Color.WHITE)
	b.pressed.connect(cb)
	return b

func _make_action_btn(txt: String, bg: Color, cb: Callable) -> Button:
	var b := Button.new(); b.text = txt; b.custom_minimum_size = Vector2(0, 42)
	var sb := StyleBoxFlat.new(); sb.bg_color = bg; sb.border_color = Color(0.96, 0.78, 0.24, 0.85)
	sb.border_width_bottom = 3; sb.border_width_top = 1; sb.border_width_left = 1; sb.border_width_right = 1
	sb.set_corner_radius_all(13); sb.set_content_margin_all(8)
	sb.shadow_color = Color(0.0, 0.0, 0.0, 0.42); sb.shadow_size = 6
	b.add_theme_stylebox_override("normal", sb)
	var sbh: StyleBoxFlat = sb.duplicate() as StyleBoxFlat; sbh.bg_color = bg.lightened(0.18); sbh.border_color = Color(1.0, 0.95, 0.60)
	b.add_theme_stylebox_override("hover", sbh); b.add_theme_stylebox_override("pressed", sbh)
	b.add_theme_font_size_override("font_size", 15); b.add_theme_color_override("font_color", Color.WHITE)
	b.pressed.connect(cb)
	return b

func _make_bar(fill_col: Color) -> ProgressBar:
	var pb := ProgressBar.new()
	pb.min_value = 0.0; pb.max_value = 100.0; pb.value = 100.0; pb.show_percentage = false
	pb.size_flags_horizontal = Control.SIZE_EXPAND_FILL; pb.custom_minimum_size = Vector2(0, 9)
	var bg := StyleBoxFlat.new(); bg.bg_color = Color(0.10, 0.12, 0.16, 0.9); bg.set_corner_radius_all(4)
	var fg := StyleBoxFlat.new(); fg.bg_color = fill_col; fg.set_corner_radius_all(4)
	pb.add_theme_stylebox_override("background", bg); pb.add_theme_stylebox_override("fill", fg)
	return pb

func _draw_crosshair() -> void:
	var c := _crosshair.size * 0.5
	var col := Color(1.0, 0.25, 0.25) if _crosshair_hit_t > 0.0 else Color(1.0, 1.0, 1.0, 0.85)
	_crosshair.draw_line(c + Vector2(-10, 0), c + Vector2(-3, 0), col, 2.0)
	_crosshair.draw_line(c + Vector2(3, 0), c + Vector2(10, 0), col, 2.0)
	_crosshair.draw_line(c + Vector2(0, -10), c + Vector2(0, -3), col, 2.0)
	_crosshair.draw_line(c + Vector2(0, 3), c + Vector2(0, 10), col, 2.0)

func flash_hitmarker() -> void:
	_crosshair_hit_t = 0.14
	if _crosshair: _crosshair.queue_redraw()

func is_fire_held() -> bool:
	return _btn_fire != null and _btn_fire.is_held

func update_vitals(hp_val: float, armor_val: float, _meds: int) -> void:
	if _hp_bar: _hp_bar.value = hp_val
	if _armor_bar: _armor_bar.value = armor_val

func update_ammo(wpn_name: String, mag: int, res: int, reloading: bool) -> void:
	if _lbl_ammo:
		_lbl_ammo.text = "%s • جاري التعمير..." % wpn_name if reloading else "%s • %d / %d" % [wpn_name, mag, res]

func update_wave_badge(show_badge: bool, wave_n: int, kills_n: int) -> void:
	if _lbl_wave:
		_lbl_wave.visible = show_badge
		_lbl_wave.text = "الموجة %d • الأصداء: %d" % [wave_n, kills_n]

func update_boss_bar(bname: String, hp_v: float, max_v: float, show_b: bool) -> void:
	if _boss_wrap:
		_boss_wrap.visible = show_b
		if show_b:
			_boss_lbl.text = bname
			_boss_bar.max_value = maxf(1.0, max_v)
			_boss_bar.value = clampf(hp_v, 0.0, max_v)

func _play_click() -> void:
	if _click_sfx and _click_sfx.stream: _click_sfx.play()

func show_toast(msg: String) -> void:
	_lbl_toast.text = msg; _lbl_toast.visible = true; _toast_t = 3.2

func _process(delta: float) -> void:
	if not _car or not _world or not _char:
		return

	var driving := _car.is_player_driving
	var focus_pos := _car.position if driving else _char.position
	var focus_yaw := _car.heading if driving else _char.cam_yaw

	if driving:
		if _use_wheel:
			_steer_wheel.tick_return(delta)
			_car.touch_steer = _steer_wheel.steer_value
		else:
			var s := 0.0
			if _btn_left.is_held: s += 1.0
			if _btn_right.is_held: s -= 1.0
			_car.touch_steer = s
		_car.touch_throttle = 1.0 if _btn_gas.is_held else 0.0
		_car.touch_brake = 1.0 if _btn_brake.is_held else 0.0
		_car.touch_drift = _btn_drift.is_held
		_car.touch_nitro = _btn_nitro.is_held
		_car.touch_horn = _btn_horn.is_held

		_speedo.kmh = _car.get_speed_kmh()
		_speedo.gear_txt = _car.get_gear_label()
		_speedo.nitro_pct = _car.nitro
		_speedo.rpm_val = _car.rpm_norm
		_speedo.queue_redraw()

		# Phase 7 uses REAL 3D Cockpit Interiors + Soldier Hands IK, so keep old 2D overlay hidden!
		_cockpit_wheel.visible = false
	else:
		_cockpit_wheel.visible = false
		_char.touch_move = _joy.value
		_char.touch_sprint = _btn_sprint.is_held
		if _btn_jump.just_pressed:
			_char.touch_jump = true
			_btn_jump.just_pressed = false
		var dist_car := _char.position.distance_to(_car.position)
		_btn_enter_exit.visible = dist_car <= 7.5
		var dist_gate := _char.position.distance_to(_world.get_safehouse_gate_pos())
		_btn_ctx_gate.visible = dist_gate <= 8.0
		_btn_ctx_gate.text = "قفل البوابة" if _world.safe_gate_open else "فتح البوابة"
		var dist_porch := _char.position.distance_to(_world.get_safehouse_porch_pos())
		_btn_ctx_outfit.visible = dist_porch <= 7.5
		_btn_ctx_sleep.visible = dist_porch <= 7.5

	var fps := int(Engine.get_frames_per_second())
	_lbl_fps.text = "%d FPS" % fps
	_lbl_fps.add_theme_color_override("font_color", Color(0.32, 0.94, 0.52) if fps >= 45 else (Color(0.98, 0.80, 0.22) if fps >= 30 else Color(0.95, 0.30, 0.30)))
	_lbl_district.text = _world.get_district_name(focus_pos.x, focus_pos.z)
	if _life:
		_lbl_clock_cash.text = "%s • %d ج.س" % [_life.get_clock_text(), _life.cash]
	_btn_ctx_tea.visible = _world.is_near_tea_stall(focus_pos.x, focus_pos.z)
	_minimap.update_state(delta, focus_pos, focus_yaw, _car.position)

	if _map_modal.visible:
		_full_map.player_pos = focus_pos
		_full_map.player_yaw = focus_yaw
		_full_map.car_pos = _car.position
		_full_map.queue_redraw()

	if _crosshair_hit_t > 0.0:
		_crosshair_hit_t -= delta
		if _crosshair_hit_t <= 0.0 and _crosshair: _crosshair.queue_redraw()
	if _toast_t > 0.0:
		_toast_t -= delta
		if _toast_t <= 0.0: _lbl_toast.visible = false
