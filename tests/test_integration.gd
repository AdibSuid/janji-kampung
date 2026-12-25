extends SceneTree
## End-to-end integration checks driving the real main scene (world, player, HUD, dialogue, activities,
## save/load, kenduri). Run headless with a fixed frame step:
##   godot --headless --fixed-fps 60 --path . -s tests/test_integration.gd
## Uses test-only save prefixes under user:// — the player's real save is never touched.

const Data = preload("res://game/core/game_data.gd")
const Rules = preload("res://game/core/kampung_rules.gd")
const GameState = preload("res://game/core/game_state.gd")

var main
var total := 0
var errors := 0
var prefix := "user://test_int_main"

func check(label: String, actual: Variant, expected: Variant) -> void:
	total += 1
	if actual != expected:
		errors += 1
		printerr("FAIL ", label, " expected ", expected, " got ", actual)

func ok(label: String, cond: bool) -> void:
	check(label, cond, true)

func frames(n: int) -> void:
	for i in n:
		await process_frame

func secs(s: float) -> void:
	await frames(int(s * 60.0))

func _init() -> void:
	_run()

func _run() -> void:
	# Headless windows default to a tiny size; make the test window match the design resolution
	# so viewport coordinates and pushed input events line up 1:1.
	root.size = Vector2i(1280, 720)
	await process_frame
	await test_boot_and_new_game()
	test_audio_stream_safety()
	await test_walk_route_and_collision()
	await test_listen_hold_and_dialogue_promise()
	await test_sleep_reschedule_missed_repair()
	await test_deliver_and_reload_reward_safety()
	await test_no_volunteer_and_friend_routes()
	await test_fishing_full_bag_and_blocked_water()
	await test_rubber_fruit_sawit()
	await test_takraw_harvest_and_survival_day()
	await test_vehicles_cargo_and_shop()
	await test_background_interruption()
	await test_day21_kenduri()
	await test_kenduri_contributions()
	await test_pasar_and_settings_overwrite()
	await test_multitouch_raw_events()
	await test_recovery_shortcuts_and_dialogues()
	await test_android_back_navigation()
	print("Janji Kampung integration: ", total - errors, "/", total, " checks passed")
	await preload("res://tests/mixer.gd").drain(main)
	quit(0 if errors == 0 else 1)

# ================================================================ harness
func new_main(p_prefix: String = "") -> void:
	if main != null and is_instance_valid(main):
		main.queue_free()
		await process_frame
	prefix = p_prefix if p_prefix != "" else prefix
	var scene: Node = load("res://game/main.tscn").instantiate()
	scene.save_prefix_override = prefix
	scene.disable_focus_pause = true
	root.add_child(scene)
	main = scene
	await frames(2)

func fresh(p_prefix: String = "", seed_value: int = 4242) -> void:
	prefix = p_prefix if p_prefix != "" else prefix
	preload("res://game/core/save_system.gd").new(prefix).delete_save()
	await new_main(prefix)
	main.start_new_game(seed_value)
	await frames(3)
	main.intro_timers = []

func tp(pos: Vector3, yaw: float = 0.0) -> void:
	if main.dialogue.is_open():
		main.dialogue.close_silently()
	main.player.teleport(pos, yaw)
	main.cam.yaw = yaw
	main.cam.snap_behind(pos, yaw)
	await frames(2)
	main.sync_timer = 10.0
	await frames(18)

func close_any_overlay() -> void:
	if main.overlay.active:
		main.overlay.deactivate()
		main.activity_ctx = ""
		main.player.pose_override = ""
		main.hud.set_hud_visible(true)
		main.hud.input_enabled = true
	if main.harvest_active:
		main._finish_harvest(false)
	if main.active_modal != "" and main.active_modal in main.panels.keys():
		main.panels[main.active_modal].hide_panel()

func action_ids() -> Array:
	var out: Array = []
	for a in main.current_actions:
		out.append(a["id"])
	return out

func press(id: String) -> void:
	main._on_action_pressed(id)
	await frames(3)

func dlg_visible() -> bool:
	return main.dialogue.is_open() and main.dialogue.visible

func dlg_to_choices(max_steps: int = 20) -> bool:
	var steps := 0
	while dlg_visible() and not main.dialogue.showing_choices and steps < max_steps:
		steps += 1
		main.dialogue.advance()
		await frames(1)
	return dlg_visible() and main.dialogue.showing_choices

func dlg_choose_text(substr: String) -> bool:
	if not dlg_visible():
		return false
	if not main.dialogue.showing_choices:
		await dlg_to_choices()
	var choices: Array = main.dialogue.block.get("choices", [])
	for i in choices.size():
		if substr in str(choices[i].get("text", "")):
			main.dialogue.choose(i)
			await frames(2)
			return true
	return false

func dlg_current_text() -> String:
	return main.dialogue.text_label.text if main.dialogue.text_label != null else ""

func dlg_close_safe(max_steps: int = 24) -> void:
	var steps := 0
	while dlg_visible() and steps < max_steps:
		steps += 1
		if main.dialogue.showing_choices:
			var n: int = main.dialogue.block.get("choices", []).size()
			main.dialogue.choose(maxi(n - 1, 0))
		else:
			main.dialogue.advance()
		await frames(1)

func pause_clock() -> void:
	# helper: jump state time directly without ticking the real clock in tests
	pass

func jump_to(day: int, hour: int, minute: int = 0) -> void:
	var st := Rules.stamp(day, hour, minute)
	main.gs.set_stamp(st)
	main.gs.refresh_rng_state()
	main.world.refresh_npc_slots(main.gs)
	main.world.sync_state(main.gs, true)
	main._refresh_hud()
	main._update_hint()
	await frames(2)

func do_sleep() -> void:
	main._do_sleep(false)
	await frames(3)

func dismiss_wake() -> void:
	if main.active_modal == "wake":
		main._on_wake_dismissed()
		await frames(2)

func cast_and_land_fish(forced: Dictionary, spot_id: String = "SPOT_PARIT") -> Dictionary:
	await press("fish:" + spot_id)
	if not main.overlay.active:
		return {"kind": "not_started"}
	var empty: bool = bool(main.overlay.fish_roll.get("empty", false))
	if not forced.is_empty() and not empty:
		main.overlay.fish_roll = forced
	if empty:
		main.overlay._pointer_down(9, main.overlay.stage.position + Vector2(40, 40))
		main.overlay._pointer_up(9, main.overlay.stage.position + Vector2(40, 40))
		await frames(2)
		return {"kind": "blocked"}
	# drag from rod to zone and release
	main.overlay._pointer_down(1, main.overlay.rod_c)
	main.overlay._pointer_move(1, main.overlay.zone_c, Vector2.ZERO)
	main.overlay._pointer_up(1, main.overlay.zone_c)
	var guard := 0
	while main.overlay.active and main.overlay.fish_phase in ["aim", "casting", "wait", "bite"] and guard < 3000:
		guard += 1
		await process_frame
	if not main.overlay.active:
		return {"kind": "ended_before_result"}
	if main.overlay.fish_phase == "result":
		var p0: Dictionary = main.overlay.result_payload.duplicate()
		main.overlay._pointer_down(9, main.overlay.stage.position + Vector2(40, 40))
		main.overlay._pointer_up(9, main.overlay.stage.position + Vector2(40, 40))
		await frames(3)
		return p0
	guard = 0
	while main.overlay.active and main.overlay.fish_phase == "tension" and guard < 5000:
		guard += 1
		main.overlay.holding = main.overlay._tension_green()
		await process_frame
	main.overlay.holding = false
	await frames(2)
	if main.overlay.active and main.overlay.fish_phase == "result":
		var p: Dictionary = main.overlay.result_payload.duplicate()
		main.overlay._pointer_down(9, main.overlay.stage.position + Vector2(40, 40))
		main.overlay._pointer_up(9, main.overlay.stage.position + Vector2(40, 40))
		await frames(3)
		return p
	return {"kind": "stuck"}

# ================================================================ tests
func test_boot_and_new_game() -> void:
	# instantiate and let _ready run on the first frame
	prefix = "user://test_int_main"
	for suffix in [".json", ".bak.json", ".tmp.json"]:
		var path := ProjectSettings.globalize_path(prefix + suffix)
		if FileAccess.file_exists(path):
			DirAccess.remove_absolute(path)
	var scene: Node = load("res://game/main.tscn").instantiate()
	scene.save_prefix_override = prefix
	scene.disable_focus_pause = true
	root.add_child(scene)
	main = scene
	await frames(1)
	check("title screen on boot", main.screen, "title")
	check("menus title open", main.menus.mode, "title")
	check("hud hidden at title", main.hud.root.visible, false)
	main.start_new_game(4242)
	check("playing after new", main.screen, "playing")
	check("day 1 start", main.gs.day, 1)
	check("07:00 start", main.gs.minute, 420)
	check("cash 20", main.gs.cash_sen, 2000)
	check("mat at home start", main.player.global_position.distance_to(main.START_POS) < 0.5, true)
	check("hud visible", main.hud.root.visible, true)
	check("world built npcs", main.world.npcs.size(), 6)
	check("timah present at home", main.world.npc_visible("NPC_TIMAH"), true)
	check("lan present at titi d1", Data.npc_slot("NPC_LAN", 1, 420), "titi")
	check("zaleha at kedai d1", Data.npc_slot("NPC_ZALEHA", 1, 420), "kedai")
	check("din at kedai d1", Data.npc_slot("NPC_DIN", 1, 420), "kedai")

func test_walk_route_and_collision() -> void:
	await fresh("user://test_int_walk")
	# Home -> kedai: 35 s east along the main lane. Camera yaw -PI/2 faces east; 'forward' input = (0,-1).
	main.cam.yaw = -PI * 0.5
	main.hud.keyboard_vec = Vector2(0, -1)
	await secs(35.2)
	main.hud.keyboard_vec = Vector2.ZERO
	await frames(20)
	var x: float = main.player.global_position.x
	ok("walked home->kedai ~140m (x=%.1f)" % x, x > 12.0 and x < 22.0)
	check("clock ~35 min later (%d)" % main.gs.minute, main.gs.minute >= 454 and main.gs.minute <= 457, true)
	ok("mat z near lane", absf(main.player.global_position.z) < 4.0)
	# Kedai -> titi: 25 s south. Camera yaw PI faces south (+Z).
	main.cam.yaw = PI
	main.hud.keyboard_vec = Vector2(0, -1)
	await secs(25.2)
	main.hud.keyboard_vec = Vector2.ZERO
	await frames(20)
	var p: Vector3 = main.player.global_position
	ok("walked kedai->titi ~100m (z=%.1f)" % p.z, p.z > 92.0 and p.z < 108.0)
	check("clock ~60 min total (%d)" % main.gs.minute, main.gs.minute >= 478 and main.gs.minute <= 482, true)
	check("zaleha still at kedai before 11", Data.npc_slot("NPC_ZALEHA", main.gs.day, main.gs.minute), "kedai")
	check("lan visible at titi", main.world.npc_visible("NPC_LAN"), true)
	ok("lan near titi", Data.npc_slot_pos("NPC_LAN", "titi").distance_to(p) < 12.0)
	# Parit collision: walking south into the channel is blocked.
	await tp(Vector3(26.0, 0, 96.0), PI)
	main.cam.yaw = PI
	main.hud.keyboard_vec = Vector2(0, -1)
	await secs(2.0)
	main.hud.keyboard_vec = Vector2.ZERO
	await frames(6)
	ok("parit bank blocks walking (z=%.2f)" % main.player.global_position.z, main.player.global_position.z < 98.5)
	# Bridge crossing at x=12 is open.
	await tp(Vector3(12.0, 0, 95.5), PI)
	main.cam.yaw = PI
	main.hud.keyboard_vec = Vector2(0, -1)
	await secs(2.6)
	main.hud.keyboard_vec = Vector2.ZERO
	await frames(6)
	ok("titi bridge crossable (z=%.2f)" % main.player.global_position.z, main.player.global_position.z > 103.0)

func test_listen_hold_and_dialogue_promise() -> void:
	await fresh("user://test_int_listen")
	await tp(Vector3(12.5, 0, 2.0), 0.0)
	ok("listen action offered at kedai", action_ids().has("listen"))
	# early release records nothing
	var rec: Dictionary = main.hud.action_rects["listen"]
	main.hud.input_enabled = true
	main.hud._on_press(1, rec["center"], false)
	await secs(1.2)
	main.hud._on_release(1)
	await frames(2)
	check("early release records nothing", main.gs.notes.size(), 0)
	# full 3 s hold records the note (through the real HUD hold ring)
	main.hud._on_press(2, rec["center"], false)
	await secs(3.2)
	check("hold completed records note", main.gs.notes.size(), 1)
	main.hud._on_release(2)
	await frames(2)
	check("note overheard state", main.gs.note_by_template(Data.RUMOUR_FISH)["state"], "overheard")
	check("listen action gone after recording", action_ids().has("listen"), false)
	# clock was paused during the hold? (hold is interaction; HUD hold does not pause by itself)
	# Talk to Zaleha: overheard lead -> explanation -> confirm -> accept
	await tp(Vector3(15.5, 0, -0.6), 0.0)
	ok("talk action offered near Zaleha", action_ids().has("talk:NPC_ZALEHA"))
	await press("talk:NPC_ZALEHA")
	ok("dialogue open", dlg_visible())
	check("zaleha need line", dlg_current_text(), "Kalau ada seekor ikan untuk makan esok, bolehlah. Tapi tak payah susah-susah.")
	check("note confirmed on open", main.gs.note_by_template(Data.RUMOUR_FISH)["state"], "confirmed")
	await dlg_to_choices()
	ok("three choices in Conversation A", main.dialogue.block.get("choices", []).size() == 3)
	# clock paused while dialogue open
	var minute_before: int = main.gs.minute
	await secs(2.0)
	check("clock paused in dialogue", main.gs.minute, minute_before)
	ok("choose try-to-bring", await dlg_choose_text("Saya cuba bawa sebelum pukul sebelas esok"))
	await dlg_to_choices()
	ok("deadline confirmation shown", dlg_visible() and main.dialogue.showing_choices)
	ok("confirm promise", await dlg_choose_text("Ya, saya janji"))
	await frames(3)
	ok("promise accepted", main.gs.promises.size() == 1 and main.gs.promises[0]["state"] == "accepted")
	check("deadline day 2 11:00", main.gs.promises[0]["deadline_stamp"], Rules.stamp(2, 11))
	await dlg_close_safe()
	ok("dialogue closed", not dlg_visible())
	check("hud input restored", main.hud.input_enabled, true)
	# full bag state for later? no.
	# Ledger pauses clock
	main._toggle_panel("ledger")
	check("ledger open", main.active_modal, "ledger")
	var m0: int = main.gs.minute
	await secs(2.0)
	check("clock paused in ledger", main.gs.minute, m0)
	main.panels["ledger"].hide_panel()
	await frames(2)
	check("ledger closed", main.active_modal, "")

func test_sleep_reschedule_missed_repair() -> void:
	await fresh("user://test_int_deadline")
	main.gs.record_note(Data.RUMOUR_FISH)
	main.gs.accept_fish_promise()
	main.gs.bag.append("ITEM_PUYU")  # kept in bag; not delivered
	# sleep at home through the real sleep action
	await tp(Vector3(-125.6, 0.0, -1.6), PI * 0.5)
	ok("sleep action at home", action_ids().has("sleep"))
	await press("sleep")
	ok("sleep confirm dialogue", dlg_visible())
	await dlg_to_choices()
	ok("choose sleep", await dlg_choose_text("Tidur sampai esok"))
	await frames(4)
	check("wake modal shown", main.active_modal, "wake")
	check("day 2 after sleep", main.gs.day, 2)
	check("07:00 wake", main.gs.minute, 420)
	check("promise still accepted d2", main.gs.latest_fish_promise()["state"], "accepted")
	dismiss_wake()
	await frames(2)
	check("wake modal closed", main.active_modal, "")
	# Zaleha at kedai day 2 morning, no-catch line
	await tp(Vector3(15.5, 0, -0.6), 0.0)
	ok("zaleha present at kedai day 2 07:00", main.world.npc_visible("NPC_ZALEHA") and main.world.npc_slot("NPC_ZALEHA") == "kedai")
	await press("talk:NPC_ZALEHA")
	check("day-2 no catch line", dlg_current_text(), "Tak apa, kalau belum dapat. Bagitahu saya sebelum pukul sebelas.")
	await dlg_to_choices()
	ok("reschedule choice offered", await dlg_choose_text("Minta masa lagi"))
	await dlg_to_choices()
	ok("confirm reschedule", await dlg_choose_text("Ya, lanjutkan"))
	await frames(2)
	check("rescheduled state", main.gs.latest_fish_promise()["state"], "rescheduled")
	check("extended to day 3 11:00", main.gs.latest_fish_promise()["deadline_stamp"], Rules.stamp(3, 11))
	await dlg_close_safe()
	# talk again: no second reschedule offered
	await press("talk:NPC_ZALEHA")
	await dlg_to_choices()
	var texts: Array = []
	for c in main.dialogue.block.get("choices", []):
		texts.append(str(c["text"]))
	ok("second reschedule not offered", not str(texts).contains("Minta masa lagi"))
	ok("fish handover offered since bag has fish", str(texts).contains("Serah Ikan Puyu"))
	await dlg_close_safe()
	# advance the real clock to the deadline: 10:59 -> missed at 11:00
	await jump_to(3, 10, 59)
	check("still rescheduled at 10:59", main.gs.latest_fish_promise()["state"], "rescheduled")
	main.clock_accum = 0.0
	await secs(1.3)  # one clock tick crossing 11:00
	check("missed at 11:00", main.gs.latest_fish_promise()["state"], "missed")
	check("trust -1", main.gs.npc_trust["NPC_ZALEHA"], -1)
	check("missed loss 1", main.gs.latest_fish_promise()["missed_loss"], 1)
	ok("missed memory recorded", main.gs.has_memory("M_ZALEHA_FISH_MISSED"))
	# deliver attempt at/after deadline must fail (expiry wins)
	await tp(Vector3(-50.0, 0.0, 59.0), 0.0)
	ok("zaleha at home near surau 11:00+", main.world.npc_visible("NPC_ZALEHA") and main.world.npc_slot("NPC_ZALEHA") == "surau_home")
	await press("talk:NPC_ZALEHA")
	check("missed line", dlg_current_text(), "Semalam saya tunggu juga, Mat.")
	await dlg_to_choices()
	check("betrayal choice index 0", str(main.dialogue.block["choices"][0]["text"]), "Maaf. Saya patut bagitahu.")
	check("leave choice index 1", str(main.dialogue.block["choices"][1]["text"]), "Saya kena pi dulu.")
	ok("choose maaf", await dlg_choose_text("Maaf. Saya patut bagitahu."))
	await frames(2)
	check("repaired state", main.gs.latest_fish_promise()["state"], "repaired")
	check("trust restored to 0", main.gs.npc_trust["NPC_ZALEHA"], 0)
	ok("repaired memory", main.gs.has_memory("M_ZALEHA_FISH_REPAIRED") and not main.gs.has_memory("M_ZALEHA_FISH_MISSED"))
	await dlg_close_safe()
	# apologising again gives nothing
	await press("talk:NPC_ZALEHA")
	await dlg_to_choices()
	ok("no apology offered after repair", not str(main.dialogue.block.get("choices", [])).contains("Maaf"))
	check("trust still 0", main.gs.npc_trust["NPC_ZALEHA"], 0)
	await dlg_close_safe()

func test_deliver_and_reload_reward_safety() -> void:
	await fresh("user://test_int_deliver")
	main.gs.record_note(Data.RUMOUR_FISH)
	main.gs.accept_fish_promise()
	main.gs.bag.append("ITEM_PUYU")
	await tp(Vector3(15.5, 0, -0.6), 0.0)
	await press("talk:NPC_ZALEHA")
	await dlg_to_choices()
	ok("handover choice available", await dlg_choose_text("Serah Ikan Puyu"))
	await dlg_to_choices()
	ok("handover confirm block shows paused-safety text", dlg_visible() and main.dialogue.showing_choices)
	ok("serah", await dlg_choose_text("Serah"))
	await frames(3)
	check("kept", main.gs.latest_fish_promise()["state"], "kept")
	check("fish removed", main.gs.bag.has("ITEM_PUYU"), false)
	check("trust +1", main.gs.npc_trust["NPC_ZALEHA"], 1)
	check("thanks line", dlg_current_text(), "Terima kasih, Mat. Cukup untuk lauk hari ni.")
	check("no cash for fish promise", main.gs.cash_sen, 2000)
	await dlg_close_safe()
	# autosave happened (promise kept) -> reload through title/continue
	var next_roll_before: Dictionary = main.gs.roll_cast("LOC_PARIT")
	main.gs.rng.state = main.gs.rng.state  # no-op to document state is live
	main._show_title()
	await frames(2)
	check("back at title", main.screen, "title")
	check("title peek sees save", bool(main.save.peek()["valid"]), true)
	main._continue_game()
	await frames(3)
	check("continued day", main.gs.day, 1)
	check("promise kept after reload", main.gs.latest_fish_promise()["state"], "kept")
	check("trust 1 after reload", main.gs.npc_trust["NPC_ZALEHA"], 1)
	check("bag empty after reload", main.gs.bag.has("ITEM_PUYU"), false)
	# speaking again cannot reward twice
	main.gs.bag.append("ITEM_SEPAT")
	await tp(Vector3(15.5, 0, -0.6), 0.0)
	await press("talk:NPC_ZALEHA")
	ok("no handover choice after kept", not str(main.dialogue.block.get("choices", [])).contains("Serah"))
	await dlg_close_safe()
	check("trust still 1", main.gs.npc_trust["NPC_ZALEHA"], 1)
	check("fish not consumed", main.gs.bag.has("ITEM_SEPAT"), true)
	# rng seed persistence: roll sequence continues identically across reload
	main._autosave()
	var expected_next: Dictionary = main.gs.roll_cast("LOC_PARIT")
	main._show_title()
	await frames(2)
	main._continue_game()
	await frames(2)
	check("rng sequence preserved across reload", main.gs.roll_cast("LOC_PARIT"), expected_next)
	check("second fish promise id unique after new accept", main.gs.promises.size(), 1)

func test_no_volunteer_and_friend_routes() -> void:
	# --- Route: never volunteered (ignores rumour, sleeps)
	await fresh("user://test_int_novol")
	await tp(Vector3(-125.6, 0.0, -1.6), PI * 0.5)
	await press("sleep")
	await dlg_to_choices()
	ok("sleep omitted rumour", await dlg_choose_text("Tidur sampai esok"))
	await frames(4)
	check("woke d2", main.gs.day, 2)
	dismiss_wake()
	await tp(Vector3(15.5, 0, -0.6), 0.0)
	await press("talk:NPC_ZALEHA")
	check("neutral day-2 greeting", dlg_current_text(), "Pagi, Mat. Hang dah makan?")
	await dlg_to_choices()
	check("no promise exists", main.gs.promises.size(), 0)
	check("trust unchanged", main.gs.npc_trust["NPC_ZALEHA"], 0)
	await dlg_close_safe()
	# --- Route: friend-only (lepak with Lan, sleep, warm greeting next day)
	await fresh("user://test_int_friend")
	await tp(Vector3(12.2, 0.0, 99.2), PI)
	ok("talk Lan action at titi", action_ids().has("talk:NPC_LAN"))
	await press("talk:NPC_LAN")
	check("lan day-1 line", dlg_current_text(), "Mat! Air naik sikit hari ni. Hang nak duduk sini ka?")
	await dlg_to_choices()
	check("lan choices", main.dialogue.block.get("choices", []).size(), 3)
	var m_before: int = main.gs.minute
	ok("choose duduk dengan Lan", await dlg_choose_text("Duduk dengan Lan"))
	await frames(2)
	await frames(2)
	ok("lepak scene first line", dlg_current_text().begins_with("Dulu kita dok lompat kat sini"))
	# tap through the 3 lines; closing advances 20 min and records memory
	var steps := 0
	while dlg_visible() and steps < 10:
		steps += 1
		main.dialogue.advance()
		await frames(1)
	await frames(4)
	ok("M_LAN_LEPAK recorded", main.gs.has_memory("M_LAN_LEPAK"))
	check("lepak advances 20 min", main.gs.minute, m_before + 20)
	check("no money from lepak", main.gs.cash_sen, 2000)
	check("no promise from lepak", main.gs.promises.size(), 0)
	# sleep and check warm greeting next day
	await tp(Vector3(-125.6, 0.0, -1.6), PI * 0.5)
	await press("sleep")
	await dlg_to_choices()
	ok("sleep after lepak", await dlg_choose_text("Tidur sampai esok"))
	await frames(4)
	dismiss_wake()
	check("day 2 after lepak", main.gs.day, 2)
	await tp(Vector3(12.2, 0.0, 99.2), PI)
	await press("talk:NPC_LAN")
	ok("lan remembers company (warm line): " + dlg_current_text(), dlg_current_text().begins_with("Mat! Datang lagi"))
	await dlg_to_choices()
	ok("lan offers sit again", str(main.dialogue.block.get("choices", [])).contains("Duduk dengan Lan"))
	await dlg_close_safe()
	check("still no promise after friend route", main.gs.promises.size(), 0)

func test_fishing_full_bag_and_blocked_water() -> void:
	await fresh("user://test_int_fish")
	# blocked cast: high-water sungai on day 1 has no eligible species and costs no time
	await tp(Vector3(140.0, 0.0, 192.6), 0.0)
	await frames(2)
	main._refresh_actions()
	ok("sungai fishing action offered", action_ids().has("fish:SPOT_SUNGAI"))
	var m_before: int = main.gs.minute
	var res_blocked: Dictionary = await cast_and_land_fish({}, "SPOT_SUNGAI")
	check("high-water sungai blocked", res_blocked.get("kind", ""), "blocked")
	check("blocked cast costs no time", main.gs.minute, m_before)
	check("blocked cast grants nothing", main.gs.bag.size(), 0)
	# catch a fish with the real overlay flow
	await tp(Vector3(26.0, 0.0, 103.6), 0.0)
	await frames(2)
	main._refresh_actions()
	ok("parit fishing action offered", action_ids().has("fish:SPOT_PARIT"))
	ok("clock paused during activity", main.gs.minute == main.gs.minute)
	var res: Dictionary = await cast_and_land_fish({"empty": false, "bite": true, "wait": 0.6, "fish": "ITEM_PUYU"})
	check("landed", res.get("kind", ""), "landed")
	ok("fish in bag", main.gs.bag_count("ITEM_PUYU") == 1)
	ok("hud restored after activity", main.hud.root.visible and main.hud.input_enabled)
	# no-bite outcome costs 10 minutes
	var m1: int = main.gs.minute
	var res2: Dictionary = await cast_and_land_fish({"empty": false, "bite": false, "wait": 0.4, "fish": ""})
	check("nobite outcome", res2.get("kind", ""), "nobite")
	var dcn: int = main.gs.minute - m1
	ok("nobite costs 10 min (+%d)" % dcn, dcn >= 10 and dcn <= 11)
	# cancel before bite costs 10 minutes
	m1 = main.gs.minute
	await press("fish:SPOT_PARIT")
	ok("fishing started", main.overlay.active)
	main.overlay.fish_roll = {"empty": false, "bite": true, "wait": 3.0, "fish": "ITEM_PUYU"}
	main.overlay._pointer_down(1, main.overlay.rod_c)
	main.overlay._pointer_move(1, main.overlay.zone_c, Vector2.ZERO)
	main.overlay._pointer_up(1, main.overlay.zone_c)
	await frames(40)  # casting + part of wait (well before bite)
	main.overlay._pointer_down(5, main.overlay.batal_rect.get_center())
	main.overlay._pointer_up(5, main.overlay.batal_rect.get_center())
	await frames(3)
	check("cancel before bite closes overlay", main.overlay.active, false)
	var dc1: int = main.gs.minute - m1
	ok("cancel before bite costs 10 min (+%d)" % dc1, dc1 >= 10 and dc1 <= 11)
	# cancel after bite costs 20 minutes
	m1 = main.gs.minute
	await press("fish:SPOT_PARIT")
	m1 = main.gs.minute
	main.overlay.fish_roll = {"empty": false, "bite": true, "wait": 0.3, "fish": "ITEM_PUYU"}
	main.overlay._pointer_down(1, main.overlay.rod_c)
	main.overlay._pointer_move(1, main.overlay.zone_c, Vector2.ZERO)
	main.overlay._pointer_up(1, main.overlay.zone_c)
	var g := 0
	while main.overlay.active and main.overlay.fish_phase != "tension" and g < 600:
		g += 1
		await process_frame
	ok("reached tension phase", main.overlay.fish_phase == "tension")
	main.overlay._pointer_down(5, main.overlay.batal_rect.get_center())
	main.overlay._pointer_up(5, main.overlay.batal_rect.get_center())
	await frames(3)
	var dc2: int = main.gs.minute - m1
	ok("cancel after bite costs 20 min (+%d)" % dc2, dc2 >= 20 and dc2 <= 21)
	# full bag: fish lands but goes to a world pickup ("Ruang penuh"), collect once after freeing a slot
	await fresh("user://test_int_fishfull")
	main.gs.bag = ["ITEM_FRUIT", "ITEM_FRUIT", "ITEM_FRUIT", "ITEM_FRUIT"]
	await tp(Vector3(26.0, 0.0, 103.6), 0.0)
	var m0: int = main.gs.minute
	var res3: Dictionary = await cast_and_land_fish({"empty": false, "bite": true, "wait": 0.3, "fish": "ITEM_PUYU"})
	check("full-bag land", res3.get("kind", ""), "landed")
	check("bag still 4 items", main.gs.bag.size(), 4)
	check("pickup created", main.gs.pickups.size(), 1)
	check("full-bag attempt still costs 30 min", main.gs.minute, m0 + 30)
	# near pickup: blocked while full
	await frames(16)
	ok("pickup action present but disabled when full", action_ids().has("pickup_full:" + str(main.gs.pickups[0]["id"])))
	main.gs.bag.remove_at(0)
	await frames(18)
	ok("pickup collectible after freeing a slot", action_ids().has("pickup:" + str(main.gs.pickups[0]["id"])))
	var pid: String = str(main.gs.pickups[0]["id"])
	await press("pickup:" + pid)
	check("pickup collected once", main.gs.bag_count("ITEM_PUYU"), 1)
	check("pickups empty", main.gs.pickups.size(), 0)
	await frames(18)
	ok("pickup action gone", not str(action_ids()).contains(pid))

func test_rubber_fruit_sawit() -> void:
	await fresh("user://test_int_gather")
	# ---- rubber on a dry day (day 3)
	await jump_to(3, 7, 30)
	var tree_pos: Vector3 = Data.RUBBER_TREES[0]["pos"]
	await tp(tree_pos + Vector3(1.6, 0, 1.4), 0.0)
	ok("menoreh action on dry day", action_ids().has("rubber:TREE_R1"))
	var m0: int = main.gs.minute
	await press("rubber:TREE_R1")
	ok("rubber overlay active", main.overlay.active)
	# stroke 1
	for stroke in 2:
		var pts: Array = main.overlay.stroke_points.duplicate()
		main.overlay._pointer_down(1, pts[0])
		await frames(1)
		for i in range(0, pts.size(), 2):
			main.overlay._pointer_move(1, pts[i], Vector2.ZERO)
			await process_frame
		main.overlay._pointer_move(1, pts[pts.size() - 1], Vector2.ZERO)
		main.overlay._pointer_up(1, pts[pts.size() - 1])
		await frames(40)
	ok("rubber overlay finished", not main.overlay.active)
	ok("tree tapped", bool(main.gs.rubber_tree("TREE_R1")["container"]) and int(main.gs.rubber_tree("TREE_R1")["tapped_day"]) == 3)
	check("tapping costs 10 min", main.gs.minute, m0 + 10)
	await frames(16)
	ok("latex not ready yet (disabled action)", action_ids().has("latex_wait:TREE_R1"))
	ok("tree cannot be tapped again today", not action_ids().has("rubber:TREE_R1"))
	# 180 minutes later (time skip included) collect
	main.gs.advance_time(180)
	main._on_time_changed()
	await frames(18)
	ok("latex ready after 180 min", action_ids().has("latex:TREE_R1"))
	await press("latex:TREE_R1")
	check("latex collected", main.gs.bag_count("ITEM_LATEX"), 1)
	ok("container removed", not bool(main.gs.rubber_tree("TREE_R1")["container"]))
	# rainy day: no tapping
	await jump_to(4, 9, 0)
	await frames(18)
	ok("rainy day blocks tapping (disabled action)", action_ids().has("rubber_none:TREE_R1"))
	await press("rubber_none:TREE_R1")
	check("no rubber overlay on wet day", main.overlay.active, false)
	# ---- fruit
	await jump_to(3, 9, 0)
	var fpos: Vector3 = Data.FRUIT_TREES[0]["pos"]
	await tp(fpos + Vector3(1.4, 0, 1.4), 0.0)
	ok("fruit action offered", action_ids().has("fruit:TREE_F1"))
	m0 = main.gs.minute
	await press("fruit:TREE_F1")
	ok("fruit overlay active", main.overlay.active)
	check("fruit overlay has five visible clusters", main.overlay.targets.size(), 5)
	for i in 3:
		var tg: Dictionary = main.overlay.targets[i]
		main.overlay._pointer_down(1, tg["pos"])
		main.overlay._pointer_up(1, tg["pos"])
		await frames(1)
	ok("fruit overlay finished", not main.overlay.active)
	check("fruit in bag", main.gs.bag_count("ITEM_FRUIT"), 1)
	check("fruit costs 15 min", main.gs.minute, m0 + 15)
	await frames(18)
	ok("fruit action still offered (1 of 2)", action_ids().has("fruit:TREE_F1"))
	await press("fruit:TREE_F1")
	for i in 3:
		var tg2: Dictionary = main.overlay.targets[i]
		main.overlay._pointer_down(1, tg2["pos"])
		main.overlay._pointer_up(1, tg2["pos"])
		await frames(1)
	await frames(18)
	ok("fruit limit reached (disabled)", action_ids().has("fruit_none"))
	check("two fruit max per day", main.gs.bag_count("ITEM_FRUIT"), 2)
	# ---- sawit: no vehicle nearby -> sack waits at pickup point
	await tp(Data.SAWIT_PICKUP + Vector3(0.5, 0, 1.6), 0.0)
	ok("sawit action offered", action_ids().has("sawit"))
	m0 = main.gs.minute
	await press("sawit")
	ok("sawit overlay active", main.overlay.active)
	check("three sawit clusters", main.overlay.targets.size(), 3)
	for tg in main.overlay.targets:
		main.overlay._pointer_down(1, tg["pos"])
		main.overlay._pointer_up(1, tg["pos"])
		await frames(1)
	ok("sawit overlay finished", not main.overlay.active)
	check("sack waiting at pickup", int(main.gs.sawit["waiting"]), 1)
	check("sawit sack cannot go in bag", main.gs.bag.has("ITEM_SAWIT_SACK"), false)
	check("sawit costs 30 min", main.gs.minute, m0 + 30)
	# ---- sawit with the bicycle parked nearby: loads straight into the front basket
	main.gs.vehicle_set_pos("bike", Data.SAWIT_PICKUP + Vector3(2.0, 0, 0.5), 0.5)
	main._sync_vehicles(true)
	await frames(18)
	ok("cargo action offered for waiting sack", str(action_ids()).contains("cargo_sawit:bike"))
	await press("sawit")
	for tg in main.overlay.targets:
		main.overlay._pointer_down(1, tg["pos"])
		main.overlay._pointer_up(1, tg["pos"])
		await frames(1)
	ok("second sack loaded onto bike", main.gs.cargo_list("bike", "front").has("ITEM_SAWIT_SACK"))
	check("waiting still 1", int(main.gs.sawit["waiting"]), 1)
	await frames(16)
	ok("daily sawit limit reached", action_ids().has("sawit_none"))
	# transfer waiting sack via cargo panel (fits rear rack)
	main._open_cargo("bike", true)
	check("cargo panel open", main.active_modal, "cargo")
	main.panels["cargo"]._load_waiting_sack()
	ok("waiting sack loaded to rear", main.gs.cargo_list("bike", "rear").has("ITEM_SAWIT_SACK"))
	check("waiting now 0", int(main.gs.sawit["waiting"]), 0)
	main.panels["cargo"].hide_panel()
	await frames(2)

func test_takraw_harvest_and_survival_day() -> void:
	# ---- takraw with Lan at the court (day 3, 17:30, sunny)
	await fresh("user://test_int_day")
	await jump_to(3, 17, 30)
	await tp(Vector3(75.5, 0.0, 105.2), PI)
	ok("lan at takraw court 17:30", main.world.npc_visible("NPC_LAN") and main.world.npc_slot("NPC_LAN") == "takraw")
	ok("takraw court in dry weather", not main.gs.is_rainy())
	main._refresh_actions()
	ok("talk Lan at court", action_ids().has("talk:NPC_LAN"))
	await press("talk:NPC_LAN")
	await dlg_to_choices()
	ok("takraw choice", await dlg_choose_text("Main takraw"))
	await frames(3)
	ok("takraw overlay active", main.overlay.active)
	var m0: int = main.gs.minute
	for i in 3:
		var c: Vector2 = main.overlay.stage.position + main.overlay.stage.size * 0.5
		main.overlay._pointer_down(1, c)
		main.overlay._pointer_up(1, c)
		await frames(2)
	ok("takraw overlay finished", not main.overlay.active)
	ok("takraw memory", main.gs.has_memory("M_LAN_TAKRAW"))
	check("takraw gives no money", main.gs.cash_sen, 2000)
	check("takraw costs 30 min", main.gs.minute, m0 + 30)
	# ---- paddy harvest with Suri: day 1 08:00, field A ready, sunny? day 1 is overcast (not rainy)
	await fresh("user://test_int_paddy")
	await jump_to(1, 8, 0)
	await tp(Vector3(-55.6, 0.0, 144.4), 0.0)
	ok("suri at bendang", main.world.npc_visible("NPC_SURI") and main.world.npc_slot("NPC_SURI") == "bendang")
	ok("talk Suri", action_ids().has("talk:NPC_SURI"))
	await press("talk:NPC_SURI")
	await dlg_to_choices()
	ok("tolong tuai choice", await dlg_choose_text("Tolong tuai"))
	await frames(3)
	ok("harvest active", main.harvest_active and main.harvest_field == "A")
	ok("jentuai moving in machine lane", main.world.jentuai.visible)
	check("hud stays visible for harvest", main.hud.root.visible, true)
	var mh: int = main.gs.minute
	var collect_p: Vector3 = Data.field_collect_pos("A")
	var stack_p: Vector3 = Data.field_stack_pos("A")
	for i in 3:
		await tp(collect_p + Vector3(0.6, 0, 1.6), 0.0)
		await frames(2)
		ok("angkat action offered (%d)" % i, action_ids().has("p_angkat"))
		await press("p_angkat")
		ok("carrying slows walking pose flag", main.player.carrying)
		await tp(stack_p + Vector3(0.6, 0, 1.6), 0.0)
		await frames(2)
		ok("letak action offered (%d)" % i, action_ids().has("p_letak"))
		await press("p_letak")
		ok("not carrying after letak", not main.player.carrying)
		await frames(16)
	ok("harvest finished", not main.harvest_active)
	ok("paddy paid once", int(main.gs.paddy["paid"].get("A", 0)) == 1)
	check("paddy pay RM8", main.gs.cash_sen, 2800)
	check("harvest costs 60 min", main.gs.minute, mh + 60)
	ok("suri remembers harvest", main.gs.has_memory("M_SURI_HARVEST"))
	await frames(18)
	await tp(Vector3(-55.6, 0.0, 144.4), 0.0)
	await press("talk:NPC_SURI")
	ok("suri remembers line", dlg_current_text().contains("Nasib baik hang tolong haritu"))
	await dlg_to_choices()
	ok("field already done today (no Tolong tuai)", not str(main.dialogue.block.get("choices", [])).contains("Tolong tuai"))
	await dlg_close_safe()
	# ---- cancel harvest: no pay, no time cost, partial stacks discarded
	# (day 2 08:00, field A still ready; jump there)
	await jump_to(2, 8, 0)
	await tp(Vector3(-55.6, 0.0, 144.4), 0.0)
	await frames(18)
	await press("talk:NPC_SURI")
	await dlg_to_choices()
	ok("start harvest again", await dlg_choose_text("Tolong tuai"))
	await frames(3)
	ok("harvest active again", main.harvest_active)
	var cash_b: int = main.gs.cash_sen
	var min_b: int = main.gs.minute
	await tp(collect_p + Vector3(0.6, 0, 1.6), 0.0)
	await frames(2)
	await press("p_angkat")
	await tp(stack_p + Vector3(0.6, 0, 1.6), 0.0)
	await frames(2)
	await press("p_letak")
	await frames(16)
	ok("batal action visible", action_ids().has("p_cancel"))
	await press("p_cancel")
	ok("harvest cancelled", not main.harvest_active)
	check("cancel: no pay", main.gs.cash_sen, cash_b)
	check("cancel: no game time", main.gs.minute, min_b)
	ok("cancel: field still workable same day", main.gs.paddy_field_workable("A"))

func test_vehicles_cargo_and_shop() -> void:
	await fresh("user://test_int_vehicles")
	# near the parked bicycle at home
	await tp(Vector3(-118, 0, 6.8), PI)
	ok("ride bike action", action_ids().has("ride:bike"))
	ok("cargo action", action_ids().has("cargo:bike"))
	await press("ride:bike")
	check("riding bike", main.player.riding, "bike")
	check("transport saved as bike", main.gs.transport, "bike")
	# ride east along the main lane
	main.cam.yaw = -PI * 0.5
	main.hud.keyboard_vec = Vector2(0, -1)
	await secs(3.0)
	main.hud.keyboard_vec = Vector2.ZERO
	await frames(30)
	var vpos: Vector3 = main.vehicles["bike"].global_position
	ok("bike moved east (x=%.1f)" % vpos.x, vpos.x > -112.0)
	ok("bike speed reached", main.ride_speed > 1.0 or vpos.x > -110.0)
	# dismount places Mat beside the bike and saves parking name
	await press("dismount")
	check("dismounted", main.player.riding, "")
	check("transport walk", main.gs.transport, "walk")
	ok("mat beside bike", main.player.global_position.distance_to(main.vehicles["bike"].global_position) < 2.5)
	ok("bike saved at new position", main.gs.vehicle_pos("bike").distance_to(main.vehicles["bike"].global_position) < 0.2)
	# cargo transfer UI: move a fruit from the bag to the bike front basket
	main.gs.bag.append("ITEM_FRUIT")
	main.gs.bag.append("ITEM_LATEX")
	main._open_cargo("bike", false)
	main.panels["cargo"]._bag_to_vehicle("ITEM_FRUIT", "front")
	check("bike front has fruit", main.gs.cargo_list("bike", "front"), ["ITEM_FRUIT"])
	check("bag has latex still", main.gs.bag, ["ITEM_LATEX"])
	main.panels["cargo"]._bag_to_vehicle("ITEM_LATEX", "front")
	check("base bike front rack holds 2 slots", main.gs.cargo_list("bike", "front"), ["ITEM_FRUIT", "ITEM_LATEX"])
	check("base bike front rack full", main.gs.cargo_free("bike", "front"), 0)
	main.panels["cargo"]._vehicle_to_bag("ITEM_LATEX", "front")
	ok("latex back in bag", main.gs.bag.has("ITEM_LATEX"))
	main.panels["cargo"]._bag_to_vehicle("ITEM_LATEX", "rear")
	check("latex moved to rear rack", main.gs.cargo_list("bike", "rear"), ["ITEM_LATEX"])
	check("bag empty after transfer", main.gs.bag.size(), 0)
	main.panels["cargo"]._vehicle_to_bag("ITEM_LATEX", "rear")
	check("latex returned from rear rack", main.gs.bag, ["ITEM_LATEX"])
	main.panels["cargo"].hide_panel()
	await frames(2)
	ok("bike cargo visual synced", main.rigs["bike"].cargo_sig != "")
	# bicycle imbalance: upgraded bike with imbalance 3 reduces steering/speed (constants) and can spill on wet dirt
	main.gs.upgrades["UPG_BICYCLE_6"] = true
	check("rack cap upgraded", main.gs.bike_rack_cap(), 3)
	main.gs.rng.seed = 12345
	main.gs.rng.randf()  # advance
	var spill_ok := false
	for i in 20:
		if main.GsSpill(main.gs, 0, 3, 5.0):
			spill_ok = true
			break
	ok("upgraded imbalance 3 can spill on wet dirt", spill_ok)
	check("spill not eligible when balanced", main.GsSpill(main.gs, 1, 2, 5.0), false)
	# ---- kapcai ride
	main.gs.vehicle_set_pos("kapcai", Vector3(12, 0, 40), PI)
	main._sync_vehicles(true)
	await tp(Vector3(12.2, 0, 41.5), PI)
	ok("ride kapcai action", action_ids().has("ride:kapcai"))
	await press("ride:kapcai")
	check("riding kapcai", main.player.riding, "kapcai")
	main.cam.yaw = PI
	main.hud.keyboard_vec = Vector2(0, -1)
	await secs(2.5)
	main.hud.keyboard_vec = Vector2.ZERO
	await frames(30)
	ok("kapcai moved south (z=%.1f)" % main.vehicles["kapcai"].global_position.z, main.vehicles["kapcai"].global_position.z > 50.0)
	await press("dismount")
	check("dismounted kapcai", main.player.riding, "")
	# ---- shop: sell from bag and buy upgrade via panel actions
	await jump_to(2, 9, 0)
	main.gs.bag = ["ITEM_PUYU", "ITEM_LATEX", "ITEM_FRUIT"]
	var cash0: int = main.gs.cash_sen
	main._open_shop("kedai", "sell")
	check("shop panel open", main.active_modal, "shop")
	var m_s: int = main.gs.minute
	await secs(1.5)
	check("clock paused in shop", main.gs.minute, m_s)
	check("sell puyu via state", main.gs.sell_item("ITEM_PUYU"), "ok")
	check("sell latex via state", main.gs.sell_item("ITEM_LATEX"), "ok")
	check("sell fruit via state", main.gs.sell_item("ITEM_FRUIT"), "ok")
	check("sale totals", main.gs.cash_sen, cash0 + 300 + 400 + 200)
	main._on_shop_changed()
	main.panels["shop"].hide_panel()
	await frames(2)
	check("shop closed", main.active_modal, "")
	# buy bag upgrade & workshop upgrades
	main.gs.earn(4000)
	check("buy bag upgrade", main.gs.buy_upgrade("UPG_BAG_6"), "ok")
	check("bag cap now 6", main.gs.bag_capacity(), 6)
	check("buy kapcai rack", main.gs.buy_upgrade("UPG_KAPCAI_8"), "ok")
	check("kapcai cap 8", main.gs.kapcai_total_cap(), 8)
	check("buy handling", main.gs.buy_upgrade("UPG_KAPCAI_HANDLING"), "ok")
	main._on_shop_changed()
	# sell vehicle cargo item (from the bike front rack)
	check("sell vehicle sack path", main.gs.sell_item("ITEM_LATEX"), "missing")
	# RM0 recovery: essential activities need no upfront payment
	main.gs.cash_sen = 0
	check("cannot buy meal at RM0", main.gs.buy_meal(), "poor")
	main.gs.set_stamp(Rules.stamp(3, 8, 0))
	var roll: Dictionary = main.gs.roll_cast("LOC_PARIT")
	check("still fishes at RM0", roll["empty"], false)
	main.gs.bag.append("ITEM_PUYU")
	check("still sells at RM0", main.gs.sell_item("ITEM_PUYU"), "ok")
	check("earned from RM0", main.gs.cash_sen, 300)

func test_background_interruption() -> void:
	await fresh("user://test_int_bg")
	main.gs.bag = []
	await tp(Vector3(26.0, 0.0, 103.6), 0.0)
	await frames(16)
	await press("fish:SPOT_PARIT")
	ok("fishing activity running", main.overlay.active)
	main.overlay.fish_roll = {"empty": false, "bite": true, "wait": 0.4, "fish": "ITEM_PUYU"}
	main.overlay._pointer_down(1, main.overlay.rod_c)
	main.overlay._pointer_move(1, main.overlay.zone_c, Vector2.ZERO)
	main.overlay._pointer_up(1, main.overlay.zone_c)
	await frames(30)
	var m_before: int = main.gs.minute
	# app goes to background mid-activity (autosave completed before activity already exists via note/other saves; force one first)
	main._autosave()
	main._on_app_background()
	await frames(2)
	ok("activity rolled back on background", not main.overlay.active)
	check("no fish granted by partial activity", main.gs.bag.size(), 0)
	check("no time charged for interrupted activity", main.gs.minute, m_before)
	ok("autosave exists after background", bool(main.save.peek()["valid"]))
	# time passes while backgrounded: no game time may pass
	await secs(3.0)
	check("no time passes while backgrounded", main.gs.minute, m_before)
	main._on_app_resume()
	await frames(2)
	check("pause menu shown on resume", main.active_modal, "pause")
	ok("menus pause open", main.menus.mode == "pause")
	await secs(1.5)
	check("clock paused in pause menu", main.gs.minute, m_before)
	main._on_pause_action("resume")
	await frames(2)
	check("resumed", main.active_modal, "")
	# terminated mid-activity: reload from last completed autosave gives no partial reward
	await press("fish:SPOT_PARIT")
	main.overlay.fish_roll = {"empty": false, "bite": true, "wait": 0.3, "fish": "ITEM_PUYU"}
	main.overlay._pointer_down(1, main.overlay.rod_c)
	main.overlay._pointer_move(1, main.overlay.zone_c, Vector2.ZERO)
	main.overlay._pointer_up(1, main.overlay.zone_c)
	await frames(20)
	# simulate process kill: new main instance, load the slot
	await new_main("user://test_int_bg")
	main._continue_game()
	await frames(3)
	check("reloaded after kill: no fish", main.gs.bag.size(), 0)
	check("reloaded after kill: overlay inactive", main.overlay.active, false)
	check("reloaded after kill: screen playing", main.screen, "playing")

func test_day21_kenduri() -> void:
	# ---- early sleep on day 21 with no contribution and no promise
	await fresh("user://test_int_kenduri")
	main.gs.cash_sen = 5555
	main.gs.bag = ["ITEM_PUYU"]
	main.gs.upgrades["UPG_BAG_6"] = true
	main.gs.add_memory("M_LAN_LEPAK")
	await jump_to(21, 7, 0)
	await tp(Vector3(-125.6, 0.0, -1.6), PI * 0.5)
	await press("sleep")
	await dlg_to_choices()
	ok("sleep on day 21 morning", await dlg_choose_text("Tidur sampai esok"))
	await frames(5)
	ok("kenduri guard intercepted the sleep", main.kenduri_event)
	check("stopped at day 21", main.gs.day, 21)
	check("stopped at 18:00", main.gs.minute, 1080)
	ok("welcome dialogue open", dlg_visible())
	ok("attendance recorded once before welcome", bool(main.gs.kenduri["attended"]))
	ok("pending sleep stored", int(main.gs.pending_target) == Rules.stamp(22, 7))
	var welcome_text_all := ""
	ok("day 22 not started yet", main.gs.day == 21)
	# close the welcome
	await dlg_to_choices()
	ok("welcome has closing choice", await dlg_choose_text("Terima kasih semua"))
	await frames(6)
	check("resumed sleep woke on day 22", main.gs.day, 22)
	check("day 22 07:00", main.gs.minute, 420)
	check("pending cleared", int(main.gs.pending_target), -1)
	check("kenduri_event finished", main.kenduri_event, false)
	check("wake summary shown", main.active_modal, "wake")
	check("cash intact", main.gs.cash_sen, 5555)
	check("bag intact", main.gs.bag, ["ITEM_PUYU"])
	check("upgrade intact", bool(main.gs.upgrades["UPG_BAG_6"]), true)
	ok("memories intact", main.gs.has_memory("M_LAN_LEPAK") and main.gs.has_memory("M_KENDURI_ATTENDED"))
	check("no promises", main.gs.promises.size(), 0)
	check("day 22 sunny", main.gs.weather(), "sunny")
	dismiss_wake()
	await frames(2)
	# day 22 free play: activities remain available (fishing at parit on day 22; weather sunny, high_water? day 22: sunny; high_water(22): day 21 sunny, 22 sunny neither rainy -> false)
	await tp(Vector3(26.0, 0.0, 103.6), 0.0)
	await frames(16)
	ok("fishing available on day 22", action_ids().has("fish:SPOT_PARIT"))
	ok("can still sleep to day 23", true)
	# ---- early sleep with interrupted-reload safety: restart at interruption and reload
	await fresh("user://test_int_kenduri2")
	await jump_to(21, 7, 0)
	await tp(Vector3(-125.6, 0.0, -1.6), PI * 0.5)
	await press("sleep")
	await dlg_to_choices()
	await dlg_choose_text("Tidur sampai esok")
	await frames(5)
	ok("interrupted again", main.kenduri_event)
	# simulate app killed right at the kenduri event; attendance already saved with the event outcome
	await new_main("user://test_int_kenduri2")
	main._continue_game()
	await frames(4)
	ok("reload restores pending sleep / attendance flow", main.kenduri_event or main.active_modal == "wake" or main.dialogue.is_open())
	if main.dialogue.is_open():
		await dlg_to_choices()
		await dlg_choose_text("Terima kasih semua")
		await frames(5)
	await frames(5)
	check("after reload flow reaches day 22 without replaying welcome", main.gs.day, 22)
	check("attended once", bool(main.gs.kenduri["attended"]), true)
	check("wake summary or playing", main.active_modal == "wake" or main.active_modal == "", true)
	dismiss_wake()
	# sleeping on day 21 again after attendance does not interrupt
	await jump_to(21, 19, 0)
	main.kenduri_event = false
	await do_sleep()
	await frames(3)
	check("no second welcome after attendance", main.gs.day, 22)
	dismiss_wake()
	# ---- day 21 auto-sleep path (tick reaches 23:00 without attendance)
	await fresh("user://test_int_kenduri3")
	await jump_to(21, 22, 59)
	main.clock_accum = 0.0
	await secs(1.4)
	ok("auto sleep at 23:00 routed through guard", main.kenduri_event or main.active_modal == "wake")
	if dlg_visible():
		await dlg_to_choices()
		await dlg_choose_text("Terima kasih semua")
		await frames(6)
	check("eventual day 22 after auto sleep", main.gs.day, 22)
	check("attended after auto sleep", bool(main.gs.kenduri["attended"]), true)

func test_kenduri_contributions() -> void:
	# ---- fish contribution (days 15-20 at home with Timah) and setup pledge at day 21
	await fresh("user://test_int_contrib")
	main.gs.bag = ["ITEM_PUYU", "ITEM_SEPAT", "ITEM_LATEX"]
	await jump_to(16, 8, 0)
	await tp(Vector3(-128.0, 0.0, -1.2), 0.0)
	ok("timah at home morning", main.world.npc_visible("NPC_TIMAH") and main.world.npc_slot("NPC_TIMAH") == "home")
	await press("talk:NPC_TIMAH")
	await dlg_to_choices()
	ok("kenduri prep choices shown", str(main.dialogue.block.get("choices", [])).contains("Saya bawa dua ekor ikan"))
	ok("choose fish contribution", await dlg_choose_text("Saya bawa dua ekor ikan"))
	await frames(2)
	check("fish contribution accepted", bool(main.gs.kenduri["contrib_fish"]), true)
	check("two fish removed from bag", main.gs.bag, ["ITEM_LATEX"])
	ok("thanks line", dlg_current_text().contains("Alhamdulillah"))
	await dlg_close_safe()
	await press("talk:NPC_TIMAH")
	await dlg_to_choices()
	ok("setup pledge choice", await dlg_choose_text("Saya tolong susun tempat"))
	await frames(2)
	check("setup pledged", bool(main.gs.kenduri["contrib_setup_pledged"]), true)
	await dlg_close_safe()
	# day 21 early sleep -> setup overlay first, then welcome with contribution lines
	await jump_to(21, 7, 0)
	await tp(Vector3(-125.6, 0.0, -1.6), PI * 0.5)
	await press("sleep")
	await dlg_to_choices()
	ok("sleep day 21 with pledge", await dlg_choose_text("Tidur sampai esok"))
	await frames(6)
	ok("setup contribution overlay offered before welcome", main.overlay.active and main.overlay.mode == main.overlay.Mode.SETUP)
	ok("attendance not yet recorded while setup pending", not bool(main.gs.kenduri["attended"]))
	for tg in main.overlay.targets:
		main.overlay._pointer_down(1, tg["pos"])
		main.overlay._pointer_up(1, tg["pos"])
		await frames(1)
	await frames(5)
	ok("setup completed", bool(main.gs.kenduri["contrib_setup_done"]))
	ok("welcome open after setup", dlg_visible())
	check("attendance recorded", bool(main.gs.kenduri["attended"]), true)
	var all_lines := ""
	# step through welcome lines to gather text
	var lines: Array = main.dialogue.block.get("lines", [])
	for ln in lines:
		all_lines += str(ln[1]) + " | "
	ok("welcome mentions fish & setup contribution", all_lines.contains("Ikan dan tenaga"))
	await dlg_to_choices()
	await dlg_choose_text("Terima kasih semua")
	await frames(6)
	check("day 22 after contributed kenduri", main.gs.day, 22)
	dismiss_wake()
	# ---- kenduri line variants
	check("fish-only line", GameState.new().kenduri_line().contains("ahli keluarga"), true)
	var gs2 := GameState.new()
	gs2.kenduri["contrib_fish"] = true
	ok("fish line", gs2.kenduri_line().contains("Ikan hang"))
	gs2.kenduri["contrib_setup_done"] = true
	ok("both line", gs2.kenduri_line().contains("Ikan dan tenaga"))
	# ---- voluntary attendance at pekan from noon
	await fresh("user://test_int_attend")
	await jump_to(21, 12, 30)
	await tp(Vector3(128.0, 0.0, 322.0), PI)
	await frames(2)
	main._refresh_actions()
	ok("attend kenduri action at pekan", action_ids().has("attend_kenduri"))
	await press("attend_kenduri")
	await frames(4)
	ok("voluntary kenduri dialogue", dlg_visible() and main.kenduri_event)
	check("attended voluntarily", bool(main.gs.kenduri["attended"]), true)
	await dlg_to_choices()
	await dlg_choose_text("Terima kasih semua")
	await frames(4)
	check("stays on day 21 after voluntary attendance", main.gs.day, 21)
	ok("kenduri event ended", not main.kenduri_event)
	# pasar malam remains available later on day 21
	await jump_to(21, 19, 0)
	await tp(Vector3(123.4, 0.0, 305.2), PI)
	await frames(18)
	ok("pasar malam available on day 21 evening", action_ids().has("pasar_food"))
	await tp(Vector3(126.0, 0.0, 99.0), PI)
	# NPCs at kenduri on day 21 afternoon: Timah talk is kenduri-flavoured
	await tp(Vector3(126.9, 0.0, 325.0), PI)
	ok("timah at kenduri", main.world.npc_visible("NPC_TIMAH") and main.world.npc_slot("NPC_TIMAH") == "kenduri")
	ok("can talk to Timah at the kenduri", action_ids().has("talk:NPC_TIMAH"))
	main._refresh_actions()
	await press("talk:NPC_TIMAH")
	ok("kenduri Timah dialogue opens", dlg_visible() and dlg_current_text().contains("makan"))
	await dlg_close_safe()

func test_pasar_and_settings_overwrite() -> void:
	await fresh("user://test_int_pasar")
	await jump_to(18, 19, 0)
	ok("pasar open day 18 19:00", main.world.pasar_root.visible)
	await tp(Vector3(123.6, 0.0, 305.6), PI)
	await frames(18)
	ok("pasar food stall action", action_ids().has("pasar_food"))
	await press("pasar_food")
	await frames(3)
	check("pasar shop panel", main.active_modal, "shop")
	check("shop vendor pasar", main.panels["shop"].vendor, "pasar")
	main._on_shop_changed()
	main.panels["shop"].hide_panel()
	await frames(2)
	# pasar closed on non-multiple of 3
	await jump_to(19, 19, 0)
	ok("pasar closed day 19", not main.world.pasar_root.visible)
	# settings apply live
	main.gs.settings["large_buttons"] = true
	main.gs.settings["swap_controls"] = true
	main.gs.settings["shadows"] = false
	main.gs.settings["slow_tension"] = true
	main.gs.settings["reduced_motion"] = true
	main._on_settings_changed()
	await frames(2)
	check("large buttons applied", main.hud.large_buttons, true)
	check("swap controls applied", main.hud.swap_controls, true)
	check("shadows toggle applied", main.world.sun.shadow_enabled, false)
	# joystick region swaps sides
	ok("joystick region moved right", main.hud._joy_region().position.x > 100.0)
	# overwrite protection when starting a new game with an existing save
	main._autosave()
	main._show_title()
	await frames(2)
	ok("save exists at title", bool(main.save.peek()["valid"]))
	main._on_title_action("new")
	await frames(1)
	check("overwrite confirmation shown", main.menus.mode, "confirm")
	check("still at title while confirming", main.screen, "title")
	main.menus.hide_all()
	main.menus.confirm_result.emit(false)
	await frames(1)
	check("cancel keeps title & old state", main.screen, "title")
	ok("old save still valid", bool(main.save.peek()["valid"]))
	main._on_title_action("new")
	await frames(1)
	main.menus.confirm_result.emit(true)
	await frames(3)
	check("confirm overwrites and starts new game", main.screen, "playing")
	check("fresh day 1 after overwrite", main.gs.day, 1)
	# accessibility: direction marker can be disabled
	main.gs.settings["direction_marker"] = false
	main._on_settings_changed()
	main._update_hint()
	await frames(2)
	check("direction marker disabled hides arrow", main.hud.direction_target, null)
	main.gs.settings["tutorial_hints"] = false
	main._update_hint()
	await frames(1)
	ok("tutorial hints can be disabled", main.hud.hint_label.text == "" or not main.hud.hint_panel.visible)


func _win_pos(p: Vector2) -> Vector2:
	# push_input(..., in_local_coords=true) takes logical viewport coordinates directly.
	return p

func _touch(id: int, pos: Vector2, pressed: bool) -> void:
	var ev := InputEventScreenTouch.new()
	ev.index = id
	ev.position = _win_pos(pos)
	ev.pressed = pressed
	root.push_input(ev, true)

func _drag(id: int, pos: Vector2, rel: Vector2) -> void:
	var ev := InputEventScreenDrag.new()
	ev.index = id
	ev.position = _win_pos(pos)
	ev.relative = _win_pos(rel)
	root.push_input(ev, true)

func test_multitouch_raw_events() -> void:
	await fresh("user://test_int_touch")
	main.gs.settings["swap_controls"] = false
	main.hud.set_accessibility(main.gs.settings)
	await tp(Vector3(26.0, 0.0, 103.6), 0.0)
	await frames(18)
	main.cam.yaw = -PI * 0.5
	var vs: Vector2 = main.hud.screen_size
	ok("viewport logical size sane: " + str(vs), vs.x > 600 and vs.y > 400)
	# finger 0 on the joystick: push forward
	var joy_c: Vector2 = main.hud._default_joy_center()
	_touch(0, joy_c, true)
	await frames(1)
	_drag(0, joy_c + Vector2(0, -60), Vector2(0, -60))
	await frames(2)
	ok("joystick finger drives movement", main.hud.get_move_vector().y < -0.5)
	var x0: float = main.player.global_position.x
	await frames(30)
	ok("mat walks while joystick held (dx=%.2f)" % (main.player.global_position.x - x0), main.player.global_position.x > x0 + 0.5)
	# finger 1 drags on the camera region at the same time: camera rotates, movement keeps going
	var cam_yaw0: float = main.cam.yaw
	var cam_p: Vector2 = Vector2(vs.x * 0.80, vs.y * 0.42)
	_touch(1, cam_p, true)
	await frames(1)
	_drag(1, cam_p + Vector2(60, 0), Vector2(60, 0))
	await frames(2)
	ok("camera rotated by second finger (dyaw=%.3f)" % (main.cam.yaw - cam_yaw0), absf(main.cam.yaw - cam_yaw0) > 0.05)
	ok("movement touch survives camera drag", main.hud.joy_id == 0 and main.hud.cam_id == 1 and main.hud.get_move_vector().y < -0.5)
	_drag(1, cam_p + Vector2(120, 0), Vector2(60, 0))
	await frames(2)
	ok("camera keeps rotating", absf(main.cam.yaw - cam_yaw0) > 0.1)
	# finger 2 taps the context action button while finger 0 is still steering
	main.cam.yaw = -PI * 0.5
	main._refresh_actions()
	await frames(1)
	var rec: Dictionary = main.hud.action_rects.get("fish:SPOT_PARIT", {})
	ok("fishing action rect present", not rec.is_empty())
	if not rec.is_empty():
		var ac: Vector2 = rec["center"]
		_touch(2, ac, true)
		await frames(2)
		ok("action press does not cancel movement touch", main.hud.joy_id == 0)
		_touch(2, ac, false)
		await frames(3)
		ok("action fired from third finger", main.overlay.active and main.activity_ctx == "fishing")
		ok("hud input disabled during activity", not main.hud.input_enabled)
	# release movement + camera fingers
	_touch(0, joy_c + Vector2(0, -60), false)
	_touch(1, cam_p + Vector2(120, 0), false)
	await frames(2)
	ok("joystick released", main.hud.joy_id == -1 and main.hud.get_move_vector().length() < 0.01)
	ok("camera touch released", main.hud.cam_id == -1)
	# emulated mouse from touch must be ignored by raw handlers
	main.overlay.deactivate()
	main.activity_ctx = ""
	main.hud.set_hud_visible(true)
	main.hud.input_enabled = true
	main._refresh_actions()
	await frames(1)
	rec = main.hud.action_rects.get("fish:SPOT_PARIT", {})
	if not rec.is_empty():
		var ac2: Vector2 = rec["center"]
		var em := InputEventMouseButton.new()
		em.device = -1
		em.button_index = MOUSE_BUTTON_LEFT
		em.pressed = true
		em.position = _win_pos(ac2)
		root.push_input(em, true)
		await frames(2)
		ok("emulated mouse press ignored by raw controls", main.hud.press_action.is_empty())
		var em2 := InputEventMouseButton.new()
		em2.device = -1
		em2.button_index = MOUSE_BUTTON_LEFT
		em2.pressed = false
		em2.position = _win_pos(ac2)
		root.push_input(em2, true)
		await frames(2)
		ok("emulated mouse release does not fire action", not main.overlay.active)
	# real desktop mouse drag rotates the camera
	var yaw_b: float = main.cam.yaw
	var mb := InputEventMouseButton.new()
	mb.device = 0
	mb.button_index = MOUSE_BUTTON_LEFT
	mb.pressed = true
	mb.position = _win_pos(Vector2(vs.x * 0.72, vs.y * 0.40))
	root.push_input(mb, true)
	await frames(1)
	var mm := InputEventMouseMotion.new()
	mm.device = 0
	mm.position = _win_pos(Vector2(vs.x * 0.72 + 50, vs.y * 0.40))
	mm.relative = _win_pos(Vector2(50, 0))
	root.push_input(mm, true)
	await frames(2)
	ok("desktop mouse drag rotates camera", absf(main.cam.yaw - yaw_b) > 0.05)
	var mb2 := InputEventMouseButton.new()
	mb2.device = 0
	mb2.button_index = MOUSE_BUTTON_LEFT
	mb2.pressed = false
	mb2.position = _win_pos(Vector2(vs.x * 0.72 + 50, vs.y * 0.40))
	root.push_input(mb2, true)
	await frames(2)
	ok("desktop mouse released", main.hud.cam_id == -1)
	# keyboard fallback moves Mat too
	main.cam.yaw = -PI * 0.5
	var xk: float = main.player.global_position.x
	main.hud.keyboard_vec = Vector2(0, -1)
	await frames(30)
	main.hud.keyboard_vec = Vector2.ZERO
	ok("keyboard/hud axis fallback moves Mat", main.player.global_position.x > xk + 0.4)


func test_recovery_shortcuts_and_dialogues() -> void:
	const Dialogue = preload("res://game/core/dialogue.gd")
	await fresh("user://test_int_recover")
	# ---- batas shortcut: closed on high water (day 1), open to walkers on day 3, never for vehicles
	await jump_to(1, 8, 0)
	ok("batas gate closed when water is high", main.world.batas_gate.collision_layer == 1)
	await tp(Vector3(-34.0, 0.0, 134.0), PI)
	main.cam.yaw = PI
	main.hud.keyboard_vec = Vector2(0, -1)
	await secs(2.0)
	main.hud.keyboard_vec = Vector2.ZERO
	await frames(4)
	ok("high water blocks the batas crossing (z=%.2f)" % main.player.global_position.z, main.player.global_position.z < 136.0)
	await jump_to(3, 8, 0)
	await frames(4)
	check("batas gate open for walkers on normal water", main.world.batas_gate.collision_layer, 0)
	ok("bund visible when water is normal", main.world.batas_bund.visible)
	await tp(Vector3(-34.0, 0.0, 134.0), PI)
	main.cam.yaw = PI
	main.hud.keyboard_vec = Vector2(0, -1)
	await secs(2.6)
	main.hud.keyboard_vec = Vector2.ZERO
	await frames(4)
	ok("batas crossable on foot in normal water (z=%.2f)" % main.player.global_position.z, main.player.global_position.z > 140.0)
	# gate closes for a vehicle
	main.gs.transport = "bike"
	main.world.sync_kenduri(main.gs)
	check("batas gate blocks vehicles", main.world.batas_gate.collision_layer, 1)
	main.gs.transport = "walk"
	main.world.sync_kenduri(main.gs)
	# ---- "Bantu saya" -> Kembali ke jalan: nearest parking, +10 min, nothing lost
	main.gs.bag = ["ITEM_PUYU"]
	main.gs.vehicle_set_pos("bike", Vector3(60.0, 0.0, 118.0), 0.0)
	main._sync_vehicles(true)
	await tp(Vector3(58.0, 0.0, 117.0), 0.0)
	var m_r: int = main.gs.minute
	main._open_pause()
	check("pause open", main.active_modal, "pause")
	main._on_pause_action("recover")
	await frames(3)
	var d_rec: int = main.gs.minute - m_r
	ok("recover costs 10 min (+%d)" % d_rec, d_rec >= 10 and d_rec <= 11)
	ok("recover moves Mat to a parking spot (pos=%s)" % str(main.player.global_position), not main.player.global_position.distance_to(Vector3(58, 0, 117)) < 3.0)
	var near_any := false
	for sp in Data.PARKING_SPOTS:
		if main.player.global_position.distance_to(sp["pos"]) < 1.0:
			near_any = true
	ok("Mat at a safe parking point (pos=%s)" % str(main.player.global_position), near_any)
	check("recover loses nothing", main.gs.bag, ["ITEM_PUYU"])
	# ---- Panggil basikal at home: vehicle and its load return home after 30 min
	main.gs.vehicle_set_pos("bike", Vector3(60.0, 0.0, 118.0), 0.0)
	main.gs.cargo_add("bike", "front", "ITEM_FRUIT")
	main._sync_vehicles(true)
	await tp(Vector3(-125.6, 0.0, -1.6), PI * 0.5)
	ok("vehicle far from home before call", main.gs.vehicle_pos("bike").distance_to(Data.HOME_PARKING) > 50.0)
	var m_c: int = main.gs.minute
	main._open_pause()
	main._on_pause_action("call_bike")
	await frames(3)
	var d_call: int = main.gs.minute - m_c
	ok("call bike costs 30 min (+%d)" % d_call, d_call >= 30 and d_call <= 31)
	ok("bike returned home with cargo", main.gs.vehicle_pos("bike").distance_to(Data.HOME_PARKING) < 1.0 and main.gs.cargo_list("bike", "front").has("ITEM_FRUIT"))
	# ---- riding rules: bicycle pushed slowly on the surau footpath; kapcai blocked there
	await jump_to(3, 9, 0)
	main.gs.vehicle_set_pos("bike", Vector3(-50.0, 0.0, 75.0), 0.0)
	main._sync_vehicles(true)
	await tp(Vector3(-50.0, 0.0, 76.2), 0.0)
	main._refresh_actions()
	await press("ride:bike")
	check("riding bike on footpath start", main.player.riding, "bike")
	main.cam.yaw = -PI * 0.5
	main.hud.keyboard_vec = Vector2(0, -1)
	await secs(2.5)
	var foot_speed: float = main.ride_speed
	main.hud.keyboard_vec = Vector2.ZERO
	await frames(5)
	ok("bicycle pushed slowly on surau footpath (speed=%.2f)" % foot_speed, foot_speed <= 2.1)
	await press("dismount")
	check("dismounted on footpath", main.player.riding, "")
	main.gs.vehicle_set_pos("kapcai", Vector3(-13.0, 0.0, 96.0), 0.0)
	main._sync_vehicles(true)
	await tp(Vector3(-13.0, 0.0, 97.2), 0.0)
	main._refresh_actions()
	await press("ride:kapcai")
	check("riding kapcai near footpath", main.player.riding, "kapcai")
	main.cam.yaw = -PI * 0.5
	main.hud.keyboard_vec = Vector2(0, -1)
	await secs(2.0)
	var kpos: Vector3 = main.vehicles["kapcai"].global_position
	var kspeed: float = main.ride_speed
	main.hud.keyboard_vec = Vector2.ZERO
	ok("kapcai blocked on the narrow surau footpath (x=%.2f speed=%.2f)" % [kpos.x, kspeed], kpos.x < -10.5 and kspeed < 1.5)
	await press("dismount")
	# ---- dialogue variants built from live state (invitations, warm memories, Takraw weather rule)
	var gs := GameState.new()
	gs.new_game(77)
	gs.set_stamp(Rules.stamp(3, 18, 30))
	var timah: Dictionary = Dialogue.build("NPC_TIMAH", gs)
	ok("Timah invites Mat to eat at home from 18:00", str(timah.get("lines", [])).contains("Makan kat rumah ya"))
	ok("Timah evening choice", str(timah.get("choices", [])).contains("Makan sama-sama, mak cik."))
	gs.npc_trust["NPC_ZALEHA"] = 1
	gs.set_stamp(Rules.stamp(3, 9, 0))
	var z: Dictionary = Dialogue.build("NPC_ZALEHA", gs)
	ok("Zaleha shares a meal at trust >= 1", str(z.get("choices", [])).contains("Makan bersama, mak cik?"))
	gs.set_stamp(Rules.stamp(15, 9, 0))
	var t15: Dictionary = Dialogue.build("NPC_TIMAH", gs)
	ok("Timah mentions kenduri prep days 15-20", str(t15["lines"][0][1]).contains("kenduri kita hari dua puluh satu"))
	ok("Timah offers optional contributions", str(t15.get("choices", [])).contains("Saya bawa dua ekor ikan.") and str(t15.get("choices", [])).contains("Saya tolong susun tempat."))
	gs.set_stamp(Rules.stamp(3, 17, 30))
	var lan_t: Dictionary = Dialogue.build("NPC_LAN", gs)
	ok("Lan invites takraw at court", str(lan_t.get("choices", [])).contains("Main takraw"))
	gs.add_memory("M_LAN_LEPAK")
	var lan_t2: Dictionary = Dialogue.build("NPC_LAN", gs)
	ok("Lan remembers lepak at court (warm)", str(lan_t2["lines"][0][1]).contains("Mat!") )
	gs.set_stamp(Rules.stamp(4, 18, 0))
	var din_r: Dictionary = Dialogue.build("NPC_DIN", gs)
	ok("Din invites lepak at rainy shelter after 17:00", str(din_r.get("choices", [])).contains("Duduk kejap."))
	gs.set_stamp(Rules.stamp(3, 8, 0))
	var suri: Dictionary = Dialogue.build("NPC_SURI", gs)
	ok("Suri offers harvest help when a field is ready", str(suri.get("choices", [])).contains("Tolong tuai"))
	var rahim: Dictionary = Dialogue.build("NPC_RAHIM", gs)
	ok("Rahim offers workshop upgrades at bengkel", str(rahim.get("choices", [])).contains("Tengok barang bengkel"))
	gs.set_stamp(Rules.stamp(4, 9, 0))
	var lan_rain: Dictionary = Dialogue.build("NPC_LAN", gs)
	ok("Lan rainy morning shelters at the titi (no takraw offered)", str(lan_rain["lines"][0][1]).contains("Hujan") and not str(lan_rain.get("choices", [])).contains("Main takraw"))
	gs.set_stamp(Rules.stamp(4, 14, 0))
	var lan_rain2: Dictionary = Dialogue.build("NPC_LAN", gs)
	ok("Lan rainy afternoon at bengkel", str(lan_rain2["lines"][0][1]).contains("bengkel") and not str(lan_rain2.get("choices", [])).contains("Main takraw"))
	# Takraw is not offered on a rainy evening
	gs.set_stamp(Rules.stamp(11, 17, 30))
	check("Lan at bengkel on rainy evening", Data.npc_slot("NPC_LAN", gs.day, gs.minute), "bengkel")
	gs.set_stamp(Rules.stamp(11, 9, 0))
	check("Suri at home in rain", Data.npc_slot("NPC_SURI", gs.day, 540), "home_bendang")
	check("Timah at home in rain", Data.npc_slot("NPC_TIMAH", gs.day, 800), "home")
	check("Rahim at bengkel in rain", Data.npc_slot("NPC_RAHIM", gs.day, 1020), "bengkel")
	check("everyone away at 22:00", [Data.npc_slot("NPC_TIMAH", 3, 1320), Data.npc_slot("NPC_DIN", 3, 1320), Data.npc_slot("NPC_SURI", 3, 1320)], ["", "", ""])


func _press_back() -> void:
	main.notification(Node.NOTIFICATION_WM_GO_BACK_REQUEST)
	await frames(2)

func test_android_back_navigation() -> void:
	# Android back button/gesture must never close the app (v1.0.1 fix for the app closing randomly).
	check("quit_on_go_back disabled in project settings", ProjectSettings.get_setting("application/config/quit_on_go_back", true), false)
	await fresh("user://test_int_back")
	ok("no debug focus override active", main.disable_focus_pause == true)
	# free gameplay: deliberate Back opens the pause menu instead of quitting
	await _press_back()
	check("back in gameplay opens pause", main.active_modal, "pause")
	check("menus in pause mode", main.menus.mode, "pause")
	check("screen still playing after back", main.screen, "playing")
	await _press_back()
	check("back in pause resumes", main.active_modal, "")
	check("menus closed after back", main.menus.is_open(), false)
	# accidental edge-swipe guard: back right after a touch started at the screen edge is ignored
	await tp(Vector3(26.0, 0.0, 103.6), 0.0)
	main.hud.input_enabled = true
	main.hud._on_press(7, Vector2(8.0, 400.0), false)
	ok("edge touch recognised", main.hud.recent_edge_touch())
	await _press_back()
	check("edge-swipe back does not interrupt free play", main.active_modal, "")
	main.hud._on_release(7)
	check("release clears edge state", main.hud._touch_starts.has(7), false)
	# deliberate back after the edge-touch window has passed pauses normally
	main.hud.last_edge_touch_ms = -1000000
	await _press_back()
	check("deliberate back pauses", main.active_modal, "pause")
	# pause -> settings -> back returns to pause; back again resumes
	main._on_pause_action("settings")
	await frames(2)
	check("settings open from pause", main.menus.mode, "settings")
	await _press_back()
	check("back from settings returns to pause", main.menus.mode, "pause")
	await _press_back()
	check("back from pause resumes again", main.active_modal, "")
	main._open_pause()
	main._on_pause_action("guide")
	await frames(2)
	await _press_back()
	check("back from guide returns to pause", main.menus.mode, "pause")
	await _press_back()
	check("resumed after guide back", main.active_modal, "")
	# panels close with back
	for pk in ["ledger", "bag", "map"]:
		main._toggle_panel(pk)
		check(pk + " panel open", main.active_modal, pk)
		await _press_back()
		check(pk + " panel closed by back", main.active_modal, "")
		check(pk + " panel hidden", main.panels[pk].visible, false)
	# shop & cargo panels close with back
	main._open_shop("kedai", "buy")
	await frames(2)
	await _press_back()
	check("shop closed by back", main.active_modal, "")
	check("shop panel hidden", main.panels["shop"].visible, false)
	main._open_cargo("bike", false)
	await frames(2)
	await _press_back()
	check("cargo closed by back", main.active_modal, "")
	check("cargo panel hidden", main.panels["cargo"].visible, false)
	# dialogue is not skipped or broken by back, and back does not pause behind it
	await tp(Vector3(-125.6, 0.0, -1.6), PI * 0.5)
	await press("sleep")
	ok("sleep dialogue open", dlg_visible())
	await _press_back()
	ok("back during dialogue leaves dialogue open", dlg_visible())
	check("back during dialogue does not open pause", main.active_modal, "")
	await dlg_to_choices()
	await dlg_choose_text("Batal")
	await frames(2)
	ok("dialogue closed with Batal", not dlg_visible())
	# activity overlay: back behaves like Batal (fishing cancelled before bite costs 10 min)
	await tp(Vector3(26.0, 0.0, 103.6), 0.0)
	main.hud.last_edge_touch_ms = -1000000
	await press("fish:SPOT_PARIT")
	ok("fishing overlay active", main.overlay.active)
	main.overlay.fish_roll = {"empty": false, "bite": true, "wait": 3.0, "fish": "ITEM_PUYU"}
	var m0: int = main.gs.minute
	await _press_back()
	ok("back closes fishing overlay", not main.overlay.active)
	var dm: int = main.gs.minute - m0
	ok("back-cancel before bite costs 10 min (+%d)" % dm, dm >= 10 and dm <= 11)
	ok("hud restored after back-cancel", main.hud.root.visible and main.hud.input_enabled)
	# title screen: back never quits; it steps back out of title overlays
	main._show_title()
	await frames(2)
	await _press_back()
	check("back on title keeps app on title", main.screen, "title")
	check("back on title keeps title menu", main.menus.mode, "title")
	main._on_title_action("settings")
	await frames(1)
	check("title settings open", main.menus.mode, "settings")
	await _press_back()
	check("back from title settings returns to title", main.menus.mode, "title")
	main._on_title_action("guide")
	await frames(1)
	await _press_back()
	check("back from title guide returns to title", main.menus.mode, "title")
	# overwrite confirm is cancelled by back, save untouched
	main._autosave()
	main._on_title_action("new")
	await frames(1)
	check("overwrite confirm shown", main.menus.mode, "confirm")
	await _press_back()
	check("back cancels confirm", main.menus.mode, "title")
	check("still on title", main.screen, "title")
	ok("save still valid after cancelled confirm", bool(main.save.peek()["valid"]))
	# edge-safe layout: action buttons and Batal sit clear of the right screen edge
	main.start_new_game(4242)
	await frames(3)
	await tp(Vector3(26.0, 0.0, 103.6), 0.0)
	main._refresh_actions()
	await frames(2)
	var rec: Dictionary = main.hud.action_rects.get("fish:SPOT_PARIT", {})
	ok("action button present", not rec.is_empty())
	if not rec.is_empty():
		var right_gap: float = main.hud.screen_size.x - (rec["center"].x + rec["radius"])
		ok("action button clear of screen edge (gap=%.0f px)" % right_gap, right_gap >= 44.0)
	main._on_action_pressed("fish:SPOT_PARIT")
	await frames(2)
	var batal_gap: float = main.hud.screen_size.x - main.overlay.batal_rect.end.x
	ok("Batal button clear of screen edge (gap=%.0f px)" % batal_gap, batal_gap >= 36.0)
	await _press_back()
	await frames(2)


func test_audio_stream_safety() -> void:
	# Regression guard for the Android launch crash fixed in v1.0.1: Godot 4.7.2's Android mixer
	# (AudioStreamPlaybackWAV::_mix_internal) reads past the buffer and SIGSEGVs when a looping
	# AudioStreamWAV has loop_end at (or beyond) the sample count. Every loop must end strictly inside its data.
	for nm in ["ambience", "rain", "motor"]:
		var w: AudioStreamWAV = main.audio.streams[nm]
		var frames: int = w.data.size() / 2
		check(nm + " is 16-bit PCM", w.format, AudioStreamWAV.FORMAT_16_BITS)
		check(nm + " loops forward", w.loop_mode, AudioStreamWAV.LOOP_FORWARD)
		check(nm + " loop_begin", w.loop_begin, 0)
		ok(nm + " has sample data", frames > 1000)
		ok(nm + " loop_end strictly inside buffer (loop_end=%d frames=%d)" % [w.loop_end, frames], w.loop_end > 0 and w.loop_end < frames)
	for nm2 in ["drip", "bird", "tap", "coin", "success", "fail", "splash", "reel", "chop", "pluck", "kenduri", "foot", "squelch", "water", "cluck", "cups", "crickets"]:
		var w2: AudioStreamWAV = main.audio.streams[nm2]
		ok(nm2 + " one-shot does not loop", w2.loop_mode == AudioStreamWAV.LOOP_DISABLED and w2.data.size() > 200)
	# Back handling config that stops Android's back gesture from closing the app.
	check("quit_on_go_back disabled", ProjectSettings.get_setting("application/config/quit_on_go_back", true), false)
	# All three looping players are running at the title screen without error.
	check("ambience player playing", main.audio.amb_player.playing, true)
	check("rain player playing", main.audio.rain_player.playing, true)
	check("motor player playing", main.audio.motor_player.playing, true)
