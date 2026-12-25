extends RefCounted
## Builds dialogue blocks for each villager from the current GameState.
## A block: {"lines": [[speaker, text], ...], "choices": [{"text", "action", "next"}],
##           "on_open": action, "on_finish": action}
## Actions are executed by main.gd. Pure data construction: no scene access.

const Data = preload("res://game/core/game_data.gd")
const Rules = preload("res://game/core/kampung_rules.gd")
const GameState = preload("res://game/core/game_state.gd")

static func block(lines: Array, choices: Array = [], on_open: Dictionary = {}, on_finish: Dictionary = {}) -> Dictionary:
	var b := {"lines": lines, "choices": choices}
	if not on_open.is_empty():
		b["on_open"] = on_open
	if not on_finish.is_empty():
		b["on_finish"] = on_finish
	return b

static func say(who: String, text: String) -> Array:
	return [who, text]

static func greet_word(gs: GameState) -> String:
	var h := gs.hour()
	if h < 12:
		return "Pagi"
	if h < 19:
		return "Petang"
	return "Malam"

static func lepak_finish(memory_id: String, minutes: int = 20) -> Dictionary:
	return {"type": "lepak", "minutes": minutes, "memory": memory_id}

static func build(npc_id: String, gs: GameState) -> Dictionary:
	match npc_id:
		"NPC_TIMAH":
			return _timah(gs)
		"NPC_LAN":
			return _lan(gs)
		"NPC_DIN":
			return _din(gs)
		"NPC_ZALEHA":
			return _zaleha(gs)
		"NPC_RAHIM":
			return _rahim(gs)
		"NPC_SURI":
			return _suri(gs)
	return block([say("Mat", "...")])

# ------------------------------------------------------------------ Mak Cik Timah
static func _timah(gs: GameState) -> Dictionary:
	var name := "Mak Cik Timah"
	var slot := Data.npc_slot("NPC_TIMAH", gs.day, gs.minute)
	# Day 1 first morning at home: the tutorial greeting.
	if gs.day == 1 and slot == "home" and gs.hour() < 12 and not bool(gs.get_flag("timah_day1_greet", false)):
		return block(
			[say(name, "Pagi, Mat. Licin lagi jalan tu.")],
			[
				{"text": "Saya pi kedai sat.", "next": block([
					say("Mat", "Saya pi kedai sat."),
					say(name, "Haa, pelan-pelan. Kalau jumpa orang, kirim salam."),
				])},
				{"text": "Duduk sat, mak cik.", "next": block([
					say("Mat", "Duduk sat, mak cik."),
					say(name, "Duduklah. Kopi dah habis pula pagi ni."),
				], [], {}, lepak_finish("M_LEPAK_TIMAH"))},
				{"text": "Nanti dulu, mak cik.", "next": block([say(name, "Haa, pergilah. Hati-hati.")])},
			],
			{"type": "set_flag", "key": "timah_day1_greet", "value": true}
		)
	# Kenduri day.
	if gs.day == Data.KENDURI_DAY:
		if gs.minute >= Data.KENDURI_OPEN:
			if not bool(gs.kenduri["attended"]):
				var opening := [say(name, "Kenduri keluarga kita dah mula kat pekan, Mat. Datang na, semua orang tunggu.")]
				if bool(gs.kenduri["contrib_setup_pledged"]) and not bool(gs.kenduri["contrib_setup_done"]):
					opening = [say(name, "Mat! Hang datang awal. Ingat lagi nak tolong susun tempat? Jom, kita susun sama-sama.")]
				return block(opening, [
					{"text": "Saya datang sekarang.", "next": block([say(name, "Bagus! Kat pekan, bawah khemah. Jumpa kat sana.")])},
					{"text": "Kejap lagi saya datang.", "next": block([say(name, "Haa, jangan lambat sangat ya.")])},
				])
			return block([say(name, "Mat! Duduklah makan. Lauk semua dah siap.")], [
				{"text": "Terima kasih, mak cik.", "next": block([say(name, "Makan sampai habis ya.")])},
				{"text": "Saya nak berjalan dulu.", "next": block([say(name, "Haa, pergilah. Jangan lupa makan.")])},
			])
		return block([say(name, "Hari ni kenduri keluarga kita kat pekan. Pukul dua belas tengah hari dah mula. Datang ya, Mat.")], [
			{"text": "Saya datang nanti.", "next": block([say(name, "Bagus. Pakai baju cantik sikit, haha.")])},
			{"text": "Apa yang boleh saya tolong?", "next": block([say(name, "Tak ada apa-apa wajib. Hang datang pun dah cukup.")])},
		])
	# Days 15-20: kenduri preparations and optional contributions.
	if gs.day >= 15 and gs.day <= 20 and slot == "home":
		var prep_lines: Array = [say(name, "Mat, kenduri kita hari dua puluh satu nanti. Mak tengah kira apa yang kurang.")]
		if bool(gs.kenduri["contrib_fish"]):
			prep_lines.append(say(name, "Ikan yang hang bagi tu dah selamat mak simpan."))
		if bool(gs.kenduri["contrib_setup_done"]) or bool(gs.kenduri["contrib_setup_pledged"]):
			prep_lines.append(say(name, "Tempat kat pekan tu nanti hang tolong susun, ya."))
		var prep_choices: Array = []
		if not bool(gs.kenduri["contrib_fish"]):
			prep_choices.append({"text": "Saya bawa dua ekor ikan.", "action": {"type": "kenduri_fish"}})
		if not bool(gs.kenduri["contrib_setup_pledged"]) and not bool(gs.kenduri["contrib_setup_done"]):
			prep_choices.append({"text": "Saya tolong susun tempat.", "action": {"type": "kenduri_pledge"}, "next": block([
				say("Mat", "Saya tolong susun tempat."),
				say(name, "Baguslah. Pagi kenduri nanti tolong susun meja dan kerusi kat pekan."),
			])})
		prep_choices.append({"text": "Nanti saja, mak cik.", "next": block([say(name, "Tak apa, Mat. Hang datang pun dah cukup.")])})
		return block(prep_lines, prep_choices)
	# Home in the evening (from 18:00): invitation to eat at home.
	if slot == "home" and gs.minute >= 1080 and gs.day != Data.KENDURI_DAY:
		return block([say(name, "Dah pukul enam, Mat. Makan kat rumah ya? Mak masak lebih.")], [
			{"text": "Makan sama-sama, mak cik.", "next": block([
				say("Mat", "Jom, saya pun lapar."),
				say(name, "Alhamdulillah. Ambil pinggan, suami tak ada, kita makan berdua."),
			], [], {}, {"type": "lepak", "minutes": 20, "memory": "M_MAKAN_TIMAH"})},
			{"text": "Nanti dulu, mak cik.", "next": block([say(name, "Haa, nanti mak simpan untuk hang.")])},
		])
	# Warung shift: meal service.
	if slot == "warung":
		return block([say(name, "Mat! Nak makan? Warung tengah buka.")], [
			{"text": "Beli makan (RM3)", "action": {"type": "buy_meal"}},
			{"text": "Duduk kejap.", "next": block([
				say("Mat", "Duduk kejap, mak cik."),
				say(name, "Duduklah. Air kopi ada dalam termos."),
			], [], {}, lepak_finish("M_LEPAK_TIMAH"))},
			{"text": "Tak ada apa, mak cik.", "next": block([say(name, "Haa, okay.")])},
		])
	var g := greet_word(gs)
	var base := [say(name, "%s, Mat. Hang dah makan?" % g)]
	if gs.day == 1:
		base = [say(name, "Haa, dah balik? Jalan licin tadi okay je?")]
	return block(base, [
		{"text": "Duduk kejap, mak cik.", "next": block([
			say("Mat", "Duduk kejap, mak cik."),
			say(name, "Duduklah. Mak tengah rehat kejap."),
		], [], {}, lepak_finish("M_LEPAK_TIMAH"))},
		{"text": "Apa khabar mak cik?", "next": block([
			say(name, "Baik. Zaleha pun okay je. Dia sibuk cari lauk untuk esok." if gs.day == 1 else "Baik. Semua orang sihat di kampung ni."),
		])},
		{"text": "Nanti dulu, mak cik.", "next": block([say(name, "Haa, pergilah.")])},
	])

# ------------------------------------------------------------------ Lan
static func _lan(gs: GameState) -> Dictionary:
	var name := "Lan"
	var slot := Data.npc_slot("NPC_LAN", gs.day, gs.minute)
	if slot == "titi" or slot == "titi_shelter":
		var met := bool(gs.get_flag("lan_titi_met", false))
		if gs.day == 1 and not met:
			return block(
				[say(name, "Mat! Air naik sikit hari ni. Hang nak duduk sini ka?")],
				[
					{"text": "Duduk dengan Lan", "next": _lan_lepak_scene(gs, true)},
					{"text": "Jom mancing", "next": block([
						say("Mat", "Jom mancing."),
						say(name, "Jom! Parit kat sebelah tu masih ada ikan. Aku tunggu sini."),
					], [], {}, {"type": "hint_fish"})},
					{"text": "Aku jalan dulu", "next": block([say(name, "Okay, jumpa nanti!")])},
				],
				{"type": "set_flag", "key": "lan_titi_met", "value": true}
			)
		if gs.has_memory("M_LAN_LEPAK"):
			var warm: Array = [say(name, "Mat! Datang lagi. Duduk la sat, air tak tinggi sangat hari ni.")]
			if slot == "titi_shelter":
				warm = [say(name, "Mat! Hujan ni. Berteduh bawah bumbung ni, duduk la sat.")]
			return block(warm, [
				{"text": "Duduk dengan Lan", "next": _lan_lepak_scene(gs, false)},
				{"text": "Jom mancing", "next": block([
					say("Mat", "Jom mancing."),
					say(name, "Jom! Aku layankan joran aku kat sini."),
				], [], {}, {"type": "hint_fish"})},
				{"text": "Aku jalan dulu", "next": block([say(name, "Okay, jumpa nanti!")])},
			])
		return block([say(name, "Mat! Hang nak duduk sini ka?")], [
			{"text": "Duduk dengan Lan", "next": _lan_lepak_scene(gs, false)},
			{"text": "Jom mancing", "next": block([
				say("Mat", "Jom mancing."),
				say(name, "Jom! Parit kat sebelah tu boleh cuba."),
			], [], {}, {"type": "hint_fish"})},
			{"text": "Aku jalan dulu", "next": block([say(name, "Okay, jumpa nanti!")])},
		])
	if slot == "takraw":
		if gs.is_rainy():
			return block([say(name, "Hujan ni, tak boleh main takraw. Aku tunggu Rahim kat bengkel.")], [
				{"text": "Jumpa nanti.", "next": block([say(name, "Haa, jumpa nanti.")])},
			])
		return block([say(name, "Mat! Main takraw jom? Ahli dah cukup, tinggal hang.")], [
			{"text": "Main takraw", "action": {"type": "start_takraw"}},
			{"text": "Lain kali, na.", "next": block([say(name, "Okay, janji esok ya!")])},
		])
	if slot == "bengkel":
		return block([say(name, "Mat! Aku tolong Rahim kat bengkel hari ni. Hang nak buat apa?")], [
			{"text": "Duduk kejap.", "next": block([
				say("Mat", "Duduk kejap."),
				say(name, "Duduklah atas bangku tu. Rahim tengah baiki motor orang."),
			], [], {}, lepak_finish("M_LEPAK_LAN"))},
			{"text": "Nak jumpa Rahim.", "next": block([say(name, "Rahim ada dalam tu. Panggil je.")])},
			{"text": "Jumpa nanti.", "next": block([say(name, "Okay, jumpa nanti.")])},
		])
	if slot == "kenduri":
		return block([say(name, "Mat! Seronok dia orang semua datang. Makan sampai habis, ya.")], [
			{"text": "Hang pun seronok?", "next": block([say(name, "Seronok lah! Dah lama tak ramai macam ni.")])},
			{"text": "Nanti kita lepak.", "next": block([say(name, "On, lepas kenduri.")])},
		])
	return block([say(name, "Mat! Apa khabar?")], [
		{"text": "Duduk kejap.", "next": block([say(name, "Jom.")], [], {}, lepak_finish("M_LEPAK_LAN"))},
		{"text": "Jumpa nanti.", "next": block([say(name, "Okay.")])},
	])

static func _lan_lepak_scene(gs: GameState, first_time: bool) -> Dictionary:
	var name := "Lan"
	if first_time or not gs.has_memory("M_LAN_LEPAK"):
		return block([
			say(name, "Dulu kita dok lompat kat sini. La ni jambatan pun dah tukar papan."),
			say("Mat", "Hang yang jatuh dulu, bukan aku."),
			say(name, "Haa, ingat lagi!"),
		], [], {}, lepak_finish("M_LAN_LEPAK"))
	return block([
		say("Mat", "Duduk la sat."),
		say(name, "Ingat tak masa kita kecik-kecik, berebut joran kat parit?"),
		say("Mat", "Ingat. Hang dapat puyu kecik je."),
		say(name, "Haha, Puyu tu pun hang yang minta!"),
	], [], {}, lepak_finish("M_LAN_LEPAK_2"))

# ------------------------------------------------------------------ Pak Din
static func _din(gs: GameState) -> Dictionary:
	var name := "Pak Din"
	var slot := Data.npc_slot("NPC_DIN", gs.day, gs.minute)
	if slot == "kedai":
		var g := greet_word(gs)
		return block([say(name, "%s, Mat. Kedai buka. Nak apa hari ni?" % g)], [
			{"text": "Beli barang", "action": {"type": "open_shop", "tab": "buy", "vendor": "kedai"}},
			{"text": "Jual hasil", "action": {"type": "open_shop", "tab": "sell", "vendor": "kedai"}},
			{"text": "Duduk kejap.", "next": block([
				say("Mat", "Duduk kejap, pak cik."),
				say(name, "Duduklah. Pagi tadi hujan, jalan licin lagi."),
			], [], {}, lepak_finish("M_LEPAK_DIN"))},
			{"text": "Tak ada apa, pak cik.", "next": block([say(name, "Haa, jalan elok-elok.")])},
		])
	if slot == "warung":
		return block([say(name, "Mat! Duduklah kejap, kopi panas ni. Warung buka sampai malam.")], [
			{"text": "Beli makan (RM3)", "action": {"type": "buy_meal"}},
			{"text": "Duduk kejap.", "next": block([
				say("Mat", "Duduk kejap, pak cik."),
				say(name, "Ambil tempat. Cerita sikit pasal kampung hari ni."),
			], [], {}, lepak_finish("M_LEPAK_DIN"))},
			{"text": "Nanti dulu, pak cik.", "next": block([say(name, "Haa, datang lagi.")])},
		])
	if slot == "warung_shelter":
		return block([say(name, "Hujan lebat ni, Mat. Berteduh dulu bawah bumbung ni.")], [
			{"text": "Duduk kejap.", "next": block([
				say("Mat", "Duduk kejap, pak cik."),
				say(name, "Duduklah. Hujan macam ni, baik tunggu reda."),
			], [], {}, lepak_finish("M_LEPAK_DIN"))},
			{"text": "Nanti dulu, pak cik.", "next": block([say(name, "Haa, jaga diri.")])},
		])
	if slot == "kenduri":
		return block([say(name, "Mat! Kenduri ni meriah betul. Pak Din tolong jaga lauk, haha.")], [
			{"text": "Lauk sedap, pak cik.", "next": block([say(name, "Itu semua air tangan Mak Cik Timah.")])},
			{"text": "Nanti saya makan lagi.", "next": block([say(name, "Ambil banyak, jangan malu.")])},
		])
	return block([say(name, "Mat! Apa khabar?")], [{"text": "Baik, pak cik.", "next": block([say(name, "Alhamdulillah.")])}])

# ------------------------------------------------------------------ Mak Cik Zaleha
static func _zaleha(gs: GameState) -> Dictionary:
	var name := "Mak Cik Zaleha"
	var slot := Data.npc_slot("NPC_ZALEHA", gs.day, gs.minute)
	if slot == "kenduri":
		return block([say(name, "Mat! Datang rupanya. Duduk makan banyak-banyak.")], [
			{"text": "Terima kasih, mak cik.", "next": block([say(name, "Sama-sama, Mat.")])},
			{"text": "Saya nak kejut yang lain makan.", "next": block([say(name, "Rajin pula budak ni.")])},
		])
	var p: Dictionary = gs.latest_fish_promise()
	var note: Dictionary = gs.note_by_template(Data.RUMOUR_FISH)
	if not p.is_empty():
		var st: String = p["state"]
		if st == "accepted" or st == "rescheduled":
			var lines: Array = []
			var d_day: int = int(p["deadline_day"])
			var d_min: int = int(p["deadline_minute"])
			var due_soon: bool = gs.day == d_day and gs.minute < d_min
			if due_soon:
				lines.append(say(name, "Tak apa, kalau belum dapat. Bagitahu saya sebelum pukul sebelas."))
			else:
				lines.append(say(name, "Haa, ikan tu ya? Pelan-pelan cari, Mat."))
			lines.append(say(name, "Janji kita: satu ikan sebelum %s." % Data.deadline_text(d_day, d_min)))
			var choices: Array = []
			var fish_list: Array = gs.bag_fish()
			if fish_list.size() > 0:
				var fish_id: String = fish_list[0]
				choices.append({"text": "Serah %s" % Data.item_name(fish_id), "next": _fish_handover_block(p, fish_id)})
			if gs.can_reschedule_promise(p):
				choices.append({"text": "Minta masa lagi", "next": _reschedule_block(p)})
			choices.append({"text": "Saya cuba lagi.", "next": block([say(name, "Haa, cuba dulu. Kena sabar sikit.")])})
			return block(lines, choices)
		if st == "kept":
			var thank: Array = []
			if gs.day == int(p.get("created_day", 1)) or (gs.now_stamp() - int(p.get("kept_stamp", 0))) < 120:
				thank = [say(name, "Terima kasih, Mat. Cukup untuk lauk hari ni.")]
			else:
				thank = [say(name, "Ikan hari tu sedap, Mat. Terima kasih ya.")]
			return _zaleha_friendly(gs, thank)
		if st == "missed":
			return block([say(name, "Semalam saya tunggu juga, Mat.")], [
				{"text": "Maaf. Saya patut bagitahu.", "action": {"type": "apologise", "promise": p["instance_id"]}, "next": block([
					say("Mat", "Maaf. Saya patut bagitahu."),
					say(name, "Tak apa, Mat. Lain kali bagitahu awal-awal."),
				])},
				{"text": "Saya kena pi dulu.", "next": block([say(name, "Haa... pergilah.")])},
			])
		if st == "repaired":
			return _zaleha_friendly(gs, [say(name, "Dah tak apa, Mat. Jangan susah hati.")])
	# Day 1: heard lead, she explains what she needs.
	if gs.day == 1 and not note.is_empty() and (note["state"] == "overheard" or note["state"] == "confirmed"):
		var accept_next := block([
			say("Mat", "Saya cuba bawa sebelum pukul sebelas esok."),
			say(name, "Betul? Janji ya. Satu ekor ikan apa-apa pun cukup."),
			say(name, "Tarikh akhir: hari kedua, pukul sebelas pagi."),
		], [
			{"text": "Ya, saya janji", "action": {"type": "accept_fish"}, "next": block([
				say(name, "Terima kasih, Mat. Pelan-pelan cari, jangan susah."),
			])},
			{"text": "Fikir dulu", "next": block([say(name, "Tak apa, fikir masak-masak.")])},
		])
		return block(
			[say(name, "Kalau ada seekor ikan untuk makan esok, bolehlah. Tapi tak payah susah-susah.")],
			[
				{"text": "Saya cuba bawa sebelum pukul sebelas esok.", "next": accept_next},
				{"text": "Saya tanya saja.", "next": block([say(name, "Haa, tanya saja pun tak apa.")])},
				{"text": "Maaf, saya tak dapat janji.", "next": block([say(name, "Tak apa, Mat. Jangan risau.")])},
			],
			{"type": "confirm_note", "template": Data.RUMOUR_FISH}
		)
	# Neutral greeting (this is the day-2 "never volunteered" greeting).
	var g := greet_word(gs)
	var greet_line := "%s, Mat. Hang dah makan?" % g
	if gs.day == 1:
		greet_line = "Pagi, Mat. Hang dah makan?"
	return _zaleha_friendly(gs, [say(name, greet_line)])

static func _zaleha_friendly(gs: GameState, lines: Array) -> Dictionary:
	var name := "Mak Cik Zaleha"
	var choices: Array = []
	if int(gs.npc_trust.get("NPC_ZALEHA", 0)) >= 1:
		choices.append({"text": "Makan bersama, mak cik?", "next": block([
			say(name, "Jom, mak cik ada masak sikit. Makan sama-sama."),
			say("Mat", "Sedap ni. Terima kasih, mak cik."),
		], [], {}, {"type": "lepak", "minutes": 20, "memory": "M_ZALEHA_MEAL"})})
	choices.append({"text": "Duduk kejap.", "next": block([
		say("Mat", "Duduk kejap, mak cik."),
		say(name, "Duduklah. Mak cik baru lepas masak."),
	], [], {}, lepak_finish("M_LEPAK_ZALEHA"))})
	choices.append({"text": "Ada apa-apa tak, mak cik?", "next": block([
		say(name, "Tak ada lah, Mat. Alhamdulillah semua cukup." if gs.day > 1 else "Tak ada lah. Nak beli barang dapur untuk makan esok."),
	])})
	choices.append({"text": "Jumpa nanti.", "next": block([say(name, "Haa, jumpa nanti.")])})
	return block(lines, choices)

static func _fish_handover_block(p: Dictionary, fish_id: String) -> Dictionary:
	return block([
		say("Mat", "Ni ada ikan untuk mak cik."),
		say("Mak Cik Zaleha", "Boleh mak cik tengok? Satu ekor pun dah cukup."),
	], [
		{"text": "Serah", "action": {"type": "deliver_fish", "promise": p["instance_id"], "item": fish_id}, "next": block([
			say("Mak Cik Zaleha", "Terima kasih, Mat. Cukup untuk lauk hari ni."),
		])},
		{"text": "Batal", "next": block([say("Mat", "Kejap lagi ya, mak cik.")])},
	])

static func _reschedule_block(p: Dictionary) -> Dictionary:
	var nd: int = Rules.extended_deadline(int(p["deadline_stamp"]))
	var nd_day := nd / 1440 + 1
	var nd_min := nd % 1440
	return block([
		say("Mat", "Boleh saya minta masa lagi? Esok sebelum pukul sebelas."),
		say("Mak Cik Zaleha", "Boleh, Mat. Mak cik bagi sampai %s." % Data.deadline_text(nd_day, nd_min)),
	], [
		{"text": "Ya, lanjutkan ke %s" % Data.deadline_text(nd_day, nd_min), "action": {"type": "reschedule", "promise": p["instance_id"]}, "next": block([
			say("Mak Cik Zaleha", "Dah dilanjutkan. Sebelum pukul sebelas ya, Mat."),
		])},
		{"text": "Batal", "next": block([say("Mak Cik Zaleha", "Tak apa.")])},
	])

# ------------------------------------------------------------------ Abang Rahim
static func _rahim(gs: GameState) -> Dictionary:
	var name := "Abang Rahim"
	var slot := Data.npc_slot("NPC_RAHIM", gs.day, gs.minute)
	if slot == "bengkel":
		var intro := "Mat! Bengkel buka. Nak upgrade apa hari ni?"
		if bool(gs.upgrades.get("UPG_BICYCLE_6", false)) or bool(gs.upgrades.get("UPG_KAPCAI_8", false)) or bool(gs.upgrades.get("UPG_KAPCAI_HANDLING", false)):
			intro = "Mat! Basikal atau kapcai hang okay lagi kan? Nak tambah apa-apa?"
		return block([say(name, intro)], [
			{"text": "Tengok barang bengkel", "action": {"type": "open_shop", "tab": "workshop", "vendor": "bengkel"}},
			{"text": "Duduk kejap.", "next": block([
				say("Mat", "Duduk kejap."),
				say(name, "Duduklah. Tangan ni penuh minyak, nanti kita sembang."),
			], [], {}, lepak_finish("M_LEPAK_RAHIM"))},
			{"text": "Tak ada, terima kasih.", "next": block([say(name, "Haa, jangan segan nak datang.")])},
		])
	if slot == "kenduri":
		return block([say(name, "Mat! Nasib baik hang datang. Kenduri tak lengkap tanpa orang muda.")], [
			{"text": "Saya pun tak nak lepas.", "next": block([say(name, "Baguslah macam tu.")])},
		])
	return block([say(name, "Penat bengkel hari ni. Lepak kejap kat warung.")], [
		{"text": "Duduk kejap.", "next": block([
			say("Mat", "Duduk kejap."),
			say(name, "Ambil tempat. Kopi memang terbaik kat sini."),
		], [], {}, lepak_finish("M_LEPAK_RAHIM"))},
		{"text": "Jumpa nanti.", "next": block([say(name, "Haa, jumpa nanti.")])},
	])

# ------------------------------------------------------------------ Kak Suri
static func _suri(gs: GameState) -> Dictionary:
	var name := "Kak Suri"
	var slot := Data.npc_slot("NPC_SURI", gs.day, gs.minute)
	if slot == "bendang":
		var field: String = Data.ready_field_for_work(gs.day, gs.paddy["paid"])
		var any_ready: String = Data.harvest_field_ready_any(gs.day)
		var lines: Array = []
		if gs.has_memory("M_SURI_HARVEST"):
			lines.append(say(name, "Nasib baik hang tolong haritu. Pendapatan sikit."))
		if gs.is_rainy():
			return block([say(name, "Hujan ni, jentuai tak boleh jalan. Rehat dulu di rumah.")], [
				{"text": "Jumpa nanti, kak.", "next": block([say(name, "Haa, jumpa nanti.")])},
			])
		if field != "":
			lines.append(say(name, "Mat! Nak tolong tuai? Jentuai tengah jalan."))
			return block(lines, [
				{"text": "Tolong tuai", "action": {"type": "start_paddy", "field": field}},
				{"text": "Duduk sat, kak.", "next": block([
					say("Mat", "Duduk sat, kak."),
					say(name, "Duduklah bawah pokok. Panas hari ni."),
				], [], {}, lepak_finish("M_LEPAK_SURI"))},
				{"text": "Tak apa, lain kali.", "next": block([say(name, "Haa, jangan segan.")])},
			])
		if any_ready != "":
			lines.append(say(name, "Kerja untuk petak ni dah siap hari ni, Mat. Esok pula ya."))
		else:
			lines.append(say(name, "Belum masak lagi padi ni, Mat. Sabar ye."))
		return block(lines, [
			{"text": "Duduk sat, kak.", "next": block([
				say("Mat", "Duduk sat, kak."),
				say(name, "Duduklah. Nampak padi menguning tak?"),
			], [], {}, lepak_finish("M_LEPAK_SURI"))},
			{"text": "Jumpa nanti, kak.", "next": block([say(name, "Haa, jumpa nanti.")])},
		])
	if slot == "fruit_grove":
		var glines: Array = [say(name, "Mat! Tengah petik buah. Musim dia tengah elok.")]
		if not gs.fruit_can_collect():
			glines.append(say(name, "Tapi petik dua biji sehari je, bagi pokok rehat sikit."))
		return block(glines, [
			{"text": "Pokok mana dah masak?", "next": block([say(name, "Pokok yang buahnya merah tu. Dekat-dekat sini je. Tekan 'Kutip'.")])},
			{"text": "Duduk sat, kak.", "next": block([
				say("Mat", "Duduk sat, kak."),
				say(name, "Duduklah. Angin petang sejuk sikit kat dusun ni."),
			], [], {}, lepak_finish("M_LEPAK_SURI"))},
			{"text": "Jumpa nanti, kak.", "next": block([say(name, "Haa, jumpa nanti.")])},
		])
	if slot == "kenduri":
		return block([say(name, "Mat, tolong ambil pinggan kat meja tu nanti, ya.")], [
			{"text": "Boleh, kak.", "next": block([say(name, "Terima kasih, Mat.")])},
		])
	return block([say(name, "Dah balik awal hari ni. Rehat kejap, Mat.")], [
		{"text": "Duduk sat, kak.", "next": block([
			say("Mat", "Duduk sat, kak."),
			say(name, "Duduklah. Rumah ni kecil je, janji selesa."),
		], [], {}, lepak_finish("M_LEPAK_SURI"))},
		{"text": "Jumpa nanti, kak.", "next": block([say(name, "Haa, jumpa nanti.")])},
	])

# ------------------------------------------------------------------ small fixed blocks
static func sleep_confirm_block() -> Dictionary:
	return block([
		say("", "Tidur sampai esok pagi? Masa akan berlalu ke pukul 07:00."),
	], [
		{"text": "Tidur sampai esok", "action": {"type": "do_sleep"}},
		{"text": "Batal", "action": {"type": "close"}},
	])

static func kenduri_welcome_block(gs: GameState, early: bool) -> Dictionary:
	var lines: Array = []
	if early:
		lines.append(say("", "Pukul 6:00 petang. Kenduri keluarga di pekan telah bermula dan semua orang sedang menunggu Mat."))
	else:
		lines.append(say("", "Mat sampai di kenduri keluarga di pekan. Meja panjang penuh dengan lauk."))
	if bool(gs.kenduri["contrib_setup_done"]):
		lines.append(say("Mak Cik Timah", "Meja dan kerusi semua dah tersusun cantik. Terima kasih, Mat."))
	lines.append(say("Mak Cik Timah", gs.kenduri_line()))
	lines.append(say("Lan", "Mat! Duduk sini. Nasi lemak mak Timah memang terbaik."))
	lines.append(say("Mak Cik Zaleha", "Makan banyak sikit, Mat. Hari ni semua orang keluarga."))
	return block(lines, [
		{"text": "Terima kasih semua.", "action": {"type": "close"}},
	])
