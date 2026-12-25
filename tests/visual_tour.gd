extends SceneTree
## Visual capture tour (desktop windowed run). Loads the real main scene, drives gameplay through
## key moments using the real UI/action paths and saves PNG screenshots for inspection.
## Uses a test-only save prefix so the player's real save is never touched.

const GameState = preload("res://game/core/game_state.gd")
const Rules = preload("res://game/core/kampung_rules.gd")
const Data = preload("res://game/core/game_data.gd")

var main
var outdir := "/tmp/jk_tour"
var only := ""

func _initialize() -> void:
	var args := OS.get_cmdline_user_args()
	if args.size() > 0:
		outdir = args[0]
	if args.size() > 1:
		only = args[1]
	DirAccess.make_dir_recursive_absolute(outdir)
	_run()

func wait(frames: int = 4) -> void:
	for i in frames:
		await process_frame

func secs(s: float) -> void:
	await wait(int(s * 60.0))

func shot(name: String) -> void:
	await RenderingServer.frame_post_draw
	var img := root.get_texture().get_image()
	img.save_png(outdir + "/" + name + ".png")
	print("[tour] shot ", name)

func say(s: String) -> void:
	print("[tour] ", s)

func tp(pos: Vector3, yaw: float = 0.0) -> void:
	main.player.teleport(pos, yaw)
	main.cam.snap_behind(pos, yaw)
	main.cam.yaw = yaw
	await wait(2)
	main.sync_timer = 1.0
	main.action_timer = 1.0
	await wait(6)
	await wait(8)

func finish_dialogue(max_steps: int = 12) -> void:
	var steps := 0
	while main.dialogue.is_open() and steps < max_steps:
		steps += 1
		if main.dialogue.showing_choices:
			main.dialogue.choose(main.dialogue.block.get("choices", []).size() - 1)
		else:
			main.dialogue.advance()
		await wait(2)

func advance_until_choices(max_steps: int = 12) -> void:
	var steps := 0
	while main.dialogue.is_open() and not main.dialogue.showing_choices and steps < max_steps:
		steps += 1
		main.dialogue.advance()
		await wait(2)

func _run() -> void:
	var test_save := ProjectSettings.globalize_path("user://test_tour_save.json")
	for suffix in [".json", ".bak.json", ".tmp.json"]:
		if FileAccess.file_exists(test_save.replace(".json", suffix)):
			DirAccess.remove_absolute(test_save.replace(".json", suffix))
	await wait(3)
	var scene: Node = load("res://game/main.tscn").instantiate()
	scene.save_prefix_override = "user://test_tour_save"
	scene.disable_focus_pause = true
	root.add_child(scene)
	main = scene
	await wait(30)
	await shot("01_title")
	main.start_new_game(4242)
	await secs(0.6)
	await shot("02_start")
	say("started day=%d min=%d pos=%s" % [main.gs.day, main.gs.minute, str(main.player.global_position)])
	await run_day1_route()
	await run_activity_shots()
	await run_other_screens()
	await run_world_tour()
	await run_upgrades()
	print("[tour] DONE")
	await preload("res://tests/mixer.gd").drain(main)
	quit(0)

func run_day1_route() -> void:
	# ---- walk a little to show movement
	main.hud.keyboard_vec = Vector2(0, -0.5)
	await secs(1.2)
	main.hud.keyboard_vec = Vector2.ZERO
	await wait(4)
	await shot("03_walk")
	say("walked to %s min=%d" % [str(main.player.global_position), main.gs.minute])

	# ---- kedai: listen to Din & Zaleha
	await tp(Vector3(12.5, 0, 2.2), 0.0)
	await shot("04_kedai_outside")
	main._refresh_actions()
	say("actions at kedai: " + str(main.current_actions.map(func(a): return a["id"])))
	main._do_listen()
	await wait(10)
	await shot("05_kedai_listened")
	say("note: " + str(main.gs.notes))

	# ---- talk to Zaleha: confirm the need
	main._talk("NPC_ZALEHA")
	await wait(12)
	await shot("06_zaleha_need")
	await advance_until_choices()
	await shot("07_zaleha_choices")
	main.dialogue.choose(0)  # try to bring before 11 tomorrow
	await wait(4)
	while main.dialogue.is_open() and not main.dialogue.showing_choices:
		main.dialogue.advance()
		await wait(2)
	await shot("08_zaleha_confirm_deadline")
	main.dialogue.choose(0)  # Ya, saya janji
	await wait(10)
	await shot("09_zaleha_accepted")
	await advance_until_choices()
	await finish_dialogue()
	await wait(6)
	say("promise: %s trust=%d bag=%s" % [str(main.gs.promises), main.gs.npc_trust["NPC_ZALEHA"], str(main.gs.bag)])

	# ---- ledger
	main._toggle_panel("ledger")
	await wait(8)
	await shot("10_ledger_janji")
	main.panels["ledger"].tab = "catatan"
	main.panels["ledger"]._refresh()
	await wait(6)
	await shot("11_ledger_catatan")
	main.panels["ledger"].hide_panel()
	await wait(4)

	# ---- bag panel
	main._toggle_panel("bag")
	await wait(8)
	await shot("12_bag")
	main.panels["bag"].hide_panel()
	await wait(4)

	# ---- map panel
	main._toggle_panel("map")
	await wait(8)
	await shot("13_map")
	main.panels["map"].hide_panel()
	await wait(4)

	# ---- titi & Lan
	await tp(Vector3(11.5, 0, 96.5), PI)
	await shot("14_titi_lan")
	main._refresh_actions()
	say("actions at titi: " + str(main.current_actions.map(func(a): return a["id"])))
	# go near Lan
	await tp(Vector3(12.2, 0, 99.2), PI)
	main._refresh_actions()
	main._on_action_pressed("talk:NPC_LAN")
	await wait(12)
	await shot("15_lan_greeting")
	await advance_until_choices()
	await shot("16_lan_choices")
	main.dialogue.choose(0)  # Duduk dengan Lan
	await wait(8)
	await shot("17_lan_lepak_scene")
	await advance_until_choices()
	await shot("18_lan_lepak_last")
	await finish_dialogue()
	await wait(10)
	say("after lepak: min=%d mem=%s" % [main.gs.minute, str(main.gs.memories)])

	# ---- fishing at the parit
	await tp(Vector3(26.0, 0, 103.6), 0.0)
	await shot("19_parit_spot")
	main._refresh_actions()
	say("actions at parit: " + str(main.current_actions.map(func(a): return a["id"])))
	main._on_action_pressed("fish:SPOT_PARIT")
	await wait(10)
	await shot("20_fishing_aim")
	# deterministic roll for the capture
	main.overlay.fish_roll = {"empty": false, "bite": true, "wait": 1.6, "fish": "ITEM_PUYU"}
	# simulate cast drag: press near rod and release inside the zone
	main.overlay._pointer_down(1, main.overlay.rod_c + Vector2(40, -40))
	main.overlay._pointer_move(1, main.overlay.zone_c, Vector2.ZERO)
	await wait(4)
	await shot("21_fishing_drag")
	main.overlay._pointer_up(1, main.overlay.zone_c)
	await secs(0.9)
	await shot("22_fishing_wait")
	var guard := 0
	while main.overlay.active and main.overlay.fish_phase != "tension" and guard < 900:
		guard += 1
		await process_frame
	await wait(2)
	await shot("23_fishing_tension")
	# hold while green until landed
	guard = 0
	while main.overlay.active and main.overlay.fish_phase == "tension" and guard < 4000:
		guard += 1
		main.overlay.holding = main.overlay._tension_green()
		if main.overlay.control_t > 2.2 and not has_meta("shot_tension2"):
			set_meta("shot_tension2", true)
			await shot("24_fishing_tension_mid")
		await process_frame
	main.overlay.holding = false
	await wait(8)
	await shot("25_fishing_result")
	var before: Dictionary = main.overlay.result_payload.duplicate()
	main.overlay._pointer_down(2, main.overlay.stage.position + Vector2(50, 50))
	main.overlay._pointer_up(2, main.overlay.stage.position + Vector2(50, 50))
	await wait(12)
	await shot("26_after_catch")
	say("fish payload=%s bag=%s min=%d" % [str(before), str(main.gs.bag), main.gs.minute])

	# ---- deliver to Zaleha (still at kedai before 11:00)
	await tp(Vector3(15.5, 0, -0.6), 0.0)
	main._refresh_actions()
	main._on_action_pressed("talk:NPC_ZALEHA")
	await wait(10)
	await advance_until_choices()
	await shot("27_zaleha_deliver_choices")
	main.dialogue.choose(0)  # Serah Ikan Puyu
	await wait(8)
	await shot("28_zaleha_handover_confirm")
	main.dialogue.choose(0)  # Serah
	await wait(10)
	await shot("29_zaleha_thanks")
	await finish_dialogue()
	await wait(6)
	say("delivered: state=%s trust=%d bag=%s" % [main.gs.latest_fish_promise()["state"], main.gs.npc_trust["NPC_ZALEHA"], str(main.gs.bag)])

	# ---- home & sleep
	await tp(Vector3(-125.6, 0, -1.6), PI * 0.5)
	await shot("30_home_evening")
	main._refresh_actions()
	say("actions at home: " + str(main.current_actions.map(func(a): return a["id"])))
	main._on_action_pressed("sleep")
	await wait(8)
	await shot("31_sleep_confirm")
	while main.dialogue.is_open() and not main.dialogue.showing_choices:
		main.dialogue.advance()
		await wait(2)
	main.dialogue.choose(0)  # Tidur sampai esok
	await wait(16)
	await shot("32_wake_summary")
	say("woke? screen modal=%s day=%d min=%d" % [main.active_modal, main.gs.day, main.gs.minute])
	main._on_wake_dismissed()
	await wait(14)
	await shot("33_day2_morning")
	# day 2 greeting from Zaleha after kept promise
	await tp(Vector3(15.5, 0, -0.6), 0.0)
	main._on_action_pressed("talk:NPC_ZALEHA")
	await wait(12)
	await shot("34_day2_zaleha_thanks")
	await finish_dialogue()
	await wait(4)

func run_activity_shots() -> void:
	# ---- rubber tapping (day 3, dry)
	main.gs.set_stamp(Rules.stamp(3, 7, 30))
	main.world.refresh_npc_slots(main.gs)
	main.world.sync_state(main.gs, true)
	main._update_hint()
	await tp(Vector3(-112.4, 0, -110.5), -0.6)
	await shot("70_rubber_spot")
	main._refresh_actions()
	say("actions at rubber: " + str(main.current_actions.map(func(a): return a["id"])))
	main._on_action_pressed("rubber:TREE_R1")
	await wait(10)
	await shot("71_rubber_overlay")
	var pts: Array = main.overlay.stroke_points.duplicate()
	main.overlay._pointer_down(1, pts[0])
	await wait(2)
	for i in range(0, int(pts.size() * 0.55)):
		main.overlay._pointer_move(1, pts[i], Vector2.ZERO)
		await wait(1)
	await shot("72_rubber_stroke_progress")
	main.overlay._pointer_down(6, main.overlay.batal_rect.get_center())
	main.overlay._pointer_up(6, main.overlay.batal_rect.get_center())
	main.overlay._pointer_up(1, pts[22])
	await wait(8)

	# ---- sawit picking (day 3 09:00)
	main.gs.set_stamp(Rules.stamp(3, 9, 0))
	main.world.refresh_npc_slots(main.gs)
	main.world.sync_state(main.gs, true)
	main._update_hint()
	await tp(Vector3(92.5, 0, -112.9), 0.0)
	await shot("73_sawit_spot")
	main._refresh_actions()
	main._on_action_pressed("sawit")
	await wait(10)
	await shot("74_sawit_overlay")
	var tgs: Array = main.overlay.targets.duplicate()
	for i in range(tgs.size()):
		main.overlay._pointer_down(1, tgs[i]["pos"])
		main.overlay._pointer_up(1, tgs[i]["pos"])
		await wait(3)
		if i == 1:
			await shot("75_sawit_mid")
	await wait(8)
	await shot("76_sawit_after")

	# ---- fruit picking (day 3 09:20)
	main.gs.set_stamp(Rules.stamp(3, 9, 20))
	main.world.refresh_npc_slots(main.gs)
	main.world.sync_state(main.gs, false)
	await tp(Vector3(-34.4, 0, -121.4), 0.0)
	main._refresh_actions()
	say("actions at fruit: " + str(main.current_actions.map(func(a): return a["id"])))
	main._on_action_pressed("fruit:TREE_F1")
	await wait(10)
	await shot("77_fruit_overlay")
	var ftgs: Array = main.overlay.targets.duplicate()
	for i in range(3):
		main.overlay._pointer_down(1, ftgs[i]["pos"])
		main.overlay._pointer_up(1, ftgs[i]["pos"])
		await wait(2)
	await wait(8)

	# ---- takraw with Lan (day 3 17:30)
	main.gs.set_stamp(Rules.stamp(3, 17, 30))
	main.world.refresh_npc_slots(main.gs)
	main.world.sync_state(main.gs, true)
	main._update_hint()
	await tp(Vector3(75.5, 0, 105.6), PI)
	await shot("78_takraw_court")
	main._refresh_actions()
	main._on_action_pressed("talk:NPC_LAN")
	await wait(8)
	await advance_until_choices()
	await shot("79_takraw_choices")
	main.dialogue.choose(0)
	await wait(10)
	await shot("80_takraw_overlay")
	var c: Vector2 = main.overlay.stage.position + main.overlay.stage.size * 0.5
	for i in 3:
		main.overlay._pointer_down(1, c)
		main.overlay._pointer_up(1, c)
		await wait(4)
	await wait(8)
	await shot("81_takraw_after")

	# ---- paddy harvest with Suri (day 2 08:00 so day 1 saved state stays clean)
	main.gs.set_stamp(Rules.stamp(2, 8, 0))
	main.world.refresh_npc_slots(main.gs)
	main.world.sync_state(main.gs, true)
	main._update_hint()
	await tp(Vector3(-55.6, 0, 144.6), 0.0)
	await shot("82_suri_bendang")
	main._refresh_actions()
	main._on_action_pressed("talk:NPC_SURI")
	await wait(8)
	await advance_until_choices()
	await shot("83_suri_choices")
	main.dialogue.choose(0)
	await wait(14)
	await shot("84_harvest_start")
	await tp(main.world.jentuai.position + Vector3(1.8,0,6),0.)
	await shot("84b_jentuai")
	await tp(Data.field_collect_pos("A") + Vector3(0.6, 0, 1.9), 0.0)
	await shot("85_harvest_collect")
	main._refresh_actions()
	main._on_action_pressed("p_angkat")
	await wait(12)
	await shot("86_harvest_carry")
	await tp(Data.field_stack_pos("A") + Vector3(0.6, 0, 1.9), 0.0)
	main._refresh_actions()
	await shot("87_harvest_stack")
	main._on_action_pressed("p_cancel")
	await wait(6)

	# ---- full ledger tabs & completed records after day-1 route: already kept
	main.gs.set_stamp(Rules.stamp(2, 8, 30))
	main.world.refresh_npc_slots(main.gs)
	main.world.sync_state(main.gs, true)
	main._update_hint()
	await wait(4)


func run_other_screens() -> void:
	# pause + settings + guide
	main._open_pause()
	await wait(8)
	await shot("40_pause")
	main._on_pause_action("settings")
	await wait(8)
	await shot("41_settings")
	main._on_pause_action("guide")
	await wait(8)
	await shot("42_guide")
	main.menus.hide_all()
	main.active_modal = ""
	main.hud.root.visible = true
	main.hud.input_enabled = true
	main.hud.set_paused_chip(false)
	await wait(4)
	# shop at kedai
	await tp(Vector3(10.5, 0, -0.8), 0.0)
	if not main.world.npc_visible("NPC_DIN"):
		main.gs.set_stamp(Rules.stamp(2, 8, 0))
		main.world.refresh_npc_slots(main.gs)
		await wait(4)
	main._open_shop("kedai", "buy")
	await wait(8)
	await shot("43_shop_buy")
	main.panels["shop"].tab = "sell"
	main.panels["shop"]._refresh()
	await wait(6)
	await shot("44_shop_sell")
	main.panels["shop"].hide_panel()
	await wait(4)
	main._open_shop("workshop", "workshop")
	await wait(8)
	await shot("45_workshop")
	main.panels["shop"].hide_panel()
	await wait(4)

func run_world_tour() -> void:
	# quick visits for scenery captures across days / weather
	await tp(Vector3(12.0, 0, 4.0), 0.0)
	await shot("50_kedai_wide")
	# day 4 rain at titi
	main.gs.set_stamp(Rules.stamp(4, 9, 0))
	main.world.refresh_npc_slots(main.gs)
	main.world.sync_state(main.gs, true)
	await tp(Vector3(12.0, 0, 92.0), PI)
	await secs(0.3)
	await shot("51_rain_titi")
	# day 3 morning bendang ready fields
	main.gs.set_stamp(Rules.stamp(3, 8, 30))
	main.world.refresh_npc_slots(main.gs)
	main.world.sync_state(main.gs, true)
	await tp(Vector3(-40.0, 0, 139.0), 0.6)
	await secs(0.3)
	await shot("52_bendang")
	await tp(Vector3(-51,0,141.8),PI)
	await shot("52b_padi")
	await tp(Vector3(-127.2,0,2.3),.48)
	await shot("52c_serambi")
	# sunset & night at kedai
	main.gs.set_stamp(Rules.stamp(3, 18, 30))
	main.world.refresh_npc_slots(main.gs)
	main.world.sync_state(main.gs, true)
	await tp(Vector3(12.0, 0, 8.0), 0.0)
	await secs(0.3)
	await shot("53_dusk_kedai")
	main.gs.set_stamp(Rules.stamp(3, 20, 0))
	main.world.refresh_npc_slots(main.gs)
	main.world.sync_state(main.gs, true)
	await tp(Vector3(26.0, 0, 8.0), PI)
	await secs(0.3)
	await shot("54_night_warung")
	await tp(Vector3(26,0,1.1),PI)
	await shot("54b_warung_lane")
	# pekan & kenduri day 21 12:30
	main.gs.set_stamp(Rules.stamp(21, 12, 30))
	main.world.refresh_npc_slots(main.gs)
	main.world.sync_state(main.gs, true)
	await tp(Vector3(128.0, 0, 308.0), PI)
	await secs(0.3)
	await shot("55_kenduri_day21")
	await tp(Vector3(128.0, 0, 334.0), 0.0)
	await secs(0.3)
	await shot("55b_kenduri_inside")
	# pekan pasar malam day 18 19:00
	main.gs.set_stamp(Rules.stamp(18, 19, 0))
	main.world.refresh_npc_slots(main.gs)
	main.world.sync_state(main.gs, true)
	await tp(Vector3(128.0, 0, 295.0), PI)
	await secs(0.3)
	await shot("56_pasar_malam")
	await tp(Vector3(125.6,0,305.65),PI*.5-.46)
	await shot("56b_gerai")
	# grove: rubber day 3 dry
	main.gs.set_stamp(Rules.stamp(3, 7, 30))
	main.world.refresh_npc_slots(main.gs)
	main.world.sync_state(main.gs, true)
	await tp(Vector3(-110.0, 0, -109.0), -0.6)
	await secs(0.3)
	await shot("57_rubber_grove")
	# sawit
	await tp(Vector3(90.0, 0, -111.0), 0.0)
	await secs(0.3)
	await shot("58_sawit_grove")
	# surau & zaleha home
	await tp(Vector3(-82.0, 0, 58.0), 0.0)
	await secs(0.3)
	await shot("59_surau")
	# bengkel
	await tp(Vector3(112.0, 0, 8.0), 0.0)
	await secs(0.3)
	await shot("60_bengkel")
	# takraw
	await tp(Vector3(78.0, 0, 124.0), 0.0)
	await secs(0.3)
	await shot("61_takraw")
	await tp(Vector3(74.0, 0, 146.5), -PI * 0.5)
	await secs(0.3)
	await shot("61b_anak_sungai_bridge")
	# day 11 heavy rain at the titi
	main.gs.set_stamp(Rules.stamp(11, 10, 0))
	main.world.refresh_npc_slots(main.gs)
	main.world.sync_state(main.gs, true)
	await tp(Vector3(12.0, 0, 92.0), PI)
	await secs(0.3)
	await shot("51b_heavy_rain_titi_day11")
	# sungai bridge
	await tp(Vector3(128.0, 0, 186.0), PI)
	await secs(0.3)
	await shot("62_sungai_bridge")
	# pekan day
	await tp(Vector3(128.0, 0, 262.0), PI)
	await secs(0.3)
	await shot("63_pekan")

func run_upgrades() -> void:
	main.gs.set_stamp(Rules.stamp(3,8,30))
	main.world.refresh_npc_slots(main.gs)
	main.world.sync_state(main.gs,true)
	await tp(Vector3(10.1,0,-.15),0.)
	main._do_listen()
	main._talk("NPC_DIN")
	await advance_until_choices()
	await shot("90_din")
	for i in main.dialogue.block.choices.size():
		if main.dialogue.block.choices[i].text=="Balang jeruk":
			main.dialogue.choose(i)
			await advance_until_choices()
			main.dialogue.choose(0)
			await advance_until_choices()
			await shot("91_confirm")
			main.dialogue.choose(0)
			break
	await finish_dialogue()
	main._toggle_panel("ledger")
	await wait(8)
	await shot("92_promises")
	main.panels.ledger.tab="jiran"
	main.panels.ledger._refresh()
	await wait(8)
	await shot("93_jiran")
	main.panels.ledger.hide_panel()
	for kind: String in ["bike","kapcai"]:
		main._place_vehicle(kind,Vector3(-90,0,1.1),-PI*.5)
		main._start_ride(kind)
		main.cam.yaw = .05
		await wait(25)
		await shot("94_"+kind)
		main._stop_riding(true)
		main._place_vehicle(kind,Data.HOME_PARKING,PI*.5)

	await tp(Vector3(-125,0,5),0.)
	main._on_action_pressed("ayam")
	await wait(55)
	await shot("95_ayam")
