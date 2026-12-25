extends RefCounted
## Serializable gameplay state and simulation for Janji Kampung.
## Owns the clock, inventory, vehicles, notes, promises, memories, pickups and daily counters.
## Uses game/core/kampung_rules.gd for pure decisions and never touches scene nodes.

signal changed
signal event(kind: String, data: Dictionary)

const Rules = preload("res://game/core/kampung_rules.gd")
const Data = preload("res://game/core/game_data.gd")
const SAVE_VERSION := 2
const DEFAULT_SEED := 20260701
const TRUST_MIN := -2
const TRUST_MAX := 3

const DEFAULT_SETTINGS := {
	"sensitivity": 1.0,
	"swap_controls": false,
	"large_buttons": false,
	"reduced_motion": false,
	"slow_tension": false,
	"text_size": 1.0,
	"tutorial_hints": true,
	"direction_marker": true,
	"follow_assist": false,
	"camera_distance": 4.8,
	"battery_saver": true,
	"shadows": true,
	"effects": true,
	"sfx": 0.9,
	"ambience": 0.8,
}

# ------------------------------------------------------------------ persistent fields
var day: int = 1
var minute: int = Data.DAY_START
var rng_seed: int = DEFAULT_SEED
var rng_state: int = 0
var clock_fraction: float = 0.0
var cash_sen: int = 2000
var bag: Array = []
var upgrades: Dictionary = {}
var vehicles: Dictionary = {}
var npc_trust: Dictionary = {}
var memories: Array = []
var notes: Array = []
var overheard_today: int = 0
var overheard_day: int = 1
var next_note_seq: int = 1
var promises: Array = []
var next_promise_seq: int = 1
var kenduri: Dictionary = {}
var rubber: Dictionary = {}
var sawit: Dictionary = {}
var fruit: Dictionary = {}
var paddy: Dictionary = {}
var pickups: Array = []
var next_pickup_seq: int = 1
var spill_stamp: int = -99999
var player_pos: Array = [-123.6, 0.0, -0.6]
var player_yaw: float = -PI * 0.5
var transport: String = "walk"
var flags: Dictionary = {}
var daily: Dictionary = {}
var settings: Dictionary = {}
var pending_target: int = -1
var pending_kind: String = ""
var pending_wake: bool = false
var play_seconds: float = 0.0

var rng := RandomNumberGenerator.new()
var _initialised: bool = false

func _init() -> void:
	new_game(DEFAULT_SEED)

# ------------------------------------------------------------------ lifecycle
func new_game(seed_value: int = DEFAULT_SEED) -> void:
	day = 1
	clock_fraction = 0.0
	minute = Data.DAY_START
	rng_seed = seed_value
	rng = RandomNumberGenerator.new()
	rng.seed = rng_seed
	rng_state = rng.state
	cash_sen = 2000
	bag = []
	upgrades = {}
	for u in Data.UPGRADE_ORDER:
		upgrades[u] = false
	vehicles = {
		"bike": {"pos": [Data.HOME_PARKING.x, 0.0, Data.HOME_PARKING.z], "yaw": PI * 0.5, "front": [], "rear": [], "parked_at": "Rumah"},
		"kapcai": {"pos": [Data.HOME_PARKING.x + 2.2, 0.0, Data.HOME_PARKING.z + 0.4], "yaw": PI * 0.5, "cargo": [], "parked_at": "Rumah"},
	}
	npc_trust = {}
	for n in Data.NPC_ORDER:
		npc_trust[n] = 0
	memories = []
	notes = []
	overheard_today = 0
	overheard_day = 1
	next_note_seq = 1
	promises = []
	next_promise_seq = 1
	kenduri = {
		"contrib_fish": false,
		"contrib_setup_pledged": false,
		"contrib_setup_done": false,
		"attended": false,
		"welcome_played": false,
		"attend_stamp": -1,
		"setup_stamp": -1,
	}
	rubber = {}
	for t in Data.RUBBER_TREES:
		rubber[t["id"]] = {"tapped_day": 0, "tap_stamp": -1, "container": false}
	sawit = {"day": 0, "generated": 0, "waiting": 0}
	fruit = {"day": 0, "count": 0}
	paddy = {"paid": {}}
	pickups = []
	next_pickup_seq = 1
	spill_stamp = -99999
	player_pos = [-123.6, 0.0, -0.6]
	player_yaw = -PI * 0.5
	transport = "walk"
	flags = {"tutorial_kedai": false, "hints_seen": {}}
	daily = {}
	if settings.is_empty():
		settings = DEFAULT_SETTINGS.duplicate(true)
		settings.battery_saver = OS.has_feature("mobile") or OS.has_feature("android")
	else:
		var keep := settings.duplicate(true)
		settings = DEFAULT_SETTINGS.duplicate(true)
		for k in keep.keys():
			if settings.has(k):
				settings[k] = keep[k]
	pending_target = -1
	pending_kind = ""
	pending_wake = false
	play_seconds = 0.0
	_initialised = true
	emit_signal("changed")

# ------------------------------------------------------------------ time helpers
func now_stamp() -> int:
	return (day - 1) * 1440 + minute

func set_stamp(s: int) -> void:
	day = int(floor(float(s) / 1440.0)) + 1
	minute = s - (day - 1) * 1440
	if minute < 0:
		minute += 1440
		day -= 1

func stamp_of(d: int, hour: int, mn: int = 0) -> int:
	return (d - 1) * 1440 + hour * 60 + mn

func hour() -> int:
	return minute / 60

func minute_of_hour() -> int:
	return minute % 60

func clock_text() -> String:
	return Data.clock_text(day, minute)

func weather() -> String:
	return Rules.weather(day)

func weather_label() -> String:
	return Data.WEATHER_LABEL.get(weather(), weather())

func is_rainy() -> bool:
	return Rules.rainy(day)

func is_wet() -> bool:
	return Rules.wet(day)

func is_high_water() -> bool:
	return Rules.high_water(day)

func is_heavy() -> bool:
	return weather() == "heavy"

func water_level() -> float:
	# visual offset for water surfaces (normal = 0.0, high = +0.22)
	return 0.22 if is_high_water() else 0.0

func refresh_rng_state() -> void:
	rng_state = rng.state

# ------------------------------------------------------------------ advancing time
func _earliest_deadline_after(now: int) -> int:
	var best := -1
	for p in promises:
		if p["state"] in ["accepted", "rescheduled"]:
			var dl: int = int(p["deadline_stamp"])
			if dl > now and (best == -1 or dl < best):
				best = dl
	return best

func _process_due_deadlines(res: Dictionary) -> void:
	var now := now_stamp()
	for p in promises:
		if p["state"] in ["accepted", "rescheduled"] and now >= int(p["deadline_stamp"]):
			var src: String = p["source_npc"]
			var trust: int = int(npc_trust.get(src, 0))
			var r: Dictionary = Rules.fish_promise_change(p["state"], "tick", now, int(p["deadline_stamp"]), trust, int(p["missed_loss"]), false)
			if r["state"] != p["state"]:
				p["state"] = r["state"]
				p["trust_applied"] = true
				p["missed_loss"] = int(r["loss"])
				p["missed_stamp"] = now
				p["memory_event_id"] = _memory_key(p,"MISSED")
				npc_trust[src] = int(r["trust"])
				add_memory(p.memory_event_id)
				if res.has("missed"):
					res["missed"].append(p["instance_id"])
				emit_signal("event", "promise_missed", p.duplicate(true))

func process_due_deadlines_now() -> Array:
	var res := {"missed": []}
	_process_due_deadlines(res)
	return res["missed"]

## Low-level chronological advance to an absolute stamp.
## opts: {"autosleep": bool, "wake": bool}
func _advance_to(target: int, opts: Dictionary = {}) -> Dictionary:
	var allow_autosleep: bool = opts.get("autosleep", false)
	var wake_finish: bool = opts.get("wake", false)
	var res := {"missed": [], "interrupted": false, "auto_sleep": false, "woke": false, "expired_notes": []}
	var safety := 0
	while safety < 2000:
		safety += 1
		var now := now_stamp()
		_process_due_deadlines(res)
		now = now_stamp()
		if now >= target:
			break
		var k_event := Rules.stamp(Data.KENDURI_DAY, Data.KENDURI_FORCE / 60)
		var k_hit: bool = Rules.crosses_kenduri(now, target, bool(kenduri["attended"]))
		if not bool(kenduri["attended"]) and not k_hit and now >= k_event and target > now and day == Data.KENDURI_DAY:
			# Safety net: never let an advance leave day 21 unattended once 18:00 has passed.
			k_hit = true
		var dl := _earliest_deadline_after(now)
		var sleep_at := -1
		if allow_autosleep and not wake_finish:
			var eod := (now / 1440) * 1440 + Data.DAY_END
			if now < eod and target >= eod:
				sleep_at = eod
		var next_stop := target
		var kind := "target"
		if dl != -1 and dl < next_stop:
			next_stop = dl
			kind = "deadline"
		if k_hit and k_event > now and k_event < next_stop:
			next_stop = k_event
			kind = "kenduri"
		elif k_hit and k_event <= now:
			next_stop = now
			kind = "kenduri"
		if sleep_at != -1 and sleep_at < next_stop:
			next_stop = sleep_at
			kind = "autosleep"
		set_stamp(next_stop)
		_process_due_deadlines(res)
		if kind == "deadline":
			continue
		if kind == "kenduri":
			pending_target = target
			pending_kind = "sleep" if wake_finish else "time"
			pending_wake = wake_finish
			res["interrupted"] = true
			emit_signal("event", "kenduri_due", {"pending_target": target, "wake": wake_finish})
			return res
		if kind == "autosleep":
			res["auto_sleep"] = true
			emit_signal("event", "auto_sleep_due", {})
			return res
		break
	if wake_finish:
		_wake_at(target, res)
		res["woke"] = true
	rng_state = rng.state
	return res

## Normal time jump (activity settlement, lepak, recovery). Handles deadlines, kenduri guard and auto-sleep.
func advance_time(mins: int) -> Dictionary:
	if mins <= 0:
		return {"missed": [], "interrupted": false, "auto_sleep": false, "woke": false, "expired_notes": []}
	return _advance_to(now_stamp() + mins, {"autosleep": true, "wake": false})

## Clock tick of one game minute. Returns {"missed": [...], "auto_sleep": bool}.
func tick_minute() -> Dictionary:
	var res := {"missed": [], "auto_sleep": false, "kenduri_now": false}
	if minute < Data.DAY_END:
		minute += 1
	_process_due_deadlines(res)
	if day == Data.KENDURI_DAY and minute == Data.KENDURI_FORCE and not bool(kenduri["attended"]):
		res["kenduri_now"] = true
		emit_signal("event", "kenduri_due_now", {})
	if minute >= Data.DAY_END:
		res["auto_sleep"] = true
	return res

## Sleep at home (or automatic 23:00 sleep). Advances to 07:00 next day, honouring the day-21 guard.
func sleep_until_morning() -> Dictionary:
	var target := (now_stamp() / 1440) * 1440 + 1440 + Data.DAY_START
	return _advance_to(target, {"autosleep": false, "wake": true})

func _wake_at(target: int, res: Dictionary) -> void:
	set_stamp(target)
	pending_target = -1
	pending_kind = ""
	pending_wake = false
	overheard_today = 0
	overheard_day = day
	# Close day-one fish leads overnight when no promise was accepted.
	var kept_notes: Array = []
	for n in notes:
		var tid: String = n["template_id"]
		if tid == "R_FISH_MEAL_D1" and day >= 2 and not has_open_fish_promise():
			# Accepted/rescheduled/kept promises keep their note history; unaccepted leads close quietly.
			if res.has("expired_notes"):
				res["expired_notes"].append(n["id"])
			continue
		if n["state"] == "overheard" and day >= int(n["expires_day"]):
			if res.has("expired_notes"):
				res["expired_notes"].append(n["id"])
			continue
		kept_notes.append(n)
	notes = kept_notes
	emit_signal("event", "woke", {"day": day, "minute": minute, "missed": res.get("missed", []), "expired_notes": res.get("expired_notes", [])})

## Resume a time jump that was interrupted by the day-21 kenduri guard.
func resume_pending() -> Dictionary:
	if pending_target < 0:
		return {"missed": [], "interrupted": false, "auto_sleep": false, "woke": false, "expired_notes": []}
	var target := pending_target
	var wake_finish := pending_wake
	pending_target = -1
	pending_kind = ""
	pending_wake = false
	if target <= now_stamp():
		return {"missed": [], "interrupted": false, "auto_sleep": false, "woke": false, "expired_notes": []}
	return _advance_to(target, {"autosleep": not wake_finish, "wake": wake_finish})

# ------------------------------------------------------------------ money
func can_afford(sen: int) -> bool:
	return cash_sen >= sen

func spend(sen: int) -> bool:
	if cash_sen < sen:
		return false
	cash_sen -= sen
	emit_signal("changed")
	return true

func earn(sen: int) -> void:
	cash_sen += sen
	emit_signal("changed")

# ------------------------------------------------------------------ bag / items
func bag_capacity() -> int:
	return 6 if upgrades.get("UPG_BAG_6", false) else 4

func bag_used() -> int:
	var used := 0
	for it in bag:
		used += Data.item_slots(it)
	return used

func bag_free() -> int:
	return bag_capacity() - bag_used()

func bag_add(item_id: String) -> bool:
	if not Data.ITEMS.has(item_id):
		return false
	if bag_free() < Data.item_slots(item_id):
		return false
	bag.append(item_id)
	emit_signal("changed")
	return true

func bag_remove(item_id: String) -> bool:
	var idx := bag.find(item_id)
	if idx == -1:
		return false
	bag.remove_at(idx)
	emit_signal("changed")
	return true

func bag_count(item_id: String) -> int:
	var c := 0
	for it in bag:
		if it == item_id:
			c += 1
	return c

func bag_fish() -> Array:
	var out: Array = []
	for it in bag:
		if Data.is_fish(it):
			out.append(it)
	return out

func bag_fish_count() -> int:
	return bag_fish().size()

func bag_sell_total() -> int:
	var total := 0
	for it in bag:
		total += Data.sell_sen(it)
	return total

# ------------------------------------------------------------------ vehicles & cargo
func vehicle(vkey: String) -> Dictionary:
	return vehicles[vkey]

func bike_total_cap() -> int:
	return 6 if upgrades.get("UPG_BICYCLE_6", false) else 4

func bike_rack_cap() -> int:
	return bike_total_cap() / 2

func kapcai_total_cap() -> int:
	return 8 if upgrades.get("UPG_KAPCAI_8", false) else 6

func cargo_cap(vkey: String, rack: String = "") -> int:
	if vkey == "bike":
		return bike_rack_cap()
	return kapcai_total_cap()

func cargo_list(vkey: String, rack: String = "") -> Array:
	var v: Dictionary = vehicles[vkey]
	if vkey == "bike":
		return v["front"] if rack == "front" else v["rear"]
	return v["cargo"]

func cargo_used(vkey: String, rack: String = "") -> int:
	var used := 0
	for it in cargo_list(vkey, rack):
		used += Data.item_slots(it)
	return used

func cargo_free(vkey: String, rack: String = "") -> int:
	return cargo_cap(vkey, rack) - cargo_used(vkey, rack)

func cargo_add(vkey: String, rack: String, item_id: String) -> bool:
	var slots := Data.item_slots(item_id)
	if cargo_free(vkey, rack) < slots:
		return false
	if Data.item_slots(item_id) == 2 and cargo_free(vkey, rack) < 2:
		return false
	cargo_list(vkey, rack).append(item_id)
	emit_signal("changed")
	return true

func cargo_remove(vkey: String, rack: String, item_id: String) -> bool:
	var lst := cargo_list(vkey, rack)
	var idx := lst.find(item_id)
	if idx == -1:
		return false
	lst.remove_at(idx)
	emit_signal("changed")
	return true

## Total free slots across a bicycle (both racks) or the single kapcai rack.
func vehicle_free_slots(vkey: String) -> int:
	if vkey == "bike":
		return cargo_free("bike", "front") + cargo_free("bike", "rear")
	return cargo_free("kapcai", "")

## Load a sawit sack (2 slots, indivisible) into the best available single rack. Returns rack key or "".
func load_sack_to_vehicle(vkey: String) -> String:
	if vkey == "bike":
		for rack in ["front", "rear"]:
			if Rules.can_fit_sack(bike_rack_cap(), cargo_used("bike", rack)):
				cargo_list("bike", rack).append("ITEM_SAWIT_SACK")
				emit_signal("changed")
				return rack
		return ""
	else:
		if Rules.can_fit_sack(kapcai_total_cap(), cargo_used("kapcai", "")):
			cargo_list("kapcai", "").append("ITEM_SAWIT_SACK")
			emit_signal("changed")
			return "kapcai"
	return ""

func vehicle_cargo_summary(vkey: String) -> String:
	if vkey == "bike":
		return "Depan %d/%d · Belakang %d/%d" % [cargo_used("bike", "front"), bike_rack_cap(), cargo_used("bike", "rear"), bike_rack_cap()]
	return "%d/%d" % [cargo_used("kapcai", ""), kapcai_total_cap()]

func vehicle_set_pos(vkey: String, pos: Vector3, yaw: float) -> void:
	vehicles[vkey]["pos"] = [pos.x, pos.y, pos.z]
	vehicles[vkey]["yaw"] = yaw

func vehicle_pos(vkey: String) -> Vector3:
	var p: Array = vehicles[vkey]["pos"]
	return Vector3(float(p[0]), float(p[1]), float(p[2]))

func vehicle_yaw(vkey: String) -> float:
	return float(vehicles[vkey].get("yaw", 0.0))

# ------------------------------------------------------------------ memories
func add_memory(id: String) -> void:
	if not memories.has(id):
		memories.append(id)
		emit_signal("changed")

func remove_memory(id: String) -> void:
	if memories.has(id):
		memories.erase(id)
		emit_signal("changed")

func has_memory(id: String) -> bool:
	return memories.has(id)

# ------------------------------------------------------------------ notes (Bisik Warung)
func note_by_template(template_id: String) -> Dictionary:
	for n in notes:
		if n["template_id"] == template_id:
			return n
	return {}

func note_result_for(template_id: String) -> String:
	_roll_daily_counters()
	var existing := not note_by_template(template_id).is_empty()
	return Rules.note_result(existing, overheard_today)

## Record an overheard note. Returns "record", "existing" or "full".
func record_note(template_id: String) -> String:
	_roll_daily_counters()
	var existing_note := not note_by_template(template_id).is_empty()
	var result: String = Rules.note_result(existing_note, overheard_today)
	if result != "record":
		return result
	var tpl: Dictionary = Data.RUMOURS.get(template_id, {"source": "NPC_ZALEHA", "speakers": [], "title": template_id, "note": ""})
	var n := {
		"id": "N_%03d" % next_note_seq,
		"template_id": template_id,
		"source_npc": tpl["source"],
		"speakers": tpl["speakers"].duplicate(),
		"title": tpl["title"],
		"note": tpl["note"],
		"state": "overheard",
		"created_day": day,
		"created_stamp": now_stamp(),
		"confirmed_stamp": -1,
		"expires_day": day + 3,
	}
	next_note_seq += 1
	notes.append(n)
	overheard_today += 1
	emit_signal("event", "note_recorded", n.duplicate(true))
	emit_signal("changed")
	return "record"

func confirm_note(template_id: String) -> bool:
	var n := note_by_template(template_id)
	if n.is_empty() or n["state"] != "overheard":
		return false
	n["state"] = "confirmed"
	n["confirmed_stamp"] = now_stamp()
	emit_signal("event", "note_confirmed", n.duplicate(true))
	emit_signal("changed")
	return true

func _roll_daily_counters() -> void:
	if overheard_day != day:
		overheard_day = day
		overheard_today = 0

# ------------------------------------------------------------------ promises
func promise_by_instance(instance_id: String) -> Dictionary:
	for p in promises:
		if p["instance_id"] == instance_id:
			return p
	return {}

func fish_promises() -> Array:
	var out: Array = []
	for p in promises:
		if p["template_id"] == Data.PROMISE_FISH:
			out.append(p)
	return out

func active_fish_promise() -> Dictionary:
	for p in promises:
		if p["template_id"] == Data.PROMISE_FISH and p["state"] in ["accepted", "rescheduled"]:
			return p
	return {}

func latest_fish_promise() -> Dictionary:
	var best: Dictionary = {}
	for p in promises:
		if p["template_id"] == Data.PROMISE_FISH:
			if best.is_empty() or int(p["created_stamp"]) >= int(best["created_stamp"]):
				best = p
	return best

func has_open_fish_promise() -> bool:
	for p in promises:
		if p["template_id"] == Data.PROMISE_FISH:
			return true
	return false

## Accept the first fish promise. Creates an accepted promise due day 2, 11:00.
func accept_fish_promise() -> Dictionary:
	var existing := latest_fish_promise()
	if not existing.is_empty():
		return existing
	var due := Rules.stamp(2, 11)
	var p := {
		"instance_id": "%s_%03d" % [Data.PROMISE_FISH, next_promise_seq],
		"template_id": Data.PROMISE_FISH,
		"source_npc": "NPC_ZALEHA",
		"state": "accepted",
		"created_day": day,
		"created_stamp": now_stamp(),
		"deadline_stamp": due,
		"deadline_day": 2,
		"deadline_minute": 660,
		"reschedule_used": false,
		"required_item": "ITEM_FISH_ANY",
		"required_qty": 1,
		"required_action": "deliver_fish",
		"reward_applied": false,
		"trust_applied": false,
		"repair_applied": false,
		"missed_loss": 0,
		"memory_event_id": "",
		"kept_stamp": -1,
		"missed_stamp": -1,
		"repaired_stamp": -1,
	}
	next_promise_seq += 1
	promises.append(p)
	confirm_note(Data.RUMOUR_FISH)
	emit_signal("event", "promise_accepted", p.duplicate(true))
	emit_signal("changed")
	return p

func _memory_key(p: Dictionary, outcome: String) -> String:
	return ("M_ZALEHA_FISH" if p.template_id==Data.PROMISE_FISH else str(p.template_id))+"_"+outcome

func active_promise() -> Dictionary:
	for p in promises:
		if p["state"] in ["accepted", "rescheduled"]:
			return p
	return {}

func can_reschedule_promise(p: Dictionary) -> bool:
	if p.is_empty():
		return false
	if p["state"] not in ["accepted", "rescheduled"]:
		return false
	return Rules.can_reschedule(now_stamp(), int(p["deadline_stamp"]), bool(p["reschedule_used"]))

func reschedule_promise(instance_id: String) -> bool:
	process_due_deadlines_now()
	var p := promise_by_instance(instance_id)
	if p.is_empty() or not can_reschedule_promise(p):
		return false
	var nd: int = Rules.extended_deadline(int(p["deadline_stamp"]))
	p["deadline_stamp"] = nd
	p["deadline_day"] = nd / 1440 + 1
	p["deadline_minute"] = nd % 1440
	p["reschedule_used"] = true
	p["state"] = "rescheduled"
	emit_signal("event", "promise_rescheduled", p.duplicate(true))
	emit_signal("changed")
	return true

## Deliver a fish for the active promise. Returns {"ok": bool, "reason": String, ...}.
func deliver_fish(instance_id: String, item_id: String) -> Dictionary:
	process_due_deadlines_now()
	var p := promise_by_instance(instance_id)
	if p.is_empty():
		return {"ok": false, "reason": "missing"}
	if p["state"] not in ["accepted", "rescheduled"]:
		return {"ok": false, "reason": "state", "state": p["state"]}
	if p.template_id!=Data.PROMISE_FISH or p.source_npc!="NPC_ZALEHA" or not Data.is_fish(item_id) or not bag.has(item_id):
		return {"ok": false, "reason": "no_fish"}
	var src: String = p["source_npc"]
	var trust: int = int(npc_trust.get(src, 0))
	var r: Dictionary = Rules.fish_promise_change(p["state"], "deliver", now_stamp(), int(p["deadline_stamp"]), trust, int(p["missed_loss"]), true)
	if r["state"] == "missed":
		# Deadline already reached: process the miss and refuse the handover.
		_process_due_deadlines({"missed": []})
		return {"ok": false, "reason": "expired", "state": "missed"}
	if not bool(r["consume"]):
		return {"ok": false, "reason": "state", "state": p["state"]}
	bag.erase(item_id)
	p["state"] = "kept"
	p["kept_stamp"] = now_stamp()
	p["trust_applied"] = true
	p["reward_applied"] = true
	p["memory_event_id"] = "M_ZALEHA_FISH_KEPT"
	npc_trust[src] = int(r["trust"])
	remove_memory(_memory_key(p,"MISSED"))
	add_memory("M_ZALEHA_FISH_KEPT")
	emit_signal("event", "promise_kept", {"promise": p.duplicate(true), "item": item_id, "trust": int(r["trust"])})
	emit_signal("changed")
	return {"ok": true, "reason": "", "state": "kept", "item": item_id, "trust": int(r["trust"])}

## Apologise for a missed promise (repairs once; restores the point actually lost).
func apologise_promise(instance_id: String) -> Dictionary:
	var p := promise_by_instance(instance_id)
	if p.is_empty():
		return {"ok": false, "reason": "missing"}
	if p["state"] != "missed" or bool(p["repair_applied"]):
		return {"ok": false, "reason": "state", "state": p["state"]}
	var src: String = p["source_npc"]
	var trust: int = int(npc_trust.get(src, 0))
	var r: Dictionary = Rules.fish_promise_change("missed", "apologise", now_stamp(), int(p["deadline_stamp"]), trust, int(p["missed_loss"]), false)
	p["state"] = "repaired"
	p["repair_applied"] = true
	p["repaired_stamp"] = now_stamp()
	p["memory_event_id"] = _memory_key(p,"REPAIRED")
	npc_trust[src] = int(r["trust"])
	remove_memory(_memory_key(p,"MISSED"))
	add_memory(p.memory_event_id)
	emit_signal("event", "promise_repaired", {"promise": p.duplicate(true), "trust": int(r["trust"])})
	emit_signal("changed")
	return {"ok": true, "reason": "", "state": "repaired", "trust": int(r["trust"])}

## Used by the ledger to show the current state of a promise (processing expiry first).
func refresh_promise(instance_id: String) -> Dictionary:
	process_due_deadlines_now()
	return promise_by_instance(instance_id)

# ------------------------------------------------------------------ kenduri
func kenduri_contribution_fish() -> Dictionary:
	if day < 15 or day > 20:
		return {"ok": false, "reason": "window"}
	if bool(kenduri["contrib_fish"]):
		return {"ok": false, "reason": "already"}
	var fish := bag_fish()
	if fish.size() < 2:
		return {"ok": false, "reason": "not_enough"}
	bag.erase(fish[0])
	bag.erase(fish[1])
	kenduri["contrib_fish"] = true
	add_memory("M_KENDURI_FISH")
	emit_signal("event", "kenduri_contribution", {"kind": "fish"})
	emit_signal("changed")
	return {"ok": true, "reason": ""}

func kenduri_pledge_setup() -> bool:
	if day < 15 or day > 20:
		return false
	if bool(kenduri["contrib_setup_pledged"]):
		return false
	kenduri["contrib_setup_pledged"] = true
	emit_signal("changed")
	return true

func kenduri_complete_setup() -> bool:
	if bool(kenduri["contrib_setup_done"]):
		return false
	kenduri["contrib_setup_done"] = true
	kenduri["setup_stamp"] = now_stamp()
	add_memory("M_KENDURI_SETUP")
	emit_signal("event", "kenduri_contribution", {"kind": "setup"})
	emit_signal("changed")
	return true

func kenduri_available() -> bool:
	return day == Data.KENDURI_DAY and minute >= Data.KENDURI_OPEN and not bool(kenduri["attended"])

func kenduri_attend() -> bool:
	if bool(kenduri["attended"]):
		return false
	kenduri["attended"] = true
	kenduri["welcome_played"] = true
	kenduri["attend_stamp"] = now_stamp()
	add_memory("M_KENDURI_ATTENDED")
	emit_signal("event", "kenduri_attended", {"fish": bool(kenduri["contrib_fish"]), "setup": bool(kenduri["contrib_setup_done"])})
	emit_signal("changed")
	return true

func kenduri_line() -> String:
	if bool(kenduri["contrib_fish"]) and bool(kenduri["contrib_setup_done"]):
		return "Terima kasih, Mat. Ikan dan tenaga hang sangat bermakna hari ni."
	if bool(kenduri["contrib_fish"]):
		return "Terima kasih, Mat. Ikan hang jadi lauk kegemaran semua orang hari ni."
	if bool(kenduri["contrib_setup_done"]):
		return "Terima kasih, Mat. Tempat dah tersusun cantik sebab hang tolong."
	return "Mat, duduklah makan. Hang memang ahli keluarga kami."

# ------------------------------------------------------------------ rubber
func rubber_tree(tree_id: String) -> Dictionary:
	if not rubber.has(tree_id):
		rubber[tree_id] = {"tapped_day": 0, "tap_stamp": -1, "container": false}
	return rubber[tree_id]

func rubber_tapping_available() -> bool:
	return not is_wet()

func rubber_tree_tappable(tree_id: String) -> bool:
	if not rubber_tapping_available():
		return false
	var t := rubber_tree(tree_id)
	if bool(t["container"]):
		return false
	return int(t["tapped_day"]) != day

func rubber_tree_latex_ready(tree_id: String) -> bool:
	var t := rubber_tree(tree_id)
	if not bool(t["container"]):
		return false
	return now_stamp() >= int(t["tap_stamp"]) + Data.LATEX_DELAY

func rubber_tap_complete(tree_id: String) -> void:
	var t := rubber_tree(tree_id)
	t["tapped_day"] = day
	t["tap_stamp"] = now_stamp()
	t["container"] = true
	emit_signal("event", "rubber_tapped", {"tree": tree_id})
	emit_signal("changed")

func rubber_collect(tree_id: String) -> String:
	## Returns "ok", "not_ready", "none" or "full".
	if not rubber_tree_latex_ready(tree_id):
		return "not_ready" if bool(rubber_tree(tree_id)["container"]) else "none"
	if bag_free() < 1:
		return "full"
	rubber_tree(tree_id)["container"] = false
	bag.append("ITEM_LATEX")
	emit_signal("event", "latex_collected", {"tree": tree_id})
	emit_signal("changed")
	return "ok"

func rubber_ready_count() -> int:
	var c := 0
	for t in Data.RUBBER_TREES:
		if rubber_tree_latex_ready(t["id"]):
			c += 1
	return c

func rubber_container_count() -> int:
	var c := 0
	for t in Data.RUBBER_TREES:
		if bool(rubber_tree(t["id"])["container"]):
			c += 1
	return c

# ------------------------------------------------------------------ sawit / fruit
func _roll_sawit() -> void:
	if int(sawit.get("day", 0)) != day:
		sawit["day"] = day
		sawit["generated"] = 0

func _roll_fruit() -> void:
	if int(fruit.get("day", 0)) != day:
		fruit["day"] = day
		fruit["count"] = 0

func sawit_can_generate() -> bool:
	_roll_sawit()
	if int(sawit["generated"]) >= Data.SAWIT_LIMIT_PER_DAY:
		return false
	if int(sawit["waiting"]) >= Data.SAWIT_MAX_WAITING:
		return false
	return true

## Place a freshly made sack: into a vehicle parked near the grove if possible, else waiting at the pickup point.
## Returns "vehicle:<rack>" or "waiting" or "none".
func sawit_deliver_sack(vehicle_rack: String) -> String:
	_roll_sawit()
	if not sawit_can_generate():
		return "none"
	sawit["generated"] = int(sawit["generated"]) + 1
	if vehicle_rack != "":
		var vkey := "bike" if vehicle_rack.begins_with("bike") else "kapcai"
		var rack := ""
		if vkey == "bike":
			rack = "front" if vehicle_rack.ends_with("front") else "rear"
		if cargo_free(vkey, rack) >= 2:
			cargo_list(vkey, rack).append("ITEM_SAWIT_SACK")
			emit_signal("event", "sawit_loaded", {"vehicle": vkey, "rack": rack})
			emit_signal("changed")
			return "vehicle:" + vehicle_rack
	sawit["waiting"] = int(sawit["waiting"]) + 1
	emit_signal("event", "sawit_waiting", {"waiting": int(sawit["waiting"])})
	emit_signal("changed")
	return "waiting"

func sawit_take_waiting() -> bool:
	if int(sawit["waiting"]) <= 0:
		return false
	sawit["waiting"] = int(sawit["waiting"]) - 1
	emit_signal("changed")
	return true

func fruit_can_collect() -> bool:
	_roll_fruit()
	return int(fruit["count"]) < Data.FRUIT_LIMIT_PER_DAY

func fruit_collect() -> String:
	_roll_fruit()
	if int(fruit["count"]) >= Data.FRUIT_LIMIT_PER_DAY:
		return "limit"
	if bag_free() < 1:
		return "full"
	fruit["count"] = int(fruit["count"]) + 1
	bag.append("ITEM_FRUIT")
	emit_signal("event", "fruit_collected", {"count": int(fruit["count"])})
	emit_signal("changed")
	return "ok"

# ------------------------------------------------------------------ paddy harvest
func paddy_field_workable(field: String) -> bool:
	if is_rainy():
		return false
	if Rules.field_stage(field, day) != "ready":
		return false
	return int(paddy["paid"].get(field, 0)) != day

func paddy_complete(field: String) -> void:
	paddy["paid"][field] = day
	add_memory("M_SURI_HARVEST")
	emit_signal("event", "paddy_done", {"field": field})

# ------------------------------------------------------------------ pickups
func add_pickup(item_id: String, pos: Vector3, label: String, location: String = "") -> String:
	var id := "PK_%03d" % next_pickup_seq
	next_pickup_seq += 1
	pickups.append({"id": id, "item": item_id, "pos": [pos.x, pos.y, pos.z], "label": label, "location": location})
	emit_signal("event", "pickup_added", {"id": id})
	emit_signal("changed")
	return id

func pickup_by_id(id: String) -> Dictionary:
	for p in pickups:
		if p["id"] == id:
			return p
	return {}

## Collect a pickup once. Returns "ok", "full" or "missing".
func collect_pickup(id: String) -> String:
	var p := pickup_by_id(id)
	if p.is_empty():
		return "missing"
	var item: String = p["item"]
	if bag_free() < Data.item_slots(item):
		return "full"
	bag.append(item)
	pickups.erase(p)
	emit_signal("event", "pickup_collected", {"id": id, "item": item})
	emit_signal("changed")
	return "ok"

func pickups_near(pos: Vector3, radius: float) -> Array:
	var out: Array = []
	for p in pickups:
		var pp := pickup_pos(p)
		if Vector2(pp.x - pos.x, pp.z - pos.z).length() <= radius:
			out.append(p)
	return out

func pickup_pos(p: Dictionary) -> Vector3:
	var a: Array = p["pos"]
	return Vector3(float(a[0]), float(a[1]), float(a[2]))

# ------------------------------------------------------------------ fish roll (seeded)
## Roll the outcome of a cast at a water location. Returns
## {"empty": bool, "bite": bool, "wait": float, "fish": String}.
func roll_cast(water_loc: String) -> Dictionary:
	var ids: Array = Rules.fish_ids(water_loc, day)
	if ids.is_empty():
		return {"empty": true, "bite": false, "wait": 0.0, "fish": ""}
	var bite: bool = rng.randf() >= 0.25
	var wait: float = 4.0 + rng.randf() * 4.0
	var fish := ""
	if bite:
		fish = ids[rng.randi_range(0, ids.size() - 1)]
	rng_state = rng.state
	return {"empty": false, "bite": bite, "wait": wait, "fish": fish}

## Grant a caught fish: to the bag if there is room, otherwise as a world pickup at the spot. Never lost or duplicated.
func grant_fish(fish_id: String, drop_pos: Vector3, label: String = "Ikan tertinggal") -> Dictionary:
	if bag_free() >= 1:
		bag.append(fish_id)
		emit_signal("changed")
		return {"added": true, "full": false, "pickup_id": ""}
	var pid := add_pickup(fish_id, drop_pos, label, "fishing")
	return {"added": false, "full": true, "pickup_id": pid}

# ------------------------------------------------------------------ shop helpers
func buy_upgrade(upgrade_id: String) -> String:
	if not Data.UPGRADES.has(upgrade_id):
		return "missing"
	if bool(upgrades.get(upgrade_id, false)):
		return "owned"
	var price: int = int(Data.UPGRADES[upgrade_id]["price_sen"])
	if cash_sen < price:
		return "poor"
	cash_sen -= price
	upgrades[upgrade_id] = true
	emit_signal("event", "upgrade_bought", {"id": upgrade_id})
	emit_signal("changed")
	return "ok"

func sell_item(item_id: String) -> String:
	var price := Data.sell_sen(item_id)
	if price <= 0:
		return "missing"
	if not bag_remove(item_id):
		return "missing"
	cash_sen += price
	emit_signal("event", "item_sold", {"item": item_id, "price": price})
	emit_signal("changed")
	return "ok"

func sell_vehicle_item(vkey: String, rack: String, item_id: String) -> String:
	var price := Data.sell_sen(item_id)
	if price <= 0:
		return "missing"
	if not cargo_remove(vkey, rack, item_id):
		return "missing"
	cash_sen += price
	emit_signal("event", "item_sold", {"item": item_id, "price": price})
	emit_signal("changed")
	return "ok"

func buy_meal() -> String:
	if cash_sen < Data.MEAL_SEN:
		return "poor"
	cash_sen -= Data.MEAL_SEN
	flags["meals"] = int(flags.get("meals", 0)) + 1
	emit_signal("event", "meal_bought", {})
	emit_signal("changed")
	return "ok"

# ------------------------------------------------------------------ misc helpers
func bump_daily(key: String) -> int:
	var rec: Dictionary = daily.get(key, {"day": day, "count": 0})
	if int(rec["day"]) != day:
		rec = {"day": day, "count": 0}
	rec["count"] = int(rec["count"]) + 1
	daily[key] = rec
	return int(rec["count"])

func daily_count(key: String) -> int:
	var rec: Dictionary = daily.get(key, {"day": day, "count": 0})
	if int(rec["day"]) != day:
		return 0
	return int(rec["count"])

func set_flag(key: String, value: Variant) -> void:
	flags[key] = value
	emit_signal("changed")

func get_flag(key: String, default_value: Variant = null) -> Variant:
	return flags.get(key, default_value)

# ------------------------------------------------------------------ serialisation
func to_dict() -> Dictionary:
	rng_state = rng.state
	return {
		"version": SAVE_VERSION,
		"day": day,
		"minute": minute,
		"rng_seed": str(rng_seed),
		"clock_fraction": clock_fraction,
		"rng_state": str(rng_state),
		"cash_sen": cash_sen,
		"bag": bag.duplicate(),
		"upgrades": upgrades.duplicate(true),
		"vehicles": vehicles.duplicate(true),
		"npc_trust": npc_trust.duplicate(true),
		"memories": memories.duplicate(),
		"notes": notes.duplicate(true),
		"overheard_today": overheard_today,
		"overheard_day": overheard_day,
		"next_note_seq": next_note_seq,
		"promises": promises.duplicate(true),
		"next_promise_seq": next_promise_seq,
		"kenduri": kenduri.duplicate(true),
		"rubber": rubber.duplicate(true),
		"sawit": sawit.duplicate(true),
		"fruit": fruit.duplicate(true),
		"paddy": paddy.duplicate(true),
		"pickups": pickups.duplicate(true),
		"next_pickup_seq": next_pickup_seq,
		"spill_stamp": spill_stamp,
		"player_pos": player_pos.duplicate(),
		"player_yaw": player_yaw,
		"transport": transport,
		"flags": flags.duplicate(true),
		"daily": daily.duplicate(true),
		"settings": settings.duplicate(true),
		"pending_target": pending_target,
		"pending_kind": pending_kind,
		"pending_wake": pending_wake,
		"play_seconds": play_seconds,
	}

static func _as_int(v: Variant, fallback: int = 0) -> int:
	if v is int:
		return v
	if v is float:
		return int(v)
	if v is String and v.is_valid_int():
		return v.to_int()
	return fallback

static func _as_float(v: Variant, fallback: float = 0.0) -> float:
	if v is float:
		return v
	if v is int:
		return float(v)
	if v is String and v.is_valid_float():
		return v.to_float()
	return fallback

static func _as_bool(v: Variant, fallback: bool = false) -> bool:
	if v is bool:
		return v
	return fallback

static func _as_array(v: Variant) -> Array:
	return v if v is Array else []

static func _as_dict(v: Variant) -> Dictionary:
	return v if v is Dictionary else {}

## Restore from a parsed save dictionary. Returns true when the data is valid.
func from_dict(raw: Variant) -> bool:
	if not (raw is Dictionary):
		return false
	var d: Dictionary = raw
	if _as_int(d.get("version", -1), -1) != SAVE_VERSION:
		return false
	if not d.has("day") or not d.has("minute"):
		return false
	var v_day := _as_int(d.get("day", 1), 1)
	var v_min := _as_int(d.get("minute", Data.DAY_START), Data.DAY_START)
	if v_day < 1 or v_min < 0 or v_min > 1439:
		return false
	new_game(_as_int(d.get("rng_seed", DEFAULT_SEED), DEFAULT_SEED))
	day = v_day
	minute = v_min
	clock_fraction = clampf(_as_float(d.get("clock_fraction")), 0.0, 0.999999)
	# seeds / rng
	var st := str(d.get("rng_state", ""))
	if st.is_valid_int():
		rng.state = st.to_int()
	else:
		rng.state = _as_int(d.get("rng_state", rng.seed), rng.seed)
	rng_state = rng.state
	cash_sen = maxi(0, _as_int(d.get("cash_sen", 2000), 2000))
	bag = []
	for it in _as_array(d.get("bag", [])):
		if typeof(it) == TYPE_STRING and Data.ITEMS.has(it):
			bag.append(it)
	var up := _as_dict(d.get("upgrades", {}))
	for u in Data.UPGRADE_ORDER:
		upgrades[u] = _as_bool(up.get(u, false))
	if d.has("vehicles") and d["vehicles"] is Dictionary:
		var vs: Dictionary = d["vehicles"]
		for vkey in ["bike", "kapcai"]:
			if vs.has(vkey) and vs[vkey] is Dictionary:
				var src: Dictionary = vs[vkey]
				var dst: Dictionary = vehicles[vkey]
				var pos: Variant = src.get("pos", dst["pos"])
				if pos is Array and pos.size() == 3:
					dst["pos"] = [_as_float(pos[0]), _as_float(pos[1]), _as_float(pos[2])]
				dst["yaw"] = _as_float(src.get("yaw", dst["yaw"]), float(dst["yaw"]))
				dst["parked_at"] = str(src.get("parked_at", dst["parked_at"]))
				if vkey == "bike":
					for rk in ["front", "rear"]:
						var arr: Array = []
						for it in _as_array(src.get(rk, [])):
							if typeof(it) == TYPE_STRING and Data.ITEMS.has(it):
								arr.append(it)
						dst[rk] = arr
				else:
					var arr2: Array = []
					for it in _as_array(src.get("cargo", [])):
						if typeof(it) == TYPE_STRING and Data.ITEMS.has(it):
							arr2.append(it)
					dst["cargo"] = arr2
	var tr := _as_dict(d.get("npc_trust", {}))
	for n in Data.NPC_ORDER:
		npc_trust[n] = clampi(_as_int(tr.get(n, 0), 0), TRUST_MIN, TRUST_MAX)
	memories = []
	for m in _as_array(d.get("memories", [])):
		if typeof(m) == TYPE_STRING and not memories.has(m):
			memories.append(m)
	notes = []
	for n in _as_array(d.get("notes", [])):
		if n is Dictionary and n.has("template_id") and n.has("id"):
			var note: Dictionary = n.duplicate(true)
			note["created_day"] = _as_int(note.get("created_day", 1), 1)
			note["created_stamp"] = _as_int(note.get("created_stamp", 0), 0)
			note["confirmed_stamp"] = _as_int(note.get("confirmed_stamp", -1), -1)
			note["expires_day"] = _as_int(note.get("expires_day", 3), 3)
			notes.append(note)
	overheard_today = _as_int(d.get("overheard_today", 0), 0)
	overheard_day = _as_int(d.get("overheard_day", day), day)
	next_note_seq = maxi(1, _as_int(d.get("next_note_seq", 1), 1))
	promises = []
	for p in _as_array(d.get("promises", [])):
		if p is Dictionary and p.has("instance_id") and p.has("state"):
			var pr: Dictionary = p.duplicate(true)
			for k in ["created_day", "created_stamp", "deadline_stamp", "deadline_day", "deadline_minute",
					"required_qty", "missed_loss", "kept_stamp", "missed_stamp", "repaired_stamp"]:
				pr[k] = _as_int(pr.get(k, 0), 0)
			for k in ["reschedule_used", "reward_applied", "trust_applied", "repair_applied"]:
				pr[k] = _as_bool(pr.get(k, false))
			promises.append(pr)
	next_promise_seq = maxi(1, _as_int(d.get("next_promise_seq", 1), 1))
	var kd := _as_dict(d.get("kenduri", {}))
	for k in kenduri.keys():
		if kd.has(k):
			if typeof(kenduri[k]) == TYPE_BOOL:
				kenduri[k] = _as_bool(kd[k], kenduri[k])
			else:
				kenduri[k] = _as_int(kd[k], int(kenduri[k]))
	rubber = {}
	for t in Data.RUBBER_TREES:
		rubber[t["id"]] = {"tapped_day": 0, "tap_stamp": -1, "container": false}
	var rb := _as_dict(d.get("rubber", {}))
	for tid in rb.keys():
		if rb[tid] is Dictionary and rubber.has(tid):
			rubber[tid] = {
				"tapped_day": _as_int(rb[tid].get("tapped_day", 0), 0),
				"tap_stamp": _as_int(rb[tid].get("tap_stamp", -1), -1),
				"container": _as_bool(rb[tid].get("container", false)),
			}
	var sw := _as_dict(d.get("sawit", {}))
	sawit = {"day": _as_int(sw.get("day", 0), 0), "generated": _as_int(sw.get("generated", 0), 0), "waiting": clampi(_as_int(sw.get("waiting", 0), 0), 0, Data.SAWIT_MAX_WAITING)}
	var fr := _as_dict(d.get("fruit", {}))
	fruit = {"day": _as_int(fr.get("day", 0), 0), "count": _as_int(fr.get("count", 0), 0)}
	var pd := _as_dict(d.get("paddy", {}))
	paddy = {"paid": {}}
	var paid := _as_dict(pd.get("paid", {}))
	for f in paid.keys():
		paddy["paid"][str(f)] = _as_int(paid[f], 0)
	pickups = []
	for pk in _as_array(d.get("pickups", [])):
		if pk is Dictionary and pk.has("id") and pk.has("item"):
			var pp: Dictionary = pk.duplicate(true)
			var arr: Variant = pp.get("pos", [0, 0, 0])
			if arr is Array and arr.size() == 3:
				pp["pos"] = [_as_float(arr[0]), _as_float(arr[1]), _as_float(arr[2])]
			else:
				pp["pos"] = [0.0, 0.0, 0.0]
			pickups.append(pp)
	next_pickup_seq = maxi(1, _as_int(d.get("next_pickup_seq", 1), 1))
	spill_stamp = _as_int(d.get("spill_stamp", -99999), -99999)
	var ppos: Variant = d.get("player_pos", [-123.6, 0.0, -0.6])
	if ppos is Array and ppos.size() == 3:
		player_pos = [_as_float(ppos[0]), _as_float(ppos[1]), _as_float(ppos[2])]
	player_yaw = _as_float(d.get("player_yaw", 0.0), 0.0)
	transport = str(d.get("transport", "walk"))
	if not transport in ["walk", "bike", "kapcai"]:
		transport = "walk"
	flags = _as_dict(d.get("flags", {})).duplicate(true)
	daily = _as_dict(d.get("daily", {})).duplicate(true)
	var stg := _as_dict(d.get("settings", {}))
	settings = DEFAULT_SETTINGS.duplicate(true)
	for k in settings.keys():
		if stg.has(k):
			if settings[k] is bool:
				settings[k] = _as_bool(stg[k], settings[k])
			else:
				settings[k] = _as_float(stg[k], settings[k])
	pending_target = _as_int(d.get("pending_target", -1), -1)
	pending_kind = str(d.get("pending_kind", ""))
	pending_wake = _as_bool(d.get("pending_wake", false))
	play_seconds = _as_float(d.get("play_seconds", 0.0), 0.0)
	emit_signal("changed")
	return true
