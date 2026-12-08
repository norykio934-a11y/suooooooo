extends CanvasLayer
class_name StartMenuUI

# ==================== PHASE 6: AAA ASYMMETRIC CINEMATIC START SCREEN, PAUSE & GAME OVER ====================
signal mode_selected(mode_id: String) # "freeroam" or "survival"
signal resume_pressed()
signal respawn_pressed()
signal shadows_toggled(enabled: bool)
signal steer_mode_toggled(use_wheel: bool)
signal replay_intro_pressed()

var _menu_root: Control
var _pause_panel: PanelContainer
var _gameover_panel: PanelContainer
var _lbl_go_stats: Label
var _btn_shadows: Button
var _btn_steer_menu: Button
var _btn_steer_pause: Button
var _shadows_on: bool = true
var _use_wheel: bool = false

func setup(arabic_font: Font, init_use_wheel: bool = false) -> void:
	layer = 10
	_use_wheel = init_use_wheel

	var root := Control.new()
	root.set_anchors_preset(Control.PRESET_FULL_RECT)
	root.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var theme := Theme.new(); theme.default_font = arabic_font; theme.default_font_size = 18
	root.theme = theme
	add_child(root)

	# ==================== 1. PRO ASYMMETRIC CINEMATIC TITLE SCREEN ====================
	# Keeps the left 60% completely open so the live 3D Khartoum Midnight skyline & Burj Al-Fateh shine!
	_menu_root = Control.new()
	_menu_root.set_anchors_preset(Control.PRESET_FULL_RECT)
	_menu_root.mouse_filter = Control.MOUSE_FILTER_STOP
	root.add_child(_menu_root)

	# Sleek Right-Side Smoked Glass Rail (replaces amateur centered modal box!)
	var right_shade := ColorRect.new()
	right_shade.anchor_left = 0.54; right_shade.anchor_right = 1.0
	right_shade.anchor_top = 0.0; right_shade.anchor_bottom = 1.0
	right_shade.color = Color(0.02, 0.04, 0.08, 0.72)
	right_shade.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_menu_root.add_child(right_shade)

	# Crisp Vertical Gold Accent Line separating 3D Khartoum view & Menu Rail
	var gold_edge := ColorRect.new()
	gold_edge.anchor_left = 0.54; gold_edge.anchor_right = 0.54
	gold_edge.offset_left = -2; gold_edge.offset_right = 1
	gold_edge.anchor_top = 0.08; gold_edge.anchor_bottom = 0.92
	gold_edge.color = Color(0.95, 0.72, 0.18, 0.85)
	gold_edge.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_menu_root.add_child(gold_edge)

	# Bottom Cinematic Bar
	var bot_bar := ColorRect.new()
	bot_bar.anchor_left = 0.0; bot_bar.anchor_right = 1.0
	bot_bar.anchor_top = 1.0; bot_bar.anchor_bottom = 1.0
	bot_bar.offset_top = -42; bot_bar.offset_bottom = 0
	bot_bar.color = Color(0.01, 0.02, 0.05, 0.82)
	bot_bar.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_menu_root.add_child(bot_bar)

	var bot_lbl := Label.new()
	bot_lbl.text = "الخرطوم الأصلية 1:8  •  812 شارع حقيقي  •  9 كباري  •  محرك Godot 4.3 الأصلي (60 FPS)"
	bot_lbl.anchor_left = 0.0; bot_lbl.anchor_right = 1.0
	bot_lbl.anchor_top = 1.0; bot_lbl.anchor_bottom = 1.0
	bot_lbl.offset_top = -36; bot_lbl.offset_bottom = -6
	bot_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	bot_lbl.add_theme_font_size_override("font_size", 13)
	bot_lbl.add_theme_color_override("font_color", Color(0.84, 0.86, 0.90, 0.88))
	_menu_root.add_child(bot_lbl)

	# Floating Top-Left Live Tag over the 3D Skyline
	var live_tag := Label.new()
	live_tag.text = "LIVE 3D  //  المقرن — برج الفاتح 00:00"
	live_tag.position = Vector2(28, 24)
	live_tag.add_theme_font_size_override("font_size", 14)
	live_tag.add_theme_color_override("font_color", Color(0.96, 0.78, 0.28, 0.90))
	_menu_root.add_child(live_tag)

	# Right-Aligned Sleek Title & Action Column
	var col := VBoxContainer.new()
	col.anchor_left = 0.57; col.anchor_right = 0.97
	col.anchor_top = 0.08; col.anchor_bottom = 0.90
	col.alignment = BoxContainer.ALIGNMENT_CENTER
	col.add_theme_constant_override("separation", 12)
	_menu_root.add_child(col)

	var t1 := Label.new()
	t1.text = "الأصداء"
	t1.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	t1.add_theme_font_size_override("font_size", 52)
	t1.add_theme_color_override("font_color", Color(1.0, 0.98, 0.94))
	col.add_child(t1)

	var t2 := Label.new()
	t2.text = "الخرطوم 00:00"
	t2.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	t2.add_theme_font_size_override("font_size", 28)
	t2.add_theme_color_override("font_color", Color(0.98, 0.44, 0.14))
	col.add_child(t2)

	var accent := ColorRect.new()
	accent.custom_minimum_size = Vector2(0, 3)
	accent.color = Color(0.95, 0.72, 0.18, 0.90)
	col.add_child(accent)

	var sp1 := Control.new(); sp1.custom_minimum_size = Vector2(0, 8); col.add_child(sp1)

	col.add_child(_mk_pro_btn("▶  حياة الخرطوم الحرة (عالم مفتوح • ترحال وبنكك)", Color(0.06, 0.44, 0.24, 0.92), Color(0.32, 0.95, 0.56), 54, 17, func():
		_menu_root.visible = false
		mode_selected.emit("freeroam")
	))

	col.add_child(_mk_pro_btn("🔥  طور البقاء: ساعة الصفر 00:00 (أسلحة وموجات)", Color(0.60, 0.11, 0.13, 0.94), Color(1.0, 0.42, 0.36), 54, 17, func():
		_menu_root.visible = false
		mode_selected.emit("survival")
	))

	var row_sub := HBoxContainer.new()
	row_sub.add_theme_constant_override("separation", 10)
	col.add_child(row_sub)

	var b_trl := _mk_pro_btn("🎬 التريلر السينمائي", Color(0.11, 0.18, 0.30, 0.90), Color(0.55, 0.78, 1.0), 44, 15, func():
		_menu_root.visible = false
		replay_intro_pressed.emit()
	)
	b_trl.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	row_sub.add_child(b_trl)

	_btn_steer_menu = _mk_pro_btn(_get_steer_label(), Color(0.18, 0.16, 0.28, 0.90), Color(0.96, 0.78, 0.26), 44, 15, func():
		_toggle_steer_mode()
	)
	_btn_steer_menu.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	row_sub.add_child(_btn_steer_menu)

	# ==================== 2. PAUSE MENU OVERLAY ====================
	_pause_panel = _mk_card(Color(0.03, 0.06, 0.11, 0.95), Color(0.92, 0.72, 0.20, 0.95), 16)
	_pause_panel.anchor_left = 0.5; _pause_panel.anchor_right = 0.5
	_pause_panel.anchor_top = 0.5; _pause_panel.anchor_bottom = 0.5
	_pause_panel.offset_left = -255; _pause_panel.offset_right = 255
	_pause_panel.offset_top = -215; _pause_panel.offset_bottom = 215
	_pause_panel.visible = false
	root.add_child(_pause_panel)

	var pv := VBoxContainer.new(); pv.add_theme_constant_override("separation", 9); _pause_panel.add_child(pv)
	var pt := Label.new(); pt.text = "الإعدادات والإيقاف المؤقت"; pt.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	pt.add_theme_font_size_override("font_size", 22); pt.add_theme_color_override("font_color", Color(1.0, 0.92, 0.45))
	pv.add_child(pt)
	pv.add_child(_mk_pro_btn("استئناف اللعب ▶", Color(0.08, 0.48, 0.26, 0.95), Color(0.35, 0.95, 0.58), 46, 17, func():
		_pause_panel.visible = false; resume_pressed.emit()
	))
	_btn_steer_pause = _mk_pro_btn(_get_steer_label(), Color(0.32, 0.22, 0.08, 0.95), Color(1.0, 0.85, 0.35), 42, 15, func():
		_toggle_steer_mode()
	)
	pv.add_child(_btn_steer_pause)
	_btn_shadows = _mk_pro_btn("ظلال الشمس: مُفعّلة ✓", Color(0.14, 0.26, 0.42, 0.95), Color(0.55, 0.80, 1.0), 42, 15, func():
		_shadows_on = not _shadows_on
		_btn_shadows.text = "ظلال الشمس: مُفعّلة ✓" if _shadows_on else "ظلال الشمس: متوقفة (أداء أقصى)"
		shadows_toggled.emit(_shadows_on)
	)
	pv.add_child(_btn_shadows)
	pv.add_child(_mk_pro_btn("الانتقال لـ «حياة الخرطوم الحرة»", Color(0.12, 0.36, 0.54, 0.95), Color(0.45, 0.85, 1.0), 40, 15, func():
		_pause_panel.visible = false; mode_selected.emit("freeroam")
	))
	pv.add_child(_mk_pro_btn("الانتقال لـ «طور البقاء 00:00»", Color(0.62, 0.14, 0.16, 0.95), Color(1.0, 0.48, 0.42), 40, 15, func():
		_pause_panel.visible = false; mode_selected.emit("survival")
	))
	pv.add_child(_mk_pro_btn("العودة للشاشة الرئيسية", Color(0.20, 0.22, 0.28, 0.95), Color(0.75, 0.78, 0.84), 40, 15, func():
		_pause_panel.visible = false; _menu_root.visible = true
	))

	# ==================== 3. GAME OVER / RESPAWN OVERLAY ====================
	_gameover_panel = _mk_card(Color(0.14, 0.03, 0.05, 0.95), Color(0.95, 0.22, 0.22, 0.95), 18)
	_gameover_panel.anchor_left = 0.5; _gameover_panel.anchor_right = 0.5
	_gameover_panel.anchor_top = 0.5; _gameover_panel.anchor_bottom = 0.5
	_gameover_panel.offset_left = -250; _gameover_panel.offset_right = 250
	_gameover_panel.offset_top = -150; _gameover_panel.offset_bottom = 150
	_gameover_panel.visible = false
	root.add_child(_gameover_panel)

	var gv := VBoxContainer.new(); gv.alignment = BoxContainer.ALIGNMENT_CENTER; gv.add_theme_constant_override("separation", 12); _gameover_panel.add_child(gv)
	var gt := Label.new(); gt.text = "سقطت في شوارع الخرطوم 00:00"; gt.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	gt.add_theme_font_size_override("font_size", 24); gt.add_theme_color_override("font_color", Color(1.0, 0.38, 0.38))
	gv.add_child(gt)
	_lbl_go_stats = Label.new(); _lbl_go_stats.text = ""; _lbl_go_stats.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_lbl_go_stats.add_theme_font_size_override("font_size", 16); gv.add_child(_lbl_go_stats)
	gv.add_child(_mk_pro_btn("إعادة المحاولة من منزلك الآمن", Color(0.08, 0.48, 0.26, 0.96), Color(0.35, 0.95, 0.58), 48, 17, func():
		_gameover_panel.visible = false; respawn_pressed.emit()
	))
	gv.add_child(_mk_pro_btn("القائمة الرئيسية", Color(0.24, 0.26, 0.32, 0.95), Color(0.75, 0.78, 0.84), 42, 15, func():
		_gameover_panel.visible = false; _menu_root.visible = true
	))

func _get_steer_label() -> String:
	return "التحكم: دركسيون 🎡" if _use_wheel else "التحكم: أسهم ◀ ▶"

func _toggle_steer_mode() -> void:
	_use_wheel = not _use_wheel
	sync_steer_label(_use_wheel)
	steer_mode_toggled.emit(_use_wheel)

func sync_steer_label(use_wheel: bool) -> void:
	_use_wheel = use_wheel
	var lbl := _get_steer_label()
	if _btn_steer_menu: _btn_steer_menu.text = lbl
	if _btn_steer_pause: _btn_steer_pause.text = lbl

func set_menu_visible(vis: bool) -> void:
	if _menu_root:
		_menu_root.visible = vis

func is_menu_open() -> bool:
	return _menu_root != null and _menu_root.visible

func toggle_pause() -> bool:
	if _menu_root.visible or _gameover_panel.visible:
		return false
	_pause_panel.visible = not _pause_panel.visible
	return _pause_panel.visible

func show_game_over(wave_num: int, kills_cnt: int) -> void:
	_lbl_go_stats.text = "صمدت حتى الموجة %d • قضيت على %d من الأصداء\n(رصيدك في بنكك وترقياتك محفوظة!)" % [wave_num, kills_cnt]
	_gameover_panel.visible = true

func _mk_card(bg: Color, border: Color, radius: int) -> PanelContainer:
	var pc := PanelContainer.new()
	var sb := StyleBoxFlat.new(); sb.bg_color = bg; sb.border_color = border
	sb.set_border_width_all(2); sb.set_corner_radius_all(radius); sb.set_content_margin_all(18)
	pc.add_theme_stylebox_override("panel", sb)
	return pc

func _mk_pro_btn(txt: String, bg: Color, accent: Color, h: int, fsz: int, cb: Callable) -> Button:
	var b := Button.new(); b.text = txt; b.custom_minimum_size = Vector2(0, h)
	var sb := StyleBoxFlat.new()
	sb.bg_color = bg; sb.border_color = accent
	sb.border_width_right = 5; sb.border_width_left = 1; sb.border_width_top = 1; sb.border_width_bottom = 1
	sb.set_corner_radius_all(10); sb.set_content_margin_all(10)
	b.add_theme_stylebox_override("normal", sb)
	var sbh: StyleBoxFlat = sb.duplicate() as StyleBoxFlat
	sbh.bg_color = bg.lightened(0.18)
	b.add_theme_stylebox_override("hover", sbh); b.add_theme_stylebox_override("pressed", sbh)
	b.add_theme_font_size_override("font_size", fsz); b.add_theme_color_override("font_color", Color.WHITE)
	b.pressed.connect(cb)
	return b
