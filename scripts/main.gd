extends Node3D

# ==================== ECHOES OF KHARTOUM 00:00 — GODOT 4.3 PHASE 4 COMPLETE EDITION ====================
var _world: KhartoumWorld
var _car: PlayerCar
var _char: PlayerCharacter
var _traffic: TrafficManager
var _peds: PedestrianManager
var _life: KhartoumLifeManager
var _echoes: EchoesManager
var _combat: CombatManager
var _story: StoryQuestManager
var _hud: GameHUD
var _menu: StartMenuUI
var _camera: Camera3D
var _sun: DirectionalLight3D
var _env: Environment
var _sky_mat: ProceduralSkyMaterial

var _in_menu: bool = true
var _in_intro: bool = false
var _paused: bool = false
var _game_mode: String = "freeroam"
var _menu_angle: float = 0.0
var _ar_font: Font
var _use_wheel: bool = false
const CTRL_CFG_PATH := "user://echoes_controls_cfg.cfg"

var _gps_active: bool = false
var _gps_target: Vector3 = Vector3.ZERO
var _gps_route: PackedVector2Array = PackedVector2Array()
var _gps_timer: float = 0.0
var _sky_timer: float = 0.0

func _ready() -> void:
	var ar_font := load("res://fonts/NotoKufiArabic-Bold.ttf") as FontFile
	var lat_font := load("res://fonts/NotoSans-Bold.ttf") as FontFile
	if ar_font and lat_font:
		ar_font.fallbacks = [lat_font]
	_ar_font = ar_font

	_setup_atmosphere()

	_camera = Camera3D.new()
	_camera.fov = 70.0
	_camera.near = 0.45
	_camera.far = 275.0 if OS.has_feature("mobile") else 540.0
	add_child(_camera)

	# 1. Real Greater Khartoum 1:8 PBR World + Blood Rift + Safe House
	_world = KhartoumWorld.new()
	add_child(_world)
	_world.setup(ar_font)

	# 2. 4 Sudanese Vehicles + Drift Smoke
	_car = PlayerCar.new()
	add_child(_car)
	_car.setup(_world, _camera)
	_car.set_driving_active(false) # Parked until player clicks Play on Title Screen!

	# 3. Animated Sudanese Character
	_char = PlayerCharacter.new()
	add_child(_char)
	_char.setup(_world, _camera)

	# 4. Live Traffic + Pedestrians
	_traffic = TrafficManager.new()
	add_child(_traffic)
	_traffic.setup(_world.data)

	_peds = PedestrianManager.new()
	add_child(_peds)
	_peds.setup(_world.data)

	# 5. Khartoum Life (Bankak, Tirhal, Bus Lines, Radio, Adhan)
	_life = KhartoumLifeManager.new()
	add_child(_life)
	_life.setup(_world, _car)
	_life.toast_requested.connect(func(m: String): _hud.show_toast(m))
	_life.gps_target_requested.connect(_on_set_gps)
	_life.gps_clear_requested.connect(_on_clear_gps)

	_story = StoryQuestManager.new()
	add_child(_story)
	_story.setup(_life)
	_story.toast_requested.connect(func(m: String): _hud.show_toast(m))
	_story.gps_target_requested.connect(_on_set_gps)
	_story.gps_clear_requested.connect(_on_clear_gps)

	# 6. Midnight Echoes Waves & Combat Weapons
	_echoes = EchoesManager.new()
	add_child(_echoes)
	_echoes.setup(_world)

	_combat = CombatManager.new()
	add_child(_combat)
	_combat.setup(_char, _camera, _echoes)

	# Load saved steering mode (Arrows vs Interactive Steering Wheel)
	var ccfg := ConfigFile.new()
	if ccfg.load(CTRL_CFG_PATH) == OK:
		_use_wheel = bool(ccfg.get_value("controls", "use_wheel", false))

	# 7. Arabic Mobile HUD + Smartphone + Interactive Map
	_hud = GameHUD.new()
	add_child(_hud)
	_hud.setup(_world, _car, _char, _life, ar_font, _use_wheel, _story)
	_hud.visible = false # Shown when game starts!
	_hud.time_cycle_pressed.connect(_on_cycle_time)
	_hud.toggle_vehicle_pressed.connect(_on_toggle_vehicle)
	_hud.fast_travel_selected.connect(_on_fast_travel)
	_hud.gps_waypoint_requested.connect(_on_set_gps)
	_hud.gps_clear_requested.connect(_on_clear_gps)
	_hud.safehouse_action_pressed.connect(_on_safehouse_action)
	_hud.tea_stall_pressed.connect(func():
		_life.drink_sudanese_tea()
		_combat.full_heal()
	)
	_hud.summon_car_pressed.connect(_on_summon_car)
	_hud.pause_pressed.connect(_on_toggle_pause)
	_hud.reload_pressed.connect(func(): _combat.start_reload())
	_hud.switch_weapon_pressed.connect(func(): _hud.show_toast("السلاح: " + _combat.cycle_weapon()))
	_hud.heal_pressed.connect(func(): _combat.use_medkit())
	_hud.armory_buy_pressed.connect(_on_armory_buy)
	_hud.steer_mode_changed.connect(_on_steer_mode_changed)

	# Wire Combat & Echoes Signals
	_combat.vitals_changed.connect(func(h: float, a: float, m: int): _hud.update_vitals(h, a, m))
	_combat.ammo_changed.connect(func(wn: String, mg: int, rs: int, rl: bool): _hud.update_ammo(wn, mg, rs, rl))
	_combat.hit_confirmed.connect(func(_k: bool): _hud.flash_hitmarker())
	_combat.toast_requested.connect(func(m: String): _hud.show_toast(m))
	_combat.player_died.connect(_on_player_died)

	_echoes.player_damaged.connect(func(d: float, _b: bool): _combat.apply_damage(d))
	_echoes.boss_hp_changed.connect(func(bn: String, hv: float, mv: float, vis: bool): _hud.update_boss_bar(bn, hv, mv, vis))
	_echoes.wave_changed.connect(func(wn: int, is_b: bool):
		_hud.update_wave_badge(true, wn, _echoes.kills)
		_hud.show_toast("تحذير! وصل حارس الصدع الكوشي في الموجة %d!" % wn if is_b else "بدأت الموجة %d من الأصداء الليلية!" % wn)
	)
	_echoes.echo_killed.connect(func(rew: int, is_b: bool, is_rk: bool, tot: int):
		_life.add_cash(rew, "دهس صدى بالمركبة!" if is_rk else ("القضاء على حارس الصدع!" if is_b else "القضاء على صدى"))
		_hud.update_wave_badge(true, _echoes.wave, tot)
		if is_b: _hud.show_toast("أسطورة! قضيت على حارس الصدع الكوشي (+%d ج.س)!" % rew)
		elif is_rk: _hud.show_toast("دهس مباشر! +%d ج.س" % rew)
	)

	_car.fuel_station_visited.connect(func(st_name: String):
		_combat.full_heal()
		_hud.show_toast("تم التفويل والصيانة والإسعاف مجاناً في: " + st_name)
	)
	_car.horn_honked.connect(func():
		var focus := _car.position if _car.is_player_driving else _char.position
		_life.on_player_honk(focus)
	)

	# 8. Cinematic Start Menu (live camera orbiting Burj Al-Fateh & Blood Rift at 00:00!)
	_menu = StartMenuUI.new()
	add_child(_menu)
	_menu.setup(ar_font, _use_wheel)
	_menu.mode_selected.connect(_start_game_mode)
	_menu.resume_pressed.connect(func(): _paused = false)
	_menu.respawn_pressed.connect(func(): _start_game_mode(_game_mode))
	_menu.shadows_toggled.connect(func(on: bool): _sun.shadow_enabled = on)
	_menu.steer_mode_toggled.connect(_on_steer_mode_changed)
	_menu.replay_intro_pressed.connect(_play_story_intro)

	# Set midnight dramatic backdrop for the Title Menu
	_life.time_hours = 0.0
	_world.set_rift_visible(true)
	_world.update_streaming(Vector3(-367.0, 0.0, -235.0), true)
	_sync_sky_to_clock()

	# Auto-play Call of Duty style opening trailer once for every new player!
	if IntroCinematic.should_play_for_new_player():
		_play_story_intro()

func _setup_atmosphere() -> void:
	_sun = DirectionalLight3D.new()
	_sun.shadow_enabled = true
	_sun.directional_shadow_mode = DirectionalLight3D.SHADOW_ORTHOGONAL
	_sun.directional_shadow_max_distance = 48.0 if OS.has_feature("mobile") else 95.0
	_sun.shadow_bias = 0.035
	_sun.shadow_normal_bias = 0.45
	_sun.shadow_opacity = 0.72
	add_child(_sun)

	_sky_mat = ProceduralSkyMaterial.new()
	var sky := Sky.new(); sky.sky_material = _sky_mat

	_env = Environment.new()
	_env.background_mode = Environment.BG_SKY
	_env.sky = sky
	_env.ambient_light_source = Environment.AMBIENT_SOURCE_SKY
	_env.ambient_light_energy = 0.88
	_env.tonemap_mode = Environment.TONE_MAPPER_FILMIC
	_env.fog_enabled = true
	_env.fog_mode = Environment.FOG_MODE_EXPONENTIAL
	_env.glow_enabled = true
	_env.glow_intensity = 0.48
	_env.glow_bloom = 0.16
	_env.glow_hdr_threshold = 1.12

	var we := WorldEnvironment.new(); we.environment = _env; add_child(we)

func _start_game_mode(mode_id: String) -> void:
	_game_mode = mode_id
	_in_menu = false
	_paused = false
	_hud.visible = true

	var spawn_car_pos := _world.safe_house_pos + Vector3(-4.0, 0.0, 1.0)
	_char.deactivate()
	_car.teleport_to(spawn_car_pos, PI * 0.5)
	_car.set_driving_active(true)
	_hud.set_driving_mode(true)

	if mode_id == "survival":
		_life.time_hours = 0.0
		_world.set_rift_visible(true)
		_combat.reset_for_mode(true)
		_echoes.start_survival(spawn_car_pos)
		_hud.update_wave_badge(true, 1, 0)
		_hud.show_toast("ساعة الصفر 00:00! دافع عن الخرطوم — منزلك الآمن منطقة حماية!")
	else:
		_life.time_hours = 15.25
		_world.set_rift_visible(false)
		_echoes.stop_survival()
		_combat.reset_for_mode(false)
		_hud.update_wave_badge(false, 0, 0)
		var ch0: Dictionary = _story.get_current_chapter()
		_story.track_current_chapter_gps()
		_hud.show_toast("حياة الخرطوم الحرة • %s: %s" % [str(ch0["code"]), str(ch0["title"])])
	_sync_sky_to_clock()

func _play_story_intro() -> void:
	if _in_intro:
		return
	_in_intro = true
	_in_menu = true
	_hud.visible = false
	_menu.set_menu_visible(false)
	_world.update_streaming(Vector3(-367.0, 0.0, -235.0), true)
	var intro := IntroCinematic.new()
	add_child(intro)
	intro.phase_changed.connect(_on_intro_phase_changed)
	intro.intro_finished.connect(_on_intro_finished)
	intro.start_intro(Vector3(-367.0, 0.0, -235.0), _ar_font)

func _on_intro_phase_changed(phase_num: int) -> void:
	if phase_num == 1:
		# Act 1: Calm Golden Khartoum Afternoon (no Rift yet!)
		_life.time_hours = 15.5
		_world.set_rift_visible(false)
	elif phase_num == 2:
		# Act 2: Eerie Dusk / Sunset Suspicion
		_life.time_hours = 18.2
		_world.set_rift_visible(false)
	else:
		# Act 3-5: Midnight 00:00 Zero Hour — Blood Rift Erupts!
		_life.time_hours = 0.0
		_world.set_rift_visible(true)
	_sync_sky_to_clock()

func _on_intro_finished() -> void:
	_in_intro = false
	_in_menu = true
	_life.time_hours = 0.0
	_world.set_rift_visible(true)
	_sync_sky_to_clock()
	_menu.set_menu_visible(true)

func _on_steer_mode_changed(use_wheel: bool) -> void:
	_use_wheel = use_wheel
	var ccfg := ConfigFile.new()
	ccfg.set_value("controls", "use_wheel", _use_wheel)
	ccfg.save(CTRL_CFG_PATH)
	if _hud: _hud.set_steering_wheel_mode(_use_wheel)
	if _menu: _menu.sync_steer_label(_use_wheel)

func _on_toggle_pause() -> void:
	if _in_menu or _in_intro: return
	_hud.clear_all_touches()
	_paused = _menu.toggle_pause()

func _on_player_died() -> void:
	_paused = true
	_car.set_driving_active(false)
	_menu.show_game_over(_echoes.wave, _echoes.kills)

func _on_armory_buy(item_id: String, cost: int) -> void:
	if item_id == "medkit":
		if _life.spend_for_armory(cost, "+2 حقيبة إسعاف"):
			_combat.add_medkit(2)
			_hud.show_toast("تم شراء +2 حقيبة إسعاف!")
	elif item_id == "akm":
		if _life.spend_for_armory(cost, "كلاش الخرطوم AKM"):
			_combat.unlock_weapon("akm")
			_hud.show_toast("مبروك! اشتريت «كلاش الخرطوم AKM» — انزل من السيارة للتجربة!")
	elif item_id == "shotgun":
		if _life.spend_for_armory(cost, "شوتقن الخرطوم"):
			_combat.unlock_weapon("shotgun")
			_hud.show_toast("مبروك! اشتريت «شوتقن الخرطوم»!")

func _sync_sky_to_clock() -> void:
	if not _life: return
	var h := _life.time_hours
	var is_mobile := OS.has_feature("mobile")
	if h >= 6.5 and h < 17.0:
		var pitch := lerpf(-22.0, -56.0, sin(clampf((h - 6.0) / 12.0, 0.0, 1.0) * PI))
		_sun.rotation_degrees = Vector3(pitch, -32.0, 0.0)
		_sun.light_color = Color(1.0, 0.94, 0.82); _sun.light_energy = 1.48
		_sky_mat.sky_top_color = Color(0.28, 0.56, 0.86)
		_sky_mat.sky_horizon_color = Color(0.86, 0.78, 0.64)
		_sky_mat.ground_horizon_color = Color(0.82, 0.73, 0.58)
		_env.ambient_light_energy = 0.90
		_env.fog_light_color = Color(0.85, 0.78, 0.65)
		_env.fog_density = 0.0036 if is_mobile else 0.0021
		if _car: _car.set_night_lights(false)
	elif (h >= 17.0 and h < 19.2) or (h >= 5.0 and h < 6.5):
		_sun.rotation_degrees = Vector3(-16.0, -78.0 if h >= 17.0 else 78.0, 0.0)
		_sun.light_color = Color(1.0, 0.58, 0.28); _sun.light_energy = 1.35
		_sky_mat.sky_top_color = Color(0.18, 0.16, 0.34)
		_sky_mat.sky_horizon_color = Color(0.92, 0.44, 0.22)
		_sky_mat.ground_horizon_color = Color(0.55, 0.30, 0.20)
		_env.ambient_light_energy = 0.66
		_env.fog_light_color = Color(0.76, 0.42, 0.28)
		_env.fog_density = 0.0040 if is_mobile else 0.0024
		if _car: _car.set_night_lights(true)
	else:
		_sun.rotation_degrees = Vector3(-55.0, 20.0, 0.0)
		_sun.light_color = Color(0.32, 0.46, 0.74); _sun.light_energy = 0.45
		_sky_mat.sky_top_color = Color(0.02, 0.04, 0.10)
		_sky_mat.sky_horizon_color = Color(0.08, 0.10, 0.18)
		_sky_mat.ground_horizon_color = Color(0.05, 0.06, 0.10)
		_env.ambient_light_energy = 0.40
		_env.fog_light_color = Color(0.05, 0.07, 0.13)
		_env.fog_density = 0.0046 if is_mobile else 0.0028
		if _car: _car.set_night_lights(true)

func _on_cycle_time() -> void:
	var h := _life.time_hours
	if h >= 6.5 and h < 17.0: _life.jump_to_hour(17.8, "غروب شارع النيل", false)
	elif h >= 17.0 and h < 19.2: _life.jump_to_hour(0.0, "منتصف الليل 00:00", false)
	else: _life.jump_to_hour(14.5, "نهار الخرطوم الدافئ", false)
	_sync_sky_to_clock()

func _on_toggle_vehicle() -> void:
	if _car == null or _char == null:
		return
	if _car.is_player_driving:
		var exit_p := _car.get_exit_position()
		_car.set_driving_active(false)
		_char.activate_at(exit_p, _car.heading)
		_hud.set_driving_mode(false)
		_hud.show_toast("نزلت من المركبة — استكشف شوارع الخرطوم بحرية!")
	else:
		if _char.position.distance_to(_car.position) <= 9.0:
			_char.deactivate()
			_car.set_driving_active(true)
			_hud.set_driving_mode(true)
			_hud.show_toast("ركبت " + _car.get_vehicle_name())
		else:
			_hud.show_toast("اقترب من المركبة أو استدعِها من التلفون!")

func _on_summon_car() -> void:
	var focus := _car.position if _car.is_player_driving else _char.position
	var yaw := _car.heading if _car.is_player_driving else _char.cam_yaw
	var fwd := Vector3(-sin(yaw), 0.0, -cos(yaw))
	var dst := focus + fwd * 5.5
	var res := _world.resolve_horizontal(dst.x, dst.z, 1.8)
	_car.teleport_to(Vector3(float(res["x"]), 0.0, float(res["z"])), yaw)
	_hud.show_toast("وصلت " + _car.get_vehicle_name() + " أمامك عبر ترحال!")

func _on_safehouse_action(action_id: String) -> void:
	if action_id == "gate":
		var is_open := _world.toggle_safe_gate()
		_hud.show_toast("تم فتح بوابة منزلك الآمن" if is_open else "تم قفل بوابة منزلك الآمن")
	elif action_id == "outfit":
		var oname := _char.cycle_outfit()
		_hud.set_driving_mode(false)
		_hud.show_toast("تم تغيير الملابس: " + oname)
	elif action_id == "sleep":
		_life.jump_to_hour(7.5, "صباح حي النصر", false)
		_sync_sky_to_clock()
		_car.fuel = 100.0; _car.nitro = 100.0
		_combat.full_heal()
		_hud.show_toast("صباح الخير! تم استعادة صحتك وشحن الوقود والنيترو 100%")

func _on_fast_travel(pos: Vector3, yaw: float, lbl: String) -> void:
	if not _car.is_player_driving:
		_char.deactivate(); _car.set_driving_active(true); _hud.set_driving_mode(true)
	_car.teleport_to(pos, yaw)
	_hud.show_toast("تم الانتقال إلى: " + lbl)
	if _gps_active: _refresh_gps()

func _on_set_gps(wp: Vector3) -> void:
	_gps_target = wp; _gps_active = true
	_world.set_gps_beacon(wp); _refresh_gps()

func _on_clear_gps() -> void:
	_gps_active = false; _gps_route = PackedVector2Array()
	_world.clear_gps_beacon(); _hud.sync_gps_visuals(_gps_route, Vector3.ZERO, false, 0)

func _refresh_gps() -> void:
	var focus := _car.position if _car.is_player_driving else _char.position
	var res := _world.compute_gps_route(focus, _gps_target)
	_gps_route = res["points"]
	_hud.sync_gps_visuals(_gps_route, _gps_target, true, int(res["distance"]))

func _unhandled_key_input(event: InputEvent) -> void:
	if _in_menu: return
	if event is InputEventKey and event.pressed and not event.echo:
		if event.keycode == KEY_ESCAPE: _on_toggle_pause()
		elif _paused: return
		elif event.keycode == KEY_F: _on_toggle_vehicle()
		elif event.keycode == KEY_M: _hud.toggle_full_map()
		elif event.keycode == KEY_N or event.keycode == KEY_P: _hud.toggle_phone()
		elif event.keycode == KEY_C and _car.is_player_driving: _hud.show_toast(_car.cycle_camera())
		elif event.keycode == KEY_V: _hud.show_toast("تم تبديل المركبة: " + _car.cycle_vehicle())
		elif event.keycode == KEY_T: _on_cycle_time()
		elif event.keycode == KEY_R: _combat.start_reload()
		elif event.keycode == KEY_1: _hud.show_toast("السلاح: " + _combat.cycle_weapon())
		elif event.keycode == KEY_G: _combat.use_medkit()

func _process(delta: float) -> void:
	# Keep real Khartoum buildings & live traffic streaming smoothly during the 3D Opening Trailer!
	if _in_intro:
		_world.tick_streaming(delta, Vector3(-367.0, 0.0, -235.0))
		_traffic.tick(delta, _car)
		return

	# Cinematic Live 3D Orbit over Burj Al-Fateh & Blood Rift while Title Menu is open!
	if _menu.is_menu_open():
		_in_menu = true
		_hud.visible = false
		_menu_angle += delta * 0.14
		var cam_p := Vector3(-367.0 + cos(_menu_angle) * 118.0, 44.0 + sin(_menu_angle * 2.0) * 3.5, -235.0 + sin(_menu_angle) * 118.0)
		_camera.global_position = cam_p
		_camera.look_at(Vector3(-367.0, 26.0, -235.0), Vector3.UP)
		_world.tick_streaming(delta, Vector3(-367.0, 0.0, -235.0))
		return

	if _paused:
		return

	var focus := _car.position if _car.is_player_driving else _char.position
	_world.tick_streaming(delta, focus)
	_traffic.tick(delta, _car)
	_peds.tick(delta, focus)
	var is_night_now := (_life.time_hours < 5.2 or _life.time_hours >= 19.0)
	_life.tick(delta, focus, _car.is_player_driving)
	_story.tick(delta, focus, _in_menu or _in_intro, is_night_now)
	_echoes.tick(delta, focus, _car, _car.is_player_driving)

	# Firing ONLY from dedicated Fire button on touchscreens or Joy R2 / Key X (no stray screen-tap firing!)
	var want_fire := _char.active and (_hud.is_fire_held() or Input.is_key_pressed(KEY_X) or Input.get_joy_axis(0, JOY_AXIS_TRIGGER_RIGHT) > 0.35)
	_combat.tick(delta, want_fire)

	_sky_timer += delta
	if _sky_timer >= 0.6:
		_sky_timer = 0.0
		_sync_sky_to_clock()

	if _gps_active:
		var d_goal := Vector2(focus.x - _gps_target.x, focus.z - _gps_target.z).length()
		if d_goal <= 20.0 and _life.active_ride.is_empty() and _life.active_bus.is_empty():
			_on_clear_gps()
			_hud.show_toast("وصلت إلى وجهتك بنجاح!")
		else:
			_gps_timer += delta
			if _gps_timer >= 1.2:
				_gps_timer = 0.0
				_refresh_gps()
