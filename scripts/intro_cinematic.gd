extends Node3D
class_name IntroCinematic

# ==================== CALL OF DUTY STYLE 5-ACT OPENING TRAILER (38.5s) ====================
# Plays automatically once for every new player on first launch + replayable anytime from Start Menu!
# Synchronized second-by-second with mastered `audio/intro_cinematic.wav` (plus optional `audio/intro_voice.ogg`)
# and live 3D Real Greater Khartoum 1:8 lighting, Blood Rift eruption, charging Echoes, gunfire tracers & Title Slam!

signal phase_changed(phase_num: int)
signal intro_finished()

const SAVE_PATH := "user://echoes_intro_cfg.cfg"
const DURATION := 38.5

var _elapsed: float = 0.0
var _active: bool = false
var _last_phase: int = -1
var _prev_cam: Camera3D = null
var _cam: Camera3D = null
var _anchor: Vector3 = Vector3(-367.0, 0.0, -235.0)
var _ar_font: Font = null

var _ui: CanvasLayer
var _fade_rect: ColorRect
var _flash_rect: ColorRect
var _vignette_rect: ColorRect
var _glitch_bar: ColorRect
var _top_bar: ColorRect
var _bot_bar: ColorRect
var _intel_label: Label
var _clock_label: Label
var _sub_label: Label
var _title_box: VBoxContainer
var _title_main: Label
var _title_sub: Label
var _skip_btn: Button

var _score_player: AudioStreamPlayer
var _voice_player: AudioStreamPlayer

var _monsters_root: Node3D
var _monsters: Array[Node3D] = []
var _tracers: Array[Dictionary] = []
var _tracer_mat: StandardMaterial3D
var _shake_power: float = 0.0
var _shot_idx: int = 0
var _shot_times: Array[float] = [25.20, 25.32, 25.44, 25.56, 27.40, 27.52, 27.64, 27.76, 29.60]

static func should_play_for_new_player() -> bool:
	var cfg := ConfigFile.new()
	if cfg.load(SAVE_PATH) != OK:
		return true
	return not bool(cfg.get_value("intro", "seen", false))

static func mark_intro_seen() -> void:
	var cfg := ConfigFile.new()
	cfg.load(SAVE_PATH)
	cfg.set_value("intro", "seen", true)
	cfg.save(SAVE_PATH)

func _ready() -> void:
	set_process(false)

func start_intro(anchor_pos: Vector3 = Vector3(-367.0, 0.0, -235.0), arabic_font: Font = null) -> void:
	if _active:
		return
	_anchor = Vector3(anchor_pos.x, 0.0, anchor_pos.z)
	_ar_font = arabic_font
	if _ar_font == null and ResourceLoader.exists("res://fonts/NotoKufiArabic-Bold.ttf"):
		_ar_font = load("res://fonts/NotoKufiArabic-Bold.ttf") as Font
	_prev_cam = get_viewport().get_camera_3d()
	_elapsed = 0.0
	_last_phase = -1
	_shot_idx = 0
	_shake_power = 0.0
	_active = true

	_build_camera_and_actors()
	_build_audio()
	_build_ui()

	# Play mastered 38.5s CoD trailer soundtrack
	if ResourceLoader.exists("res://audio/intro_cinematic.wav"):
		_score_player.stream = load("res://audio/intro_cinematic.wav")
		_score_player.volume_db = 0.0
		_score_player.play()

	# Auto-play optional user-recorded voiceover if dropped into audio/intro_voice.ogg or .wav!
	for vp in ["res://audio/intro_voice.ogg", "res://audio/intro_voice.wav", "res://audio/intro_voice.mp3"]:
		if ResourceLoader.exists(vp):
			_voice_player.stream = load(vp)
			_voice_player.volume_db = 2.0
			_voice_player.play()
			break

	set_process(true)

func _build_camera_and_actors() -> void:
	_cam = Camera3D.new()
	_cam.fov = 62.0
	_cam.near = 0.45
	_cam.far = 360.0 if OS.has_feature("mobile") else 780.0
	add_child(_cam)
	_cam.current = true

	_tracer_mat = StandardMaterial3D.new()
	_tracer_mat.albedo_color = Color(1.0, 0.90, 0.32)
	_tracer_mat.emission_enabled = true
	_tracer_mat.emission = Color(1.0, 0.78, 0.18)
	_tracer_mat.emission_energy_multiplier = 3.2
	_tracer_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED

	# Cinematic Echo Monsters + Crowned Kushite Rift Boss charging down the Khartoum street in Act 4!
	_monsters_root = Node3D.new()
	_monsters_root.visible = false
	add_child(_monsters_root)

	var body_mat := StandardMaterial3D.new()
	body_mat.albedo_color = Color(0.05, 0.03, 0.07)
	body_mat.roughness = 0.85
	body_mat.emission_enabled = true
	body_mat.emission = Color(0.24, 0.02, 0.05)
	body_mat.emission_energy_multiplier = 0.45

	var eye_red := StandardMaterial3D.new()
	eye_red.albedo_color = Color(1.0, 0.10, 0.10)
	eye_red.emission_enabled = true
	eye_red.emission = Color(1.0, 0.08, 0.08)
	eye_red.emission_energy_multiplier = 4.5
	eye_red.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED

	var eye_gold := StandardMaterial3D.new()
	eye_gold.albedo_color = Color(1.0, 0.76, 0.16)
	eye_gold.emission_enabled = true
	eye_gold.emission = Color(1.0, 0.72, 0.12)
	eye_gold.emission_energy_multiplier = 3.8
	eye_gold.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED

	var offsets: Array[Vector3] = [
		Vector3(0.0, 0.0, 0.0), Vector3(-4.2, 0.0, -3.5), Vector3(4.5, 0.0, -4.0),
		Vector3(-2.4, 0.0, -7.8), Vector3(2.9, 0.0, -8.5), Vector3(0.0, 0.0, -12.5)
	]
	for i in range(offsets.size()):
		var m := Node3D.new()
		var is_boss := (i == 0)
		var sc := 1.75 if is_boss else 1.12
		m.position = _anchor + Vector3(0.0, 0.0, -30.0) + offsets[i]

		var torso := MeshInstance3D.new()
		var bm := BoxMesh.new(); bm.size = Vector3(0.68 * sc, 1.25 * sc, 0.40 * sc)
		torso.mesh = bm; torso.material_override = body_mat; torso.position.y = 1.10 * sc
		m.add_child(torso)

		var head := MeshInstance3D.new()
		var hm := BoxMesh.new(); hm.size = Vector3(0.42 * sc, 0.42 * sc, 0.42 * sc)
		head.mesh = hm; head.material_override = body_mat; head.position.y = 1.92 * sc
		m.add_child(head)

		var emat: Material = eye_gold if is_boss else eye_red
		for ex in [-0.11 * sc, 0.11 * sc]:
			var eye := MeshInstance3D.new()
			var sm := BoxMesh.new(); sm.size = Vector3(0.10 * sc, 0.07 * sc, 0.05 * sc)
			eye.mesh = sm; eye.material_override = emat
			eye.position = Vector3(ex, 1.96 * sc, 0.22 * sc)
			m.add_child(eye)

		# Outstretched stalking arms
		for ax in [-0.46 * sc, 0.46 * sc]:
			var arm := MeshInstance3D.new()
			var am := BoxMesh.new(); am.size = Vector3(0.18 * sc, 0.20 * sc, 0.78 * sc)
			arm.mesh = am; arm.material_override = body_mat
			arm.position = Vector3(ax, 1.22 * sc, 0.26 * sc)
			m.add_child(arm)

		# Glowing Kushite Gold Crown Horns on Boss
		if is_boss:
			for hx in [-0.18 * sc, 0.18 * sc]:
				var horn := MeshInstance3D.new()
				var hbm := BoxMesh.new(); hbm.size = Vector3(0.10 * sc, 0.40 * sc, 0.10 * sc)
				horn.mesh = hbm; horn.material_override = eye_gold
				horn.position = Vector3(hx, 2.28 * sc, 0.0)
				m.add_child(horn)

		_monsters_root.add_child(m)
		_monsters.append(m)

func _build_audio() -> void:
	_score_player = AudioStreamPlayer.new()
	_voice_player = AudioStreamPlayer.new()
	add_child(_score_player)
	add_child(_voice_player)

func _build_ui() -> void:
	_ui = CanvasLayer.new()
	_ui.layer = 120
	add_child(_ui)

	var root := Control.new()
	root.set_anchors_preset(Control.PRESET_FULL_RECT)
	if _ar_font:
		var th := Theme.new()
		th.default_font = _ar_font
		th.default_font_size = 18
		root.theme = th
	_ui.add_child(root)

	# Crimson Tension Overlay
	_vignette_rect = ColorRect.new()
	_vignette_rect.set_anchors_preset(Control.PRESET_FULL_RECT)
	_vignette_rect.color = Color(0.55, 0.0, 0.02, 0.0)
	_vignette_rect.mouse_filter = Control.MOUSE_FILTER_IGNORE
	root.add_child(_vignette_rect)

	# CoD Radio Signal Glitch Scan Bar
	_glitch_bar = ColorRect.new()
	_glitch_bar.set_anchors_preset(Control.PRESET_TOP_WIDE)
	_glitch_bar.offset_bottom = 16
	_glitch_bar.color = Color(0.65, 1.0, 0.78, 0.0)
	_glitch_bar.mouse_filter = Control.MOUSE_FILTER_IGNORE
	root.add_child(_glitch_bar)

	# Cinematic Widescreen Black Letterbox Bars
	_top_bar = ColorRect.new()
	_top_bar.set_anchors_preset(Control.PRESET_TOP_WIDE)
	_top_bar.offset_bottom = 64
	_top_bar.color = Color(0.0, 0.0, 0.0, 0.96)
	_top_bar.mouse_filter = Control.MOUSE_FILTER_IGNORE
	root.add_child(_top_bar)

	_bot_bar = ColorRect.new()
	_bot_bar.set_anchors_preset(Control.PRESET_BOTTOM_WIDE)
	_bot_bar.offset_top = -98
	_bot_bar.color = Color(0.0, 0.0, 0.0, 0.96)
	_bot_bar.mouse_filter = Control.MOUSE_FILTER_IGNORE
	root.add_child(_bot_bar)

	# CoD Military Intel Coordinates Telemetry (Top-Left below top bar)
	_intel_label = Label.new()
	_intel_label.position = Vector2(28, 76)
	_intel_label.add_theme_color_override("font_color", Color(0.45, 1.0, 0.62, 0.94))
	_intel_label.add_theme_font_size_override("font_size", 16)
	root.add_child(_intel_label)

	# Tactical Countdown Clock (Top-Right below top bar)
	_clock_label = Label.new()
	_clock_label.set_anchors_preset(Control.PRESET_TOP_RIGHT)
	_clock_label.offset_left = -280
	_clock_label.offset_right = -24
	_clock_label.offset_top = 74
	_clock_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	_clock_label.add_theme_color_override("font_color", Color(0.98, 0.90, 0.52, 0.96))
	_clock_label.add_theme_font_size_override("font_size", 24)
	root.add_child(_clock_label)

	# Arabic Cinematic Subtitles (Centered in bottom letterbox bar)
	_sub_label = Label.new()
	_sub_label.set_anchors_preset(Control.PRESET_BOTTOM_WIDE)
	_sub_label.offset_left = 44
	_sub_label.offset_right = -44
	_sub_label.offset_top = -88
	_sub_label.offset_bottom = -12
	_sub_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_sub_label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	_sub_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_sub_label.add_theme_color_override("font_color", Color(0.98, 0.96, 0.90, 1.0))
	_sub_label.add_theme_font_size_override("font_size", 20)
	root.add_child(_sub_label)

	# Kinetic Final Title Card Slam (Act 5)
	_title_box = VBoxContainer.new()
	_title_box.set_anchors_preset(Control.PRESET_CENTER)
	_title_box.offset_left = -380
	_title_box.offset_right = 380
	_title_box.offset_top = -95
	_title_box.offset_bottom = 95
	_title_box.alignment = BoxContainer.ALIGNMENT_CENTER
	_title_box.visible = false
	root.add_child(_title_box)

	_title_main = Label.new()
	_title_main.text = "الأصداء"
	_title_main.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_title_main.add_theme_color_override("font_color", Color(1.0, 0.97, 0.92))
	_title_main.add_theme_font_size_override("font_size", 66)
	_title_box.add_child(_title_main)

	_title_sub = Label.new()
	_title_sub.text = "الخرطوم 00:00"
	_title_sub.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_title_sub.add_theme_color_override("font_color", Color(1.0, 0.34, 0.12))
	_title_sub.add_theme_font_size_override("font_size", 38)
	_title_box.add_child(_title_sub)

	# Muzzle/Cut Flash + Fade-to-Black Rects
	_flash_rect = ColorRect.new()
	_flash_rect.set_anchors_preset(Control.PRESET_FULL_RECT)
	_flash_rect.color = Color(1.0, 0.92, 0.84, 0.0)
	_flash_rect.mouse_filter = Control.MOUSE_FILTER_IGNORE
	root.add_child(_flash_rect)

	_fade_rect = ColorRect.new()
	_fade_rect.set_anchors_preset(Control.PRESET_FULL_RECT)
	_fade_rect.color = Color(0.0, 0.0, 0.0, 1.0)
	_fade_rect.mouse_filter = Control.MOUSE_FILTER_IGNORE
	root.add_child(_fade_rect)

	# Sleek Skip Button (appears after 2.5s so players can skip on replay)
	_skip_btn = Button.new()
	_skip_btn.text = "تخطي التريلر ⏭"
	_skip_btn.position = Vector2(20, 13)
	_skip_btn.custom_minimum_size = Vector2(158, 38)
	var sb := StyleBoxFlat.new()
	sb.bg_color = Color(0.10, 0.14, 0.22, 0.90)
	sb.border_color = Color(0.94, 0.74, 0.20, 0.85)
	sb.set_border_width_all(1); sb.set_corner_radius_all(10); sb.set_content_margin_all(6)
	_skip_btn.add_theme_stylebox_override("normal", sb)
	_skip_btn.add_theme_font_size_override("font_size", 15)
	_skip_btn.add_theme_color_override("font_color", Color.WHITE)
	_skip_btn.visible = false
	_skip_btn.pressed.connect(_finish_intro)
	root.add_child(_skip_btn)

func _spawn_cinematic_tracer(from_p: Vector3, to_p: Vector3) -> void:
	var seg := to_p - from_p
	var slen := seg.length()
	if slen < 0.5: return
	var bm := BoxMesh.new(); bm.size = Vector3(0.07, 0.07, slen)
	var mi := MeshInstance3D.new(); mi.mesh = bm; mi.material_override = _tracer_mat
	add_child(mi)
	mi.global_position = from_p + seg * 0.5
	mi.look_at(to_p, Vector3.UP)
	_tracers.append({"node": mi, "t": 0.08})

func _process(delta: float) -> void:
	if not _active:
		return
	var dt := minf(delta, 0.05)
	_elapsed += dt

	if _elapsed >= 2.5 and not _skip_btn.visible:
		_skip_btn.visible = true

	_flash_rect.color.a = maxf(0.0, _flash_rect.color.a - dt * 2.8)
	_shake_power = maxf(0.0, _shake_power - dt * 2.1)

	for i in range(_tracers.size() - 1, -1, -1):
		_tracers[i]["t"] = float(_tracers[i]["t"]) - dt
		if float(_tracers[i]["t"]) <= 0.0:
			var nd: Node3D = _tracers[i]["node"]
			if is_instance_valid(nd): nd.queue_free()
			_tracers.remove_at(i)

	var phase := _get_phase(_elapsed)
	if phase != _last_phase:
		_enter_phase(phase)
		_last_phase = phase

	_update_phase(phase, dt)

	if _elapsed >= DURATION:
		_finish_intro()

func _get_phase(t: float) -> int:
	if t < 8.0: return 1
	if t < 16.0: return 2
	if t < 24.0: return 3
	if t < 32.0: return 4
	return 5

func _enter_phase(phase: int) -> void:
	phase_changed.emit(phase)
	match phase:
		1:
			_intel_label.text = "15.6119° N  32.5076° E  //  الخرطوم — قطاع المقرن والنيلين"
			_clock_label.text = "15:30:12"
			_sub_label.text = "الخرطوم... عاصمة النيلين. يوم عادي زي أي يوم؛ زحمة الكباري، صوت العود في الراديو، والمدينة ما بتنام."
		2:
			_flash_rect.color = Color(0.85, 0.95, 1.0, 0.35)
			_intel_label.text = "[تنبيه ترددات] تشويش غير مفسّر — انقطاع الكهرباء عن 4 أحياء"
			_intel_label.add_theme_color_override("font_color", Color(1.0, 0.78, 0.25))
			_sub_label.text = "لكن الساعة 11:48 بالليل... الإذاعة قطعت فجأة. الكباري فضت من العربات، وظهرت إشارات غريبة فوق المقرن."
		3:
			_flash_rect.color = Color(1.0, 0.14, 0.08, 0.80)
			_shake_power = 1.8
			_intel_label.text = "[تحذير حرج // ساعة الصفر] انفتاح الصدع القرمزي فوق برج الفاتح"
			_intel_label.add_theme_color_override("font_color", Color(1.0, 0.22, 0.18))
			_clock_label.add_theme_color_override("font_color", Color(1.0, 0.18, 0.14))
			_sub_label.text = "مع دقة الساعة 00:00... السماء انشقت فوق النيلين. الشي الطلع من الضلمة... ما كان من عالمنا."
		4:
			_monsters_root.visible = true
			_flash_rect.color = Color(1.0, 0.95, 0.82, 0.82)
			_shake_power = 2.0
			_intel_label.text = "[اشتباك مباشر] تهديد غير معروف — القطاع الأوسط"
			_sub_label.text = "أصواتهم بترجع زي الصدى في الشوارع الفاضية... مافي إمداد، ومافي مخرج. يا تقاتل لحد الصباح، يا تبقى واحد منهم."
		5:
			_monsters_root.visible = false
			_sub_label.text = ""
			_intel_label.text = ""
			_clock_label.text = ""
			_vignette_rect.color.a = 0.0
			_glitch_bar.color.a = 0.0
			_fade_rect.color = Color(0.0, 0.0, 0.0, 1.0)
			_title_box.visible = true
			_flash_rect.color = Color(1.0, 0.30, 0.10, 0.60)

func _update_phase(phase: int, dt: float) -> void:
	var cam_pos := _anchor + Vector3(0.0, 35.0, 90.0)
	var look_at_pos := _anchor + Vector3(0.0, 12.0, 0.0)

	match phase:
		1:
			var p := clampf(_elapsed / 8.0, 0.0, 1.0)
			_fade_rect.color.a = clampf(1.0 - _elapsed * 0.9, 0.0, 1.0)
			cam_pos = _anchor + Vector3(lerpf(-105.0, 52.0, p), lerpf(44.0, 26.0, p), lerpf(118.0, 74.0, p))
			look_at_pos = _anchor + Vector3(0.0, 18.0, -4.0)
		2:
			var p := clampf((_elapsed - 8.0) / 8.0, 0.0, 1.0)
			var sec := int(lerpf(10.0, 58.0, p))
			_clock_label.text = "23:59:%02d" % sec
			_vignette_rect.color.a = lerpf(0.0, 0.24, p)
			if randf() < 0.16:
				_glitch_bar.position.y = randf_range(76.0, 560.0)
				_glitch_bar.color.a = randf_range(0.14, 0.36)
			else:
				_glitch_bar.color.a = 0.0
			cam_pos = _anchor + Vector3(lerpf(22.0, -14.0, p), lerpf(12.0, 7.0, p), lerpf(48.0, 2.0, p))
			look_at_pos = _anchor + Vector3(0.0, 10.0, -56.0)
		3:
			var p := clampf((_elapsed - 16.0) / 8.0, 0.0, 1.0)
			_clock_label.text = "00:00:00"
			_glitch_bar.color.a = 0.0
			_vignette_rect.color.a = 0.26 + 0.16 * absf(sin(_elapsed * 7.5))
			# Dramatic tilt upward toward Burj Al-Fateh & erupting Blood Rift Portal at y=92!
			cam_pos = _anchor + Vector3(lerpf(-34.0, 28.0, p), lerpf(12.0, 28.0, p), lerpf(62.0, 44.0, p))
			look_at_pos = _anchor + Vector3(0.0, lerpf(24.0, 92.0, p), 0.0)
			if randf() < 0.035:
				_flash_rect.color = Color(1.0, 0.16, 0.12, 0.45)
				_shake_power = maxf(_shake_power, 1.0)
		4:
			var p := clampf((_elapsed - 24.0) / 8.0, 0.0, 1.0)
			_vignette_rect.color.a = 0.36
			for i in range(_monsters.size()):
				var m: Node3D = _monsters[i]
				m.position.z += dt * (3.6 + float(i % 3) * 0.85)
				m.position.y = absf(sin(_elapsed * 9.0 + float(i))) * 0.24
			cam_pos = _anchor + Vector3(sin(_elapsed * 3.0) * 1.4, 2.35, lerpf(-3.0, 4.5, p))
			look_at_pos = _anchor + Vector3(0.0, 2.2, -22.0)

			# Sync muzzle flashes, camera kick & golden bullet tracers with exact AKM/Shotgun shots in audio!
			while _shot_idx < _shot_times.size() and _elapsed >= _shot_times[_shot_idx]:
				var is_sg := (_shot_idx == _shot_times.size() - 1)
				_shot_idx += 1
				_shake_power = 1.9 if is_sg else 1.25
				_flash_rect.color = Color(1.0, 0.84, 0.36, 0.55 if is_sg else 0.35)
				var target_m: Node3D = _monsters[_shot_idx % _monsters.size()]
				var tgt_pt := target_m.global_position + Vector3(randf_range(-0.4, 0.4), 1.6, 0.0)
				_spawn_cinematic_tracer(cam_pos + Vector3(0.45, -0.35, -0.6), tgt_pt)
		5:
			var p := clampf((_elapsed - 32.0) / 6.5, 0.0, 1.0)
			_title_box.modulate.a = clampf(1.0 - maxf(0.0, (p - 0.72) / 0.28), 0.0, 1.0)
			return

	if _shake_power > 0.01:
		cam_pos += Vector3(randf_range(-1.0, 1.0), randf_range(-1.0, 1.0), randf_range(-0.5, 0.5)) * _shake_power * 0.45

	_cam.global_position = cam_pos
	_cam.look_at(look_at_pos, Vector3.UP)

func _finish_intro() -> void:
	if not _active:
		return
	_active = false
	set_process(false)
	mark_intro_seen()
	if _score_player and _score_player.playing: _score_player.stop()
	if _voice_player and _voice_player.playing: _voice_player.stop()
	if _prev_cam and is_instance_valid(_prev_cam):
		_prev_cam.current = true
	intro_finished.emit()
	queue_free()
