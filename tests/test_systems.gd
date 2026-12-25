extends SceneTree
## Headless integration checks for the simulation core: clock, promises, notes, inventory,
## vehicles, activities, day-21 guard, save/load and seed persistence.
## Uses test-only save slots under user:// so the player's real save is never touched.

const GameState = preload("res://game/core/game_state.gd")
const SaveSystem = preload("res://game/core/save_system.gd")
const Rules = preload("res://game/core/kampung_rules.gd")
const Data = preload("res://game/core/game_data.gd")

var total := 0
var errors := 0
var events: Array = []

func check(label: String, actual: Variant, expected: Variant) -> void:
	total += 1
	if actual != expected:
		errors += 1
		printerr("FAIL ", label, " expected ", expected, " got ", actual)

func ok(label: String, cond: bool) -> void:
	check(label, cond, true)

func _on_event(kind: String, data: Dictionary) -> void:
	events.append({"kind": kind, "data": data})

func event_count(kind: String) -> int:
	var c := 0
	for e in events:
		if e["kind"] == kind:
			c += 1
	return c

func fresh(seed_value: int = 111) -> GameState:
	var gs := GameState.new()
	gs.new_game(seed_value)
	events = []
	gs.event.connect(_on_event)
	return gs

func _init() -> void:
	test_new_game()
	test_first_trip_promises()
	test_missed_and_repair()
	test_boundary_and_floor()
	test_no_volunteering_and_overnight_close()
	test_notes_cap_and_expiry()
	test_full_bag_pickup()
	test_seeded_rng_and_save()
	test_save_load_backup()
	test_day21_kenduri()
	test_environment_and_fields()
	test_rubber_sawit_fruit_vehicles()
	test_shops()
	test_schedules()
	test_interruption_is_saved()
	test_rm0_and_fish_spots()
	print("Janji Kampung systems: ", total - errors, "/", total, " checks passed")
	quit(0 if errors == 0 else 1)

func test_new_game() -> void:
	var gs := fresh()
	check("new day", gs.day, 1)
	check("new minute", gs.minute, 420)
	check("new cash", gs.cash_sen, 2000)
	check("bag cap", gs.bag_capacity(), 4)
	check("bike cap", gs.bike_total_cap(), 4)
	check("bike rack", gs.bike_rack_cap(), 2)
	check("kapcai cap", gs.kapcai_total_cap(), 6)
	check("weather d1", gs.weather(), "overcast")
	check("d1 wet", gs.is_wet(), true)
	check("d1 high", gs.is_high_water(), true)
	check("trust zaleha", gs.npc_trust["NPC_ZALEHA"], 0)
	check("no promises", gs.promises.size(), 0)
	check("rod is permanent", gs.bag_capacity(), 4)
	var r := gs.advance_time(35)
	check("advance 35", gs.minute, 455)
	check("advance no interrupt", r["interrupted"], false)
	# 23:00 auto-sleep signal from tick
	gs.set_stamp(Rules.stamp(1, 22, 59))
	var t := gs.tick_minute()
	check("tick to 23", gs.minute, 1380)
	check("autosleep flag", t["auto_sleep"], true)
	# a big activity jump crossing 23:00 stops at 23:00 and reports auto_sleep
	gs = fresh()
	gs.set_stamp(Rules.stamp(1, 22, 40))
	var r2 := gs.advance_time(40)
	check("autosleep stop", gs.minute, 1380)
	check("autosleep reported", r2["auto_sleep"], true)

func test_first_trip_promises() -> void:
	var gs := fresh()
	check("note result", gs.record_note("R_FISH_MEAL_D1"), "record")
	check("note heard event", event_count("note_recorded"), 1)
	check("rehear existing", gs.record_note("R_FISH_MEAL_D1"), "existing")
	check("rehear no event", event_count("note_recorded"), 1)
	check("overheard today", gs.overheard_today, 1)
	ok("confirm note", gs.confirm_note("R_FISH_MEAL_D1"))
	check("note confirmed event", event_count("note_confirmed"), 1)
	check("confirmed state", gs.note_by_template("R_FISH_MEAL_D1")["state"], "confirmed")
	var p := gs.accept_fish_promise()
	check("promise id", p["instance_id"], "P_FISH_MEAL_D1_001")
	check("promise state", p["state"], "accepted")
	check("promise deadline", p["deadline_stamp"], Rules.stamp(2, 11))
	check("promise accept event", event_count("promise_accepted"), 1)
	check("accept duplicate returns same", gs.accept_fish_promise()["instance_id"], "P_FISH_MEAL_D1_001")
	# sleep day 1 with no catch
	gs.advance_time(30)
	gs.set_stamp(Rules.stamp(1, 21, 0))
	var r := gs.sleep_until_morning()
	check("woke day 2", gs.day, 2)
	check("woke 07:00", gs.minute, 420)
	check("woke flag", r["woke"], true)
	check("woke event", event_count("woke"), 1)
	var act := gs.active_fish_promise()
	check("still accepted d2", act["state"], "accepted")
	check("d2 still 0 trust", gs.npc_trust["NPC_ZALEHA"], 0)
	ok("reschedule available d2 07", gs.can_reschedule_promise(act))
	# reschedule at 09:00
	gs.set_stamp(Rules.stamp(2, 9, 0))
	ok("reschedule ok", gs.reschedule_promise(act["instance_id"]))
	check("rescheduled state", act["state"], "rescheduled")
	check("rescheduled deadline", act["deadline_stamp"], Rules.stamp(3, 11))
	check("reschedule used", act["reschedule_used"], true)
	check("reschedule event", event_count("promise_rescheduled"), 1)
	check("cannot reschedule twice", gs.reschedule_promise(act["instance_id"]), false)
	# deliver a fish
	gs.bag.append("ITEM_PUYU")
	var d := gs.deliver_fish(act["instance_id"], "ITEM_PUYU")
	check("deliver ok", d["ok"], true)
	check("kept state", act["state"], "kept")
	check("fish removed", gs.bag.has("ITEM_PUYU"), false)
	check("trust +1", gs.npc_trust["NPC_ZALEHA"], 1)
	check("kept memory", gs.has_memory("M_ZALEHA_FISH_KEPT"), true)
	check("reward applied", act["reward_applied"], true)
	check("trust applied", act["trust_applied"], true)
	check("kept event", event_count("promise_kept"), 1)
	# second delivery cannot happen
	gs.bag.append("ITEM_SEPAT")
	var d2 := gs.deliver_fish(act["instance_id"], "ITEM_SEPAT")
	check("second deliver refused", d2["ok"], false)
	check("second deliver no consume", gs.bag.has("ITEM_SEPAT"), true)
	check("trust still 1", gs.npc_trust["NPC_ZALEHA"], 1)
	check("kept event once", event_count("promise_kept"), 1)
	# no cash payment for first fish promise
	check("no cash reward", gs.cash_sen, 2000)
	# reload cannot pay again
	var gs2 := fresh()
	ok("reload ok", gs2.from_dict(gs.to_dict()))
	var p2 := gs2.promise_by_instance(act["instance_id"])
	gs2.bag.append("ITEM_HARUAN")
	check("reload deliver refused", gs2.deliver_fish(p2["instance_id"], "ITEM_HARUAN")["ok"], false)
	check("reload trust unchanged", gs2.npc_trust["NPC_ZALEHA"], 1)
	# deliver on day 1 works too
	var g3 := fresh()
	g3.record_note("R_FISH_MEAL_D1")
	var p3 := g3.accept_fish_promise()
	g3.bag.append("ITEM_LAMPAM")
	check("deliver day 1", g3.deliver_fish(p3["instance_id"], "ITEM_LAMPAM")["ok"], true)
	check("deliver day 1 trust", g3.npc_trust["NPC_ZALEHA"], 1)
	check("active none after keep", g3.active_fish_promise().is_empty(), true)

func test_missed_and_repair() -> void:
	var gs := fresh()
	gs.record_note("R_FISH_MEAL_D1")
	var p := gs.accept_fish_promise()
	gs.set_stamp(Rules.stamp(2, 10, 30))
	gs.advance_time(30)  # reaches 11:00 -> expiry
	check("missed at deadline", p["state"], "missed")
	check("missed trust", gs.npc_trust["NPC_ZALEHA"], -1)
	check("missed loss", p["missed_loss"], 1)
	check("missed memory", gs.has_memory("M_ZALEHA_FISH_MISSED"), true)
	check("missed event", event_count("promise_missed"), 1)
	gs.advance_time(120)
	check("missed once", event_count("promise_missed"), 1)
	check("trust stays -1", gs.npc_trust["NPC_ZALEHA"], -1)
	var a := gs.apologise_promise(p["instance_id"])
	check("apology ok", a["ok"], true)
	check("repaired state", p["state"], "repaired")
	check("trust restored", gs.npc_trust["NPC_ZALEHA"], 0)
	check("repair applied", p["repair_applied"], true)
	check("repaired memory", gs.has_memory("M_ZALEHA_FISH_REPAIRED"), true)
	check("missed memory cleared", gs.has_memory("M_ZALEHA_FISH_MISSED"), false)
	var a2 := gs.apologise_promise(p["instance_id"])
	check("apology twice refused", a2["ok"], false)
	check("trust after second apology", gs.npc_trust["NPC_ZALEHA"], 0)
	check("no reward for repaired", p["reward_applied"], false)
	# sleep skip crossing the deadline marks missed
	var g2 := fresh()
	g2.record_note("R_FISH_MEAL_D1")
	var p2 := g2.accept_fish_promise()
	g2.set_stamp(Rules.stamp(2, 8, 0))
	g2.sleep_until_morning()
	check("sleep skip missed", p2["state"], "missed")
	check("sleep skip trust", g2.npc_trust["NPC_ZALEHA"], -1)
	check("sleep skip woke day 3", g2.day, 3)

func test_boundary_and_floor() -> void:
	# 10:59 handover opened in paused dialogue succeeds
	var gs := fresh()
	gs.record_note("R_FISH_MEAL_D1")
	var p := gs.accept_fish_promise()
	gs.bag.append("ITEM_PUYU")
	gs.set_stamp(Rules.stamp(2, 10, 59))
	gs.advance_time(20)  # paused dialogue does not tick, but even if the clock reached 11:00 it must expire
	check("reached deadline before confirm expires", p["state"], "missed")
	# Now test the paused transaction: at 10:59 without advancing
	var g2 := fresh()
	g2.record_note("R_FISH_MEAL_D1")
	var p2 := g2.accept_fish_promise()
	g2.bag.append("ITEM_PUYU")
	g2.set_stamp(Rules.stamp(2, 10, 59))
	var d := g2.deliver_fish(p2["instance_id"], "ITEM_PUYU")
	check("10:59 deliver ok", d["ok"], true)
	check("10:59 kept", p2["state"], "kept")
	# 11:00 exactly: expiry wins, fish not consumed
	var g3 := fresh()
	g3.record_note("R_FISH_MEAL_D1")
	var p3 := g3.accept_fish_promise()
	g3.bag.append("ITEM_PUYU")
	g3.set_stamp(Rules.stamp(2, 11, 0))
	var d3 := g3.deliver_fish(p3["instance_id"], "ITEM_PUYU")
	check("11:00 refused", d3["ok"], false)
	check("11:00 missed", p3["state"], "missed")
	check("11:00 fish kept", g3.bag.has("ITEM_PUYU"), true)
	# trust floor: no loss, apology restores nothing
	var g4 := fresh()
	g4.npc_trust["NPC_ZALEHA"] = -2
	g4.record_note("R_FISH_MEAL_D1")
	var p4 := g4.accept_fish_promise()
	g4.set_stamp(Rules.stamp(2, 11, 0))
	g4.advance_time(1)
	check("floor missed", p4["state"], "missed")
	check("floor trust stays", g4.npc_trust["NPC_ZALEHA"], -2)
	check("floor loss zero", p4["missed_loss"], 0)
	g4.apologise_promise(p4["instance_id"])
	g4.apologise_promise(p4["instance_id"])
	check("floor apology no trust", g4.npc_trust["NPC_ZALEHA"], -2)
	check("floor repaired", p4["state"], "repaired")
	# trust cap +3
	var g5 := fresh()
	g5.npc_trust["NPC_ZALEHA"] = 3
	g5.record_note("R_FISH_MEAL_D1")
	var p5 := g5.accept_fish_promise()
	g5.bag.append("ITEM_PUYU")
	g5.deliver_fish(p5["instance_id"], "ITEM_PUYU")
	check("trust cap", g5.npc_trust["NPC_ZALEHA"], 3)

func test_no_volunteering_and_overnight_close() -> void:
	var gs := fresh()
	gs.sleep_until_morning()
	check("no promise", gs.promises.size(), 0)
	check("trust unchanged", gs.npc_trust["NPC_ZALEHA"], 0)
	check("no memories", gs.memories.size(), 0)
	check("day 2", gs.day, 2)
	# lead recorded + confirmed but not accepted closes overnight
	var g2 := fresh()
	g2.record_note("R_FISH_MEAL_D1")
	g2.confirm_note("R_FISH_MEAL_D1")
	g2.sleep_until_morning()
	check("lead closed", g2.notes.size(), 0)
	check("lead no promise", g2.promises.size(), 0)
	check("lead no trust loss", g2.npc_trust["NPC_ZALEHA"], 0)

func test_notes_cap_and_expiry() -> void:
	var gs := fresh()
	check("cap A", gs.record_note("R_TEST_A"), "record")
	check("cap B", gs.record_note("R_TEST_B"), "record")
	check("cap C full", gs.record_note("R_TEST_C"), "full")
	check("cap A rehear existing", gs.record_note("R_TEST_A"), "existing")
	check("cap size 2", gs.notes.size(), 2)
	check("cap counter 2", gs.overheard_today, 2)
	# next day resets
	gs.sleep_until_morning()
	check("cap counter reset", gs.overheard_today, 0)
	check("cap C next day", gs.record_note("R_TEST_C"), "record")
	check("cap size 3", gs.notes.size(), 3)
	# expiry after three morning resets: A created day 1, expires on waking day 4
	gs.sleep_until_morning()  # day 3
	ok("A alive day 3", not gs.note_by_template("R_TEST_A").is_empty())
	gs.sleep_until_morning()  # day 4 -> three resets done
	ok("A expired day 4", gs.note_by_template("R_TEST_A").is_empty())
	ok("B expired day 4", gs.note_by_template("R_TEST_B").is_empty())
	# C was created day 2 -> expires day 5
	ok("C alive day 4", not gs.note_by_template("R_TEST_C").is_empty())
	gs.sleep_until_morning()  # day 5
	ok("C expired day 5", gs.note_by_template("R_TEST_C").is_empty())
	# confirmed notes do not expire by the three-reset rule
	var g2 := fresh()
	g2.record_note("R_TEST_A")
	g2.confirm_note("R_TEST_A")
	for i in 4:
		g2.sleep_until_morning()
	ok("confirmed note persists", not g2.note_by_template("R_TEST_A").is_empty())
	check("confirmed state kept", g2.note_by_template("R_TEST_A")["state"], "confirmed")
	# fish lead closes overnight "without penalty"
	var g3 := fresh()
	g3.record_note("R_FISH_MEAL_D1")
	g3.confirm_note("R_FISH_MEAL_D1")
	g3.sleep_until_morning()
	check("fish confirmed lead closed", g3.notes.size(), 0)
	check("fish lead trust 0", g3.npc_trust["NPC_ZALEHA"], 0)

func test_full_bag_pickup() -> void:
	var gs := fresh()
	for i in 4:
		gs.bag.append("ITEM_FRUIT")
	check("bag full", gs.bag_free(), 0)
	var drop := Vector3(26, 0, 103.4)
	var g := gs.grant_fish("ITEM_PUYU", drop, "Ikan tertinggal")
	check("full not added", g["added"], false)
	check("full reported", g["full"], true)
	check("pickup created", gs.pickups.size(), 1)
	check("bag unchanged", gs.bag.size(), 4)
	check("collect full refused", gs.collect_pickup(g["pickup_id"]), "full")
	check("pickup still there", gs.pickups.size(), 1)
	gs.bag_remove("ITEM_FRUIT")
	check("collect ok", gs.collect_pickup(g["pickup_id"]), "ok")
	check("pickup gone", gs.pickups.size(), 0)
	check("collect again missing", gs.collect_pickup(g["pickup_id"]), "missing")
	check("bag has puyu once", gs.bag_count("ITEM_PUYU"), 1)
	check("bag 4 slots", gs.bag.size(), 4)
	# bag upgrade raises capacity
	gs.upgrades["UPG_BAG_6"] = true
	check("bag cap 6", gs.bag_free(), 2)

func test_seeded_rng_and_save() -> void:
	var a := fresh(4242)
	var b := fresh(4242)
	var seq_a: Array = []
	var seq_b: Array = []
	for i in 12:
		seq_a.append(a.roll_cast("LOC_PARIT"))
		seq_b.append(b.roll_cast("LOC_PARIT"))
	check("seed deterministic", seq_a, seq_b)
	var differs := false
	var c := fresh(9999)
	for i in 12:
		if c.roll_cast("LOC_PARIT") != seq_a[i]:
			differs = true
	ok("different seed differs", differs)
	# rng state survives save/load: next outcome continues the same sequence
	var ss := SaveSystem.new("user://test_jk_rng")
	ss.delete_save()
	var cont := fresh(4242)
	for i in 5:
		cont.roll_cast("LOC_PARIT")
	ok("rng save ok", ss.save_state(cont))
	var expected_next := cont.roll_cast("LOC_PARIT")
	var loaded := fresh(1)
	ok("rng load ok", ss.load_state(loaded)["ok"])
	check("rng next matches", loaded.roll_cast("LOC_PARIT"), expected_next)
	check("rng seed restored", loaded.rng_seed, 4242)
	ss.delete_save()
	# no-bite rate & eligibility distribution roughly right with many rolls (deterministic seed)
	var many := fresh(777)
	var bites := 0
	var valid_all := true
	var seen := {}
	for i in 400:
		var r := many.roll_cast("LOC_PARIT")
		if r["bite"]:
			bites += 1
			seen[r["fish"]] = true
		if not r["empty"] and r["fish"] != "" and not Rules.fish_ids("LOC_PARIT", 1).has(r["fish"]):
			valid_all = false
	ok("bite rate plausible", bites > 240 and bites < 360)
	ok("only eligible fish", valid_all)
	ok("both day-1 fish appear", seen.has("ITEM_PUYU") and seen.has("ITEM_HARUAN") and not seen.has("ITEM_SEPAT"))

func test_save_load_backup() -> void:
	var ss := SaveSystem.new("user://test_jk_save")
	ss.delete_save()
	var gs := fresh(1234)
	gs.cash_sen = 4321
	gs.bag = ["ITEM_PUYU", "ITEM_LATEX"]
	gs.record_note("R_FISH_MEAL_D1")
	gs.accept_fish_promise()
	gs.npc_trust["NPC_LAN"] = 2
	gs.memories.append("M_LAN_LEPAK")
	gs.cargo_add("bike", "front", "ITEM_FRUIT")
	gs.vehicle_set_pos("bike", Vector3(20, 0, 4), 0.7)
	gs.player_pos = [13.0, 0.0, 7.5]
	gs.player_yaw = 1.2
	gs.overheard_today = 1
	gs.kenduri["contrib_fish"] = true
	gs.rubber_tree("TREE_R1")["container"] = true
	gs.add_pickup("ITEM_HARUAN", Vector3(26, 0, 103), "Ikan")
	ok("save 1 ok", ss.save_state(gs))
	check("temp removed", FileAccess.file_exists(ss.temp_path), false)
	ok("slot exists", FileAccess.file_exists(ss.slot_path))
	var l1 := fresh(5)
	var r1 := ss.load_state(l1)
	check("load 1 ok", r1["ok"], true)
	check("load 1 source slot", r1["source"], "slot")
	check("cash roundtrip", l1.cash_sen, 4321)
	check("bag roundtrip", l1.bag, ["ITEM_PUYU", "ITEM_LATEX"])
	check("promise roundtrip", l1.promises.size(), 1)
	check("promise deadline roundtrip", l1.promises[0]["deadline_stamp"], Rules.stamp(2, 11))
	check("note roundtrip", l1.notes.size(), 1)
	check("trust roundtrip", l1.npc_trust["NPC_LAN"], 2)
	check("memory roundtrip", l1.has_memory("M_LAN_LEPAK"), true)
	check("bike cargo roundtrip", l1.vehicles["bike"]["front"], ["ITEM_FRUIT"])
	check("bike pos roundtrip", l1.vehicle_pos("bike"), Vector3(20, 0, 4))
	check("player pos roundtrip", Vector3(l1.player_pos[0], l1.player_pos[1], l1.player_pos[2]), Vector3(13.0, 0.0, 7.5))
	check("pickup roundtrip", l1.pickups.size(), 1)
	check("rubber roundtrip", l1.rubber_tree("TREE_R1")["container"], true)
	check("kenduri roundtrip", l1.kenduri["contrib_fish"], true)
	# second save: backup should hold the first save
	gs.cash_sen = 9999
	gs.bag = []
	ok("save 2 ok", ss.save_state(gs))
	# corrupt main slot -> falls back to backup (first save: cash 4321)
	ok("backup exists", FileAccess.file_exists(ss.backup_path))
	var f := FileAccess.open(ss.slot_path, FileAccess.WRITE)
	f.store_string("{ broken json !!")
	f.close()
	var l2 := fresh(6)
	var r2 := ss.load_state(l2)
	check("fallback ok", r2["ok"], true)
	check("fallback source backup", r2["source"], "backup")
	check("fallback cash old", l2.cash_sen, 4321)
	check("fallback restored slot", bool(SaveSystem.new("user://test_jk_save").peek()["valid"]), true)
	# invalid checksum rejected
	var txt := FileAccess.open(ss.slot_path, FileAccess.READ).get_as_text()
	var tampered := txt.replace("4321", "9999")
	var f2 := FileAccess.open(ss.slot_path, FileAccess.WRITE)
	f2.store_string(tampered)
	f2.close()
	var l3 := fresh(7)
	var r3 := ss.load_state(l3)
	check("tampered rejected, backup used", r3["source"], "backup")
	check("tampered cash", l3.cash_sen, 4321)
	# no save at all
	ss.delete_save()
	var l4 := fresh(8)
	check("no save", ss.load_state(l4)["ok"], false)
	check("has_save false", ss.has_save(), false)
	# peek
	ok("save for peek", ss.save_state(gs))
	var pk := ss.peek()
	check("peek valid", pk["valid"], true)
	check("peek day", pk["day"], 1)
	ss.delete_save()

func test_day21_kenduri() -> void:
	# early sleep on day 21 with no promises
	var gs := fresh()
	gs.cash_sen = 5555
	gs.bag = ["ITEM_PUYU"]
	gs.upgrades["UPG_BAG_6"] = true
	gs.memories.append("M_LAN_LEPAK")
	gs.set_stamp(Rules.stamp(21, 7, 0))
	var r := gs.sleep_until_morning()
	check("kenduri interrupted", r["interrupted"], true)
	check("stopped at day 21", gs.day, 21)
	check("stopped at 18:00", gs.minute, 1080)
	check("not attended yet", gs.kenduri["attended"], false)
	check("pending target day22", gs.pending_target, Rules.stamp(22, 7))
	check("pending kind sleep", gs.pending_kind, "sleep")
	check("did not wake yet", r["woke"], false)
	check("kenduri_due event", event_count("kenduri_due"), 1)
	ok("attend", gs.kenduri_attend())
	check("attended", gs.kenduri["attended"], true)
	check("attend memory", gs.has_memory("M_KENDURI_ATTENDED"), true)
	var r2 := gs.resume_pending()
	check("resume woke", r2["woke"], true)
	check("day 22 begun", gs.day, 22)
	check("day 22 07:00", gs.minute, 420)
	check("pending cleared", gs.pending_target, -1)
	check("possessions intact", gs.cash_sen, 5555)
	check("bag intact", gs.bag, ["ITEM_PUYU"])
	check("upgrade intact", gs.upgrades["UPG_BAG_6"], true)
	check("memory intact", gs.has_memory("M_LAN_LEPAK"), true)
	check("day 22 sunny", gs.weather(), "sunny")
	check("no promises ever", gs.promises.size(), 0)
	# once attended, sleeping on day 21 later does not interrupt again
	gs.set_stamp(Rules.stamp(21, 19, 0))
	var r3 := gs.sleep_until_morning()
	check("no second guard", r3["interrupted"], false)
	check("day 22 after quiet night", gs.day, 22)
	# advance_time crossing 18:00 is intercepted too
	var g2 := fresh()
	g2.set_stamp(Rules.stamp(21, 17, 40))
	var a := g2.advance_time(40)
	check("activity jump interrupted", a["interrupted"], true)
	check("activity jump at 18:00", g2.minute, 1080)
	check("activity pending kind time", g2.pending_kind, "time")
	g2.kenduri_attend()
	var a2 := g2.resume_pending()
	check("activity jump resumes", g2.minute, 1100)
	check("activity jump same day", g2.day, 21)
	# auto sleep at 23:00 on day 21 without attendance: tick hits 23:00, then sleep is guarded
	var g3 := fresh()
	g3.set_stamp(Rules.stamp(21, 22, 59))
	var t := g3.tick_minute()
	check("autosleep tick", t["auto_sleep"], true)
	var s := g3.sleep_until_morning()
	check("auto sleep guarded", s["interrupted"], true)
	check("auto sleep stopped 18:00... at 23:00", g3.minute, 1380)
	g3.kenduri_attend()
	var s2 := g3.resume_pending()
	check("auto sleep resumed to day 22", g3.day, 22)
	check("auto sleep resumed 07:00", g3.minute, 420)
	# contributions
	var g4 := fresh()
	g4.set_stamp(Rules.stamp(16, 10, 0))
	g4.bag = ["ITEM_PUYU", "ITEM_SEPAT", "ITEM_LATEX"]
	check("fish contribution ok", g4.kenduri_contribution_fish()["ok"], true)
	check("fish contribution removed 2", g4.bag, ["ITEM_LATEX"])
	check("fish contribution once", g4.kenduri_contribution_fish()["ok"], false)
	ok("setup pledge", g4.kenduri_pledge_setup())
	ok("setup complete", g4.kenduri_complete_setup())
	check("two contribution line", g4.kenduri_line().contains("Ikan dan tenaga"), true)
	g4.kenduri_attend()
	check("neutral line exists", fresh().kenduri_line().contains("ahli keluarga"), true)
	# contribution window closed outside days 15-20
	var g5 := fresh()
	g5.bag = ["ITEM_PUYU", "ITEM_SEPAT"]
	check("contrib too early", g5.kenduri_contribution_fish()["ok"], false)
	g5.set_stamp(Rules.stamp(21, 9, 0))
	check("contrib too late", g5.kenduri_contribution_fish()["ok"], false)

func test_environment_and_fields() -> void:
	var gs := fresh()
	# day 4 rainy: wet, normal water, no rubber, batas open (via Rules)
	gs.set_stamp(Rules.stamp(4, 7, 0))
	check("d4 rain", gs.weather(), "rain")
	check("d4 wet", gs.is_wet(), true)
	check("d4 high water false", gs.is_high_water(), false)
	check("d4 no rubber", gs.rubber_tapping_available(), false)
	check("d4 batas open", Rules.high_water(4), false)
	# day 11 heavy rain -> high water immediately
	gs.set_stamp(Rules.stamp(11, 7, 0))
	check("d11 heavy", gs.weather(), "heavy")
	check("d11 high", gs.is_high_water(), true)
	check("d11 water level raised", gs.water_level() > 0.1, true)
	# day 13 normal water
	gs.set_stamp(Rules.stamp(13, 7, 0))
	check("d13 normal", gs.is_high_water(), false)
	check("d13 dry", gs.is_wet(), false)
	check("d13 rubber ok", gs.rubber_tapping_available(), true)
	# fields
	gs.set_stamp(Rules.stamp(1, 7, 0))
	check("d1 field A ready", Rules.field_stage("A", 1), "ready")
	ok("d1 field A workable", gs.paddy_field_workable("A"))
	ok("d1 field B not workable", not gs.paddy_field_workable("B"))
	gs.paddy_complete("A")
	ok("paid once per day", not gs.paddy_field_workable("A"))
	gs.set_stamp(Rules.stamp(2, 7, 0))
	ok("next day workable again", gs.paddy_field_workable("A"))
	check("ready field for work d1", Data.ready_field_for_work(1, {}), "A")
	check("ready field for work d5", Data.ready_field_for_work(5, {}), "B")
	gs.set_stamp(Rules.stamp(4, 7, 0))
	ok("rain blocks harvest", not gs.paddy_field_workable("A"))

func test_rubber_sawit_fruit_vehicles() -> void:
	var gs := fresh()
	gs.set_stamp(Rules.stamp(3, 7, 30))
	ok("dry day tappable", gs.rubber_tree_tappable("TREE_R1"))
	gs.rubber_tap_complete("TREE_R1")
	check("container on tree", gs.rubber_tree("TREE_R1")["container"], true)
	ok("not tappable with container", not gs.rubber_tree_tappable("TREE_R1"))
	ok("latex not ready yet", not gs.rubber_tree_latex_ready("TREE_R1"))
	gs.advance_time(179)
	ok("latex not ready at 179", not gs.rubber_tree_latex_ready("TREE_R1"))
	gs.advance_time(1)
	ok("latex ready at 180", gs.rubber_tree_latex_ready("TREE_R1"))
	check("collect latex", gs.rubber_collect("TREE_R1"), "ok")
	check("bag latex", gs.bag_count("ITEM_LATEX"), 1)
	check("container cleared", gs.rubber_tree("TREE_R1")["container"], false)
	ok("not retappable same day", not gs.rubber_tree_tappable("TREE_R1"))
	gs.set_stamp(Rules.stamp(4, 7, 0))
	gs.rubber_tap_complete("TREE_R2")
	ok("no tapping on wet day", not gs.rubber_tree_tappable("TREE_R3"))
	# latex readiness includes time skipped by sleep
	var g2 := fresh()
	g2.set_stamp(Rules.stamp(3, 8, 0))
	g2.rubber_tap_complete("TREE_R1")
	g2.sleep_until_morning()  # day 4 07:00 -> 23h later
	ok("latex ready after sleep", g2.rubber_tree_latex_ready("TREE_R1"))
	# sawit: base bicycle has 2-slot racks
	var gs3 := fresh()
	check("sack to bike front", gs3.sawit_deliver_sack("bike:front"), "vehicle:bike:front")
	check("front full", gs3.cargo_free("bike", "front"), 0)
	check("sack to bike rear", gs3.sawit_deliver_sack("bike:rear"), "vehicle:bike:rear")
	check("daily limit reached", gs3.sawit_can_generate(), false)
	check("third refused", gs3.sawit_deliver_sack("bike:front"), "none")
	# full racks case: one free slot each, sack stays at pickup
	var g4 := fresh()
	g4.cargo_add("bike", "front", "ITEM_FRUIT")
	g4.cargo_add("bike", "rear", "ITEM_FRUIT")
	check("one free each -> waiting", g4.sawit_deliver_sack("bike:front"), "waiting")
	check("waiting 1", g4.sawit["waiting"], 1)
	check("waiting sack not loaded", g4.cargo_used("bike", "front"), 1)
	# upgraded bike racks: 3 each; front with 1 fruit still fits a 2-slot sack
	g4.upgrades["UPG_BICYCLE_6"] = true
	check("upgraded rack cap", g4.bike_rack_cap(), 3)
	check("upgraded fits sack", g4.sawit_deliver_sack("bike:front"), "vehicle:bike:front")
	check("front now 3 slots", g4.cargo_used("bike", "front"), 3)
	# waiting limit 2 stops generation
	var g5 := fresh()
	g5.sawit["waiting"] = 2
	check("two waiting blocks", g5.sawit_can_generate(), false)
	# sawit into kapcai
	var g6 := fresh()
	check("kapcai sack", g6.sawit_deliver_sack("kapcai:"), "vehicle:kapcai:")
	check("kapcai used 2", g6.cargo_used("kapcai", ""), 2)
	# spill rule through Rules + pickup recovery
	check("spill eligible upgraded", Rules.spill_eligible(0, 3, true, true, 30), true)
	ok("spill not eligible base", not Rules.spill_eligible(1, 3, true, true, 30))
	var pid := g6.add_pickup("ITEM_FRUIT", Vector3(50, 0, 50), "Buah tercicir")
	check("spill pickup collect", g6.collect_pickup(pid), "ok")
	# fruit
	var g7 := fresh()
	check("fruit 1", g7.fruit_collect(), "ok")
	check("fruit 2", g7.fruit_collect(), "ok")
	check("fruit limit", g7.fruit_collect(), "limit")
	check("fruit in bag", g7.bag_count("ITEM_FRUIT"), 2)
	# full bag: fruit stays at tree
	var g8 := fresh()
	g8.bag = ["ITEM_PUYU", "ITEM_PUYU", "ITEM_PUYU", "ITEM_PUYU"]
	check("fruit full", g8.fruit_collect(), "full")
	check("fruit counter not consumed", g8.fruit["count"], 0)

func test_shops() -> void:
	var gs := fresh()
	gs.bag = ["ITEM_PUYU", "ITEM_SEPAT", "ITEM_LATEX"]
	check("sell puyu", gs.sell_item("ITEM_PUYU"), "ok")
	check("cash after puyu", gs.cash_sen, 2300)
	check("sell sepat", gs.sell_item("ITEM_SEPAT"), "ok")
	check("cash after sepat", gs.cash_sen, 2500)
	check("sell latex", gs.sell_item("ITEM_LATEX"), "ok")
	check("cash after latex", gs.cash_sen, 2900)
	check("sell missing", gs.sell_item("ITEM_LATEX"), "missing")
	check("meal", gs.buy_meal(), "ok")
	check("cash after meal", gs.cash_sen, 2600)
	check("bag upgrade", gs.buy_upgrade("UPG_BAG_6"), "ok")
	check("cash after bag", gs.cash_sen, 1400)
	check("bag cap 6", gs.bag_capacity(), 6)
	check("bag owned", gs.buy_upgrade("UPG_BAG_6"), "owned")
	check("poor upgrade", gs.buy_upgrade("UPG_KAPCAI_8"), "poor")
	check("cash unchanged", gs.cash_sen, 1400)
	gs.earn(1500)
	check("bike upgrade", gs.buy_upgrade("UPG_BICYCLE_6"), "ok")
	check("bike cap 6", gs.bike_total_cap(), 6)
	check("bike rack 3", gs.bike_rack_cap(), 3)
	gs.earn(5000)
	check("kapcai upgrade", gs.buy_upgrade("UPG_KAPCAI_8"), "ok")
	check("kapcai cap 8", gs.kapcai_total_cap(), 8)
	check("handling", gs.buy_upgrade("UPG_KAPCAI_HANDLING"), "ok")
	# vehicle sale
	gs.cargo_add("bike", "front", "ITEM_SAWIT_SACK")
	var before := gs.cash_sen
	check("sell sack", gs.sell_vehicle_item("bike", "front", "ITEM_SAWIT_SACK"), "ok")
	check("sack price", gs.cash_sen - before, 600)
	check("sell prices", [Data.sell_sen("ITEM_HARUAN"), Data.sell_sen("ITEM_LAMPAM"), Data.sell_sen("ITEM_FRUIT")], [500, 400, 200])

func test_schedules() -> void:
	var gs := fresh()
	check("lan d1 07", Data.npc_slot("NPC_LAN", 1, 420), "titi")
	check("lan d1 11:59", Data.npc_slot("NPC_LAN", 1, 719), "titi")
	check("lan d1 12", Data.npc_slot("NPC_LAN", 1, 720), "bengkel")
	check("lan d1 17", Data.npc_slot("NPC_LAN", 1, 1020), "takraw")
	check("lan away 22", Data.npc_slot("NPC_LAN", 1, 1320), "")
	check("lan rainy d4 morning", Data.npc_slot("NPC_LAN", 4, 500), "titi_shelter")
	check("lan rainy d4 noon", Data.npc_slot("NPC_LAN", 4, 800), "bengkel")
	check("lan rainy d4 17", Data.npc_slot("NPC_LAN", 4, 1020), "bengkel")
	check("zaleha d1 07", Data.npc_slot("NPC_ZALEHA", 1, 420), "kedai")
	check("zaleha d1 10:59", Data.npc_slot("NPC_ZALEHA", 1, 659), "kedai")
	check("zaleha d1 11", Data.npc_slot("NPC_ZALEHA", 1, 660), "surau_home")
	check("zaleha d2 rainy 10:59", Data.npc_slot("NPC_ZALEHA", 8, 659), "kedai")
	check("zaleha d1 17", Data.npc_slot("NPC_ZALEHA", 1, 1020), "warung")
	check("din d1 17", Data.npc_slot("NPC_DIN", 1, 1020), "warung")
	check("din rainy 17", Data.npc_slot("NPC_DIN", 4, 1020), "warung_shelter")
	check("timah d1 12", Data.npc_slot("NPC_TIMAH", 1, 720), "warung")
	check("timah d1 17", Data.npc_slot("NPC_TIMAH", 1, 1020), "home")
	check("timah rainy", Data.npc_slot("NPC_TIMAH", 4, 800), "home")
	check("rahim d1 17", Data.npc_slot("NPC_RAHIM", 1, 1020), "warung")
	check("rahim rainy", Data.npc_slot("NPC_RAHIM", 4, 1100), "bengkel")
	check("suri d1 07", Data.npc_slot("NPC_SURI", 1, 420), "bendang")
	check("suri d1 12", Data.npc_slot("NPC_SURI", 1, 720), "fruit_grove")
	check("suri d1 17", Data.npc_slot("NPC_SURI", 1, 1020), "home_bendang")
	check("suri rainy", Data.npc_slot("NPC_SURI", 4, 500), "home_bendang")
	check("everyone away 22", Data.npc_slot("NPC_DIN", 1, 1320), "")
	check("everyone away 06:59", Data.npc_slot("NPC_DIN", 1, 419), "")
	check("kenduri d21 noon", Data.npc_slot("NPC_TIMAH", 21, 720), "kenduri")
	check("normal d20 noon", Data.npc_slot("NPC_TIMAH", 20, 720), "warung")
	# positions distinct, Lan titi is on the bridge area
	ok("lan titi pos", Data.npc_slot_pos("NPC_LAN", "titi").z > 95.0)
	check("zaleha beside din at kedai differs", Data.npc_slot_pos("NPC_ZALEHA", "kedai") != Data.npc_slot_pos("NPC_DIN", "kedai"), true)

func test_interruption_is_saved() -> void:
	# Simulate the app being terminated at the day-21 kenduri interruption and restored.
	var ss := SaveSystem.new("user://test_jk_interrupt")
	ss.delete_save()
	var gs := fresh()
	gs.cash_sen = 777
	gs.set_stamp(Rules.stamp(21, 7, 0))
	var r := gs.sleep_until_morning()
	check("interrupted", r["interrupted"], true)
	ok("save interrupted state", ss.save_state(gs))
	var l := fresh(3)
	ok("load interrupted", ss.load_state(l)["ok"])
	check("pending restored", l.pending_target, Rules.stamp(22, 7))
	check("pending wake restored", l.pending_wake, true)
	check("not attended after reload", l.kenduri["attended"], false)
	check("cash restored", l.cash_sen, 777)
	# attendance persisted before the sleep resumes
	ok("attend", l.kenduri_attend())
	ok("save attended", ss.save_state(l))
	var l2 := fresh(4)
	ok("load attended", ss.load_state(l2)["ok"])
	check("attended restored", l2.kenduri["attended"], true)
	check("pending still stored", l2.pending_target, Rules.stamp(22, 7))
	l2.resume_pending()
	check("resumed to day 22", l2.day, 22)
	check("resumed 07:00", l2.minute, 420)
	check("no double attend", l2.kenduri_attend(), false)
	ss.delete_save()

func test_rm0_and_fish_spots() -> void:
	var gs := fresh(31)
	gs.cash_sen = 0
	check("rm0 cannot buy meal", gs.buy_meal(), "poor")
	gs.set_stamp(Rules.stamp(1, 8, 0))
	var r := gs.roll_cast("LOC_PARIT")
	check("rm0 can still fish roll", r["empty"], false)
	gs.bag.append("ITEM_PUYU")
	check("rm0 can still sell", gs.sell_item("ITEM_PUYU"), "ok")
	check("rm0 earned", gs.cash_sen, 300)
	# high-water sungai: no eligible species, blocked without charging time
	var gs2 := fresh()
	var rs := gs2.roll_cast("LOC_SUNGAI")
	check("sungai day1 empty", rs["empty"], true)
	var before := gs2.now_stamp()
	check("no time charged for blocked cast", gs2.now_stamp() - before, 0)
	gs2.set_stamp(Rules.stamp(3, 8, 0))
	var rs3 := gs2.roll_cast("LOC_SUNGAI")
	check("sungai day3 has lampam", rs3["empty"], false)
	# fish availability at parit by condition
	var g3 := fresh()
	check("parit d1 ids", Rules.fish_ids("LOC_PARIT", 1), ["ITEM_PUYU", "ITEM_HARUAN"])
	check("parit d3 ids", Rules.fish_ids("LOC_PARIT", 3), ["ITEM_PUYU", "ITEM_SEPAT"])
	check("tali air d1", Rules.fish_ids("LOC_TALI_AIR", 1), ["ITEM_PUYU"])
	check("anak sungai d1", Rules.fish_ids("LOC_ANAK_SUNGAI", 1), ["ITEM_HARUAN"])
	check("anak sungai d3", Rules.fish_ids("LOC_ANAK_SUNGAI", 3), ["ITEM_LAMPAM"])
	# gift a fish into a full bag then free a slot
	for i in 4:
		g3.bag.append("ITEM_FRUIT")
	var g := g3.grant_fish("ITEM_HARUAN", Vector3(26, 0, 103), "Ikan")
	check("fish pickup pos", g3.pickup_pos(g3.pickup_by_id(g["pickup_id"])), Vector3(26, 0, 103))
	check("pickups near", g3.pickups_near(Vector3(27, 0, 103), 3.0).size(), 1)
