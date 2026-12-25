extends RefCounted
## Optional conversations, shared meals and trades. The ledger and save use
## stable instance keys even if the Malay prose changes.
const Data = preload("res://game/core/game_data.gd")
const Rules = preload("res://game/core/kampung_rules.gd")
const STORIES := {
	"NPC_DIN":{"key":"P_DIN_JERUK","day":3,"item":"ITEM_FRUIT","topic":"Balang jeruk","ask":"Balang kosong tu dulu arwah mak isi jeruk. Kalau hang lalu dusun, bawak sebiji buah mai. Nak cuba resipi dia.","thanks":"Masam dia sampai ke telinga! Ni baru rasa macam jeruk mak aku.","after":"Lan dah dua kali mai minta jeruk hang tu."},
	"NPC_LAN":{"key":"P_LAN_BEKAL","day":5,"item":"ITEM_FRUIT","topic":"Bekal adik Lan","ask":"Adik aku masuk acara lari esok. Dia pesan buah dusun kita buat bekal. Hang sempat singgah dak?","thanks":"Haa, elok dah ni. Aku kupas siap-siap malam ni.","after":"Adik aku dapat tempat ketiga. Katanya bekal hang tu bawa tuah."},
	"NPC_SURI":{"key":"P_SURI_BENDANG","day":8,"item":"ITEM_PUYU","topic":"Lauk orang bendang","ask":"Dah lama kami makan lauk kedai. Satu puyu pun cukup buat pekasam kalau hang dapat nanti.","thanks":"Mai tengok. Garam dulu, baru gaul beras goreng.","after":"Pekasam hari tu dah masak. Laku sungguh waktu rehat tadi."},
	"NPC_RAHIM":{"key":"P_RAHIM_UPAH","day":11,"item":"ITEM_FRUIT","topic":"Orang tunggu bas","ask":"Pak Ngah dok tunggu bas kat bengkel tiap pagi. Nak bagi dia buah dusun. Boleh hang carikan satu?","thanks":"Aku bungkus dalam surat khabar. Takut terhimpit dalam beg dia.","after":"Pak Ngah kirim salam. Katanya buah kita lagi manis dari buah pekan."},
	"NPC_TIMAH":{"key":"P_TIMAH_ASAM","day":15,"item":"ITEM_HARUAN","topic":"Gulai asam","ask":"Bunga kantan belakang rumah dah kembang. Mak teringin nak buat gulai asam haruan. Kalau hang pi mancing nanti…","thanks":"Awat besaq sangat ni! Cukup boleh panggil Zaleha sekali.","after":"Zaleha tanya lagi pasai gulai kita. Suruh dia mai makan malam nanti."}
}

static func record(gs: RefCounted, who: String) -> Dictionary:
	for p: Dictionary in gs.promises:
		if p.source_npc==who and p.template_id!=Data.PROMISE_FISH: return p
	return {}

static func eligible(gs: RefCounted, who: String) -> bool:
	if not STORIES.has(who) or gs.day==21 or not record(gs,who).is_empty(): return false
	var story: Dictionary = STORIES[who]
	if gs.day<int(story.day) or Data.npc_slot(who,gs.day,gs.minute)=="": return false
	# Haruan needs rain or high water. An item already in hand works too.
	return story.item!="ITEM_HARUAN" or gs.is_high_water() or gs.is_rainy() or gs.bag.has(story.item)

static func accept(gs: RefCounted, who: String) -> bool:
	if not eligible(gs,who): return false
	var story: Dictionary = STORIES[who]
	var p := {"instance_id":"%s_%03d"%[story.key,gs.next_promise_seq],"template_id":story.key,
		"source_npc":who,"state":"accepted","created_day":gs.day,"created_stamp":gs.now_stamp(),
		"deadline_stamp":Rules.stamp(gs.day+1,11),"deadline_day":gs.day+1,"deadline_minute":660,
		"reschedule_used":false,"required_item":story.item,"required_qty":1,"required_action":"bring",
		"reward_applied":false,"trust_applied":false,"repair_applied":false,"missed_loss":0,
		"memory_event_id":"","kept_stamp":-1,"missed_stamp":-1,"repaired_stamp":-1}
	gs.next_promise_seq += 1
	gs.promises.append(p)
	gs.event.emit("promise_accepted",p.duplicate(true))
	gs.changed.emit()
	return true

static func deliver(gs: RefCounted, who: String, instance: String) -> bool:
	gs.process_due_deadlines_now()
	var p := record(gs,who)
	if p.is_empty() or p.instance_id!=instance or p.state not in ["accepted","rescheduled"]: return false
	if Data.npc_slot(who,gs.day,gs.minute)=="" or p.reward_applied: return false
	if not gs.bag.has(p.required_item): return false
	gs.bag.erase(p.required_item)
	p.state = "kept"
	p.kept_stamp = gs.now_stamp()
	p.reward_applied = true
	p.trust_applied = true
	p.memory_event_id = p.template_id+"_KEPT"
	gs.npc_trust[who] = mini(3,gs.npc_trust[who]+1)
	gs.add_memory(p.memory_event_id)
	gs.event.emit("promise_kept",{"promise":p.duplicate(true),"item":p.required_item,"trust":gs.npc_trust[who]})
	gs.changed.emit()
	return true

static func dialogue(base: Dictionary, who: String, gs: RefCounted) -> Dictionary:
	if not STORIES.has(who) or gs.day==21: return base
	var p := record(gs,who)
	if p.is_empty() and not eligible(gs,who): return base
	var story: Dictionary = STORIES[who]
	var person := Data.npc_name(who)
	var choices: Array = base.get("choices",[])
	var options: Array = []
	var line := str(story.ask)
	var item := Data.item_name(story.item)
	if p.is_empty():
		var due := Data.deadline_text(gs.day+1,660)
		var confirm := {"lines":[["Mat","Saya bawa satu %s sebelum %s."%[item,due]]],
			"choices":[{"text":"Ya, saya janji.","action":{"type":"offer","who":who}},{"text":"Tak berani janji lagi."}]}
		options.append({"text":"Saya boleh tolong.","next":confirm})
	elif p.state in ["accepted","rescheduled"]:
		line = "Pasai %s tu, sempat sebelum %s?"%[item,Data.deadline_text(p.deadline_day,660)]
		if gs.bag.has(story.item):
			var handover := {"lines":[["Mat","Serahkan satu %s kepada %s?"%[item,person]]],
				"choices":[{"text":"Serah","action":{"type":"bring","who":who,"promise":p.instance_id}},{"text":"Batal"}]}
			options.append({"text":"Ada dalam beg saya.","next":handover})
		if gs.can_reschedule_promise(p):
			options.append({"text":"Minta masa sampai Hari %d, 11:00."%[p.deadline_day+1],"action":{"type":"extend","who":who,"promise":p.instance_id}})
	elif p.state=="missed":
		line = "Aku tunggu juga hari tu. Kalau tak sempat, habaq mai."
		options.append({"text":"Maaf, saya tak tepati janji.","action":{"type":"repair","who":who,"promise":p.instance_id}})
	else:
		if gs.day>int(p.created_day) and not gs.get_flag(p.instance_id+"_after",false):
			gs.set_flag(p.instance_id+"_after",true)
			base.lines.push_front([person,story.after if p.state=="kept" else "Dah selesai hal hari tu. Kita orang kampung juga."])
		return base
	options.append({"text":"Nanti dulu."})
	choices.insert(maxi(0,choices.size()-1),{"text":story.topic,"next":{"lines":[[person,line]],"choices":options}})
	base.choices = choices
	return base
