extends CanvasLayer
class_name GameHUD

# ==================== NATIVE GODOT 4.3 ARABIC MOBILE HUD (PHASE 2) ====================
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

class TouchPadBtn extends PanelContainer:
	var is_held: bool = false
	var just_pressed: bool = false
	var _finger_id: int = -1
	var _normal_sb: StyleBoxFlat
	var _pressed_sb: StyleBoxFlat
	var _lbl: Label

	func _init(txt: String, bg: Color, border: Color, font_sz := 20) -> void:
		mouse_filter = Control.MOUSE_FILTER_STOP
		_normal_sb = StyleBoxFlat.new()
		_normal_sb.bg_color = bg; _normal_sb.border_color = border
		_normal_sb.set_border_width_all(2); _normal_sb.set_corner_radius_all(14)
		_pressed_sb = _normal_sb.duplicate()
		_pressed_sb.bg_color = bg.lightened(0.26); _pressed_sb.border_color = Color(1.0, 0.92, 0.35)
		add_theme_stylebox_override("panel", _normal_sb)
		_lbl = Label.new()
		_lbl.text = txt; _lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER; _lbl.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
		_lbl.add_theme_font_size_override("font_size", font_sz); _lbl.add_theme_color_override("font_color", Color.WHITE)
		_lbl.mouse_filter = Control.MOUSE_FILTER_IGNORE
		add_child(_lbl)

	func _set_state(down: bool) -> void:
		if down and not is_held: just_pressed = true
		is_held = down
		add_theme_stylebox_override("panel", _pressed_sb if down else _normal_sb)

	func _gui_input(event: InputEvent) -> void:
		if event is InputEventScreenTouch:
			if event.pressed and _finger_id == -1:
				_finger_id = event.index; _set_state(true)
			elif not event.pressed and event.index == _finger_id:
				_finger_id = -1; _set_state(false)
		elif event is InputEventMouseButton and event.button_index == MOUSE_BUTTON_LEFT:
			_set_state(event.pressed)

class VirtualJoystick extends Control:
	var value: Vector2 = Vector2.ZERO # x=right, y=up
	var _finger_id: int = -1
	var _knob_pos: Vector2 = Vector2.ZERO
	var _radius: float = 54.0

	func _init() -> void:
		custom_minimum_size = Vector2(148, 148)
		mouse_filter = Control.MOUSE_FILTER_STOP

	func _update_knob(local_pt: Vector2) -> void:
		var center := size * 0.5
		var d := local_pt - center
		if d.length() > _radius:
			d = d.normalized() * _radius
		_knob_pos = d
		value = Vector2(d.x / _radius, -d.y / _radius)
		queue_redraw()

	func _reset() -> void:
		_finger_id = -1; _knob_pos = Vector2.ZERO; value = Vector2.ZERO
		queue_redraw()

	func _gui_input(event: InputEvent) -> void:
		if event is InputEventScreenTouch:
			if event.pressed and _finger_id == -1:
				_finger_id = event.index; _update_knob(event.position)
			elif not event.pressed and event.index == _finger_id:
				_reset()
		elif event is InputEventScreenDrag and event.index == _finger_id:
			_update_knob(event.position)
		elif event is InputEventMouseButton and event.button_index == MOUSE_BUTTON_LEFT:
			if event.pressed: _finger_id = 99; _update_knob(event.position)
			else: _reset()
		elif event is InputEventMouseMotion and _finger_id == 99:
			_update_knob(event.position)

	func _draw() -> void:
		var c := size * 0.5
		draw_circle(c, _radius + 8.0, Color(0.06, 0.10, 0.16, 0.65))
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
		# Dark dashboard hood rim
		draw_rect(Rect2(Vector2(0, size.y - 54), Vector2(size.x, 54)), Color(0.06, 0.07, 0.09, 0.88), true)
		var c := Vector2(cx, cy)
		var ang := -steer_val * 1.15
		draw_arc(c, r, 0.0, TAU, 36, Color(0.12, 0.13, 0.16, 0.96), 16.0)
		draw_arc(c, r, 0.0, TAU, 36, Color(0.28, 0.30, 0.34, 0.85), 3.0)
		# Rotating 3 spokes
		for a_off in [0.0, 2.2, -2.2]:
			var dir := Vector2(sin(ang + a_off), -cos(ang + a_off))
			draw_line(c + dir * 24.0, c + dir * (r - 6.0), Color(0.18, 0.20, 0.24, 0.96), 11.0)
		# Center horn hub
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

var _lbl_district: Label
var _lbl_speed: Label
var _lbl_fps: Label
var _lbl_veh: Label
var _lbl_clock_cash: Label
var _lbl_gps: Label
var _lbl_ammo: Label
var _lbl_wave: Label
var _hp_bar: ProgressBar
var _armor_bar: ProgressBar
var _boss_wrap: PanelContainer
var _boss_lbl: Label
var _boss_bar: ProgressBar
var _crosshair: Control
var _crosshair_hit_t: float = 0.0
var _btn_fire: TouchPadBtn
var _lbl_toast: Label
var _toast_t: float = 0.0
var _click_sfx: AudioStreamPlayer

# Driving vs On-Foot control roots
var _drive_root: Control
var _foot_root: Control
var _look_pad: Control
var _look_finger: int = -1
var _look_last: Vector2 = Vector2.ZERO

var _btn_left: TouchPadBtn
var _btn_right: TouchPadBtn
var _btn_gas: TouchPadBtn
var _btn_brake: TouchPadBtn
var _btn_drift: TouchPadBtn
var _btn_nitro: TouchPadBtn

var _joy: VirtualJoystick
var _btn_sprint: TouchPadBtn
var _btn_jump: TouchPadBtn
var _btn_enter_exit: Button
var _context_box: HBoxContainer
var _btn_ctx_gate: Button
var _btn_ctx_outfit: Button
var _btn_ctx_sleep: Button
var _btn_ctx_tea: Button

func setup(world: KhartoumWorld, car: PlayerCar, pchar: PlayerCharacter, life: KhartoumLifeManager, arabic_font: Font) -> void:
	_world = world
	_car = car
	_char = pchar
	_life = life
	_font = arabic_font

	_click_sfx = AudioStreamPlayer.new()
	if ResourceLoader.exists("res://audio/click.wav"):
		_click_sfx.stream = load("res://audio/click.wav")
		_click_sfx.volume_db = -8.0
		add_child(_click_sfx)

	var root := Control.new()
	root.set_anchors_preset(Control.PRESET_FULL_RECT)
	root.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var theme := Theme.new()
	theme.default_font = _font; theme.default_font_size = 17
	root.theme = theme
	add_child(root)

	# 0. Cockpit Steering Wheel Overlay (visible only in HOOD/Cockpit camera while driving!)
	_cockpit_wheel = CockpitWheelOverlay.new()
	_cockpit_wheel.set_anchors_preset(Control.PRESET_FULL_RECT)
	_cockpit_wheel.visible = false
	root.add_child(_cockpit_wheel)

	# 0b. Right-Half Screen Touch Camera Look Pad (active only when On-Foot!)
	_look_pad = Control.new()
	_look_pad.anchor_left = 0.42; _look_pad.anchor_right = 1.0
	_look_pad.anchor_top = 0.0; _look_pad.anchor_bottom = 1.0
	_look_pad.mouse_filter = Control.MOUSE_FILTER_STOP
	_look_pad.visible = false
	_look_pad.gui_input.connect(_on_look_pad_input)
	root.add_child(_look_pad)

	# 1. TOP-LEFT ROTATING MINIMAP (Tap to Open Full Interactive Khartoum Map!)
	var radar_box := _make_card(Color(0.05, 0.08, 0.14, 0.85), Color(0.92, 0.72, 0.20, 0.8), 10)
	radar_box.position = Vector2(18, 16)
	radar_box.custom_minimum_size = Vector2(214, 158)
	root.add_child(radar_box)

	var rv := VBoxContainer.new()
	rv.add_theme_constant_override("separation", 4)
	radar_box.add_child(rv)

	_lbl_district = Label.new()
	_lbl_district.text = "حي النصر • شرق النيل"
	_lbl_district.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_lbl_district.add_theme_font_size_override("font_size", 14)
	_lbl_district.add_theme_color_override("font_color", Color(1.0, 0.92, 0.45))
	rv.add_child(_lbl_district)

	_minimap = KhartoumMinimap.new()
	_minimap.custom_minimum_size = Vector2(196, 114)
	_minimap.setup(_world.data)
	_minimap.minimap_clicked.connect(toggle_full_map)
	rv.add_child(_minimap)

	var v_row := HBoxContainer.new(); v_row.add_theme_constant_override("separation", 6); rv.add_child(v_row)
	_hp_bar = _make_bar(Color(0.88, 0.18, 0.20))
	_armor_bar = _make_bar(Color(0.20, 0.66, 0.96))
	v_row.add_child(_hp_bar); v_row.add_child(_armor_bar)

	# 2. TOP-CENTER STRIP (FPS + Mode/Vehicle + Speed + GPS Distance)
	var top_bar := _make_card(Color(0.05, 0.08, 0.14, 0.84), Color(0.92, 0.72, 0.20, 0.75), 12)
	top_bar.anchor_left = 0.5; top_bar.anchor_right = 0.5
	top_bar.offset_left = -320; top_bar.offset_right = 320
	top_bar.offset_top = 12; top_bar.offset_bottom = 58
	root.add_child(top_bar)

	var th := HBoxContainer.new()
	th.alignment = BoxContainer.ALIGNMENT_CENTER
	th.add_theme_constant_override("separation", 16)
	top_bar.add_child(th)

	_lbl_fps = Label.new(); _lbl_fps.text = "60 FPS"; _lbl_fps.add_theme_font_size_override("font_size", 15)
	_lbl_fps.add_theme_color_override("font_color", Color(0.32, 0.94, 0.52)); th.add_child(_lbl_fps)

	_lbl_veh = Label.new(); _lbl_veh.text = _car.get_vehicle_name(); _lbl_veh.add_theme_font_size_override("font_size", 15)
	_lbl_veh.add_theme_color_override("font_color", Color(1.0, 0.94, 0.72)); th.add_child(_lbl_veh)

	_lbl_speed = Label.new(); _lbl_speed.text = "0 كم/س"; _lbl_speed.add_theme_font_size_override("font_size", 17)
	_lbl_speed.add_theme_color_override("font_color", Color(0.45, 0.85, 1.0)); th.add_child(_lbl_speed)

	_lbl_clock_cash = Label.new(); _lbl_clock_cash.text = "15:15 • 1200 ج.س"; _lbl_clock_cash.add_theme_font_size_override("font_size", 15)
	_lbl_clock_cash.add_theme_color_override("font_color", Color(0.45, 1.0, 0.58)); th.add_child(_lbl_clock_cash)

	# GPS Distance Pill
	_lbl_gps = Label.new()
	_lbl_gps.anchor_left = 0.5; _lbl_gps.anchor_right = 0.5
	_lbl_gps.offset_left = -180; _lbl_gps.offset_right = 180
	_lbl_gps.offset_top = 64; _lbl_gps.offset_bottom = 92
	_lbl_gps.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_lbl_gps.add_theme_font_size_override("font_size", 15)
	_lbl_gps.add_theme_color_override("font_color", Color(0.98, 0.55, 0.95))
	_lbl_gps.visible = false
	root.add_child(_lbl_gps)

	# Toast Notification
	_lbl_toast = Label.new()
	_lbl_toast.anchor_left = 0.5; _lbl_toast.anchor_right = 0.5
	_lbl_toast.offset_left = -280; _lbl_toast.offset_right = 280
	_lbl_toast.offset_top = 96; _lbl_toast.offset_bottom = 132
	_lbl_toast.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_lbl_toast.add_theme_font_size_override("font_size", 18)
	_lbl_toast.add_theme_color_override("font_color", Color(1.0, 0.94, 0.45))
	_lbl_toast.visible = false
	root.add_child(_lbl_toast)

	# 3. TOP-RIGHT QUICK BUTTONS
	var actions := VBoxContainer.new()
	actions.anchor_left = 1.0; actions.anchor_right = 1.0
	actions.offset_left = -196; actions.offset_right = -16
	actions.offset_top = 14; actions.offset_bottom = 320
	actions.add_theme_constant_override("separation", 7)
	root.add_child(actions)

	actions.add_child(_make_action_btn("القائمة الرئيسية ☰", Color(0.20, 0.22, 0.28, 0.94), func():
		_play_click(); pause_pressed.emit()
	))
	actions.add_child(_make_action_btn("تلفون الخرطوم (بنكك/ترحال)", Color(0.08, 0.50, 0.28, 0.95), func():
		_play_click(); toggle_phone()
	))
	actions.add_child(_make_action_btn("خريطة الخرطوم وGPS", Color(0.46, 0.14, 0.56, 0.92), func():
		_play_click(); toggle_full_map()
	))
	actions.add_child(_make_action_btn("تغيير السيارة (4)", Color(0.55, 0.32, 0.08, 0.90), func():
		_play_click()
		var vname := _car.cycle_vehicle()
		if _car.is_player_driving: _lbl_veh.text = vname
		show_toast("تم تبديل المركبة: " + vname)
	))
	actions.add_child(_make_action_btn("تغيير الكاميرا", Color(0.18, 0.24, 0.34, 0.90), func():
		_play_click()
		if _car.is_player_driving: show_toast(_car.cycle_camera())
		else: show_toast("اسحب يمين الشاشة لتدوير الكاميرا حول الشخصية")
	))
	actions.add_child(_make_action_btn("نهار / غروب / ليل", Color(0.24, 0.16, 0.38, 0.90), func():
		_play_click(); time_cycle_pressed.emit()
	))

	# 4. CENTER-BOTTOM CONTEXT BUTTONS (Enter/Exit Vehicle + SafeHouse Gate / Outfit / Sleep!)
	_context_box = HBoxContainer.new()
	_context_box.anchor_left = 0.5; _context_box.anchor_right = 0.5
	_context_box.anchor_top = 1.0; _context_box.anchor_bottom = 1.0
	_context_box.offset_left = -220; _context_box.offset_right = 220
	_context_box.offset_top = -148; _context_box.offset_bottom = -96
	_context_box.alignment = BoxContainer.ALIGNMENT_CENTER
	_context_box.add_theme_constant_override("separation", 10)
	root.add_child(_context_box)

	_btn_enter_exit = _make_action_btn("نزول من السيارة", Color(0.12, 0.44, 0.30, 0.92), func():
		_play_click(); toggle_vehicle_pressed.emit()
	)
	_btn_enter_exit.custom_minimum_size = Vector2(142, 46)
	_context_box.add_child(_btn_enter_exit)

	_btn_ctx_gate = _make_action_btn("البوابة", Color(0.54, 0.38, 0.08, 0.92), func():
		_play_click(); safehouse_action_pressed.emit("gate")
	)
	_btn_ctx_gate.visible = false
	_context_box.add_child(_btn_ctx_gate)

	_btn_ctx_outfit = _make_action_btn("تغيير اللبس", Color(0.16, 0.34, 0.62, 0.92), func():
		_play_click(); safehouse_action_pressed.emit("outfit")
	)
	_btn_ctx_outfit.visible = false
	_context_box.add_child(_btn_ctx_outfit)

	_btn_ctx_sleep = _make_action_btn("نوم للصباح", Color(0.28, 0.18, 0.48, 0.92), func():
		_play_click(); safehouse_action_pressed.emit("sleep")
	)
	_btn_ctx_sleep.visible = false
	_context_box.add_child(_btn_ctx_sleep)

	_btn_ctx_tea = _make_action_btn("شاي وجبنة (25 ج.س)", Color(0.62, 0.26, 0.08, 0.95), func():
		_play_click(); tea_stall_pressed.emit()
	)
	_btn_ctx_tea.visible = false
	_context_box.add_child(_btn_ctx_tea)

	# 5. DRIVING CONTROLS ROOT
	_drive_root = Control.new()
	_drive_root.set_anchors_preset(Control.PRESET_FULL_RECT)
	_drive_root.mouse_filter = Control.MOUSE_FILTER_IGNORE
	root.add_child(_drive_root)

	var steer_row := HBoxContainer.new()
	steer_row.anchor_top = 1.0; steer_row.anchor_bottom = 1.0
	steer_row.offset_left = 22; steer_row.offset_right = 290
	steer_row.offset_top = -124; steer_row.offset_bottom = -22
	steer_row.add_theme_constant_override("separation", 16)
	_drive_root.add_child(steer_row)

	_btn_left = TouchPadBtn.new("◀", Color(0.08, 0.12, 0.20, 0.78), Color(0.92, 0.72, 0.20, 0.8), 32)
	_btn_left.custom_minimum_size = Vector2(118, 96); steer_row.add_child(_btn_left)
	_btn_right = TouchPadBtn.new("▶", Color(0.08, 0.12, 0.20, 0.78), Color(0.92, 0.72, 0.20, 0.8), 32)
	_btn_right.custom_minimum_size = Vector2(118, 96); steer_row.add_child(_btn_right)

	var horn_btn := _make_action_btn("بوري", Color(0.62, 0.44, 0.08, 0.88), func(): _car.play_horn())
	horn_btn.anchor_top = 1.0; horn_btn.anchor_bottom = 1.0
	horn_btn.offset_left = 22; horn_btn.offset_right = 116
	horn_btn.offset_top = -176; horn_btn.offset_bottom = -134
	_drive_root.add_child(horn_btn)

	var pedal_box := VBoxContainer.new()
	pedal_box.anchor_left = 1.0; pedal_box.anchor_right = 1.0
	pedal_box.anchor_top = 1.0; pedal_box.anchor_bottom = 1.0
	pedal_box.offset_left = -268; pedal_box.offset_right = -20
	pedal_box.offset_top = -206; pedal_box.offset_bottom = -20
	pedal_box.add_theme_constant_override("separation", 12)
	_drive_root.add_child(pedal_box)

	var top_ped := HBoxContainer.new(); top_ped.add_theme_constant_override("separation", 12); pedal_box.add_child(top_ped)
	_btn_drift = TouchPadBtn.new("تفحيط", Color(0.55, 0.28, 0.08, 0.82), Color(0.98, 0.65, 0.20, 0.85), 18)
	_btn_drift.custom_minimum_size = Vector2(114, 62); top_ped.add_child(_btn_drift)
	_btn_nitro = TouchPadBtn.new("نيترو", Color(0.08, 0.36, 0.65, 0.84), Color(0.32, 0.82, 1.0, 0.9), 18)
	_btn_nitro.custom_minimum_size = Vector2(114, 62); top_ped.add_child(_btn_nitro)

	var bot_ped := HBoxContainer.new(); bot_ped.add_theme_constant_override("separation", 12); pedal_box.add_child(bot_ped)
	_btn_brake = TouchPadBtn.new("فرامل", Color(0.58, 0.12, 0.14, 0.84), Color(0.96, 0.38, 0.38, 0.9), 20)
	_btn_brake.custom_minimum_size = Vector2(114, 102); bot_ped.add_child(_btn_brake)
	_btn_gas = TouchPadBtn.new("بنزين", Color(0.08, 0.48, 0.24, 0.88), Color(0.34, 0.95, 0.54, 0.95), 22)
	_btn_gas.custom_minimum_size = Vector2(114, 102); bot_ped.add_child(_btn_gas)

	# 6. ON-FOOT CONTROLS ROOT (Virtual Joystick + Sprint + Jump)
	_foot_root = Control.new()
	_foot_root.set_anchors_preset(Control.PRESET_FULL_RECT)
	_foot_root.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_foot_root.visible = false
	root.add_child(_foot_root)

	_joy = VirtualJoystick.new()
	_joy.anchor_top = 1.0; _joy.anchor_bottom = 1.0
	_joy.offset_left = 26; _joy.offset_right = 178
	_joy.offset_top = -178; _joy.offset_bottom = -26
	_foot_root.add_child(_joy)

	# On-Foot Combat & Movement Pad (Fire, Reload, Switch Weapon, Heal, Sprint, Jump!)
	var foot_v := VBoxContainer.new()
	foot_v.anchor_left = 1.0; foot_v.anchor_right = 1.0
	foot_v.anchor_top = 1.0; foot_v.anchor_bottom = 1.0
	foot_v.offset_left = -316; foot_v.offset_right = -18
	foot_v.offset_top = -224; foot_v.offset_bottom = -22
	foot_v.add_theme_constant_override("separation", 10)
	_foot_root.add_child(foot_v)

	var fr_top := HBoxContainer.new(); fr_top.add_theme_constant_override("separation", 8); foot_v.add_child(fr_top)
	var b_wpn := _make_action_btn("سلاح", Color(0.34, 0.24, 0.12, 0.92), func(): switch_weapon_pressed.emit())
	b_wpn.size_flags_horizontal = Control.SIZE_EXPAND_FILL; fr_top.add_child(b_wpn)
	var b_rel := _make_action_btn("تعمير", Color(0.20, 0.28, 0.42, 0.92), func(): reload_pressed.emit())
	b_rel.size_flags_horizontal = Control.SIZE_EXPAND_FILL; fr_top.add_child(b_rel)
	var b_med := _make_action_btn("إسعاف +", Color(0.08, 0.48, 0.28, 0.92), func(): heal_pressed.emit())
	b_med.size_flags_horizontal = Control.SIZE_EXPAND_FILL; fr_top.add_child(b_med)

	var fr_bot := HBoxContainer.new(); fr_bot.add_theme_constant_override("separation", 10); foot_v.add_child(fr_bot)
	_btn_sprint = TouchPadBtn.new("جري", Color(0.10, 0.42, 0.65, 0.86), Color(0.36, 0.85, 1.0, 0.9), 18)
	_btn_sprint.custom_minimum_size = Vector2(88, 92); fr_bot.add_child(_btn_sprint)
	_btn_jump = TouchPadBtn.new("قفز", Color(0.10, 0.50, 0.28, 0.86), Color(0.36, 0.95, 0.56, 0.9), 18)
	_btn_jump.custom_minimum_size = Vector2(88, 92); fr_bot.add_child(_btn_jump)
	_btn_fire = TouchPadBtn.new("إطلاق", Color(0.76, 0.12, 0.14, 0.92), Color(1.0, 0.45, 0.45, 0.98), 22)
	_btn_fire.custom_minimum_size = Vector2(104, 92); fr_bot.add_child(_btn_fire)

	# Ammo & Survival Wave Readout
	_lbl_ammo = Label.new()
	_lbl_ammo.anchor_left = 1.0; _lbl_ammo.anchor_right = 1.0
	_lbl_ammo.anchor_top = 1.0; _lbl_ammo.anchor_bottom = 1.0
	_lbl_ammo.offset_left = -316; _lbl_ammo.offset_right = -18
	_lbl_ammo.offset_top = -256; _lbl_ammo.offset_bottom = -226
	_lbl_ammo.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_lbl_ammo.add_theme_font_size_override("font_size", 16)
	_lbl_ammo.add_theme_color_override("font_color", Color(1.0, 0.92, 0.45))
	_foot_root.add_child(_lbl_ammo)

	# Center Aim Crosshair (visible when On-Foot!)
	_crosshair = Control.new()
	_crosshair.anchor_left = 0.5; _crosshair.anchor_right = 0.5
	_crosshair.anchor_top = 0.5; _crosshair.anchor_bottom = 0.5
	_crosshair.offset_left = -16; _crosshair.offset_right = 16
	_crosshair.offset_top = -16; _crosshair.offset_bottom = 16
	_crosshair.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_crosshair.draw.connect(_draw_crosshair)
	_foot_root.add_child(_crosshair)

	# Survival Wave Badge + Boss Health Bar
	_lbl_wave = Label.new()
	_lbl_wave.position = Vector2(18, 180)
	_lbl_wave.add_theme_font_size_override("font_size", 15)
	_lbl_wave.add_theme_color_override("font_color", Color(1.0, 0.48, 0.48))
	_lbl_wave.visible = false
	root.add_child(_lbl_wave)

	_boss_wrap = _make_card(Color(0.16, 0.04, 0.06, 0.90), Color(0.95, 0.24, 0.24, 0.95), 10)
	_boss_wrap.anchor_left = 0.5; _boss_wrap.anchor_right = 0.5
	_boss_wrap.offset_left = -220; _boss_wrap.offset_right = 220
	_boss_wrap.offset_top = 132; _boss_wrap.offset_bottom = 186
	_boss_wrap.visible = false
	root.add_child(_boss_wrap)
	var bv := VBoxContainer.new(); bv.add_theme_constant_override("separation", 4); _boss_wrap.add_child(bv)
	_boss_lbl = Label.new(); _boss_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_boss_lbl.add_theme_font_size_override("font_size", 14); _boss_lbl.add_theme_color_override("font_color", Color(1.0, 0.86, 0.35))
	bv.add_child(_boss_lbl)
	_boss_bar = _make_bar(Color(0.92, 0.16, 0.18)); _boss_bar.custom_minimum_size = Vector2(0, 12); bv.add_child(_boss_bar)

	# 7. FULL INTERACTIVE MAP MODAL + FAST TRAVEL + KHARTOUM SMARTPHONE
	_build_full_map_modal(root)
	_build_fast_travel_panel(root)
	_phone = EchoPhoneUI.new()
	root.add_child(_phone)
	_phone.setup(_life, _font)
	_phone.landmark_fast_travel.connect(func(pos: Vector3, yaw: float, lbl: String):
		fast_travel_selected.emit(pos, yaw, lbl)
	)
	_phone.landmark_gps.connect(func(pos: Vector3, _lbl: String):
		gps_waypoint_requested.emit(pos)
	)
	_phone.summon_car_pressed.connect(func():
		summon_car_pressed.emit()
	)
	_phone.armory_buy_pressed.connect(func(item_id: String, cost: int):
		armory_buy_pressed.emit(item_id, cost)
	)

func _on_look_pad_input(event: InputEvent) -> void:
	if not _char or not _char.active: return
	if event is InputEventScreenTouch:
		if event.pressed and _look_finger == -1:
			_look_finger = event.index; _look_last = event.position
		elif not event.pressed and event.index == _look_finger:
			_look_finger = -1
	elif event is InputEventScreenDrag and event.index == _look_finger:
		var d: Vector2 = event.position - _look_last
		_look_last = event.position
		_char.add_look_delta(d.x, d.y)
	elif event is InputEventMouseButton and event.button_index == MOUSE_BUTTON_RIGHT:
		if event.pressed: _look_finger = 99; _look_last = event.position
		else: _look_finger = -1
	elif event is InputEventMouseMotion and _look_finger == 99:
		var d: Vector2 = event.position - _look_last
		_look_last = event.position
		_char.add_look_delta(d.x, d.y)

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
	ttl.add_theme_font_size_override("font_size", 17)
	ttl.add_theme_color_override("font_color", Color(1.0, 0.92, 0.45))
	hdr.add_child(ttl)
	hdr.add_child(_make_action_btn("تكبير +", Color(0.14, 0.24, 0.36, 0.94), func(): _full_map.zoom_by(1.30)))
	hdr.add_child(_make_action_btn("تصغير -", Color(0.14, 0.24, 0.36, 0.94), func(): _full_map.zoom_by(0.76)))
	hdr.add_child(_make_action_btn("إلغاء GPS", Color(0.45, 0.16, 0.42, 0.94), func():
		_play_click(); gps_clear_requested.emit()
	))
	hdr.add_child(_make_action_btn("إغلاق ✕", Color(0.62, 0.14, 0.16, 0.94), func():
		_play_click(); _map_modal.visible = false
	))

	_full_map = KhartoumFullMap.new()
	_full_map.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_full_map.size_flags_vertical = Control.SIZE_EXPAND_FILL
	_full_map.setup(_world.data, _font)
	_full_map.waypoint_picked.connect(func(wp: Vector3):
		_play_click(); gps_waypoint_requested.emit(wp)
	)
	vb.add_child(_full_map)

func toggle_phone(tab_name := "") -> void:
	_ft_panel.visible = false
	_map_modal.visible = false
	if _phone.visible and tab_name == "":
		_phone.visible = false
	else:
		_phone.open_tab(tab_name)

func toggle_full_map() -> void:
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
		_lbl_gps.text = "مسار GPS نشط — المسافة المتبقية: %d متر" % dist_m
		_lbl_gps.visible = true
	else:
		_lbl_gps.visible = false

func set_driving_mode(driving: bool) -> void:
	_drive_root.visible = driving
	_foot_root.visible = not driving
	_look_pad.visible = not driving
	if driving:
		_lbl_veh.text = _car.get_vehicle_name()
		_btn_enter_exit.text = "نزول من السيارة"
		_btn_enter_exit.visible = true
		_btn_ctx_gate.visible = false
		_btn_ctx_outfit.visible = false
		_btn_ctx_sleep.visible = false
	else:
		_lbl_veh.text = "على الأقدام • " + _char.outfit_names[_char.outfit_index]
		_btn_enter_exit.text = "ركوب السيارة"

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
	title.add_theme_font_size_override("font_size", 19)
	title.add_theme_color_override("font_color", Color(1.0, 0.92, 0.45))
	hdr.add_child(title)
	hdr.add_child(_make_action_btn("إغلاق ✕", Color(0.62, 0.14, 0.16, 0.92), func():
		_play_click(); _ft_panel.visible = false
	))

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

func _make_card(bg: Color, border: Color, radius := 12) -> PanelContainer:
	var pc := PanelContainer.new()
	var sb := StyleBoxFlat.new(); sb.bg_color = bg; sb.border_color = border
	sb.set_border_width_all(2); sb.set_corner_radius_all(radius); sb.set_content_margin_all(8)
	pc.add_theme_stylebox_override("panel", sb)
	return pc

func _make_action_btn(txt: String, bg: Color, cb: Callable) -> Button:
	var b := Button.new(); b.text = txt; b.custom_minimum_size = Vector2(0, 38)
	var sb := StyleBoxFlat.new(); sb.bg_color = bg; sb.border_color = Color(0.92, 0.72, 0.20, 0.7)
	sb.set_border_width_all(1); sb.set_corner_radius_all(10); sb.set_content_margin_all(6)
	b.add_theme_stylebox_override("normal", sb)
	var sbh: StyleBoxFlat = sb.duplicate() as StyleBoxFlat; sbh.bg_color = bg.lightened(0.16)
	b.add_theme_stylebox_override("hover", sbh); b.add_theme_stylebox_override("pressed", sbh)
	b.add_theme_font_size_override("font_size", 15); b.add_theme_color_override("font_color", Color.WHITE)
	b.pressed.connect(cb)
	return b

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
		var s := 0.0
		if _btn_left.is_held: s += 1.0
		if _btn_right.is_held: s -= 1.0
		_car.touch_steer = s
		_car.touch_throttle = 1.0 if _btn_gas.is_held else 0.0
		_car.touch_brake = 1.0 if _btn_brake.is_held else 0.0
		_car.touch_drift = _btn_drift.is_held
		_car.touch_nitro = _btn_nitro.is_held
		_lbl_speed.text = "%d كم/س" % _car.get_speed_kmh()
		_cockpit_wheel.visible = (_car.cam_mode == PlayerCar.CamMode.HOOD and not _map_modal.visible and not _phone.visible)
		if _cockpit_wheel.visible:
			_cockpit_wheel.steer_val = _car.steer_angle
			_cockpit_wheel.queue_redraw()
	else:
		_cockpit_wheel.visible = false
		_char.touch_move = _joy.value
		_char.touch_sprint = _btn_sprint.is_held
		if _btn_jump.just_pressed:
			_char.touch_jump = true
			_btn_jump.just_pressed = false
		_lbl_speed.text = "مشي"
		# Context proximity checks (Enter parked car, SafeHouse gate, SafeHouse porch!)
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

func _make_bar(fill_col: Color) -> ProgressBar:
	var pb := ProgressBar.new()
	pb.min_value = 0.0; pb.max_value = 100.0; pb.value = 100.0; pb.show_percentage = false
	pb.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	pb.custom_minimum_size = Vector2(0, 10)
	var bg := StyleBoxFlat.new(); bg.bg_color = Color(0.10, 0.12, 0.16, 0.9); bg.set_corner_radius_all(4)
	var fg := StyleBoxFlat.new(); fg.bg_color = fill_col; fg.set_corner_radius_all(4)
	pb.add_theme_stylebox_override("background", bg)
	pb.add_theme_stylebox_override("fill", fg)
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
		_lbl_wave.text = "الموجة %d • الأصداء المقتولة: %d" % [wave_n, kills_n]

func update_boss_bar(bname: String, hp_v: float, max_v: float, show_b: bool) -> void:
	if _boss_wrap:
		_boss_wrap.visible = show_b
		if show_b:
			_boss_lbl.text = bname
			_boss_bar.max_value = maxf(1.0, max_v)
			_boss_bar.value = clampf(hp_v, 0.0, max_v)
