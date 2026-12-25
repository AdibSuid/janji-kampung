extends SceneTree
const State = preload("res://game/core/game_state.gd")
const Neighbours = preload("res://game/core/neighbours.gd")
const Slot = preload("res://game/core/save_system.gd")
var errors := 0
var checks := 0

func check(ok: bool, message: String) -> void:
	checks += 1
	if not ok:
		push_error(message)
		errors += 1

func _initialize() -> void:
	call_deferred("run")

func run() -> void:
	var slot := Slot.new("user://test_upgrade")
	slot.delete_save()
	var old := FileAccess.get_file_as_string("res://docs/upgrade/before/v1.json")
	var f := FileAccess.open(slot.slot_path, FileAccess.WRITE)
	f.store_string(old)
	f.close()
	var gs := State.new()
	check(slot.load_state(gs).ok, "Read original 1.0.1 save")
	check(gs.cash_sen == 3520 and gs.bag == ["ITEM_PUYU"] and gs.settings.large_buttons, "Preserve inventory and settings")
	check(gs.active_fish_promise().instance_id == "P_FISH_MEAL_D1_001", "Preserve promise")
	gs.clock_fraction = 0.73
	check(slot.save_state(gs), "Write upgrade")
	check(FileAccess.get_file_as_string(slot.backup_path) == old, "Keep exact v1 backup")
	var fresh := State.new()
	check(slot.load_state(fresh).ok and is_equal_approx(fresh.clock_fraction, 0.73), "Resume fraction")
	check(gs.roll_cast("LOC_PARIT") == fresh.roll_cast("LOC_PARIT"), "Preserve next cast")
	slot.delete_save()
	for who: String in Neighbours.STORIES:
		var story: Dictionary = Neighbours.STORIES[who]
		gs.new_game(440)
		gs.day = story.day
		gs.bag_add(story.item)
		check(Neighbours.accept(gs,who) and not Neighbours.accept(gs,who),who+" one acceptance")
		var instance: String = gs.promises[0].instance_id
		check(not gs.deliver_fish(instance,"ITEM_PUYU").ok,who+" rejects wrong transaction")
		check(not Neighbours.deliver(gs,"NPC_ZALEHA",instance),who+" verifies source")
		check(gs.reschedule_promise(instance) and not gs.reschedule_promise(instance),who+" one extension")
		check(Neighbours.deliver(gs,who,instance) and gs.bag.is_empty(),who+" exact item")
		check(slot.save_state(gs) and slot.load_state(fresh).ok and fresh.npc_trust[who]==1 and not Neighbours.deliver(fresh,who,instance),who+" durable reward")
		gs.new_game(440)
		gs.day = story.day
		gs.bag_add(story.item)
		Neighbours.accept(gs,who)
		gs.sleep_until_morning()
		gs.sleep_until_morning()
		check(gs.npc_trust[who]==-1 and not gs.has_memory("M_ZALEHA_FISH_MISSED"),who+" separate memories")
		check(gs.apologise_promise(instance).ok and gs.npc_trust[who]==0 and not gs.apologise_promise(instance).ok,who+" repair")
	slot.delete_save()
	var main: Node = load("res://game/main.tscn").instantiate()
	main.save_prefix_override = slot.prefix
	main.disable_focus_pause = true
	root.add_child(main)
	main.start_new_game(777)
	await process_frame
	check(slot.peek().valid, "Initial autosave")
	check(main.world.pasar_root.get_node("StallCol1").collision_layer==0,"No ghost stall")
	check(main.world.kenduri_root.get_node("KenduriTableA").collision_layer==0,"No ghost table")
	main.gs.day = 21
	main.gs.minute = 1155
	main.world.sync_kenduri(main.gs)
	check(main.world.pasar_root.get_node("StallCol1").collision_layer==1 and main.world.kenduri_root.get_node("KenduriTableA").collision_layer==1,"Events become solid")
	main.player.teleport(Vector3(125,0,316))
	main._refresh_actions()
	check(main.current_actions.any(func(a: Dictionary) -> bool: return a.id=="pasar_food"),"Second market row sells food")
	main.gs.day=1
	main.gs.minute=420
	main.player.teleport(Vector3(-125,0,3.8))
	main._refresh_actions()
	main._on_action_pressed("ayam")
	main._on_action_pressed("ayam")
	check(main.gs.daily_count("ayam")==1 and main.gs.minute==425 and main.gs.has_memory("M_AYAM"),"Feed once per day")
	main._start_harvest("A")
	main._harvest_lift()
	main.player.teleport(Vector3(-60,0,144))
	main._on_app_background()
	check(not main.player.carrying and main.player.position.distance_to(main.activity_origin) < 0.1, "Interrupted harvest restores position")
	check(main.world.harvest_root.get_child_count() == 0, "Remove invisible barrier")
	main._on_app_resume()
	main._on_pause_action("resume")
	var before: int = main.gs.rng.state
	main._start_fishing("SPOT_PARIT")
	main._on_app_background()
	check(main.gs.rng.state == before, "Interrupted cast preserves RNG")
	main._on_app_resume()
	main._on_pause_action("resume")
	main._start_ride("bike")
	main.hud.keyboard_vec = Vector2.UP
	for i in 165:
		await physics_frame
	check(main.ride_speed > 5.0, "Ground does not brake vehicle")
	check(absf(angle_difference(main.player.human.rotation.y, main.vehicles.bike.rotation.y)) < 0.01, "Rider follows steering")
	main.gs.settings["battery_saver"] = true
	main._apply_settings_live()
	check(main.world.economy and root.scaling_3d_scale<.9 and main.world.sun.directional_shadow_max_distance==24., "Low power rendering")
	main.gs.settings["battery_saver"] = false
	main._apply_settings_live()
	check(not main.world.economy and root.scaling_3d_scale==1., "Restore desktop rendering")
	var audio: Node = main.audio
	audio.walk(Vector3.ZERO,true,false)
	var voice: int = audio.pool_idx
	audio.walk(Vector3(.4,0,0),true,false)
	audio.walk(Vector3(.82,0,0),true,false)
	check(audio.pool_idx != voice and audio.pool[voice].stream==audio.streams.foot,"Dry stride triggers one footfall")
	voice = audio.pool_idx
	audio.walk(Vector3(60,0,0),true,true)
	check(audio.pool_idx==voice,"No footsteps from teleport")
	audio.walk(Vector3(60.8,0,0),true,true)
	check(audio.pool[voice].stream==audio.streams.squelch,"Wet footfall")
	await preload("res://tests/mixer.gd").drain(main)
	slot.delete_save()
	print("Upgrade checks passed ", checks-errors, "/", checks)
	quit(1 if errors else 0)
