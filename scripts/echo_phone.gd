extends PanelContainer
class_name EchoPhoneUI

signal closed()
signal landmark_fast_travel(pos: Vector3, yaw: float, label: String)
signal landmark_gps(pos: Vector3, label: String)
signal summon_car_pressed()
signal armory_buy_pressed(item_id: String, cost: int)

var _life: KhartoumLifeManager
var _font: Font
var _tab: String = "story"
var _story_mgr: StoryQuestManager
var _lbl_status: Label
var _lbl_wallet: Label
var _content_box: VBoxContainer
var _tab_btns: Dictionary = {}

func setup(life: KhartoumLifeManager, arabic_font: Font, story_mgr: StoryQuestManager = null) -> void:
	_story_mgr = story_mgr
	_life = life
	_font = arabic_font

	var sb := StyleBoxFlat.new()
	sb.bg_color = Color(0.03, 0.05, 0.10, 0.97)
	sb.border_color = Color(0.96, 0.76, 0.22, 0.96)
	sb.set_border_width_all(4); sb.set_corner_radius_all(28); sb.set_content_margin_all(14)
	sb.shadow_color = Color(0.0, 0.0, 0.0, 0.65); sb.shadow_size = 18
	add_theme_stylebox_override("panel", sb)

	anchor_left = 0.5; anchor_right = 0.5
	anchor_top = 0.5; anchor_bottom = 0.5
	offset_left = -368; offset_right = 368
	offset_top = -266; offset_bottom = 266
	visible = false

	var vb := VBoxContainer.new(); vb.add_theme_constant_override("separation", 8); add_child(vb)

	# Sleek Smartphone Top Notch / Carrier & Battery Status Strip
	var notch_card := PanelContainer.new()
	var nsb := StyleBoxFlat.new()
	nsb.bg_color = Color(0.06, 0.10, 0.18, 0.95)
	nsb.border_color = Color(0.32, 0.44, 0.64, 0.55)
	nsb.set_border_width_all(1); nsb.set_corner_radius_all(14); nsb.set_content_margin_all(7)
	notch_card.add_theme_stylebox_override("panel", nsb)
	vb.add_child(notch_card)

	var hdr := HBoxContainer.new(); hdr.add_theme_constant_override("separation", 10); notch_card.add_child(hdr)
	var sig_lbl := Label.new()
	sig_lbl.text = "📶 5G الخرطوم • 🔋98%"
	sig_lbl.add_theme_font_size_override("font_size", 12)
	sig_lbl.add_theme_color_override("font_color", Color(0.62, 0.84, 1.0))
	hdr.add_child(sig_lbl)

	_lbl_status = Label.new()
	_lbl_status.text = "تلفون الخرطوم الذكي • 15:15"
	_lbl_status.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_lbl_status.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_lbl_status.add_theme_font_size_override("font_size", 16)
	_lbl_status.add_theme_color_override("font_color", Color(1.0, 0.92, 0.45))
	hdr.add_child(_lbl_status)

	_lbl_wallet = Label.new()
	_lbl_wallet.text = "كاش: 1200 | بنكك: 2500"
	_lbl_wallet.add_theme_font_size_override("font_size", 14)
	_lbl_wallet.add_theme_color_override("font_color", Color(0.45, 0.96, 0.58))
	hdr.add_child(_lbl_wallet)

	hdr.add_child(_mk_btn("✕ إغلاق", Color(0.68, 0.14, 0.18, 0.96), func():
		visible = false; closed.emit()
	))

	var tabs_row := HBoxContainer.new(); tabs_row.add_theme_constant_override("separation", 6); vb.add_child(tabs_row)
	for td in [["story", "📜 القصة"], ["bankak", "🏦 بنكك"], ["tirhal", "🚖 ترحال"], ["bus", "🚌 مواصلات"], ["radio", "📻 راديو/أذان"], ["places", "📍 المعالم"]]:
		var tid: String = td[0]
		var b := _mk_btn(td[1], Color(0.11, 0.17, 0.27, 0.95), func():
			_tab = tid; rebuild_content()
		)
		b.custom_minimum_size = Vector2(0, 42)
		b.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		tabs_row.add_child(b)
		_tab_btns[tid] = b

	var sc := ScrollContainer.new()
	sc.size_flags_vertical = Control.SIZE_EXPAND_FILL; sc.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	vb.add_child(sc)

	_content_box = VBoxContainer.new()
	_content_box.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_content_box.add_theme_constant_override("separation", 8)
	sc.add_child(_content_box)

	_life.state_changed.connect(func():
		if visible: rebuild_content()
	)
	rebuild_content()

func open_tab(tab_name: String = "") -> void:
	if tab_name != "": _tab = tab_name
	visible = true
	rebuild_content()

func _mk_btn(txt: String, bg: Color, cb: Callable) -> Button:
	var b := Button.new(); b.text = txt; b.custom_minimum_size = Vector2(0, 40)
	var sb := StyleBoxFlat.new()
	sb.bg_color = bg; sb.border_color = Color(0.96, 0.78, 0.24, 0.78)
	sb.border_width_bottom = 3; sb.border_width_top = 1; sb.border_width_left = 1; sb.border_width_right = 1
	sb.set_corner_radius_all(12); sb.set_content_margin_all(7)
	sb.shadow_color = Color(0.0, 0.0, 0.0, 0.35); sb.shadow_size = 4
	b.add_theme_stylebox_override("normal", sb)
	var sbh: StyleBoxFlat = sb.duplicate() as StyleBoxFlat; sbh.bg_color = bg.lightened(0.18); sbh.border_color = Color(1.0, 0.94, 0.55)
	b.add_theme_stylebox_override("hover", sbh); b.add_theme_stylebox_override("pressed", sbh)
	b.add_theme_font_size_override("font_size", 14); b.add_theme_color_override("font_color", Color.WHITE)
	b.pressed.connect(cb)
	return b

func _mk_lbl(txt: String, col := Color.WHITE, sz := 15) -> Label:
	var l := Label.new(); l.text = txt; l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	l.add_theme_font_size_override("font_size", sz); l.add_theme_color_override("font_color", col)
	return l

func _mk_section(bg := Color(0.08, 0.12, 0.20, 0.92)) -> VBoxContainer:
	var pc := PanelContainer.new()
	var sb := StyleBoxFlat.new()
	sb.bg_color = bg; sb.border_color = Color(0.32, 0.44, 0.60, 0.55)
	sb.set_border_width_all(1); sb.set_corner_radius_all(10); sb.set_content_margin_all(10)
	pc.add_theme_stylebox_override("panel", sb)
	_content_box.add_child(pc)
	var vb := VBoxContainer.new(); vb.add_theme_constant_override("separation", 6); pc.add_child(vb)
	return vb

func _process(_delta: float) -> void:
	if visible and _life:
		_lbl_status.text = "تلفون الخرطوم الذكي • الساعة %s" % _life.get_clock_text()
		_lbl_wallet.text = "كاش: %d | بنكك: %d ج.س" % [_life.cash, _life.bankak]

func rebuild_content() -> void:
	if not _content_box or not _life: return
	for c in _content_box.get_children(): c.queue_free()

	for tid in _tab_btns.keys():
		var b: Button = _tab_btns[tid]
		var sb := StyleBoxFlat.new()
		sb.bg_color = Color(0.82, 0.56, 0.08, 0.98) if tid == _tab else Color(0.10, 0.16, 0.26, 0.95)
		sb.border_color = Color(1.0, 0.94, 0.52) if tid == _tab else Color(0.42, 0.52, 0.68, 0.55)
		sb.border_width_bottom = 4 if tid == _tab else 2
		sb.border_width_top = 2 if tid == _tab else 1
		sb.border_width_left = 1; sb.border_width_right = 1
		sb.set_corner_radius_all(13); sb.set_content_margin_all(6)
		b.add_theme_stylebox_override("normal", sb)

	if _tab == "story": _build_story_tab()
	elif _tab == "bankak": _build_bankak_tab()
	elif _tab == "tirhal": _build_tirhal_tab()
	elif _tab == "bus": _build_bus_tab()
	elif _tab == "radio": _build_radio_tab()
	else: _build_places_tab()

func _build_bankak_tab() -> void:
	var s1 := _mk_section(Color(0.06, 0.18, 0.14, 0.94))
	s1.add_child(_mk_lbl("تطبيق بنكك — بنك الخرطوم (المحفظة الرقمية)", Color(0.45, 1.0, 0.65), 17))
	s1.add_child(_mk_lbl("الرصيد في بنكك: %d ج.س   •   الكاش في يدك: %d ج.س" % [_life.bankak, _life.cash], Color(1.0, 0.94, 0.68), 16))
	var row := HBoxContainer.new(); row.add_theme_constant_override("separation", 8); s1.add_child(row)
	var b1 := _mk_btn("إيداع 500 في بنكك", Color(0.08, 0.46, 0.26, 0.95), func(): _life.bankak_deposit(500))
	b1.size_flags_horizontal = Control.SIZE_EXPAND_FILL; row.add_child(b1)
	var b2 := _mk_btn("سحب 500 كاش", Color(0.14, 0.34, 0.58, 0.95), func(): _life.bankak_withdraw(500))
	b2.size_flags_horizontal = Control.SIZE_EXPAND_FILL; row.add_child(b2)
	var b3 := _mk_btn("استدعاء عربيتي هنا", Color(0.54, 0.32, 0.08, 0.95), func():
		visible = false; summon_car_pressed.emit()
	)
	b3.size_flags_horizontal = Control.SIZE_EXPAND_FILL; row.add_child(b3)

	var s2 := _mk_section()
	s2.add_child(_mk_lbl("الدلالة وترقيات المركبة (الدفع فوري ببنكك أو كاش)", Color(1.0, 0.88, 0.38), 16))
	var g := GridContainer.new(); g.columns = 2; g.add_theme_constant_override("h_separation", 8); g.add_theme_constant_override("v_separation", 8); s2.add_child(g)
	var u1 := _mk_btn("تيربو رياضي +25% سرعة" + (" (مُركّب ✓)" if _life.upg_turbo else " — 1200 ج.س"), Color(0.14, 0.40, 0.28, 0.94) if _life.upg_turbo else Color(0.16, 0.24, 0.38, 0.94), func(): _life.buy_upgrade("turbo"))
	u1.size_flags_horizontal = Control.SIZE_EXPAND_FILL; g.add_child(u1)
	var u2 := _mk_btn("خزان نيترو مضاعف 2x" + (" (مُركّب ✓)" if _life.upg_nitro2x else " — 900 ج.س"), Color(0.14, 0.40, 0.28, 0.94) if _life.upg_nitro2x else Color(0.16, 0.24, 0.38, 0.94), func(): _life.buy_upgrade("nitro2x"))
	u2.size_flags_horizontal = Control.SIZE_EXPAND_FILL; g.add_child(u2)
	var u3 := _mk_btn("طلاء كوش الذهبي الفخم" + (" (مُفعّل ✓)" if _life.upg_gold else " — 1800 ج.س"), Color(0.58, 0.44, 0.08, 0.94) if _life.upg_gold else Color(0.45, 0.30, 0.08, 0.94), func(): _life.buy_upgrade("gold"))
	u3.size_flags_horizontal = Control.SIZE_EXPAND_FILL; g.add_child(u3)
	var u4 := _mk_btn("طوارئ بنكك (تفويل + نيترو) — 150 ج.س", Color(0.10, 0.38, 0.56, 0.94), func(): _life.buy_upgrade("fuel_service"))
	u4.size_flags_horizontal = Control.SIZE_EXPAND_FILL; g.add_child(u4)

	var s_arm := _mk_section(Color(0.18, 0.07, 0.09, 0.94))
	s_arm.add_child(_mk_lbl("التسليح والإسعاف الطارئ لساعة الصفر 00:00", Color(1.0, 0.56, 0.56), 16))
	var ag := HBoxContainer.new(); ag.add_theme_constant_override("separation", 6); s_arm.add_child(ag)
	var ab1 := _mk_btn("كلاش AKM (850 ج.س)", Color(0.55, 0.16, 0.18, 0.95), func(): armory_buy_pressed.emit("akm", 850))
	ab1.size_flags_horizontal = Control.SIZE_EXPAND_FILL; ag.add_child(ab1)
	var ab2 := _mk_btn("شوتقن (1100 ج.س)", Color(0.55, 0.16, 0.18, 0.95), func(): armory_buy_pressed.emit("shotgun", 1100))
	ab2.size_flags_horizontal = Control.SIZE_EXPAND_FILL; ag.add_child(ab2)
	var ab3 := _mk_btn("+2 إسعاف (200 ج.س)", Color(0.08, 0.46, 0.28, 0.95), func(): armory_buy_pressed.emit("medkit", 200))
	ab3.size_flags_horizontal = Control.SIZE_EXPAND_FILL; ag.add_child(ab3)

	var s3 := _mk_section()
	s3.add_child(_mk_lbl("آخر عمليات كشف حساب بنكك:", Color(0.65, 0.82, 0.98), 14))
	for h in _life.bankak_history:
		s3.add_child(_mk_lbl("• " + h, Color(0.86, 0.90, 0.94), 13))

func _build_tirhal_tab() -> void:
	var s1 := _mk_section(Color(0.16, 0.12, 0.06, 0.94))
	s1.add_child(_mk_lbl("تطبيق ترحال الخرطوم — رحلاتك المكتملة: %d" % _life.rides_done, Color(1.0, 0.86, 0.28), 17))
	if not _life.active_ride.is_empty():
		var r: Dictionary = _life.active_ride
		var st_txt := "التوجه لاستلام الراكب" if str(r["stage"]) == "pickup" else "توصيل الراكب للوجهة"
		s1.add_child(_mk_lbl("الرحلة النشطة الآن: %s • %s ← %s (%d ج.س)" % [str(r["passenger"]), str(r["from_name"]), str(r["to_name"]), int(r["fare"])], Color(0.45, 1.0, 0.65), 15))
		s1.add_child(_mk_lbl("الحالة: %s (اتبع الخط الوردي على الخريطة واضرب بوري عند الراكب!)" % st_txt, Color(0.95, 0.95, 0.95), 14))
		s1.add_child(_mk_btn("إلغاء الرحلة الحالية", Color(0.60, 0.16, 0.16, 0.94), func(): _life.cancel_tirhal_ride(true)))
	else:
		s1.add_child(_mk_btn("تحديث طلبات الركاب القريبين", Color(0.14, 0.34, 0.54, 0.94), func(): _life.refresh_tirhal_offers()))
		for i in range(_life.tirhal_offers.size()):
			var o: Dictionary = _life.tirhal_offers[i]
			var idx := i
			var card := _mk_section()
			card.add_child(_mk_lbl("الراكب: %s  |  الأجرة: %d ج.س" % [str(o["passenger"]), int(o["fare"])], Color(1.0, 0.92, 0.45), 15))
			card.add_child(_mk_lbl("من: %s  ←  إلى: %s" % [str(o["from_name"]), str(o["to_name"])], Color(0.88, 0.92, 0.96), 14))
			card.add_child(_mk_btn("قبول المشوار وفتح الـ GPS", Color(0.08, 0.48, 0.26, 0.95), func():
				_life.accept_tirhal_ride(idx); visible = false
			))

func _build_bus_tab() -> void:
	var s1 := _mk_section(Color(0.08, 0.14, 0.24, 0.94))
	s1.add_child(_mk_lbl("خطوط المواصلات والأمجاد — المحطات المكتملة: %d" % _life.bus_stops_done, Color(0.45, 0.88, 1.0), 17))
	if not _life.active_bus.is_empty():
		var line: Dictionary = _life.active_bus["line"]
		var stops: Array = line["stops"]
		var idx := int(_life.active_bus["stop_idx"])
		s1.add_child(_mk_lbl("الخط النشط: %s (محطة %d / %d)" % [str(line["name"]), idx + 1, stops.size()], Color(0.45, 1.0, 0.65), 15))
		if idx < stops.size():
			s1.add_child(_mk_lbl("المحطة القادمة: " + str(stops[idx]["n"]), Color(1.0, 0.92, 0.45), 15))
		s1.add_child(_mk_btn("إنهاء الخط الحالي", Color(0.60, 0.16, 0.16, 0.94), func(): _life.cancel_bus_line(true)))
	else:
		for i in range(_life.bus_lines.size()):
			var line: Dictionary = _life.bus_lines[i]
			var idx := i
			var card := _mk_section()
			card.add_child(_mk_lbl(str(line["name"]), Color(1.0, 0.92, 0.45), 15))
			card.add_child(_mk_lbl("4 محطات حقيقية • مكافأة إنهاء الخط: +%d ج.س" % int(line["bonus"]), Color(0.82, 0.90, 0.96), 14))
			card.add_child(_mk_btn("ابدأ الخط الآن", Color(0.10, 0.44, 0.62, 0.95), func():
				_life.start_bus_line(idx); visible = false
			))

func _build_radio_tab() -> void:
	var s1 := _mk_section(Color(0.14, 0.08, 0.22, 0.94))
	s1.add_child(_mk_lbl("راديو الخرطوم FM (يعمل داخل السيارة وأثناء اللعب)", Color(0.82, 0.68, 1.0), 17))
	for i in range(_life.radio_stations.size()):
		var st: Dictionary = _life.radio_stations[i]
		var idx := i
		var is_cur := (idx == _life.radio_index)
		s1.add_child(_mk_btn(str(st["name"]) + (" ◀ شغال" if is_cur else ""), Color(0.10, 0.48, 0.28, 0.95) if is_cur else Color(0.14, 0.18, 0.28, 0.94), func():
			_life.set_radio_station(idx, true)
		))

	var vol_row := HBoxContainer.new(); vol_row.add_theme_constant_override("separation", 10); s1.add_child(vol_row)
	vol_row.add_child(_mk_lbl("مستوى الصوت:", Color(1.0, 0.94, 0.72), 14))
	var sl := HSlider.new(); sl.min_value = 0.0; sl.max_value = 1.0; sl.step = 0.05; sl.value = _life.radio_volume
	sl.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	sl.value_changed.connect(func(v: float): _life.set_radio_volume(v))
	vol_row.add_child(sl)

	var s2 := _mk_section(Color(0.06, 0.16, 0.14, 0.94))
	s2.add_child(_mk_lbl("مواقيت الصلاة والأذان في الخرطوم (الساعة الآن %s)" % _life.get_clock_text(), Color(0.45, 1.0, 0.68), 16))
	var ar := HBoxContainer.new(); ar.add_theme_constant_override("separation", 8); s2.add_child(ar)
	var b_en := _mk_btn("الأذان التلقائي: " + ("مُفعّل ✓" if _life.adhan_enabled else "متوقف"), Color(0.08, 0.46, 0.26, 0.95) if _life.adhan_enabled else Color(0.45, 0.20, 0.20, 0.95), func():
		_life.toggle_adhan_enabled()
	)
	b_en.size_flags_horizontal = Control.SIZE_EXPAND_FILL; ar.add_child(b_en)
	var b_test := _mk_btn("إيقاف الأذان" if _life.adhan_playing else "تشغيل الأذان الآن", Color(0.55, 0.34, 0.08, 0.95), func():
		if _life.adhan_playing: _life.stop_adhan()
		else: _life.trigger_adhan("توقيت الخرطوم")
	)
	b_test.size_flags_horizontal = Control.SIZE_EXPAND_FILL; ar.add_child(b_test)

	var pg := GridContainer.new(); pg.columns = 3; pg.add_theme_constant_override("h_separation", 6); pg.add_theme_constant_override("v_separation", 6); s2.add_child(pg)
	for pr in _life.prayer_schedule:
		var pname: String = str(pr["name"]); var ph := float(pr["h"]); var ptxt := str(pr["txt"])
		var pb := _mk_btn("%s (%s)" % [pname, ptxt], Color(0.12, 0.22, 0.30, 0.94), func():
			_life.jump_to_hour(ph, pname, true)
		)
		pb.size_flags_horizontal = Control.SIZE_EXPAND_FILL; pg.add_child(pb)
	var mid_b := _mk_btn("منتصف الليل (00:00)", Color(0.18, 0.10, 0.28, 0.94), func():
		_life.jump_to_hour(0.0, "ساعة الصفر 00:00", false)
	)
	mid_b.size_flags_horizontal = Control.SIZE_EXPAND_FILL; pg.add_child(mid_b)

func _build_places_tab() -> void:
	var s1 := _mk_section()
	s1.add_child(_mk_lbl("معالم الخرطوم الأصلية — اختر مسار GPS أو انتقال سريع", Color(1.0, 0.92, 0.45), 16))
	var hubs := [
		["منزلك الآمن — حي النصر", Vector3(882, 0, 1), PI * 0.5],
		["القصر الجمهوري", Vector3(-51, 0, -98), PI * 0.5],
		["برج الفاتح والمقرن", Vector3(-355, 0, -212), -1.2],
		["السوق العربي والمسجد الكبير", Vector3(-118, 0, -68), 0.0],
		["جامعة الخرطوم", Vector3(158, 0, -130), PI],
		["مطار الخرطوم الدولي", Vector3(204, 0, 76), PI * 0.5],
		["الساحة الخضراء", Vector3(252, 0, 344), 0.0],
		["الميناء البري", Vector3(107, 0, 628), 0.0],
		["عفراء مول والرياض", Vector3(508, 0, 424), 0.0],
		["جزيرة توتي", Vector3(-395, 0, -356), 0.0],
		["جامع بحري والمحطة الوسطى", Vector3(-4, 0, -708), 0.0],
		["قبة المهدي — أم درمان", Vector3(-618, 0, -718), PI * 0.5],
		["إستاد المريخ", Vector3(-718, 0, -599), PI * 0.5],
		["إستاد الهلال", Vector3(-752, 0, -772), PI * 0.5],
		["كبري الحلفايا", Vector3(-52, 0, -1258), PI * 0.5],
		["الكلاكلة", Vector3(-655, 0, 1565), 0.0]
	]
	for h in hubs:
		var lbl: String = h[0]; var pos: Vector3 = h[1]; var yaw: float = h[2]
		var r := HBoxContainer.new(); r.add_theme_constant_override("separation", 6); s1.add_child(r)
		var nl := _mk_lbl(lbl, Color.WHITE, 14); nl.size_flags_horizontal = Control.SIZE_EXPAND_FILL; r.add_child(nl)
		r.add_child(_mk_btn("GPS", Color(0.46, 0.14, 0.56, 0.94), func():
			visible = false; landmark_gps.emit(pos, lbl)
		))
		r.add_child(_mk_btn("انتقال", Color(0.10, 0.40, 0.58, 0.94), func():
			visible = false; landmark_fast_travel.emit(pos, yaw, lbl)
		))

func _build_story_tab() -> void:
	if _story_mgr == null:
		return
	var s_ev := _mk_section(Color(0.16, 0.11, 0.04, 0.95))
	s_ev.add_child(_mk_lbl("الحكاية الكبرى — الأصداء: الخرطوم 00:00 (8 فصول)", Color(1.0, 0.88, 0.32), 18))
	s_ev.add_child(_mk_lbl("تقدم القصة: %d / %d فصول  •  مهام جانبية منجزة: %d  •  إجمالي أرباح الحكاية: %d ج.س" % [
		_story_mgr.chapters.size() if _story_mgr.story_completed_all else _story_mgr.chapter_idx,
		_story_mgr.chapters.size(),
		_story_mgr.total_side_completed,
		_story_mgr.total_story_cash_earned
	], Color(0.75, 0.92, 1.0), 13))

	if _story_mgr.random_event_text != "":
		s_ev.add_child(_mk_lbl(_story_mgr.random_event_text, Color(0.45, 1.0, 0.72), 14))

	if _story_mgr.story_completed_all:
		s_ev.add_child(_mk_lbl("أنهيت الفصول الثمانية لقصة الخرطوم 00:00 بالكامل! يمكنك إعادة خوض الحكاية أو استكمال المهام الجانبية الثمانية.", Color(0.55, 1.0, 0.65), 15))
		s_ev.add_child(_mk_btn("إعادة تشغيل الحكاية من الفصل الأول", Color(0.14, 0.36, 0.56, 0.95), func():
			_story_mgr.chapter_idx = 0
			_story_mgr.chapter_stage = 0
			_story_mgr.story_completed_all = false
			_story_mgr._save_story()
			_story_mgr.track_current_chapter_gps()
			rebuild_content()
		))
	else:
		var ch: Dictionary = _story_mgr.get_current_chapter()
		s_ev.add_child(_mk_lbl("%s — %s (%s)" % [str(ch["code"]), str(ch["title"]), str(ch["act"])], Color(1.0, 0.58, 0.24), 16))
		s_ev.add_child(_mk_lbl(str(ch["brief"]), Color(0.92, 0.94, 0.98), 14))
		s_ev.add_child(_mk_lbl("%s:\n%s" % [str(ch["npc"]), str(ch["dialog"])], Color(0.78, 0.94, 1.0), 14))
		s_ev.add_child(_mk_lbl("المرحلة الحالية (%d / 2): %s  |  المكافأة: +%d ج.س (%s)" % [
			_story_mgr.chapter_stage + 1,
			_story_mgr.get_current_objective_name(),
			int(ch["reward_cash"]),
			str(ch["reward_xp"])
		], Color(0.45, 1.0, 0.65), 14))
		s_ev.add_child(_mk_btn("تتبع وجهة الفصل الحالي بالـ GPS", Color(0.08, 0.48, 0.26, 0.95), func():
			_story_mgr.track_current_chapter_gps()
			visible = false
		))

	var s_sm := _mk_section(Color(0.07, 0.13, 0.22, 0.95))
	s_sm.add_child(_mk_lbl("المهام الجانبية (8 مهام عبر الخرطوم، أم درمان، بحري، وتوتي)", Color(0.45, 0.88, 1.0), 17))
	if not _story_mgr.active_side.is_empty():
		var as_d: Dictionary = _story_mgr.active_side
		s_sm.add_child(_mk_lbl("مهمة نشطة الآن: %s (+%d ج.س)" % [str(as_d["title"]), int(as_d["reward"])], Color(0.45, 1.0, 0.65), 15))
		s_sm.add_child(_mk_btn("إلغاء المهمة الجانبية", Color(0.60, 0.16, 0.16, 0.95), func():
			_story_mgr.cancel_side_mission()
			rebuild_content()
		))
	else:
		for i in range(_story_mgr.side_missions.size()):
			var sm: Dictionary = _story_mgr.side_missions[i]
			var idx := i
			var done_mark := "  ✓ مكتملة" if _story_mgr.completed_side_ids.has(str(sm["id"])) else ""
			var box := _mk_section()
			box.add_child(_mk_lbl("[%s] %s%s" % [str(sm["cat"]), str(sm["title"]), done_mark], Color(1.0, 0.92, 0.45), 15))
			box.add_child(_mk_lbl(str(sm["desc"]), Color(0.88, 0.92, 0.96), 14))
			box.add_child(_mk_btn("قبول المهمة وفتح الـ GPS", Color(0.12, 0.42, 0.62, 0.95), func():
				_story_mgr.accept_side_mission(idx)
				visible = false
			))
