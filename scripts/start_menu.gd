extends CanvasLayer
class_name StartMenuUI

# ==================== PHASE 4: CINEMATIC START MENU, PAUSE & GAME OVER ====================
signal mode_selected(mode_id: String) # "freeroam" or "survival"
signal resume_pressed()
signal respawn_pressed()
signal shadows_toggled(enabled: bool)
signal replay_intro_pressed()

var _menu_root: Control
var _pause_panel: PanelContainer
var _gameover_panel: PanelContainer
var _lbl_go_stats: Label
var _btn_shadows: Button
var _shadows_on: bool = true

func setup(arabic_font: Font) -> void:
	layer = 10
	var root := Control.new()
	root.set_anchors_preset(Control.PRESET_FULL_RECT)
	root.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var theme := Theme.new(); theme.default_font = arabic_font; theme.default_font_size = 18
	root.theme = theme
	add_child(root)

	# ==================== 1. CINEMATIC TITLE SCREEN ====================
	_menu_root = Control.new()
	_menu_root.set_anchors_preset(Control.PRESET_FULL_RECT)
	_menu_root.mouse_filter = Control.MOUSE_FILTER_STOP
	root.add_child(_menu_root)

	# Subtle dark gradient vignette over live 3D Burj Al-Fateh & Blood Rift backdrop!
	var bg := ColorRect.new()
	bg.set_anchors_preset(Control.PRESET_FULL_RECT)
	bg.color = Color(0.03, 0.05, 0.10, 0.42)
	bg.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_menu_root.add_child(bg)

	var card := _mk_card(Color(0.04, 0.07, 0.13, 0.88), Color(0.92, 0.72, 0.20, 0.95), 22)
	card.anchor_left = 0.5; card.anchor_right = 0.5
	card.anchor_top = 0.5; card.anchor_bottom = 0.5
	card.offset_left = -310; card.offset_right = 310
	card.offset_top = -255; card.offset_bottom = 255
	_menu_root.add_child(card)

	var vb := VBoxContainer.new()
	vb.alignment = BoxContainer.ALIGNMENT_CENTER
	vb.add_theme_constant_override("separation", 12)
	card.add_child(vb)

	var t1 := Label.new()
	t1.text = "الأصداء: الخرطوم 00:00"
	t1.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	t1.add_theme_font_size_override("font_size", 36)
	t1.add_theme_color_override("font_color", Color(1.0, 0.92, 0.42))
	vb.add_child(t1)

	var t2 := Label.new()
	t2.text = "خريطة الخرطوم الأصلية 1:8 • نسخة Godot 4 الأصلية للهواتف"
	t2.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	t2.add_theme_font_size_override("font_size", 15)
	t2.add_theme_color_override("font_color", Color(0.82, 0.88, 0.96))
	vb.add_child(t2)

	var sep := HSeparator.new(); vb.add_child(sep)

	var b_free := _mk_btn("حياة الخرطوم الحرة (عالم مفتوح • ترحال وبنكك)", Color(0.08, 0.48, 0.26, 0.96), 54, 18, func():
		_menu_root.visible = false
		mode_selected.emit("freeroam")
	)
	vb.add_child(b_free)

	var b_surv := _mk_btn("طور البقاء: ساعة الصفر 00:00 (أسلحة وموجات الأصداء)", Color(0.68, 0.14, 0.16, 0.96), 54, 18, func():
		_menu_root.visible = false
		mode_selected.emit("survival")
	)
	vb.add_child(b_surv)

	var b_trl := _mk_btn("مشاهدة التريلر السينمائي للقصة 🎬", Color(0.14, 0.22, 0.36, 0.95), 44, 16, func():
		_menu_root.visible = false
		replay_intro_pressed.emit()
	)
	vb.add_child(b_trl)

	var hint := Label.new()
	hint.text = "812 شارع حقيقي • 9 كباري • 13 معلم • بنكك وترحال والمواصلات والراديو والأذان"
	hint.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	hint.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	hint.add_theme_font_size_override("font_size", 13)
	hint.add_theme_color_override("font_color", Color(0.75, 0.82, 0.90))
	vb.add_child(hint)

	# ==================== 2. PAUSE MENU OVERLAY ====================
	_pause_panel = _mk_card(Color(0.04, 0.07, 0.13, 0.95), Color(0.92, 0.72, 0.20, 0.95), 18)
	_pause_panel.anchor_left = 0.5; _pause_panel.anchor_right = 0.5
	_pause_panel.anchor_top = 0.5; _pause_panel.anchor_bottom = 0.5
	_pause_panel.offset_left = -240; _pause_panel.offset_right = 240
	_pause_panel.offset_top = -185; _pause_panel.offset_bottom = 185
	_pause_panel.visible = false
	root.add_child(_pause_panel)

	var pv := VBoxContainer.new(); pv.add_theme_constant_override("separation", 10); _pause_panel.add_child(pv)
	var pt := Label.new(); pt.text = "قائمة الإيقاف المؤقت"; pt.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	pt.add_theme_font_size_override("font_size", 24); pt.add_theme_color_override("font_color", Color(1.0, 0.92, 0.45))
	pv.add_child(pt)
	pv.add_child(_mk_btn("استئناف اللعب ▶", Color(0.08, 0.48, 0.26, 0.95), 46, 17, func():
		_pause_panel.visible = false; resume_pressed.emit()
	))
	_btn_shadows = _mk_btn("ظلال الشمس: مُفعّلة ✓", Color(0.14, 0.26, 0.42, 0.95), 42, 15, func():
		_shadows_on = not _shadows_on
		_btn_shadows.text = "ظلال الشمس: مُفعّلة ✓" if _shadows_on else "ظلال الشمس: متوقفة (أداء أقصى)"
		shadows_toggled.emit(_shadows_on)
	)
	pv.add_child(_btn_shadows)
	pv.add_child(_mk_btn("الانتقال لـ «حياة الخرطوم الحرة»", Color(0.12, 0.36, 0.54, 0.95), 42, 15, func():
		_pause_panel.visible = false; mode_selected.emit("freeroam")
	))
	pv.add_child(_mk_btn("الانتقال لـ «طور البقاء 00:00»", Color(0.62, 0.14, 0.16, 0.95), 42, 15, func():
		_pause_panel.visible = false; mode_selected.emit("survival")
	))
	pv.add_child(_mk_btn("العودة للشاشة الرئيسية", Color(0.24, 0.26, 0.32, 0.95), 42, 15, func():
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
	gv.add_child(_mk_btn("إعادة المحاولة من منزلك الآمن", Color(0.08, 0.48, 0.26, 0.96), 48, 17, func():
		_gameover_panel.visible = false; respawn_pressed.emit()
	))
	gv.add_child(_mk_btn("القائمة الرئيسية", Color(0.24, 0.26, 0.32, 0.95), 42, 15, func():
		_gameover_panel.visible = false; _menu_root.visible = true
	))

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
	sb.set_border_width_all(3); sb.set_corner_radius_all(radius); sb.set_content_margin_all(18)
	pc.add_theme_stylebox_override("panel", sb)
	return pc

func _mk_btn(txt: String, bg: Color, h: int, fsz: int, cb: Callable) -> Button:
	var b := Button.new(); b.text = txt; b.custom_minimum_size = Vector2(0, h)
	var sb := StyleBoxFlat.new(); sb.bg_color = bg; sb.border_color = Color(1.0, 0.88, 0.35, 0.75)
	sb.set_border_width_all(2); sb.set_corner_radius_all(12); sb.set_content_margin_all(8)
	b.add_theme_stylebox_override("normal", sb)
	var sbh: StyleBoxFlat = sb.duplicate() as StyleBoxFlat; sbh.bg_color = bg.lightened(0.16)
	b.add_theme_stylebox_override("hover", sbh); b.add_theme_stylebox_override("pressed", sbh)
	b.add_theme_font_size_override("font_size", fsz); b.add_theme_color_override("font_color", Color.WHITE)
	b.pressed.connect(cb)
	return b
