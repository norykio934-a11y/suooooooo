extends Node
class_name StoryQuestManager

# ==================== PHASE 9: MEGA STORY CHRONICLES, 8 SIDE MISSIONS & DYNAMIC EVENTS ====================
signal toast_requested(msg: String)
signal gps_target_requested(pos: Vector3)
signal gps_clear_requested()
signal state_changed()

const SAVE_PATH := "user://echoes_story_p9.json"

var chapter_idx: int = 0
var chapter_stage: int = 0 # 0 = reach location, 1 = confirm/secure objective & advance
var story_completed_all: bool = false
var total_story_cash_earned: int = 0
var total_side_completed: int = 0

var chapters := [
	{
		"num": 1,
		"code": "الفصل الأول • شرارة حي النصر",
		"title": "الراديو الذي لم ينطفئ",
		"act": "التمهيد — شرق النيل",
		"brief": "في حي النصر بشرق النيل، يبدأ كل شيء عند الفجر والغروب: جيرانك يلاحظون أن الموجات الصوتية على النيل تغيّرت، والعم عثمان يرسل لك أول إشارة على هاتفك.",
		"npc": "العم عثمان — حارس الحي",
		"dialog": "«يا أحمد... النيل الليلة عندو كلام تاني. الميّة هادية والهواء تقيل كأنو في حاجة بتستنى الساعة 00:00. ابدأ من المقرن وشوف بعينك.»",
		"stage0_name": "برج الفاتح والمقرن",
		"stage0_pos": Vector3(-355.0, 0.0, -212.0),
		"stage1_name": "القصر الجمهوري — ساحة الرصد",
		"stage1_pos": Vector3(-51.0, 0.0, -98.0),
		"reward_cash": 750,
		"reward_xp": "رتبة: كشّاف النيلين"
	},
	{
		"num": 2,
		"code": "الفصل الثاني • أصداء السوق العربي",
		"title": "سجل الترددات المفقود",
		"act": "الغموض — قلب الخرطوم",
		"brief": "وسط السوق العربي وجامعة الخرطوم، تلتقط د. نوال ذبذبات غريبة تصدر من تحت الأرض قبل منتصف الليل؛ مطلوب منك جمع الأدلة وتأمين الممر.",
		"npc": "د. نوال — باحثة الموجات",
		"dialog": "«التسجيلات بتقول إنو الرنين بدأ من السوق العربي وامتد لحد شارع الجامعة. امشي جيب القراءة من هناك قبل ما يقطعوا الإشارة!»",
		"stage0_name": "السوق العربي والمسجد الكبير",
		"stage0_pos": Vector3(-118.0, 0.0, -68.0),
		"stage1_name": "جامعة الخرطوم — شارع الجامعة",
		"stage1_pos": Vector3(158.0, 0.0, -130.0),
		"reward_cash": 950,
		"reward_xp": "رتبة: محلل الأصداء"
	},
	{
		"num": 3,
		"code": "الفصل الثالث • ضباب أم درمان",
		"title": "حرس القبة وطريق العرضة",
		"brief": "الضباب يزحف عبر النيل نحو أم درمان وقبة المهدي؛ الأصوات تتكرر كالصدى في الأزقة القديمة وتختبر أعصاب السائقين.",
		"npc": "الشيخ إبراهيم — راوي أم درمان",
		"dialog": "«أم درمان صامدة بتاريخها وناسها... لكن الليلة في صدى غريب بيتردد قرب القبة والعرضة. أمشي اتأكد من الطريق.»",
		"stage0_name": "قبة المهدي — أم درمان",
		"stage0_pos": Vector3(-618.0, 0.0, -718.0),
		"stage1_name": "شارع العرضة — إستاد المريخ",
		"stage1_pos": Vector3(-718.0, 0.0, -599.0),
		"reward_cash": 1150,
		"reward_xp": "رتبة: حامي الغرب"
	},
	{
		"num": 4,
		"code": "الفصل الرابع • نداء بحري وشمبات",
		"title": "ممر المحطة الوسطى",
		"brief": "في الخرطوم بحري تتقاطع خطوط المواصلات مع الكباري النيلية؛ يجب فتح نقطة تواصل آمنة قرب المحطة الوسطى وجزيرة توتي.",
		"npc": "ملازم طارق — قائد الدورية",
		"dialog": "«بحري وتوتي محتاجين عين صاحية؛ لو أمّنّا المحطة الوسطى وربطنا مع توتي بنقفل ثغرة كبيرة قبل الليل.»",
		"stage0_name": "جامع بحري والمحطة الوسطى",
		"stage0_pos": Vector3(-4.0, 0.0, -708.0),
		"stage1_name": "جزيرة توتي — الضفة النيلية",
		"stage1_pos": Vector3(-395.0, 0.0, -356.0),
		"reward_cash": 1300,
		"reward_xp": "رتبة: فارس الكباري"
	},
	{
		"num": 5,
		"code": "الفصل الخامس • شريان الجنوب",
		"title": "قافلة الميناء البري والصحافة",
		"brief": "من الميناء البري والصحافة مروراً بشارع إفريقيا والمطار، تتحرك إمدادات الطوارئ وسط مراقبة مشددة.",
		"npc": "آمنة بشير — منسقة الإمداد",
		"dialog": "«الميناء البري والساحة الخضراء هم شريان الحركة جنوباً. وصّل التقرير للميناء البري واطمئن على الساحة الخضراء!»",
		"stage0_name": "الميناء البري — الصحافة",
		"stage0_pos": Vector3(107.0, 0.0, 628.0),
		"stage1_name": "الساحة الخضراء — شارع إفريقيا",
		"stage1_pos": Vector3(252.0, 0.0, 344.0),
		"reward_cash": 1500,
		"reward_xp": "رتبة: قائد القافلة"
	},
	{
		"num": 6,
		"code": "الفصل السادس • ما قبل منتصف الليل (23:59)",
		"title": "تجمّع الظلال في الرياض والمقرن",
		"brief": "تقترب الساعة من منتصف الليل؛ الأضواء ترتجف في الرياض وعفراء مول، والصدع القرمزي يستعد للانفتاح فوق المقرن.",
		"npc": "د. نوال — عبر الهاتف المشفّر",
		"dialog": "«العقارب قربت على 00:00! روح عفراء مول والرياض الأول، وبعدها ارجع للمقرن قبل ما يبدأ الرنين الكامل.»",
		"stage0_name": "عفراء مول والرياض",
		"stage0_pos": Vector3(508.0, 0.0, 424.0),
		"stage1_name": "برج الفاتح والمقرن",
		"stage1_pos": Vector3(-355.0, 0.0, -212.0),
		"reward_cash": 1750,
		"reward_xp": "رتبة: صائد الترددات"
	},
	{
		"num": 7,
		"code": "الفصل السابع • ساعة الصفر 00:00",
		"title": "انشطار السماء ونداء الأصداء",
		"brief": "دقّت الساعة 00:00:00! الصدع القرمزي يشتعل فوق النيلين والأصداء تتحرك في الشوارع؛ لا تراجع إلا بالثبات.",
		"npc": "العم عثمان — عبر اللاسلكي",
		"dialog": "«جات ساعة الصفر يا أحمد... الليلة ما زي أي ليلة. اثبت في الميدان واجمع طاقة المواجهة وارجع لحي النصر!»",
		"stage0_name": "مطار الخرطوم الدولي — القطاع الأوسط",
		"stage0_pos": Vector3(204.0, 0.0, 76.0),
		"stage1_name": "منزلك الآمن — حي النصر",
		"stage1_pos": Vector3(882.0, 0.0, 1.0),
		"reward_cash": 2200,
		"reward_xp": "رتبة: بطل الصفر"
	},
	{
		"num": 8,
		"code": "الفصل الثامن • فجر الخرطوم الجديد",
		"title": "كلمة السر الأخيرة وصمود النيلين",
		"brief": "الفصل الختامي للحكاية: بعد طول المطاردة والترحال والصمود، تكتمل خريطة الأصداء وتعود الطمأنينة إلى أحياء الخرطوم.",
		"npc": "أهل الخرطوم جميعاً",
		"dialog": "«أثبتّ إنو الخرطوم بتقوم مهما طال الليل. أكمل المرحلة الأخيرة في حي النصر لتسجيل اسمك في سجل الأسطورة!»",
		"stage0_name": "السوق العربي والمسجد الكبير",
		"stage0_pos": Vector3(-118.0, 0.0, -68.0),
		"stage1_name": "منزلك الآمن — حي النصر",
		"stage1_pos": Vector3(882.0, 0.0, 1.0),
		"reward_cash": 3500,
		"reward_xp": "اللقب الأسطوري: حارس الخرطوم 00:00"
	}
]

var side_missions := [
	{
		"id": "sm_tea_run",
		"cat": "توصيل ومجتمع",
		"title": "جولة شاي وجبنة للمرابطين",
		"desc": "توجّه إلى الساحة الخضراء لتسليم طلبية شاي وجبنة سريعة (+450 ج.س).",
		"pos": Vector3(252.0, 0.0, 344.0),
		"reward": 450,
		"radius": 24.0
	},
	{
		"id": "sm_bridge_patrol",
		"cat": "دورية كباري",
		"title": "دورية كبري الحلفايا شمالاً",
		"desc": "تفقد نقطة المراقبة شمالاً قرب كبري الحلفايا وأبّلغ عن حركة الطريق (+600 ج.س).",
		"pos": Vector3(-52.0, 0.0, -1258.0),
		"reward": 600,
		"radius": 28.0
	},
	{
		"id": "sm_tuti_scout",
		"cat": "استطلاع نهري",
		"title": "استطلاع جزيرة توتي",
		"desc": "اعبر إلى جزيرة توتي وتأكد من هدوء الضفة النيلية (+550 ج.س).",
		"pos": Vector3(-395.0, 0.0, -356.0),
		"reward": 550,
		"radius": 25.0
	},
	{
		"id": "sm_kalkala_escort",
		"cat": "نجدة جنوبية",
		"title": "نجدة الكلاكلة جنوب الخرطوم",
		"desc": "توجّه جنوباً نحو الكلاكلة لإيصال رسالة عاجلة (+750 ج.س).",
		"pos": Vector3(-655.0, 0.0, 1565.0),
		"reward": 750,
		"radius": 30.0
	},
	{
		"id": "sm_hilal_stadium",
		"cat": "مهمة أم درمان",
		"title": "مراجعة محيط إستاد الهلال",
		"desc": "توجّه إلى إستاد الهلال في أم درمان لتأمين المحيط الغربي (+650 ج.س).",
		"pos": Vector3(-752.0, 0.0, -772.0),
		"reward": 650,
		"radius": 26.0
	},
	{
		"id": "sm_afraa_mall",
		"cat": "مهمة الرياض",
		"title": "تأمين تقاطع عفراء مول والرياض",
		"desc": "مرّ عبر عفراء مول في حي الرياض وافتح مسار الإمداد (+500 ج.س).",
		"pos": Vector3(508.0, 0.0, 424.0),
		"reward": 500,
		"radius": 24.0
	},
	{
		"id": "sm_university_run",
		"cat": "رسالة عاجلة",
		"title": "تسليم ملفات جامعة الخرطوم",
		"desc": "توجّه إلى شارع الجامعة قرب جامعة الخرطوم لاستلام الملف (+520 ج.س).",
		"pos": Vector3(158.0, 0.0, -130.0),
		"reward": 520,
		"radius": 24.0
	},
	{
		"id": "sm_night_echo_sweep",
		"cat": "صمود 00:00",
		"title": "دورية المقرن تحت الصدع",
		"desc": "توجّه إلى برج الفاتح والمقرن لرصد تحركات الأصداء (+850 ج.س).",
		"pos": Vector3(-355.0, 0.0, -212.0),
		"reward": 850,
		"radius": 26.0
	}
]

var active_side: Dictionary = {}
var completed_side_ids: Array = []

var random_event_text: String = ""
var random_event_timer: float = 0.0
var _event_cooldown: float = 24.0
var _life: KhartoumLifeManager

func setup(life: KhartoumLifeManager) -> void:
	_life = life
	_load_story()

func _load_story() -> void:
	if not FileAccess.file_exists(SAVE_PATH):
		return
	var parsed = JSON.parse_string(FileAccess.get_file_as_string(SAVE_PATH))
	if typeof(parsed) != TYPE_DICTIONARY:
		return
	chapter_idx = clampi(int(parsed.get("chapter_idx", 0)), 0, chapters.size() - 1)
	chapter_stage = clampi(int(parsed.get("chapter_stage", 0)), 0, 1)
	story_completed_all = bool(parsed.get("story_completed_all", false))
	total_story_cash_earned = int(parsed.get("total_story_cash_earned", 0))
	total_side_completed = int(parsed.get("total_side_completed", 0))
	var sid_arr = parsed.get("completed_side_ids", [])
	if typeof(sid_arr) == TYPE_ARRAY:
		completed_side_ids = sid_arr.duplicate()

func _save_story() -> void:
	var f := FileAccess.open(SAVE_PATH, FileAccess.WRITE)
	if f:
		f.store_string(JSON.stringify({
			"chapter_idx": chapter_idx,
			"chapter_stage": chapter_stage,
			"story_completed_all": story_completed_all,
			"total_story_cash_earned": total_story_cash_earned,
			"total_side_completed": total_side_completed,
			"completed_side_ids": completed_side_ids
		}))
		f.close()

func get_current_chapter() -> Dictionary:
	return chapters[clampi(chapter_idx, 0, chapters.size() - 1)]

func get_current_objective_name() -> String:
	var ch: Dictionary = get_current_chapter()
	return str(ch["stage1_name"]) if chapter_stage == 1 else str(ch["stage0_name"])

func get_current_objective_pos() -> Vector3:
	var ch: Dictionary = get_current_chapter()
	return ch["stage1_pos"] if chapter_stage == 1 else ch["stage0_pos"]

func track_current_chapter_gps() -> void:
	if story_completed_all:
		toast_requested.emit("أنهيت الفصول الثمانية للقصة الكبرى! جرّب المهام الجانبية أو أعد الحكاية.")
		return
	active_side.clear()
	var tp: Vector3 = get_current_objective_pos()
	gps_target_requested.emit(tp)
	toast_requested.emit("تم توجيه الـ GPS إلى: " + get_current_objective_name())

func accept_side_mission(idx: int) -> void:
	if idx < 0 or idx >= side_missions.size():
		return
	var sm: Dictionary = side_missions[idx]
	active_side = sm.duplicate()
	var p: Vector3 = active_side["pos"]
	gps_target_requested.emit(p)
	toast_requested.emit("مهمة جانبية نشطة: %s (+%d ج.س)" % [str(sm["title"]), int(sm["reward"])])
	state_changed.emit()

func cancel_side_mission() -> void:
	if active_side.is_empty():
		return
	active_side.clear()
	gps_clear_requested.emit()
	toast_requested.emit("تم إلغاء المهمة الجانبية")
	state_changed.emit()

func trigger_random_khartoum_event(focus_pos: Vector3, is_night: bool) -> void:
	var events_day := [
		"حدث عشوائي: زحمة نشطة على الكباري — ركّاب ترحال وخطوط المواصلات جاهزين!",
		"حدث عشوائي: نسيم خفيف على شاطئ النيل — كباية شاي وجبنة بتظبط المزاج والنشاط.",
		"حدث عشوائي: إشعار من تطبيق بنكك — التحويلات والترقيات شغالة بكفاءة في كل الأحياء.",
		"حدث عشوائي: ركشات الخرطوم تتسابق في الشوارع الجانبية بسرعة وخفة!"
	]
	var events_night := [
		"حدث عشوائي (00:00): وميض قرمزي بعيد في السماء — صدى الليل يقترب من الأحياء!",
		"حدث عشوائي: تشويش ترددات في الراديو — غيّر المحطة أو شغّل القرآن والأذان.",
		"حدث عشوائي: صمت مفاجئ في الشوارع المجاورة — خليك جاهز وابقَ قريب من منزلك الآمن.",
		"حدث عشوائي: حركة سريعة في الظلام — انتبه للـ GPS والـ Minimap."
	]
	var pool: Array = events_night if is_night else events_day
	random_event_text = str(pool[randi() % pool.size()])
	random_event_timer = 7.5
	if _life != null and randf() < 0.40:
		var bonus := 150
		total_story_cash_earned += bonus
		_life.add_cash(bonus, "مكافأة حدث عشوائي")
	toast_requested.emit(random_event_text)
	state_changed.emit()

func tick(delta: float, focus_pos: Vector3, is_in_menu: bool, is_night: bool) -> void:
	var dt := minf(delta, 0.05)
	if random_event_timer > 0.0:
		random_event_timer = maxf(0.0, random_event_timer - dt)
		if random_event_timer <= 0.0:
			random_event_text = ""

	if not is_in_menu:
		_event_cooldown -= dt
		if _event_cooldown <= 0.0:
			_event_cooldown = randf_range(24.0, 38.0)
			trigger_random_khartoum_event(focus_pos, is_night)

		# Main multi-stage story progression
		if not story_completed_all and active_side.is_empty():
			var tp: Vector3 = get_current_objective_pos()
			if Vector2(focus_pos.x - tp.x, focus_pos.z - tp.z).length() <= 25.0:
				var ch: Dictionary = get_current_chapter()
				if chapter_stage == 0:
					chapter_stage = 1
					_save_story()
					var nxt_pos: Vector3 = get_current_objective_pos()
					gps_target_requested.emit(nxt_pos)
					toast_requested.emit("تم رصد الإشارة في %s! توجّه الآن إلى: %s" % [str(ch["stage0_name"]), get_current_objective_name()])
					state_changed.emit()
				else:
					var rew := int(ch["reward_cash"])
					var xp := str(ch["reward_xp"])
					total_story_cash_earned += rew
					if _life != null:
						_life.add_cash(rew, "إتمام " + str(ch["code"]))
					chapter_stage = 0
					if chapter_idx + 1 < chapters.size():
						chapter_idx += 1
						_save_story()
						var nxt_ch: Dictionary = get_current_chapter()
						gps_target_requested.emit(get_current_objective_pos())
						toast_requested.emit("أنهيت %s (+%d ج.س • %s)! التالي: %s" % [str(ch["code"]), rew, xp, str(nxt_ch["title"])])
					else:
						story_completed_all = true
						_save_story()
						gps_clear_requested.emit()
						toast_requested.emit("أسطورة الخرطوم! أنهيت الفصول الثمانية وحصلت على +%d ج.س!" % rew)
					state_changed.emit()

		# Active side mission progression
		if not active_side.is_empty():
			var sp: Vector3 = active_side["pos"]
			var rad := float(active_side.get("radius", 25.0))
			if Vector2(focus_pos.x - sp.x, focus_pos.z - sp.z).length() <= rad:
				var srew := int(active_side["reward"])
				var stitle := str(active_side["title"])
				var sid := str(active_side["id"])
				if not completed_side_ids.has(sid):
					completed_side_ids.append(sid)
				total_side_completed += 1
				total_story_cash_earned += srew
				active_side.clear()
				gps_clear_requested.emit()
				if _life != null:
					_life.add_cash(srew, "مهمة جانبية: " + stitle)
				_save_story()
				toast_requested.emit("تم إنجاز المهمة «%s» (+%d ج.س)!" % [stitle, srew])
				state_changed.emit()
