extends SceneTree
## Desktop performance probe (windowed run, NOT a device measurement).
## Loads the real main scene, visits the busiest scenes and reports measured frame rate and draw calls.
##   godot --path . --resolution 1280x720 --disable-vsync -s tests/perf_probe.gd

const Rules = preload("res://game/core/kampung_rules.gd")
const Data = preload("res://game/core/game_data.gd")

var main
var out := {}

func _initialize() -> void:
	_run()

func frames(n: int) -> void:
	for i in n:
		await process_frame

func measure(label: String, seconds: float = 3.0) -> void:
	await frames(20)
	var n := 0
	var t0 := Time.get_ticks_usec()
	var worst := 0.0
	var last := t0
	while true:
		await process_frame
		var now := Time.get_ticks_usec()
		var dt := float(now - last) / 1_000_000.0
		last = now
		if dt > worst:
			worst = dt
		n += 1
		if float(now - t0) / 1_000_000.0 >= seconds:
			break
	var elapsed := float(Time.get_ticks_usec() - t0) / 1_000_000.0
	var fps := float(n) / elapsed
	var draws := int(RenderingServer.get_rendering_info(RenderingServer.RENDERING_INFO_TOTAL_DRAW_CALLS_IN_FRAME))
	var prims := int(RenderingServer.get_rendering_info(RenderingServer.RENDERING_INFO_TOTAL_PRIMITIVES_IN_FRAME))
	var objs := int(RenderingServer.get_rendering_info(RenderingServer.RENDERING_INFO_TOTAL_OBJECTS_IN_FRAME))
	out[label] = {"fps": fps, "frames": n, "worst_ms": worst * 1000.0, "draw_calls": draws, "primitives": prims, "objects": objs}
	print("[perf] %-22s avg %6.1f fps  worst frame %5.1f ms  draws %4d  prims %7d  objects %4d" % [label, fps, worst * 1000.0, draws, prims, objs])

func _run() -> void:
	Engine.max_fps = 0
	var test_save := ProjectSettings.globalize_path("user://test_perf_save.json")
	for suffix in [".json", ".bak.json", ".tmp.json"]:
		if FileAccess.file_exists(test_save.replace(".json", suffix)):
			DirAccess.remove_absolute(test_save.replace(".json", suffix))
	var scene: Node = load("res://game/main.tscn").instantiate()
	scene.save_prefix_override = "user://test_perf_save"
	scene.disable_focus_pause = true
	root.add_child(scene)
	main = scene
	await frames(5)
	main.start_new_game(4242)
	main.gs.settings.battery_saver = "--saver" in OS.get_cmdline_user_args()
	main._apply_settings_live()
	await frames(3)
	main.intro_timers = []
	# 1. Day 1 overcast morning at home (first trip start)
	await frames(2)
	await measure("d1_overcast_home")
	# 2. Day 4 rain at the village centre (kedai / warung cluster)
	main.gs.set_stamp(Rules.stamp(4, 9, 0))
	main.world.refresh_npc_slots(main.gs)
	main.world.sync_state(main.gs, true)
	main.player.teleport(Vector3(16.0, 0, 10.0), 0.2)
	main.cam.snap_behind(Vector3(16.0, 0, 10.0), 0.2)
	await frames(4)
	await measure("d4_rain_village_centre")
	# 3. Day 11 heavy rain at the titi
	main.gs.set_stamp(Rules.stamp(11, 10, 0))
	main.world.refresh_npc_slots(main.gs)
	main.world.sync_state(main.gs, true)
	main.player.teleport(Vector3(12.0, 0, 93.0), PI)
	main.cam.snap_behind(Vector3(12.0, 0, 93.0), PI)
	await frames(4)
	await measure("d11_heavy_rain_titi")
	# 4. Harvest at the bendang (jentuai + 3 fields of rice)
	main.gs.set_stamp(Rules.stamp(2, 10, 0))
	main.world.refresh_npc_slots(main.gs)
	main.world.sync_state(main.gs, true)
	main.player.teleport(Vector3(-60.0, 0, 140.0), 0.5)
	main.cam.snap_behind(Vector3(-60.0, 0, 140.0), 0.5)
	main._start_harvest("A")
	await frames(4)
	await measure("d2_bendang_harvest")
	main._finish_harvest(false)
	await frames(4)
	# 5. Day 21 kenduri at the pekan
	main.gs.set_stamp(Rules.stamp(21, 12, 30))
	main.world.refresh_npc_slots(main.gs)
	main.world.sync_state(main.gs, true)
	main.player.teleport(Vector3(128.0, 0, 310.0), PI)
	main.cam.snap_behind(Vector3(128.0, 0, 310.0), PI)
	await frames(4)
	await measure("d21_kenduri_pekan")
	# 6. Day 21 19:00: kenduri + pasar malam + night
	main.gs.set_stamp(Rules.stamp(21, 19, 0))
	main.world.refresh_npc_slots(main.gs)
	main.world.sync_state(main.gs, true)
	main.player.teleport(Vector3(128.0, 0, 300.0), PI)
	main.cam.snap_behind(Vector3(128.0, 0, 300.0), PI)
	await frames(4)
	await measure("d21_pasar_kenduri_eve")
	print("[perf] renderer=", RenderingServer.get_current_rendering_method(), " adapter=", RenderingServer.get_video_adapter_name(), " window=", DisplayServer.window_get_size())
	await preload("res://tests/mixer.gd").drain(main)
	quit(0)
