extends SceneTree
## Render a narrow landscape window at maximum text scale and reduced 3D budget.
var main: Node
var out := ""
var failed := 0

func _initialize() -> void:
	call_deferred("run")

func shot(id: String) -> void:
	for i in 15: await process_frame
	await RenderingServer.frame_post_draw
	var err := root.get_texture().get_image().save_png(out+"/"+id+".png")
	if err!=OK: failed+=1
	for button in root.find_children("*","Button",true,false):
		if not button.is_visible_in_tree(): continue
		var r: Rect2 = button.get_global_rect()
		if not root.get_visible_rect().grow(1.).encloses(r):
			print("Off screen ",button.text," ",r)
			failed += 1

func run() -> void:
	out = OS.get_cmdline_user_args()[0]
	DirAccess.make_dir_recursive_absolute(out)
	main = load("res://game/main.tscn").instantiate()
	main.save_prefix_override = "user://test_phone_views"
	main.disable_focus_pause = true
	root.add_child(main)
	main.start_new_game(45812)
	main.gs.settings.text_size=1.4
	main.gs.settings.large_buttons=true
	main.gs.settings.battery_saver=true
	main._apply_settings_live()
	main._autosave()
	main._show_title()
	await shot("96_large_title")
	main._continue_game()
	main.intro_timers=[]
	await shot("97_large_play")
	main._open_pause()
	await shot("98_large_pause")
	main._on_pause_action("resume")
	main.gs.day=3
	main.world.refresh_npc_slots(main.gs)
	main.player.teleport(Vector3(12,0,-2.25))
	main._talk("NPC_DIN")
	for i in 8:
		if main.dialogue.showing_choices: break
		main.dialogue.advance()
	await shot("99_large_choices")
	main.save.delete_save()
	await preload("res://tests/mixer.gd").drain(main)
	print("Off-screen controls and capture errors ",failed)
	quit(1 if failed>0 else 0)
