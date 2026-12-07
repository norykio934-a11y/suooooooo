extends Node3D
class_name KhartoumLifeManager

# ==================== PHASE 3: KHARTOUM LIFE, BANKAK, TIRHAL, BUS LINES, RADIO & ADHAN ====================
signal toast_requested(msg: String)
signal gps_target_requested(pos: Vector3)
signal gps_clear_requested()
signal state_changed()
signal adhan_started(prayer_name: String)

const SAVE_PATH := "user://echoes_khartoum_p3.json"

var cash: int = 1200
var bankak: int = 2500
var rides_done: int = 0
var bus_stops_done: int = 0
var upg_turbo: bool = false
var upg_nitro2x: bool = false
var upg_gold: bool = false
var bankak_history: Array[String] = ["رصيد افتتاحي • بنك الخرطوم (+2,500 ج.س)"]

var time_hours: float = 15.25
var time_speed: float = 0.012
var adhan_enabled: bool = true
var adhan_playing: bool = false
var _last_prayer_fired: int = -1
var prayer_schedule := [
	{"name": "صلاة الفجر",   "h": 5.25,  "txt": "05:15"},
	{"name": "صلاة الظهر",   "h": 12.25, "txt": "12:15"},
	{"name": "صلاة العصر",   "h": 15.50, "txt": "15:30"},
	{"name": "صلاة المغرب",  "h": 18.15, "txt": "18:10"},
	{"name": "صلاة العشاء",  "h": 19.50, "txt": "19:30"}
]

var radio_index: int = 0
var radio_volume: float = 0.75
var radio_stations := [
	{"name": "الراديو متوقف",                         "custom": "",                        "fallback": ""},
	{"name": "إذاعة القرآن الكريم 99.0 FM",            "custom": "res://audio/quran.ogg",   "fallback": "res://audio/quran_chime.wav"},
	{"name": "إذاعة أم درمان — عود وتراث 94.5 FM",    "custom": "res://audio/oud.ogg",     "fallback": "res://audio/oud_sudan.wav"},
	{"name": "إذاعة الخرطوم 00:00 — سهر 101.5 FM",    "custom": "res://audio/midnight.ogg","fallback": "res://audio/midnight_fm.wav"}
]
var _radio_player: AudioStreamPlayer
var _adhan_player: AudioStreamPlayer
var _cash_sfx: AudioStreamPlayer
var _notify_sfx: AudioStreamPlayer
var _radio_paused_for_adhan: bool = false

var tirhal_offers: Array[Dictionary] = []
var active_ride: Dictionary = {}
var _passenger_marker: Node3D

var bus_lines := [
	{
		"id": "line_nasr_souq",
		"name": "خط شرق النيل ⇄ السوق العربي (كبري المنشية)",
		"bonus": 600,
		"stops": [
			{"n": "محطة حي النصر — شرق النيل", "p": Vector3(868, 0, -25), "fare": 180},
			{"n": "عبور كبري المنشية — بري",   "p": Vector3(640, 0, -58), "fare": 200},
			{"n": "شارع الجامعة — جامعة الخرطوم", "p": Vector3(158, 0, -130), "fare": 220},
			{"n": "السوق العربي — الموقف العام", "p": Vector3(-118, 0, -68), "fare": 260}
		]
	},
	{
		"id": "line_bahri_omd",
		"name": "خط بحري المحطة الوسطى ⇄ أم درمان وقبة المهدي",
		"bonus": 700,
		"stops": [
			{"n": "المحطة الوسطى — الخرطوم بحري", "p": Vector3(-4, 0, -708), "fare": 200},
			{"n": "كبري شمبات — النيل الرئيسي",   "p": Vector3(-365, 0, -680), "fare": 220},
			{"n": "قبة المهدي وسوق أم درمان",     "p": Vector3(-618, 0, -718), "fare": 250},
			{"n": "شارع العرضة — إستاد المريخ",   "p": Vector3(-718, 0, -599), "fare": 250}
		]
	},
	{
		"id": "line_landport_mugran",
		"name": "خط الميناء البري ⇄ شارع إفريقيا والمطار والمقرن",
		"bonus": 800,
		"stops": [
			{"n": "الميناء البري — الصحافة",      "p": Vector3(107, 0, 628), "fare": 200},
			{"n": "الساحة الخضراء — شارع إفريقيا", "p": Vector3(252, 0, 344), "fare": 220},
			{"n": "مطار الخرطوم الدولي",          "p": Vector3(204, 0, 76),  "fare": 240},
			{"n": "برج الفاتح — المقرن",          "p": Vector3(-355, 0, -212), "fare": 300}
		]
	}
]
var active_bus: Dictionary = {}
var _stop_ring: Node3D

var _world: KhartoumWorld
var _car: PlayerCar

func setup(world: KhartoumWorld, car: PlayerCar) -> void:
	_world = world
	_car = car

	_radio_player = AudioStreamPlayer.new()
	add_child(_radio_player)
	_adhan_player = AudioStreamPlayer.new()
	_adhan_player.finished.connect(_on_adhan_finished)
	add_child(_adhan_player)

	_cash_sfx = _mk_sfx("res://audio/cash.wav", -5.0)
	_notify_sfx = _mk_sfx("res://audio/notify.wav", -6.0)

	_build_3d_markers()
	_load_save()
	_car.apply_upgrades(upg_turbo, upg_nitro2x, upg_gold)
	refresh_tirhal_offers()
	set_radio_station(radio_index, false)

func _mk_sfx(path: String, vol: float) -> AudioStreamPlayer:
	if not ResourceLoader.exists(path): return null
	var p := AudioStreamPlayer.new()
	p.stream = load(path); p.volume_db = vol; add_child(p)
	return p

func _build_3d_markers() -> void:
	_passenger_marker = Node3D.new()
	_passenger_marker.visible = false
	add_child(_passenger_marker)

	var m_cyan := StandardMaterial3D.new()
	m_cyan.albedo_color = Color(0.18, 0.88, 0.98, 0.55)
	m_cyan.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	m_cyan.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	m_cyan.cull_mode = BaseMaterial3D.CULL_DISABLED
	var ring_m := CylinderMesh.new(); ring_m.top_radius = 4.2; ring_m.bottom_radius = 4.2; ring_m.height = 0.14; ring_m.radial_segments = 18
	var rn := MeshInstance3D.new(); rn.mesh = ring_m; rn.material_override = m_cyan; rn.position.y = 0.14
	_passenger_marker.add_child(rn)

	var m_jalab := StandardMaterial3D.new(); m_jalab.albedo_color = Color(0.98, 0.97, 0.92)
	var m_skin := StandardMaterial3D.new(); m_skin.albedo_color = Color(0.36, 0.22, 0.13)
	var robe := CylinderMesh.new(); robe.top_radius = 0.24; robe.bottom_radius = 0.34; robe.height = 1.25; robe.radial_segments = 8
	var r_nd := MeshInstance3D.new(); r_nd.mesh = robe; r_nd.material_override = m_jalab; r_nd.position.y = 0.72
	var hd := SphereMesh.new(); hd.radius = 0.20; hd.height = 0.40
	var h_nd := MeshInstance3D.new(); h_nd.mesh = hd; h_nd.material_override = m_skin; h_nd.position.y = 1.56
	_passenger_marker.add_child(r_nd); _passenger_marker.add_child(h_nd)

	_stop_ring = Node3D.new()
	_stop_ring.visible = false
	add_child(_stop_ring)
	var m_yel := StandardMaterial3D.new()
	m_yel.albedo_color = Color(0.98, 0.82, 0.14, 0.62)
	m_yel.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	m_yel.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	m_yel.cull_mode = BaseMaterial3D.CULL_DISABLED
	var sr := CylinderMesh.new(); sr.top_radius = 5.4; sr.bottom_radius = 5.4; sr.height = 0.16; sr.radial_segments = 20
	var sn := MeshInstance3D.new(); sn.mesh = sr; sn.material_override = m_yel; sn.position.y = 0.16
	_stop_ring.add_child(sn)

func save_career() -> void:
	var payload := {
		"cash": cash, "bankak": bankak, "rides_done": rides_done, "bus_stops_done": bus_stops_done,
		"upg_turbo": upg_turbo, "upg_nitro2x": upg_nitro2x, "upg_gold": upg_gold,
		"radio_index": radio_index, "radio_volume": radio_volume, "adhan_enabled": adhan_enabled
	}
	var f := FileAccess.open(SAVE_PATH, FileAccess.WRITE)
	if f:
		f.store_string(JSON.stringify(payload))
		f.close()

func _load_save() -> void:
	if not FileAccess.file_exists(SAVE_PATH): return
	var parsed = JSON.parse_string(FileAccess.get_file_as_string(SAVE_PATH))
	if typeof(parsed) != TYPE_DICTIONARY: return
	cash = int(parsed.get("cash", cash))
	bankak = int(parsed.get("bankak", bankak))
	rides_done = int(parsed.get("rides_done", 0))
	bus_stops_done = int(parsed.get("bus_stops_done", 0))
	upg_turbo = bool(parsed.get("upg_turbo", false))
	upg_nitro2x = bool(parsed.get("upg_nitro2x", false))
	upg_gold = bool(parsed.get("upg_gold", false))
	radio_index = clampi(int(parsed.get("radio_index", 0)), 0, radio_stations.size() - 1)
	radio_volume = clampf(float(parsed.get("radio_volume", 0.75)), 0.0, 1.0)
	adhan_enabled = bool(parsed.get("adhan_enabled", true))

func _log_bankak(entry: String) -> void:
	bankak_history.push_front(entry)
	if bankak_history.size() > 8:
		bankak_history.resize(8)

func add_cash(amt: int, reason: String) -> void:
	cash += amt
	if _cash_sfx: _cash_sfx.play()
	_log_bankak("+%d ج.س كاش • %s" % [amt, reason])
	save_career()
	state_changed.emit()

func bankak_deposit(amt: int) -> bool:
	var a := mini(amt, cash)
	if a <= 0:
		toast_requested.emit("ما عندك كاش كافي للإيداع في بنكك!")
		return false
	cash -= a; bankak += a
	if _cash_sfx: _cash_sfx.play()
	_log_bankak("إيداع في بنكك: +%d ج.س" % a)
	toast_requested.emit("تم إيداع %d ج.س في حسابك ببنكك بنجاح!" % a)
	save_career(); state_changed.emit()
	return true

func bankak_withdraw(amt: int) -> bool:
	var a := mini(amt, bankak)
	if a <= 0:
		toast_requested.emit("رصيد بنكك غير كافٍ للسحب!")
		return false
	bankak -= a; cash += a
	if _cash_sfx: _cash_sfx.play()
	_log_bankak("سحب كاش من بنكك: -%d ج.س" % a)
	toast_requested.emit("تم سحب %d ج.س كاش من بنكك!" % a)
	save_career(); state_changed.emit()
	return true

func _spend_any(cost: int, title: String) -> bool:
	if bankak >= cost:
		bankak -= cost
		_log_bankak("دفع ببنكك (-%d ج.س) • %s" % [cost, title])
		if _cash_sfx: _cash_sfx.play()
		save_career(); state_changed.emit()
		return true
	if cash >= cost:
		cash -= cost
		_log_bankak("دفع كاش (-%d ج.س) • %s" % [cost, title])
		if _cash_sfx: _cash_sfx.play()
		save_career(); state_changed.emit()
		return true
	toast_requested.emit("الرصيد غير كافٍ! تحتاج %d ج.س (اشتغل ترحال أو مواصلات)." % cost)
	return false

func buy_upgrade(upg_id: String) -> void:
	if upg_id == "turbo":
		if upg_turbo: toast_requested.emit("التيربو مركّب فعلاً على مركبتك!"); return
		if _spend_any(1200, "تركيب تيربو رياضي"):
			upg_turbo = true
			_car.apply_upgrades(upg_turbo, upg_nitro2x, upg_gold)
			save_career(); state_changed.emit()
			toast_requested.emit("تم تركيب التيربو! السرعة زادت +25%!")
	elif upg_id == "nitro2x":
		if upg_nitro2x: toast_requested.emit("خزان النيترو المضاعف مركّب فعلاً!"); return
		if _spend_any(900, "خزان نيترو مضاعف"):
			upg_nitro2x = true; _car.nitro = 100.0
			_car.apply_upgrades(upg_turbo, upg_nitro2x, upg_gold)
			save_career(); state_changed.emit()
			toast_requested.emit("تم تركيب خزان النيترو المضاعف!")
	elif upg_id == "gold":
		if upg_gold: toast_requested.emit("الطلاء الذهبي الفخم مفعّل فعلاً!"); return
		if _spend_any(1800, "طلاء كوش الذهبي"):
			upg_gold = true
			_car.apply_upgrades(upg_turbo, upg_nitro2x, upg_gold)
			save_career(); state_changed.emit()
			toast_requested.emit("مبروك! تم طلاء مركبتك بـ «ذهب كوش الفخم»!")
	elif upg_id == "fuel_service":
		if _spend_any(150, "طوارئ بنكك — وقود وصيانة"):
			_car.fuel = 100.0; _car.nitro = 100.0
			toast_requested.emit("تم شحن الوقود والنيترو 100% عبر بنكك طوارئ!")

func drink_sudanese_tea() -> void:
	if _spend_any(25, "شاي وجبنة عند ست الشاي"):
		_car.nitro = 100.0
		toast_requested.emit("بالهناء والشفاء! أحلى كباية شاي وجبنة سودانية — النيترو والنشاط 100%!")

func set_radio_station(idx: int, announce := true) -> void:
	radio_index = clampi(idx, 0, radio_stations.size() - 1)
	if radio_index == 0:
		_radio_player.stop()
		if announce: toast_requested.emit("تم إيقاف راديو السيارة")
	else:
		var st: Dictionary = radio_stations[radio_index]
		var path := str(st["custom"]) if ResourceLoader.exists(str(st["custom"])) else str(st["fallback"])
		if path != "" and ResourceLoader.exists(path):
			var stream = load(path)
			if stream is AudioStreamWAV:
				stream.loop_mode = AudioStreamWAV.LOOP_FORWARD
			_radio_player.stream = stream
			_radio_player.volume_db = linear_to_db(maxf(0.01, radio_volume * 0.65))
			if not adhan_playing:
				_radio_player.play()
		if announce:
			toast_requested.emit("الراديو: " + str(st["name"]))
	save_career(); state_changed.emit()

func set_radio_volume(v: float) -> void:
	radio_volume = clampf(v, 0.0, 1.0)
	_radio_player.volume_db = linear_to_db(maxf(0.01, radio_volume * 0.65))
	save_career()

func toggle_adhan_enabled() -> bool:
	adhan_enabled = not adhan_enabled
	save_career(); state_changed.emit()
	return adhan_enabled

func trigger_adhan(prayer_name: String) -> void:
	var path := "res://audio/adhan.ogg" if ResourceLoader.exists("res://audio/adhan.ogg") else (
		"res://audio/adhan.mp3" if ResourceLoader.exists("res://audio/adhan.mp3") else "res://audio/adhan_call.wav"
	)
	if not ResourceLoader.exists(path): return
	adhan_playing = true
	if _radio_player.playing:
		_radio_paused_for_adhan = true
		_radio_player.stream_paused = true
	_adhan_player.stream = load(path)
	_adhan_player.volume_db = linear_to_db(maxf(0.05, radio_volume * 0.90))
	_adhan_player.play()
	adhan_started.emit(prayer_name)
	toast_requested.emit("حان الآن موعد " + prayer_name + " حسب توقيت الخرطوم")
	state_changed.emit()

func stop_adhan() -> void:
	if _adhan_player.playing:
		_adhan_player.stop()
	_on_adhan_finished()

func _on_adhan_finished() -> void:
	adhan_playing = false
	if _radio_paused_for_adhan:
		_radio_paused_for_adhan = false
		_radio_player.stream_paused = false
	state_changed.emit()

func get_clock_text() -> String:
	var h := int(floor(time_hours)) % 24
	var m := int(floor((time_hours - floor(time_hours)) * 60.0)) % 60
	return "%02d:%02d" % [h, m]

func jump_to_hour(h: float, label: String, play_adhan_now := false) -> void:
	time_hours = fposmod(h, 24.0)
	toast_requested.emit("تم ضبط التوقيت: " + label + " (" + get_clock_text() + ")")
	if play_adhan_now and adhan_enabled:
		trigger_adhan(label)
	state_changed.emit()

func refresh_tirhal_offers() -> void:
	tirhal_offers.clear()
	var names := ["أحمد الطيب", "سارة المهدي", "عثمان ود النيل", "د. نوال", "طارق الفكي", "آمنة بشير", "مزمل حسن", "ريان التوم"]
	var spots := [
		["حي النصر (شرق النيل)", Vector3(868, 0, -25)],
		["القصر ووسط الخرطوم",  Vector3(-51, 0, -98)],
		["السوق العربي",         Vector3(-118, 0, -68)],
		["برج الفاتح والمقرن",   Vector3(-355, 0, -212)],
		["جامعة الخرطوم",        Vector3(158, 0, -130)],
		["مطار الخرطوم الدولي",  Vector3(204, 0, 76)],
		["الساحة الخضراء",       Vector3(252, 0, 344)],
		["عفراء مول والرياض",    Vector3(508, 0, 424)],
		["الميناء البري",        Vector3(107, 0, 628)],
		["جامع بحري والمحطة",    Vector3(-4, 0, -708)],
		["أم درمان وقبة المهدي", Vector3(-618, 0, -718)],
		["إستاد المريخ",         Vector3(-718, 0, -599)],
		["جزيرة توتي",           Vector3(-395, 0, -356)]
	]
	for _i in range(4):
		var a_i := randi() % spots.size()
		var b_i := (a_i + 1 + (randi() % (spots.size() - 1))) % spots.size()
		var pa: Vector3 = spots[a_i][1]; var pb: Vector3 = spots[b_i][1]
		var dist := pa.distance_to(pb)
		var fare := clampi(int(round(dist * 0.45 / 10.0)) * 10 + 180, 220, 780)
		tirhal_offers.append({
			"passenger": names[randi() % names.size()],
			"from_name": str(spots[a_i][0]),
			"to_name": str(spots[b_i][0]),
			"pickup": pa,
			"dropoff": pb,
			"fare": fare
		})
	state_changed.emit()

func accept_tirhal_ride(idx: int) -> void:
	if idx < 0 or idx >= tirhal_offers.size(): return
	cancel_bus_line(false)
	var o: Dictionary = tirhal_offers[idx]
	active_ride = o.duplicate()
	active_ride["stage"] = "pickup"
	var p: Vector3 = active_ride["pickup"]
	_passenger_marker.position = Vector3(p.x, 0.0, p.z)
	_passenger_marker.visible = true
	_stop_ring.visible = false
	if _notify_sfx: _notify_sfx.play()
	gps_target_requested.emit(p)
	toast_requested.emit("ترحال: توجه لاستلام %s في %s (%d ج.س)" % [str(active_ride["passenger"]), str(active_ride["from_name"]), int(active_ride["fare"])])
	state_changed.emit()

func cancel_tirhal_ride(announce := true) -> void:
	if active_ride.is_empty(): return
	active_ride.clear()
	_passenger_marker.visible = false
	_stop_ring.visible = false
	gps_clear_requested.emit()
	if announce: toast_requested.emit("تم إلغاء رحلة ترحال")
	state_changed.emit()

func start_bus_line(line_idx: int) -> void:
	if line_idx < 0 or line_idx >= bus_lines.size(): return
	cancel_tirhal_ride(false)
	var line: Dictionary = bus_lines[line_idx]
	active_bus = {"line": line, "stop_idx": 0}
	var stops: Array = line["stops"]
	var s0: Dictionary = stops[0]
	var p0: Vector3 = s0["p"]
	_stop_ring.position = Vector3(p0.x, 0.0, p0.z)
	_stop_ring.visible = true
	if _notify_sfx: _notify_sfx.play()
	gps_target_requested.emit(p0)
	toast_requested.emit("انطلقت في %s — أول محطة: %s" % [str(line["name"]), str(s0["n"])])
	state_changed.emit()

func cancel_bus_line(announce := true) -> void:
	if active_bus.is_empty(): return
	active_bus.clear()
	_stop_ring.visible = false
	gps_clear_requested.emit()
	if announce: toast_requested.emit("تم إنهاء خط المواصلات")
	state_changed.emit()

func on_player_honk(focus_pos: Vector3) -> void:
	if not active_ride.is_empty() and str(active_ride["stage"]) == "pickup":
		var p: Vector3 = active_ride["pickup"]
		if Vector2(focus_pos.x - p.x, focus_pos.z - p.z).length() <= 24.0:
			_board_tirhal_passenger()

func _board_tirhal_passenger() -> void:
	active_ride["stage"] = "dropoff"
	_passenger_marker.visible = false
	var dp: Vector3 = active_ride["dropoff"]
	_stop_ring.position = Vector3(dp.x, 0.0, dp.z)
	_stop_ring.visible = true
	if _notify_sfx: _notify_sfx.play()
	gps_target_requested.emit(dp)
	toast_requested.emit("ركب %s — واصل بالـ GPS إلى %s!" % [str(active_ride["passenger"]), str(active_ride["to_name"])])
	state_changed.emit()

func tick(delta: float, focus_pos: Vector3, is_driving: bool) -> void:
	var dt := minf(delta, 0.05)

	var prev_h := time_hours
	time_hours = fposmod(time_hours + time_speed * dt, 24.0)
	if adhan_enabled and not adhan_playing:
		for i in range(prayer_schedule.size()):
			var ph := float(prayer_schedule[i]["h"])
			if prev_h < ph and time_hours >= ph and _last_prayer_fired != i:
				_last_prayer_fired = i
				trigger_adhan(str(prayer_schedule[i]["name"]))
				break

	if not active_ride.is_empty() and is_driving:
		if str(active_ride["stage"]) == "pickup":
			var p: Vector3 = active_ride["pickup"]
			if Vector2(focus_pos.x - p.x, focus_pos.z - p.z).length() <= 16.0:
				_board_tirhal_passenger()
		else:
			var dp: Vector3 = active_ride["dropoff"]
			if Vector2(focus_pos.x - dp.x, focus_pos.z - dp.z).length() <= 18.0:
				var fare := int(active_ride["fare"])
				var pname := str(active_ride["passenger"])
				active_ride.clear()
				_stop_ring.visible = false
				rides_done += 1
				gps_clear_requested.emit()
				add_cash(fare, "رحلة ترحال (%s)" % pname)
				toast_requested.emit("وصل %s بالسلامة! استلمت %d ج.س" % [pname, fare])
				refresh_tirhal_offers()

	if not active_bus.is_empty() and is_driving:
		var line: Dictionary = active_bus["line"]
		var stops: Array = line["stops"]
		var idx := int(active_bus["stop_idx"])
		if idx < stops.size():
			var st: Dictionary = stops[idx]
			var sp: Vector3 = st["p"]
			if Vector2(focus_pos.x - sp.x, focus_pos.z - sp.z).length() <= 20.0:
				bus_stops_done += 1
				var fare := int(st["fare"])
				add_cash(fare, "محطة: " + str(st["n"]))
				idx += 1
				if idx >= stops.size():
					var bonus := int(line["bonus"])
					active_bus.clear()
					_stop_ring.visible = false
					gps_clear_requested.emit()
					add_cash(bonus, "مكافأة إكمال الخط!")
					toast_requested.emit("أكملت الخط بنجاح! مكافأة +%d ج.س" % bonus)
				else:
					active_bus["stop_idx"] = idx
					var nxt: Dictionary = stops[idx]
					var np: Vector3 = nxt["p"]
					_stop_ring.position = Vector3(np.x, 0.0, np.z)
					gps_target_requested.emit(np)
					toast_requested.emit("نزلوا الركاب (+%d ج.س)! المحطة الجاية: %s" % [fare, str(nxt["n"])])
				state_changed.emit()

func spend_for_armory(cost: int, title: String) -> bool:
	return _spend_any(cost, title)
