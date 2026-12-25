extends Node3D
## Janji Kampung — main orchestrator.
## Owns the player/world/UI wiring, input routing, interaction detection, dialogue actions,
## activity settlement, clock, autosave and the day-21 kenduri guard.

const Neighbours = preload("res://game/core/neighbours.gd")
const Data = preload("res://game/core/game_data.gd")
const Rules = preload("res://game/core/kampung_rules.gd")
const GameState = preload("res://game/core/game_state.gd")
const SaveSystem = preload("res://game/core/save_system.gd")
const Dialogue = preload("res://game/core/dialogue.gd")
const World = preload("res://game/world/world.gd")
const PlayerScript = preload("res://game/world/player.gd")
const CameraScript = preload("res://game/world/camera_rig.gd")
const VehicleRig = preload("res://game/world/vehicle_rig.gd")
const UK = preload("res://game/ui/ui_kit.gd")
const HudScript = preload("res://game/ui/hud.gd")
const DialogueBox = preload("res://game/ui/dialogue_box.gd")
const ActivityOverlay = preload("res://game/ui/activity_overlay.gd")
const MenusScript = preload("res://game/ui/menus.gd")
const LedgerPanel = preload("res://game/ui/panels/ledger_panel.gd")
const BagPanel = preload("res://game/ui/panels/bag_panel.gd")
const MapPanel = preload("res://game/ui/panels/map_panel.gd")
const ShopPanel = preload("res://game/ui/panels/shop_panel.gd")
const CargoPanel = preload("res://game/ui/panels/cargo_panel.gd")
const AudioManager = preload("res://game/audio/audio_manager.gd")

const SAVE_PREFIX := "user://janji_kampung_save"
const START_POS := Vector3(-123.6, 0.0, -0.6)
const START_YAW := -PI * 0.5

var gs: GameState
var save: SaveSystem
var world
var player
var cam
var hud
var dialogue
var overlay
var menus
var audio
var panels_layer: CanvasLayer
var panels: Dictionary = {}
var vehicles: Dictionary = {}      # vkey -> CharacterBody3D
var rigs: Dictionary = {}          # vkey -> VehicleRig

var screen: String = "title"
var clock_accum: float = 0.0
var active_modal: String = ""      # ledger | bag | map | shop | cargo | pause | settings | guide | wake | confirm | ""
var kenduri_event: bool = false
var harvest_active: bool = false
var harvest_field: String = ""
var harvest_field_name: String = ""
var harvest_carried: bool = false
var harvest_stacked: int = 0
var harvest_taken: int = 0
var activity_origin := Vector3.ZERO
var activity_yaw := 0.0
var activity_rng := 0
var chain_timer := 0.0
var activity_ctx: String = ""
var ride_speed: float = 0.0
var ride_steer_accum: float = 0.0
var ride_sharp_clock: float = 0.0
var ride_warned: bool = false
var foot_warned: bool = false
var backgrounded: bool = false
var confirm_cb: Callable = Callable()

var field_work := preload("res://game/world/field_work.gd").new()
var tackle := preload("res://game/world/fishing_rig.gd").new()
var speaker: Node3D
var current_actions: Array = []
var direction: Dictionary = {}
var custom_hint: Dictionary = {}
var intro_timers: Array = []
var rain_follow_t: float = 0.0
var sync_timer: float = 0.0
var action_timer: float = 0.0
var last_minute_seen: int = -1
var last_day_seen: int = -1
var tutorial_timah_done := false
var test_hooks: bool = false
var save_prefix_override: String = ""
var disable_focus_pause: bool = false

func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	gs = GameState.new()
	save = SaveSystem.new(save_prefix_override if save_prefix_override != "" else SAVE_PREFIX)
	save.delete_temp_only()
	var title_info := save.peek()
	if title_info.valid:
		gs.settings = title_info.settings.duplicate(true)
	# ---- world
	world = World.new()
	world.name = "KampungWorld"
	add_child(world)
	# ---- vehicles
	_make_vehicles()
	# ---- player & camera
	player = PlayerScript.new()
	player.name = "Player"
	add_child(player)
	cam = CameraScript.new()
	cam.name = "CameraRig"
	add_child(cam)
	# ---- audio
	audio = AudioManager.new()
	audio.name = "Audio"
	add_child(audio)
	audio.apply_settings(gs.settings)
	# ---- UI layers
	hud = HudScript.new()
	add_child(hud)
	dialogue = DialogueBox.new()
	var d_layer := CanvasLayer.new()
	d_layer.layer = 12
	add_child(d_layer)
	d_layer.add_child(dialogue)
	overlay = ActivityOverlay.new()
	overlay.audio_ref = audio
	overlay.world = world
	add_child(tackle)
	add_child(field_work)
	var o_layer := CanvasLayer.new()
	o_layer.layer = 14
	add_child(o_layer)
	o_layer.add_child(overlay)
	panels_layer = CanvasLayer.new()
	panels_layer.layer = 20
	add_child(panels_layer)
	menus = MenusScript.new()
	add_child(menus)

	_build_panels()
	_connect_ui()
	_apply_safe_area()
	dialogue.apply_settings(gs.settings)
	_apply_settings_live()
	_refresh_ui_text()
	_show_title()

func _apply_safe_area() -> void:
	var safe := Vector4(0, 0, 0, 0)
	if OS.has_feature("mobile") or DisplayServer.get_name() == "Android":
		var win := DisplayServer.window_get_size()
		var sa := DisplayServer.get_display_safe_area()
		if sa.size.x > 0 and win.x > 0 and win.y > 0:
			var sx := 1280.0 / float(win.x)
			var sy := 720.0 / float(win.y)
			var scr := get_viewport().get_visible_rect().size
			var scale_f := minf(scr.x / float(win.x), scr.y / float(win.y))
			safe = Vector4(sa.position.x * scale_f, sa.position.y * scale_f, maxf((win.x - sa.end.x) * scale_f, 0.0), maxf((win.y - sa.end.y) * scale_f, 0.0))
	hud.set_safe_area(safe.x, safe.y + 6.0, safe.z, safe.w)
	overlay.safe = safe
	menus.safe = safe
	dialogue.safe_bottom = safe.w
	dialogue.apply_safe()

func _make_vehicles() -> void:
	for vkey in ["bike", "kapcai"]:
		var body := CharacterBody3D.new()
		body.name = "Vehicle_" + vkey
		body.collision_layer = 0
		body.collision_mask = 1
		var cs := CollisionShape3D.new()
		var box := BoxShape3D.new()
		box.size = Vector3(0.7, 1.3, 2.1)
		cs.shape = box
		cs.position = Vector3(0, 0.75, 0)
		body.add_child(cs)
		add_child(body)
		var rig := VehicleRig.new()
		rig.build(vkey)
		body.add_child(rig)
		vehicles[vkey] = body
		rigs[vkey] = rig

func _build_panels() -> void:
	for p in [["ledger", LedgerPanel.new()], ["bag", BagPanel.new()], ["map", MapPanel.new()], ["shop", ShopPanel.new()], ["cargo", CargoPanel.new()]]:
		var key: String = p[0]
		var node: Control = p[1]
		node.name = "Panel_" + key
		panels_layer.add_child(node)
		panels[key] = node
		node.closed.connect(func(_r): _on_panel_closed(key))
	panels["ledger"].direction_requested.connect(_on_ledger_direction)
	panels["shop"].changed_state.connect(_on_shop_changed)
	panels["shop"].notice.connect(func(t, k): hud.show_toast(t, k))
	panels["cargo"].changed_state.connect(_on_cargo_changed)
	panels["cargo"].notice.connect(func(t, k): hud.show_toast(t, k))

func _connect_ui() -> void:
	hud.action_pressed.connect(_on_action_pressed)
	hud.menu_button.connect(_on_menu_button)
	hud.camera_dragged.connect(func(dx, dy): cam.rotate_camera(dx, dy))
	hud.camera_zoomed.connect(func(amt):
		cam.zoom(amt)
		gs.settings["camera_distance"] = cam.distance)
	dialogue.choice_made.connect(_on_dialogue_choice)
	dialogue.closed.connect(_on_dialogue_closed)
	overlay.finished.connect(_on_activity_finished)
	menus.title_action.connect(_on_title_action)
	menus.pause_action.connect(_on_pause_action)
	menus.settings_changed.connect(_on_settings_changed)
	menus.wake_dismissed.connect(_on_wake_dismissed)
	menus.confirm_result.connect(_on_confirm_result)

func _refresh_ui_text() -> void:
	_apply_theme_text()
	_apply_settings_live()

func _apply_theme_text() -> void:
	# rebuild UI text-dependent nodes with the current text scale
	hud.set_accessibility(gs.settings)

# ================================================================ title / game flow
func _show_title() -> void:
	screen = "title"
	active_modal = ""
	kenduri_event = false
	harvest_active = false
	overlay.deactivate()
	dialogue.close_silently()
	for k in panels.keys():
		panels[k].visible = false
	hud.set_hud_visible(false)
	hud.set_actions([])
	player.set_move(Vector3.ZERO, 0.0)
	audio.set_weather(false, false)
	audio.set_moving("", 0.0)
	audio.set_place("",false)
	audio.set_context("home",false)
	gs.player_pos = [START_POS.x, 0.0, START_POS.z]
	gs.player_yaw = START_YAW
	gs.transport = "walk"
	_place_player_at_start()
	world.refresh_npc_slots(gs)
	world.sync_state(gs, true)
	_sync_vehicles(true)
	cam.fov = 47.
	cam.position = Vector3(-126,2.15,4.9)
	cam.look_at(Vector3(-135,2.29,-6),Vector3.UP)
	menus.show_title(save.peek(), float(gs.settings.get("text_size", 1.0)))

func _place_player_at_start() -> void:
	if player.riding != "":
		_stop_riding(true)
	player.teleport(START_POS, START_YAW)
	player.pose_override = ""
	player.set_carrying(false)
	cam.snap_behind(START_POS, START_YAW)

func _on_title_action(action: String) -> void:
	audio.play("tap", -6.0)
	match action:
		"new":
			if save.has_save():
				menus.show_confirm("Mulai permainan baru?", "Simpanan sedia ada akan ditimpa apabila anda mula bermain. Tindakan ini tidak boleh dibatalkan.", "Ya, main baru", "Batal")
				confirm_cb = Callable(self, "_start_new_after_confirm")
			else:
				start_new_game(GameState.DEFAULT_SEED)
		"continue":
			_continue_game()
		"settings":
			menus.show_settings(gs.settings, false, false)
		"guide":
			menus.show_guide_from("title")
		"quit":
			get_tree().quit()

func _start_new_after_confirm(ok: bool) -> void:
	if ok:
		start_new_game(GameState.DEFAULT_SEED)

func start_new_game(seed_value: int = GameState.DEFAULT_SEED) -> void:
	title_changes.clear()
	var keep_settings: Dictionary = gs.settings.duplicate(true)
	gs.new_game(seed_value)
	gs.settings = keep_settings
	_begin_play(false)
	_autosave(true)

var title_changes: Dictionary = {}

func _continue_game() -> void:
	var r := save.load_state(gs)
	if not bool(r["ok"]):
		gs.new_game(GameState.DEFAULT_SEED)
		menus.show_confirm("Simpanan tidak dapat dibaca", "Fail simpanan rosak dan tiada sandaran yang sah. Mulakan permainan baru?", "Main baru", "Kembali")
		confirm_cb = Callable(self, "_start_new_after_confirm")
		return
	if not title_changes.is_empty():
		gs.settings.merge(title_changes,true)
		title_changes.clear()
	_begin_play(true)
	if str(r["source"]) == "backup":
		hud.show_toast("Simpanan utama rosak — sandaran dipulihkan.", "info")

func _begin_play(continued: bool) -> void:
	screen = "playing"
	active_modal = ""
	kenduri_event = false
	harvest_active = false
	dialogue.close_silently()
	overlay.deactivate()
	menus.hide_all()
	for k in panels.keys():
		panels[k].visible = false
	clock_accum = gs.clock_fraction
	_intro_clock = 0.0
	last_minute_seen = -1
	last_day_seen = -1
	direction = {}
	custom_hint = {}
	intro_timers = []
	player.pose_override = ""
	player.set_carrying(false)
	_apply_settings_live()
	cam.sensitivity = float(gs.settings.get("sensitivity", 1.0))
	hud.set_accessibility(gs.settings)
	hud.set_hud_visible(true)
	audio.apply_settings(gs.settings)
	# unload any previous ride
	if player.riding != "":
		player.set_riding("")
	player.collision_layer = 2
	player.collision_mask = 1
	var pos := Vector3(float(gs.player_pos[0]), float(gs.player_pos[1]), float(gs.player_pos[2]))
	var yaw: float = float(gs.player_yaw)
	player.teleport(pos, yaw)
	if gs.transport in ["bike", "kapcai"] and gs.vehicles.has(gs.transport):
		_place_vehicle(gs.transport, pos, yaw)
		_begin_riding(gs.transport)
	else:
		gs.transport = "walk"
	cam.snap_behind(pos, yaw)
	_sync_vehicles(true)
	world.refresh_npc_slots(gs)
	world.sync_state(gs, true)
	_refresh_hud()
	_update_hint()
	if not continued:
		# intro timers: camera hint then Timah's opening line (first 15 seconds)
		intro_timers = [{"at": 5.8, "kind": "cam_hint", "done": false}, {"at": .45, "kind": "timah_line", "done": false}]
		audio.play("drip", -8.0)
		audio.play("bird", -12.0)
		if bool(gs.settings.get("tutorial_hints", true)):
			hud.set_hint("")
			_set_direction(Data.loc_pos("LOC_KEDAI"), "Kedai Runcit", -1, "tutorial_kedai")
	else:
		# restore pending day-21 event or resume an interrupted sleep
		if int(gs.pending_target) >= 0:
			if not bool(gs.kenduri["attended"]):
				_trigger_kenduri(false)
			else:
				_resume_after_kenduri()
		else:
			_update_hint()
		hud.show_toast("Selamat kembali — Hari %d, %s" % [gs.day, Data.time_text(gs.minute)], "info")
	_sync_audio_place()

func _resume_after_kenduri() -> void:
	kenduri_event = false
	var res: Dictionary = gs.resume_pending()
	_process_time_result(res)

# ================================================================ clock & time flow
func _is_busy() -> bool:
	return active_modal != "" or dialogue.is_open() or overlay.active or kenduri_event or menus.is_open() or harvest_active or backgrounded or screen != "playing"

func _clock_running() -> bool:
	return screen == "playing" and not _is_busy()

func _process(delta: float) -> void:
	if screen != "title":
		# clock
		if _clock_running():
			clock_accum += delta
			var guard := 0
			while clock_accum >= 1.0 and guard < 5:
				guard += 1
				clock_accum -= 1.0
				_on_clock_tick()
	# other per-frame updates
	if screen == "playing":
		# input → movement
		var axis := _read_move_axis()
		_update_player_movement(axis)
		if _can_move() or dialogue.is_open(): world.tick_npcs(delta,player.position)
		world.update_rain_follow(player.global_position)
		# camera
		var tpos: Vector3 = player.global_position
		var tyaw: float = player.facing_yaw
		if player.riding != "":
			tpos = vehicles[player.riding].global_position
			tyaw = vehicles[player.riding].rotation.y
		if speaker != null and dialogue.is_open() and not overlay.active:
			var eye_target := tpos
			if world.npc_slot(str(speaker.get_meta("npc_id","")))=="kedai":
				eye_target = speaker.position+Vector3(clampf(tpos.x-speaker.position.x,-.6,.6),0,2.)
				speaker.rotation.y = atan2(speaker.position.x-eye_target.x,-2.)
			cam.conversation(speaker,eye_target)
			speaker.gesture = "talk"
			player.human.visible = false
		elif not overlay.active and not kenduri_event:
			if speaker != null:
				speaker.gesture = ""
				speaker = null
			player.human.visible = true
			cam.update_camera(delta, tpos, tyaw, Vector2(axis.x, axis.y).length() > 0.2 and (player.riding != "" or player.current_speed > 0.4))
		if dialogue.is_open():
			hud.root.visible = false
		elif not menus.is_open() and not overlay.active and active_modal=="" and not kenduri_event:
			hud.root.visible = true
		if activity_ctx=="fishing":
			player.pose_override = "reel" if overlay.fish_phase in ["tension","bite"] else "cast"
		field_work.update(overlay,player,cam)
		player.animate(delta)
		if activity_ctx=="fishing" and overlay.active:
			tackle.update(cam,player,overlay)
		else:
			tackle.visible = false
		# throttled syncs
		sync_timer += delta
		if sync_timer >= 0.25:
			sync_timer = 0.0
			world.sync_state(gs, false)
			action_timer += 0.25
			if action_timer >= 0.12:
				action_timer = 0.0
				_refresh_actions()
				_update_direction_state()
				_update_hud_throttled()
		for vkey in rigs.keys():
			if player.riding == vkey:
				rigs[vkey].spin_wheels(delta, ride_speed)
		if harvest_active:
			world.tick_harvest_anim(delta)
		audio.set_moving(player.riding, ride_speed)
		audio.walk(player.global_position,player.riding=="" and _can_move(),gs.is_wet() and (player.position.z<3. or player.position.x<100.))
		# intro timers
		if _clock_running() and not intro_timers.is_empty():
			if _intro_clock<3.2 and not cam.reduced_motion and axis.length()<.05 and absf(cam.yaw-START_YAW)<.015 and absf(cam.pitch-.188)<.01:
				var ease := smoothstep(0.,3.2,_intro_clock)
				var angle := lerp_angle(atan2(3.3,4.2),cam.yaw,ease)
				var radius := lerpf(5.34,cam.distance*cos(cam.pitch),ease)
				cam.position = player.position+Vector3(sin(angle)*radius,lerpf(1.94,cam.position.y,ease),cos(angle)*radius)
				cam.look_at(Vector3(-127.3,1.42,-2.5).lerp(player.position+Vector3.UP*1.32,ease),Vector3.UP)
			elif _intro_clock<3.2:
				_intro_clock = 3.2
			if gs.day != 1 or player.position.distance_to(START_POS) > 20:
				intro_timers.clear()
				if world.npc_node("NPC_TIMAH").gesture=="wave": world.npc_node("NPC_TIMAH").gesture=""
				hud.show_subtitle("","",0.)
			else:
				_tick_intro(delta)

var _intro_clock: float = 0.0
var _intro_active: bool = false

func _tick_intro(delta: float) -> void:
	if intro_timers.is_empty():
		_intro_active = false
		return
	_intro_active = true
	_intro_clock += delta
	if _intro_clock > 3.45:
		var timah: Node3D = world.npc_node("NPC_TIMAH")
		if timah.gesture=="wave": timah.gesture=""
	for it in intro_timers:
		if bool(it["done"]):
			continue
		if _intro_clock >= float(it["at"]):
			it["done"] = true
			match str(it["kind"]):
				"cam_hint":
					if bool(gs.settings.get("tutorial_hints", true)):
						hud.show_subtitle("", "Seret untuk lihat", 3.4)
				"timah_line":
					hud.show_subtitle("Mak Cik Timah", "Pagi, Mat. Licin lagi jalan tu.", 4.2)
					audio.play("drip", -10.0)
					world.npc_node("NPC_TIMAH").gesture = "wave"

func _on_clock_tick() -> void:
	if not _clock_running():
		return
	var res: Dictionary = gs.tick_minute()
	gs.refresh_rng_state()
	if gs.minute >= Data.DAY_END:
		res["auto_sleep"] = true
	_process_time_result(res)

func _process_time_result(res: Dictionary) -> void:
	if not (res.get("missed", []) as Array).is_empty():
		for pid in res["missed"]:
			var p: Dictionary = gs.promise_by_instance(str(pid))
			hud.show_toast("Janji terlepas — %s" % Data.npc_name(p.get("source_npc", "NPC_ZALEHA")), "bad")
		audio.play("fail", -4.0)
		_autosave()
	if bool(res.get("interrupted", false)):
		_trigger_kenduri(true)
		return
	if bool(res.get("auto_sleep", false)):
		_do_sleep(true)
		return
	if bool(res.get("woke", false)):
		_on_woke(res)
		return
	_on_time_changed()

func _on_time_changed() -> void:
	world.refresh_npc_slots(gs)
	world.sync_state(gs, false)
	_refresh_hud()
	_update_hint()
	_sync_audio_place()
	audio.set_weather(gs.is_rainy(), gs.is_heavy())
	if gs.minute % 10 == 0:
		_update_map_if_open()

func _refresh_hud() -> void:
	if hud == null:
		return
	hud.update_top(gs)

func _update_hud_throttled() -> void:
	_refresh_hud()
	# tutorial kedai detection
	if gs.day == 1 and not bool(gs.get_flag("tutorial_kedai", false)) and not harvest_active:
		if player.global_position.distance_to(Data.loc_pos("LOC_KEDAI")) < 11.0:
			gs.set_flag("tutorial_kedai", true)
			_update_hint()
	_sync_audio_place()

func _sync_audio_place() -> void:
	if audio == null:
		return
	var kind := ""
	var p: Vector3 = player.global_position
	if absf(p.z - 100.0) < 14.0 and p.x > -90.0 and p.x < 78.0:
		kind = "parit"
	elif absf(p.z - 137.6) < 12.0 and p.x > -150.0 and p.x < -2.0:
		kind = "tali_air"
	elif p.x > 34.0 and p.x < 140.0 and p.z > 190.0 and p.z < 228.0:
		kind = "sungai"
	elif p.x > 55.0 and p.x < 100.0 and p.z > 70.0 and p.z < 195.0:
		kind = "anak_sungai"
	var region := "river" if kind!="" else ""
	if p.distance_squared_to(Vector3(-125,0,3.8))<175.: region="home"
	elif p.distance_squared_to(Vector3(26,0,6))<138.: region="warung"
	elif p.z>294. and (_pasar_open() or world.kenduri_root.visible): region="market"
	audio.set_context(region,gs.minute>=1125)
	audio.set_place(kind, gs.is_rainy())
	audio.set_weather(gs.is_rainy(), gs.is_heavy())

# ================================================================ input
func _can_move() -> bool:
	return screen == "playing" and not backgrounded and active_modal == "" and not dialogue.is_open() and not overlay.active and not kenduri_event and not menus.is_open()

func _read_move_axis() -> Vector2:
	var a := Vector2.ZERO
	if not _can_move():
		return Vector2.ZERO
	var hv: Vector2 = hud.get_move_vector()
	if hv.length() > 0.05:
		a = hv
	else:
		# keyboard
		if Input.is_key_pressed(KEY_A) or Input.is_key_pressed(KEY_LEFT):
			a.x -= 1.0
		if Input.is_key_pressed(KEY_D) or Input.is_key_pressed(KEY_RIGHT):
			a.x += 1.0
		if Input.is_key_pressed(KEY_W) or Input.is_key_pressed(KEY_UP):
			a.y -= 1.0
		if Input.is_key_pressed(KEY_S) or Input.is_key_pressed(KEY_DOWN):
			a.y += 1.0
		if a.length() > 1.0:
			a = a.normalized()
	return a

func _camera_forward() -> Vector3:
	return Vector3(-sin(cam.yaw), 0.0, -cos(cam.yaw))

func _camera_right() -> Vector3:
	return Vector3(cos(cam.yaw), 0.0, -sin(cam.yaw))

func _update_player_movement(axis: Vector2) -> void:
	if player.riding != "":
		player.set_move(Vector3.ZERO, 0.0)
		return
	if not _can_move():
		player.set_move(Vector3.ZERO, 0.0)
		return
	if harvest_active:
		var dir_h := _camera_forward() * (-axis.y) + _camera_right() * axis.x
		if dir_h.length() > 1.0:
			dir_h = dir_h.normalized()
		player.set_move(dir_h, Data.CARRY_SLOW if harvest_carried else Data.WALK_SPEED)
		return
	var dir_w := _camera_forward() * (-axis.y) + _camera_right() * axis.x
	if dir_w.length() > 1.0:
		dir_w = dir_w.normalized()
	var wet_track: bool = gs.is_wet() and world.on_dirt(player.position)
	player.set_move(dir_w, Data.WALK_SPEED * dir_w.length() * (0.8 if wet_track else 1.0))

func _unhandled_key_input(event: InputEvent) -> void:
	if not (event is InputEventKey) or not event.pressed or event.echo:
		return
	var key: int = event.keycode
	if key == KEY_F12:
		_save_screenshot()
		return
	if screen != "playing":
		return
	# dialogue takes number keys / advance
	if dialogue.is_open():
		if key == KEY_E or key == KEY_ENTER or key == KEY_SPACE:
			dialogue.advance()
			get_viewport().set_input_as_handled()
		elif key >= KEY_1 and key <= KEY_9:
			dialogue.choose(key - KEY_1)
			get_viewport().set_input_as_handled()
		return
	if active_modal != "" or overlay.active or kenduri_event:
		return
	match key:
		KEY_ESCAPE:
			_open_pause()
			get_viewport().set_input_as_handled()
		KEY_TAB:
			_toggle_panel("ledger")
			get_viewport().set_input_as_handled()
		KEY_B:
			_toggle_panel("bag")
			get_viewport().set_input_as_handled()
		KEY_M:
			_toggle_panel("map")
			get_viewport().set_input_as_handled()
		KEY_E, KEY_ENTER, KEY_SPACE:
			if not current_actions.is_empty():
				var first: Dictionary = current_actions[0]
				if bool(first.get("enabled", true)):
					_on_action_pressed(str(first["id"]))
				get_viewport().set_input_as_handled()
		KEY_Q:
			cam.rotate_camera(-120.0, 0.0)
		KEY_R:
			cam.rotate_camera(120.0, 0.0)

func _save_screenshot() -> void:
	var img := get_viewport().get_texture().get_image()
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path("user://screenshots"))
	var n := 1
	while FileAccess.file_exists("user://screenshots/shot_%03d.png" % n):
		n += 1
	img.save_png("user://screenshots/shot_%03d.png" % n)
	hud.show_toast("Tangkapan layar disimpan (%d)" % n, "info")

# ================================================================ interactions: gather actions
func _dist2(a: Vector3, b: Vector3) -> float:
	return Vector2(a.x - b.x, a.z - b.z).length()

func _refresh_actions() -> void:
	if screen != "playing" or _is_busy():
		if not harvest_active:
			if not current_actions.is_empty():
				current_actions = []
				hud.set_actions([])
			return
	if harvest_active:
		_collect_harvest_actions()
		return
	var list: Array = []
	var p: Vector3 = player.global_position
	if player.riding != "":
		list = [{"id": "dismount", "label": "Turun", "primary": true, "sub": "Basikal" if player.riding == "bike" else "Kapcai"}]
		current_actions = list
		hud.set_actions(list)
		return
	# ----- listening (Bisik Warung): Din & Zaleha talking together at the kedai on day 1 before 11:00
	if _listen_available():
		list.append({"id": "listen", "label": "Dengar", "hold": 3.0, "primary": true, "sub": "Tahan 3 saat"})
	# ----- kenduri attendance
	if gs.kenduri_available() and _dist2(p, Vector3(128, 0, 322)) < 9.0:
		list.append({"id": "attend_kenduri", "label": "Hadiri kenduri", "primary": list.is_empty(), "sub": "Kenduri keluarga"})
	# ----- NPC talk (nearest available)
	var best_npc := ""
	var best_d := 2.9
	for id in Data.NPC_ORDER:
		if not world.npc_visible(id):
			continue
		var d: float = _dist2(p, world.npc_pos(id))
		if d < best_d:
			best_d = d
			best_npc = id
	if best_npc != "":
		list.append({"id": "talk:" + best_npc, "label": "Cakap", "primary": list.is_empty(), "sub": Data.npc_name(best_npc)})
	# ----- fishing spots
	for sid in Data.FISH_SPOTS.keys():
		var sp: Dictionary = Data.FISH_SPOTS[sid]
		if _dist2(p, sp["pos"]) < 3.4:
			list.append({"id": "fish:" + sid, "label": "Mancing", "primary": list.is_empty(), "sub": str(sp["name"])})
			break
	# ----- rubber trees & latex
	for t in Data.RUBBER_TREES:
		var tp: Vector3 = t["pos"]
		if _dist2(p, tp) < 3.1:
			var tid: String = t["id"]
			var rec: Dictionary = gs.rubber_tree(tid)
			if bool(rec["container"]):
				if gs.rubber_tree_latex_ready(tid):
					list.append({"id": "latex:" + tid, "label": "Kutip lateks", "primary": list.is_empty(), "sub": "RM4"})
				else:
					var left: int = maxi(int(rec["tap_stamp"]) + Data.LATEX_DELAY - gs.now_stamp(), 0)
					list.append({"id": "latex_wait:" + tid, "label": "Kutip lateks", "enabled": false, "sub": "Siap %d min lagi" % left})
			elif gs.rubber_tree_tappable(tid):
				list.append({"id": "rubber:" + tid, "label": "Menoreh", "primary": list.is_empty(), "sub": "Getah"})
			else:
				var why := "Hari basah" if not gs.rubber_tapping_available() else "Dah ditoreh hari ni"
				list.append({"id": "rubber_none:" + tid, "label": "Menoreh", "enabled": false, "sub": why})
			break
	# ----- fruit trees
	for t in Data.FRUIT_TREES:
		if _dist2(p, t["pos"]) < 3.2:
			var tid2: String = t["id"]
			if not gs.fruit_can_collect():
				list.append({"id": "fruit_none", "label": "Kutip", "enabled": false, "sub": "Cukup untuk hari ni"})
			elif gs.bag_free() < 1:
				list.append({"id": "fruit_none", "label": "Kutip", "enabled": false, "sub": "Beg penuh"})
			else:
				list.append({"id": "fruit:" + tid2, "label": "Kutip", "primary": list.is_empty(), "sub": "Buah masak · RM2"})
			break
	# ----- sawit pickup
	if _dist2(p, Data.SAWIT_PICKUP) < 3.4:
		if gs.sawit_can_generate():
			list.append({"id": "sawit", "label": "Kutip buah lerai", "primary": list.is_empty(), "sub": "Guni sawit · RM6"})
		else:
			var why2 := "Had harian dicapai" if int(gs.sawit["generated"]) >= Data.SAWIT_LIMIT_PER_DAY else "Dua guni sedang menunggu"
			list.append({"id": "sawit_none", "label": "Kutip buah lerai", "enabled": false, "sub": why2})
		if int(gs.sawit["waiting"]) > 0:
			var vnear := _nearest_vehicle(p, 8.0)
			if vnear != "":
				list.append({"id": "cargo_sawit:" + vnear, "label": "Pindah muatan", "sub": "Guni menunggu"})
	# ----- vehicles (parked)
	var vkey_near := _nearest_vehicle(p, 2.8)
	if vkey_near != "":
		list.append({"id": "ride:" + vkey_near, "label": "Naik", "primary": list.is_empty(), "sub": "Basikal" if vkey_near == "bike" else "Kapcai"})
		list.append({"id": "cargo:" + vkey_near, "label": "Pindah muatan", "sub": "Beg ↔ kenderaan"})
	if _dist2(p, world.street.COOPS[0])<2.35 and gs.daily_count("ayam")==0:
		list.append({"id":"ayam","label":"Tabur dedak","primary":list.is_empty(),"sub":"Ayam kampung · 5 min"})
	# ----- home sleep
	if _dist2(p, Vector3(-126.0, 0, -2.4)) < 4.0:
		list.append({"id": "sleep", "label": "Tidur", "primary": list.is_empty(), "sub": "Sampai esok"})
	# ----- pasar malam stalls
	if _pasar_open():
		if minf(_dist2(p,Vector3(123.4,0,304)),_dist2(p,Vector3(123.4,0,316))) < 3.4:
			list.append({"id": "pasar_food", "label": "Beli makan", "primary": list.is_empty(), "sub": "RM3"})
		elif minf(_dist2(p,Vector3(132.6,0,304)),_dist2(p,Vector3(132.6,0,322))) < 3.4:
			list.append({"id": "pasar_goods", "label": "Beli kuih", "primary": list.is_empty(), "sub": "RM2"})
	# ----- world pickups (full-bag fish, spilled cargo)
	for pk in gs.pickups_near(p, 2.6):
		var pid: String = pk["id"]
		if gs.bag_free() >= Data.item_slots(pk["item"]):
			list.append({"id": "pickup:" + pid, "label": "Kutip", "primary": list.is_empty(), "sub": str(pk.get("label", "Tertinggal"))})
		else:
			list.append({"id": "pickup_full:" + pid, "label": "Kutip", "enabled": false, "sub": "Ruang penuh"})
		break
	# limit to 3 buttons, keep priority order
	if list.size() > 3:
		list = list.slice(0, 3)
	current_actions = list
	hud.set_actions(list)

func _collect_harvest_actions() -> void:
	var list: Array = []
	var p: Vector3 = player.global_position
	var collect_p: Vector3 = Data.field_collect_pos(harvest_field)
	var stack_p: Vector3 = Data.field_stack_pos(harvest_field)
	if not harvest_carried and harvest_taken < 3 and _dist2(p, collect_p) < 3.4:
		list.append({"id": "p_angkat", "label": "Angkat", "primary": true, "sub": "Guni padi %d/3" % (harvest_taken + 1)})
	elif harvest_carried and _dist2(p, stack_p) < 3.4:
		list.append({"id": "p_letak", "label": "Letak", "primary": true, "sub": "Susun di petak %s" % harvest_field})
	elif harvest_carried:
		list.append({"id": "p_carry_info", "label": "Bawa", "enabled": false, "sub": "Ke tempat susun"})
	else:
		list.append({"id": "p_walk_info", "label": "Angkat", "enabled": false, "sub": "Pergi ke titik kutipan"})
	list.append({"id": "p_cancel", "label": "Batal", "sub": "Tinggalkan kerja"})
	current_actions = list
	hud.set_actions(list)

func _nearest_vehicle(p: Vector3, radius: float) -> String:
	var best := ""
	var bd := radius
	for vkey in ["bike", "kapcai"]:
		if player.riding == vkey:
			continue
		var d: float = _dist2(p, vehicles[vkey].global_position)
		if d < bd:
			bd = d
			best = vkey
	return best

func _nearby_story() -> String:
	for key: String in [Data.RUMOUR_FISH,"R_DIN_JERUK","R_LAN_BEKAL"]:
		var rumour: Dictionary = Data.RUMOURS[key]
		if gs.day!=rumour.offer_day or not gs.note_by_template(key).is_empty(): continue
		if key==Data.RUMOUR_FISH and (gs.minute>=660 or gs.get_flag("fish_rumour_listened",false)): continue
		var a: String = rumour.speakers[0]
		var b: String = rumour.speakers[1]
		if not world.npc_visible(a) or not world.npc_visible(b): continue
		var start: Vector3 = world.npc_pos(a)
		var end: Vector3 = world.npc_pos(b)
		if start.distance_to(end)<8.0 and player.position.distance_to(start.lerp(end,.5))<9.:
			return key
	return ""

func _listen_available() -> bool:
	return _nearby_story()!=""

func _pasar_open() -> bool:
	return (gs.day % 3 == 0) and gs.minute >= Data.PASAR_FROM and gs.minute < Data.PASAR_UNTIL

func _on_menu_button(name: String) -> void:
	audio.play("tap", -6.0)
	match name:
		"bag":
			_toggle_panel("bag")
		"ledger":
			_toggle_panel("ledger")
		"map":
			_toggle_panel("map")
		"pause":
			_open_pause()

func _toggle_panel(key: String) -> void:
	if screen != "playing" or kenduri_event or overlay.active:
		return
	if active_modal == key:
		_close_panel(key)
		return
	if _is_busy():
		return
	_open_panel(key)

func _open_panel(key: String) -> void:
	hud.release_all()
	active_modal = key
	hud.set_paused_chip(true)
	hud.input_enabled = false
	var ts := float(gs.settings.get("text_size", 1.0))
	match key:
		"ledger":
			panels["ledger"].open(gs, "janji", ts)
		"bag":
			panels["bag"].open(gs, ts)
		"map":
			panels["map"].open(gs, ts)
	hud.root.visible = false

func _close_panel(key: String) -> void:
	panels[key].visible = false
	active_modal = ""
	hud.set_paused_chip(false)
	hud.input_enabled = true
	hud.root.visible = true
	_refresh_hud()
	_update_hint()

func _on_panel_closed(key: String) -> void:
	if active_modal == key:
		_close_panel(key)

func _update_map_if_open() -> void:
	if active_modal == "map":
		panels["map"].refresh(gs)

# ================================================================ actions
func _on_action_pressed(id: String) -> void:
	if screen != "playing":
		return
	if harvest_active:
		if id == "p_angkat":
			_harvest_lift()
		elif id == "p_letak":
			_harvest_place()
		elif id == "p_cancel":
			_finish_harvest(false)
		return
	if _is_busy():
		return
	audio.play("tap", -8.0)
	if id.begins_with("talk:"):
		_talk(npcs_target(id))
	elif id.begins_with("fish:"):
		_start_fishing(id.substr(5))
	elif id.begins_with("rubber:"):
		_start_rubber(id.substr(7))
	elif id.begins_with("latex:"):
		_collect_latex(id.substr(6))
	elif id.begins_with("rubber_none:") or id.begins_with("latex_wait:") or id == "sawit_none" or id == "fruit_none" or id.begins_with("pickup_full:"):
		hud.show_toast(_disabled_reason(id), "info")
	elif id.begins_with("fruit:"):
		_start_fruit(id.substr(6))
	elif id == "sawit":
		_start_sawit()
	elif id == "listen":
		_do_listen()
	elif id == "sleep":
		_show_dialogue_block(Dialogue.sleep_confirm_block())
	elif id == "attend_kenduri":
		_trigger_kenduri(false)
	elif id.begins_with("ride:"):
		_start_ride(id.substr(5))
	elif id == "dismount":
		_stop_riding(false)
	elif id.begins_with("cargo:"):
		_open_cargo(id.substr(6), false)
	elif id.begins_with("cargo_sawit:"):
		_open_cargo(id.substr(12), true)
	elif id.begins_with("pickup:"):
		_collect_pickup(id.substr(7))
	elif id == "ayam" and gs.daily_count("ayam")==0:
		gs.bump_daily("ayam")
		gs.add_memory("M_AYAM")
		world.street.fed = true
		audio.play("cluck",-9.,1.08)
		hud.show_subtitle("Mak Cik Timah", "Anak ayam tu dah pandai ikut hang, Mat.",3.8)
		_after_activity_time(5,true)
		_refresh_actions()
	elif id == "pasar_food":
		_open_shop("pasar", "buy")
	elif id == "pasar_goods":
		_open_shop("pasar", "buy")

func npcs_target(id: String) -> String:
	return id.substr(5)

func _disabled_reason(id: String) -> String:
	if id.begins_with("rubber_none:"):
		return "Hari basah — getah tidak boleh ditoreh." if not gs.rubber_tapping_available() else "Pokok ini sudah ditoreh hari ini."
	if id.begins_with("latex_wait:"):
		return "Lateks belum siap. Ia siap 180 minit selepas pokok ditoreh."
	if id == "sawit_none":
		return "Had harian dicapai atau dua guni masih menunggu di titik kutipan."
	if id == "fruit_none":
		return "Had dua buah sehari dicapai atau beg Mat penuh."
	if id.begins_with("pickup_full:"):
		return "Ruang penuh — kosongkan satu ruang beg dahulu."
	return "Tidak tersedia sekarang."

# ================================================================ listening
func _do_listen() -> void:
	var key := _nearby_story()
	if key=="": return
	var result: String = gs.record_note(key)
	match result:
		"record":
			if key==Data.RUMOUR_FISH: gs.set_flag("fish_rumour_listened", true)
			hud.show_toast("Catatan didengar — lihat dalam Buku Janji (Catatan).", "good")
			audio.play("success", -8.0)
			_autosave()
		"existing":
			hud.show_toast("Catatan ini sudah ada dalam buku.", "info")
		"full":
			hud.show_toast("Cukup catatan untuk hari ini", "info")
	_update_hint()
	_refresh_actions()

# ================================================================ dialogue engine
func _talk(npc_id: String) -> void:
	var block := Neighbours.dialogue(Dialogue.build(npc_id,gs),npc_id,gs)
	for note: Dictionary in gs.notes:
		if note.source_npc==npc_id and note.template_id!=Data.RUMOUR_FISH and gs.confirm_note(note.template_id):
			_autosave()
	gs.set_flag("visit_"+npc_id,gs.day)
	var npc = world.npc_node(npc_id)
	speaker = npc
	if npc != null:
		npc.set_meta("npc_id",npc_id)
		# face each other
		var d: Vector3 = player.global_position - npc.global_position
		d.y = 0
		if d.length() > 0.1:
			npc.rotation.y = atan2(-d.x, -d.z)
			player.facing_yaw = atan2(d.x, d.z)
			player.human.rotation.y = player.facing_yaw
	_show_dialogue_block(block)

func _show_dialogue_block(block: Dictionary) -> void:
	if block.has("on_open"):
		_run_silent_action(block["on_open"])
	hud.release_all()
	hud.input_enabled = false
	hud.set_actions([])
	current_actions = []
	if dialogue.is_open():
		dialogue.show_block(block)
	else:
		dialogue.open(block)
	# gesture: talking pose while dialogue is open
	player.pose_override = "talk"

func _on_dialogue_choice(action: Dictionary, next_block: Dictionary) -> void:
	var res := _exec_dialogue_action(action)
	if res.get("close_all", false):
		# The action already closed the dialogue and may have opened another UI or dialogue
		# (for example sleep -> day-21 kenduri welcome), so never close anything here.
		if not dialogue.is_open() and active_modal == "" and not overlay.active and not kenduri_event:
			player.pose_override = ""
		return
	if bool(res.get("next", false)):
		if not next_block.is_empty():
			_show_dialogue_block(next_block)
		else:
			_close_dialogue_now()
		return
	if res.has("block"):
		_show_dialogue_block(res["block"])
		return
	_close_dialogue_now()

func _close_dialogue_now() -> void:
	# emulate the natural close: run on_finish of the current block
	var fin: Dictionary = dialogue.block.get("on_finish", {})
	player.pose_override = ""
	dialogue.close_silently()
	_run_on_finish(fin)

func _on_dialogue_closed(fin: Dictionary) -> void:
	player.pose_override = ""
	_run_on_finish(fin)

func _run_silent_action(action: Dictionary) -> void:
	match str(action.get("type", "")):
		"set_flag":
			gs.set_flag(str(action["key"]), action["value"])
		"confirm_note":
			var tpl: String = str(action.get("template", Data.RUMOUR_FISH))
			if gs.confirm_note(tpl):
				audio.play("tap", -10.0)
				_autosave()

func _exec_dialogue_action(action: Dictionary) -> Dictionary:
	var t: String = str(action.get("type", "close"))
	match t:
		"close":
			return {"next": true}
		"offer","bring","extend","repair":
			var who := str(action.who)
			var instance := str(action.get("promise",""))
			if speaker!=world.npc_node(who) or not world.npc_visible(who): return {"next":false}
			if t!="offer" and Neighbours.record(gs,who).get("instance_id","")!=instance: return {"next":false}
			var line := ""
			match t:
				"offer":
					if Neighbours.accept(gs,who): line = "Terima kasih, Mat. Esok sebelum pukul sebelas, na."
				"bring":
					if Neighbours.deliver(gs,who,instance): line = Neighbours.STORIES[who].thanks
				"extend":
					if gs.reschedule_promise(instance): line = "Baiklah, aku tunggu sehari lagi."
				"repair":
					if gs.apologise_promise(instance).ok: line = "Takpa, Mat. Lain kali habaq awal sikit."
			if line.is_empty(): return {"next":false}
			_autosave()
			_update_hint()
			audio.play("success",-9.)
			return {"block":Dialogue.block([Dialogue.say(Data.npc_name(who),line)])}
		"accept_fish":
			var p: Dictionary = gs.accept_fish_promise()
			hud.show_toast("Janji diterima — tarikh akhir: %s" % Data.deadline_text(int(p["deadline_day"]), int(p["deadline_minute"])), "good")
			audio.play("success", -6.0)
			_autosave()
			_update_hint()
			return {"next": true}
		"reschedule":
			var ok: bool = gs.reschedule_promise(str(action.get("promise", "")))
			if ok:
				var pr: Dictionary = gs.promise_by_instance(str(action.get("promise", "")))
				hud.show_toast("Janji dilanjutkan — tarikh akhir baharu: %s" % Data.deadline_text(int(pr["deadline_day"]), int(pr["deadline_minute"])), "good")
				audio.play("success", -6.0)
				_autosave()
				_update_hint()
				return {"next": true}
			return {"block": Dialogue.block([Dialogue.say("Mak Cik Zaleha", "Maaf, Mat. Masa untuk melanjutkan janji dah lepas.")])}
		"deliver_fish":
			var d: Dictionary = gs.deliver_fish(str(action.get("promise", "")), str(action.get("item", "")))
			if bool(d["ok"]):
				hud.show_toast("Janji ditepati — kepercayaan Mak Cik Zaleha meningkat.", "good")
				audio.play("success", -5.0)
				_autosave()
				_update_hint()
				return {"next": true}
			var reason: String = str(d.get("reason", ""))
			if reason == "expired":
				hud.show_toast("Janji terlepas — tarikh akhir telah tiba.", "bad")
				audio.play("fail", -6.0)
				_autosave()
				_update_hint()
				return {"block": Dialogue.block([Dialogue.say("Mak Cik Zaleha", "Maaf, Mat. Dah sampai masanya. Janji tu dah terlepas.")])}
			if reason == "no_fish":
				return {"block": Dialogue.block([Dialogue.say("Mak Cik Zaleha", "Mana ikannya, Mat? Beg hang kosong.")])}
			return {"next": false}
		"apologise":
			var a: Dictionary = gs.apologise_promise(str(action.get("promise", "")))
			if bool(a["ok"]):
				hud.show_toast("Maaf diterima — kepercayaan dipulihkan.", "good")
				audio.play("success", -8.0)
				_autosave()
				_update_hint()
				return {"next": true}
			return {"next": false}
		"buy_meal":
			var r: String = gs.buy_meal()
			if r == "ok":
				hud.show_toast("Nasi lauk RM3.00 — sedap!", "good")
				audio.play("coin", -6.0)
				_autosave()
				return {"block": Dialogue.block([Dialogue.say("", "Mat makan nasi lauk panas. RM3.00. Kenyang!")])}
			return {"block": Dialogue.block([Dialogue.say("", "Duit tak cukup untuk beli makan.")])}
		"kenduri_fish":
			var r2: Dictionary = gs.kenduri_contribution_fish()
			if bool(r2["ok"]):
				hud.show_toast("Sumbangan ikan untuk kenduri diterima.", "good")
				audio.play("success", -6.0)
				_autosave()
				return {"block": Dialogue.block([Dialogue.say("Mak Cik Timah", "Alhamdulillah. Nanti mak masak untuk kenduri. Terima kasih, Mat.")])}
			if str(r2["reason"]) == "not_enough":
				return {"block": Dialogue.block([Dialogue.say("Mak Cik Timah", "Nampak macam tak cukup dua ekor tu, Mat. Bawak dua ekor ya.")])}
			if str(r2["reason"]) == "window":
				return {"block": Dialogue.block([Dialogue.say("Mak Cik Timah", "Simpan dulu ikan tu, Mat. Nanti dekat-dekat kenduri kita kira.")])}
			return {"block": Dialogue.block([Dialogue.say("Mak Cik Timah", "Ikan tu dah mak terima. Terima kasih, Mat.")])}
		"kenduri_pledge":
			if gs.kenduri_pledge_setup():
				hud.show_toast("Mak Cik Timah mencatat bantuan Mat untuk menyusun tempat.", "good")
				audio.play("tap", -8.0)
				_autosave()
			return {"next": true}
		"open_shop":
			player.pose_override = ""
			dialogue.close_silently()
			_open_shop(str(action.get("vendor", "kedai")), str(action.get("tab", "buy")))
			return {"close_all": true}
		"start_takraw":
			player.pose_override = ""
			dialogue.close_silently()
			_start_takraw()
			return {"close_all": true}
		"start_paddy":
			player.pose_override = ""
			dialogue.close_silently()
			_start_harvest(str(action.get("field", "")))
			return {"close_all": true}
		"do_sleep":
			player.pose_override = ""
			dialogue.close_silently()
			_do_sleep(false)
			return {"close_all": true}
		"lepak":
			return {"next": false}
	return {"next": false}

func _run_on_finish(fin: Dictionary) -> void:
	if fin.is_empty():
		_finish_dialogue_resume()
		return
	match str(fin.get("type", "")):
		"lepak":
			_do_lepak(int(fin.get("minutes", 20)), str(fin.get("memory", "")))
		"hint_fish":
			if bool(gs.settings.get("tutorial_hints", true)):
				_set_custom_hint("Lan di titi. Cuba mancing di rusuk parit berhampiran.", 40.0, Data.FISH_SPOTS["SPOT_PARIT"]["pos"], "Parit")
			_finish_dialogue_resume()
		_:
			_finish_dialogue_resume()

func _finish_dialogue_resume() -> void:
	if kenduri_event:
		# welcome finished (or pre-kenduri dialogue) → finish kenduri flow
		if bool(gs.kenduri["attended"]) and not dialogue.is_open():
			_finish_kenduri_flow()
		return
	hud.input_enabled = true
	_refresh_actions()
	_update_hint()

func _do_lepak(minutes: int, memory_id: String) -> void:
	if memory_id != "":
		gs.add_memory(memory_id)
	if minutes > 0:
		var res: Dictionary = gs.advance_time(minutes)
		hud.show_toast("Lepak +%d minit%s" % [minutes, (" · " + str(Data.MEMORY_LABELS.get(memory_id, ""))) if memory_id != "" else ""], "info")
		_autosave()
		hud.input_enabled = true
		_process_time_result(res)
	else:
		hud.input_enabled = true
		_autosave()
		_refresh_actions()
		_update_hint()

# ================================================================ panels: shop / cargo
func _open_shop(vendor: String, tab: String) -> void:
	hud.release_all()
	dialogue.close_silently()
	active_modal = "shop"
	hud.set_paused_chip(true)
	hud.input_enabled = false
	hud.root.visible = false
	panels["shop"].open(gs, vendor, tab, float(gs.settings.get("text_size", 1.0)))

func _on_shop_changed() -> void:
	gs.refresh_rng_state()
	_autosave()
	_sync_vehicles(true)
	_refresh_hud()

func _open_cargo(vkey: String, pickup: bool) -> void:
	if vkey == "" or not vehicles.has(vkey):
		return
	hud.release_all()
	active_modal = "cargo"
	hud.set_paused_chip(true)
	hud.input_enabled = false
	hud.root.visible = false
	panels["cargo"].open(gs, vkey, pickup, float(gs.settings.get("text_size", 1.0)))

func _on_cargo_changed() -> void:
	_autosave()
	_sync_vehicles(true)
	_refresh_hud()
	world.sync_state(gs, false)

func _on_ledger_direction(pos: Vector3, label: String) -> void:
	_set_direction(pos, label, 240.0,"ledger")
	_close_panel("ledger")
	hud.show_toast("Penunjuk arah ditetapkan ke %s." % label, "info")

# ================================================================ activities: fishing / rubber / fruit / sawit / takraw
func _begin_activity(ctx: String) -> void:
	activity_origin = player.global_position
	activity_yaw = player.facing_yaw
	activity_rng = gs.rng.state
	player.teleport(activity_origin, activity_yaw)
	activity_ctx = ctx
	hud.release_all()
	hud.set_actions([])
	current_actions = []
	hud.input_enabled = false
	hud.set_paused_chip(true)
	hud.set_hud_visible(false)

func _start_fishing(spot_id: String) -> void:
	if not Data.FISH_SPOTS.has(spot_id):
		return
	_begin_activity("fishing")
	fish_spot_last = spot_id
	player.pose_override = "cast"
	var sp: Dictionary = Data.FISH_SPOTS[spot_id]
	# face the water
	var wp: Vector3 = sp["water_pos"]
	var d: Vector3 = Vector3(wp.x, 0, wp.z) - player.global_position
	if d.length() > 0.1:
		player.facing_yaw = atan2(-d.x, -d.z)
		player.human.rotation.y = player.facing_yaw
	overlay.start_fishing(sp, gs, gs.settings)
	player.human.visible = true
	tackle.frame(cam,player,wp,gs.water_level())
	tackle.update(cam,player,overlay)

func _start_rubber(tree_id: String) -> void:
	_begin_activity("rubber")
	rubber_target_id = tree_id
	player.pose_override = "work"
	overlay.start_rubber(tree_id, gs, gs.settings)
	field_work.start("rubber",world.rubber_cuts[tree_id].global_position,cam,overlay,player)

func _start_fruit(tree_id: String) -> void:
	_begin_activity("fruit")
	fruit_target_id = tree_id
	player.pose_override = "hold"
	overlay.start_fruit(tree_id, gs, gs.settings)
	var fruit: Node3D = world.fruit_clusters[tree_id]
	field_work.start("fruit",fruit.global_position,cam,overlay,player,fruit)

func _start_sawit() -> void:
	_begin_activity("sawit")
	player.pose_override = "hold"
	overlay.start_sawit(gs, gs.settings)
	field_work.start("sawit",Data.SAWIT_PALM,cam,overlay,player,world.sawit_clusters)

func _start_takraw() -> void:
	_begin_activity("takraw")
	player.pose_override = "hold"
	overlay.start_takraw(gs, gs.settings)
	field_work.start("takraw",player.position,cam,overlay,player)

func _collect_latex(tree_id: String) -> void:
	var r: String = gs.rubber_collect(tree_id)
	match r:
		"ok":
			hud.show_toast("+1 Lateks (RM4) masuk beg.", "good")
			audio.play("pluck", -8.0)
			_autosave()
		"full":
			hud.show_toast("Ruang penuh — lateks kekal di pokok.", "bad")
		"not_ready":
			hud.show_toast("Lateks belum siap (180 minit selepas ditoreh).", "info")
		_:
			hud.show_toast("Tiada lateks di pokok ini.", "info")
	world.sync_state(gs, false)
	_refresh_hud()
	_refresh_actions()

func _collect_pickup(pickup_id: String) -> void:
	var r: String = gs.collect_pickup(pickup_id)
	if r == "ok":
		hud.show_toast("Diambil masuk beg.", "good")
		audio.play("pluck", -8.0)
		_autosave()
		world.sync_pickups(gs)
		_refresh_hud()
		_refresh_actions()
	elif r == "full":
		hud.show_toast("Ruang penuh.", "bad")

func _on_activity_finished(res: Dictionary) -> void:
	field_work.finish(player)
	var kind: String = str(res.get("kind", ""))
	player.pose_override = ""
	hud.set_hud_visible(true)
	hud.set_paused_chip(false)
	hud.input_enabled = true
	match activity_ctx:
		"fishing":
			_finish_fishing(kind, res)
		"rubber":
			_finish_rubber(kind)
		"fruit":
			_finish_fruit(kind)
		"sawit":
			_finish_sawit(kind)
		"takraw":
			_finish_takraw(kind, res)
		"kenduri_setup":
			_finish_kenduri_setup(kind)
	activity_ctx = ""
	if not kenduri_event:
		_refresh_actions()
		_update_hint()

func _finish_fishing(kind: String, res: Dictionary) -> void:
	var sp: Dictionary = Data.FISH_SPOTS.get(_last_fish_spot(), {"pos": player.global_position, "water_pos": player.global_position, "water": "LOC_PARIT"})
	match kind:
		"blocked":
			pass  # no time cost
		"cancel_before":
			hud.show_toast("Mancing dibatalkan (+10 min).", "info")
			_after_activity_time(10, false)
		"nobite":
			hud.show_toast("Tiada sambaran (+10 min).", "info")
			_after_activity_time(10, false)
		"cancel_after":
			hud.show_toast("Mancing dibatalkan selepas sambaran (+20 min).", "info")
			_after_activity_time(20, false)
		"fail":
			hud.show_toast("Talian putus — ikan terlepas (+20 min).", "bad")
			audio.play("fail", -6.0)
			_after_activity_time(20, false)
		"landed":
			var fish: String = str(res.get("fish", "ITEM_PUYU"))
			var drop := Vector3(sp["pos"].x, 0.0, sp["pos"].z) + Vector3(0.8, 0.0, -0.6)
			var g: Dictionary = gs.grant_fish(fish, drop, "Ikan tertinggal")
			if bool(g["full"]):
				hud.show_toast("Ruang penuh — %s diletakkan di titik kutipan berhampiran. Kosongkan ruang beg dan kutip semula." % Data.item_name(fish), "bad")
				audio.play("fail", -8.0)
			else:
				hud.show_toast("Dapat %s! (RM%.2f) — masuk beg." % [Data.item_name(fish), Data.sell_sen(fish) / 100.0], "good")
				audio.play("success", -5.0)
			world.sync_pickups(gs)
			_after_activity_time(30, true)

var fish_spot_last: String = "SPOT_PARIT"

func _last_fish_spot() -> String:
	return fish_spot_last

func _after_activity_time(mins: int, save_now: bool) -> void:
	gs.refresh_rng_state()
	var res: Dictionary = gs.advance_time(mins)
	_autosave()
	world.sync_state(gs, false)
	_refresh_hud()
	_process_time_result(res)

func _finish_rubber(kind: String) -> void:
	if kind == "done":
		gs.rubber_tap_complete(rubber_target_id)
		hud.show_toast("Pokok ditoreh. Lateks boleh dikutip 180 minit dari sekarang (+10 min).", "good")
		audio.play("chop", -5.0)
		world.sync_state(gs, false)
		_after_activity_time(10, true)
	else:
		hud.show_toast("Menoreh dibatalkan (+5 min). Pokok itu belum ditoreh.", "info")
		_after_activity_time(5, true)

var rubber_target_id: String = "TREE_R1"
var fruit_target_id: String = "TREE_F1"

func _finish_fruit(kind: String) -> void:
	if kind == "done":
		var r: String = gs.fruit_collect()
		match r:
			"ok":
				hud.show_toast("+1 Buah Tempatan (RM2) masuk beg (+15 min).", "good")
				audio.play("pluck", -5.0)
			"full":
				hud.show_toast("Ruang penuh — buah kekal di pokok. Kosongkan satu ruang beg.", "bad")
			"limit":
				hud.show_toast("Had dua buah sehari sudah dicapai.", "info")
		world.sync_state(gs, false)
		_after_activity_time(15, true)
	else:
		# cancelling fruit gathering has no stated time cost
		_autosave()
		_refresh_hud()
		_refresh_actions()

func _finish_sawit(kind: String) -> void:
	if kind == "done":
		# prefer a vehicle parked near the grove; the sack must fit whole in a single rack
		var near := _nearest_vehicle(player.global_position, 9.0)
		# also consider any vehicle within 12 m of the pickup point
		if near == "":
			for vkey in ["bike", "kapcai"]:
				if _dist2(vehicles[vkey].global_position, Data.SAWIT_PICKUP) < 12.0:
					near = vkey
					break
		var pref := ""
		if near == "bike":
			if gs.cargo_free("bike", "front") >= 2:
				pref = "bike:front"
			elif gs.cargo_free("bike", "rear") >= 2:
				pref = "bike:rear"
			else:
				pref = "bike:front"
		elif near == "kapcai":
			pref = "kapcai:"
		var r: String = gs.sawit_deliver_sack(pref)
		if r.begins_with("vehicle:"):
			hud.show_toast("Guni sawit dimuatkan ke kenderaan (+30 min). Nilai RM6.", "good")
			audio.play("chop", -5.0)
			_sync_vehicles(true)
		elif r == "waiting":
			hud.show_toast("Guni sawit diletakkan di titik kutipan (+30 min). Tiada kenderaan dengan dua ruang kosong dalam satu rak.", "info")
			audio.play("chop", -5.0)
		world.sync_state(gs, false)
		_after_activity_time(30, true)
	else:
		hud.show_toast("Buah lerai tidak sempat dikutip (+10 min).", "info")
		_after_activity_time(10, true)

func _finish_takraw(kind: String, res: Dictionary) -> void:
	if kind == "done":
		gs.add_memory("M_LAN_TAKRAW")
		var hits: int = int(res.get("hits", 0))
		hud.show_toast("Main takraw dengan Lan! %d/3 sepakan tepat. (+30 min)" % hits, "good")
		audio.play("success", -6.0)
		_after_activity_time(30, true)
	else:
		_autosave()
		_refresh_hud()
		_refresh_actions()

func _finish_kenduri_setup(kind: String) -> void:
	if kind == "done":
		if gs.kenduri_complete_setup():
			hud.show_toast("Meja, kerusi dan pinggan tersusun cantik! Mak Cik Timah berterima kasih.", "good")
			audio.play("success", -6.0)
			world.sync_kenduri(gs)
			_autosave()
	_kenduri_attend_and_welcome(false)

# ================================================================ paddy harvest (free-roam activity)
func _start_harvest(field: String) -> void:
	if field == "" or not gs.paddy_field_workable(field):
		hud.show_toast("Petak ini tidak boleh dituai sekarang.", "info")
		return
	activity_origin = player.global_position
	activity_yaw = player.facing_yaw
	harvest_active = true
	harvest_field = field
	harvest_carried = false
	harvest_stacked = 0
	harvest_taken = 0
	player.set_carrying(false)
	hud.set_paused_chip(true)
	world.set_harvest_mode(field)
	world.set_harvest_carry(false, 0, 0)
	audio.play("tap", -6.0)
	_update_hint()
	_refresh_actions()

func _harvest_lift() -> void:
	if harvest_carried or harvest_taken >= 3:
		return
	harvest_carried = true
	harvest_taken += 1
	player.set_carrying(true)
	audio.play("chop", -4.0)
	world.set_harvest_carry(true, harvest_stacked, harvest_taken)
	_refresh_actions()
	_update_hint()

func _harvest_place() -> void:
	if not harvest_carried:
		return
	harvest_carried = false
	harvest_stacked += 1
	player.set_carrying(false)
	audio.play("chop", -4.0)
	world.set_harvest_carry(false, harvest_stacked, harvest_taken)
	if harvest_stacked >= 3:
		_finish_harvest(true)
	else:
		_refresh_actions()
		_update_hint()

func _finish_harvest(completed: bool) -> void:
	if not harvest_active:
		return
	var field: String = harvest_field
	harvest_active = false
	harvest_carried = false
	player.set_carrying(false)
	hud.set_paused_chip(false)
	world.set_harvest_mode("")
	if completed:
		gs.paddy_complete(field)
		gs.earn(Data.PADI_PAY_SEN)
		hud.show_toast("Tuai selesai! Upah RM8.00 (+60 min). Kak Suri berterima kasih.", "good")
		audio.play("success", -6.0)
		player.pose_override = ""
		_after_activity_time(60, true)
	else:
		hud.show_toast("Kerja tuai dibatalkan. Tiada bayaran, tiada masa dicaj.", "info")
		_refresh_actions()
		_update_hint()

# ================================================================ riding
func _place_vehicle(vkey: String, pos: Vector3, yaw: float) -> void:
	var body: CharacterBody3D = vehicles[vkey]
	body.position = Vector3(pos.x, 0.0, pos.z)
	body.rotation.y = yaw
	body.velocity = Vector3.ZERO

func _sync_vehicles(force: bool = false) -> void:
	for vkey in ["bike", "kapcai"]:
		var body: CharacterBody3D = vehicles[vkey]
		if player.riding != vkey:
			var p: Vector3 = gs.vehicle_pos(vkey)
			body.position = Vector3(p.x, 0.0, p.z)
			body.rotation.y = gs.vehicle_yaw(vkey)
			body.velocity = Vector3.ZERO
		rigs[vkey].sync_cargo(gs)

func _start_ride(vkey: String) -> void:
	if player.riding != "":
		return
	var body: CharacterBody3D = vehicles[vkey]
	# carry the ridden vehicle position into state so saves stay consistent
	gs.vehicle_set_pos(vkey, body.global_position, body.rotation.y)
	player.global_position = body.global_position
	_begin_riding(vkey)
	audio.play("tap", -6.0)
	cam.yaw = body.rotation.y

func _begin_riding(vkey: String) -> void:
	var body: CharacterBody3D = vehicles[vkey]
	player.set_riding(vkey)
	player.global_position = body.global_position
	player.facing_yaw = body.rotation.y
	player.human.rotation.y = body.rotation.y
	player.human.position = Vector3.ZERO
	gs.transport = vkey
	ride_speed = 0.0
	ride_steer_accum = 0.0
	ride_sharp_clock = 0.0
	ride_warned = false
	foot_warned = false
	hud.release_all()
	player.control_enabled = false
	_refresh_actions()

func _stop_riding(silent: bool) -> void:
	var vkey: String = player.riding
	if vkey == "":
		return
	var body: CharacterBody3D = vehicles[vkey]
	var pos := body.global_position
	var yaw := body.rotation.y
	# choose a safe dismount spot beside the vehicle
	var best := pos
	for off in [Vector3(1.0, 0, 0), Vector3(-1.0, 0, 0), Vector3(0, 0, 1.2), Vector3(0, 0, -1.2)]:
		var cand: Vector3 = pos + off.rotated(Vector3.UP, yaw)
		if _spot_is_free(cand):
			best = cand
			break
	gs.vehicle_set_pos(vkey, pos, yaw)
	gs.vehicles[vkey]["parked_at"] = _nearest_parking_name(pos)
	player.set_riding("")
	player.collision_layer = 2
	player.collision_mask = 1
	player.human.position = Vector3.ZERO
	player.human.rotation.y = 0.0
	player.teleport(best, yaw)
	gs.transport = "walk"
	ride_speed = 0.0
	player.control_enabled = true
	foot_warned = false
	hud.release_all()
	hud.set_hint("")
	if not silent:
		_autosave()
		audio.play("tap", -8.0)
	_refresh_actions()
	_update_hint()

func _spot_is_free(pos: Vector3) -> bool:
	if pos.x < -160 or pos.x > 160 or pos.z < -158 or pos.z > 352:
		return false
	var space := get_world_3d().direct_space_state
	var q := PhysicsShapeQueryParameters3D.new()
	var sh := SphereShape3D.new()
	sh.radius = 0.34
	q.shape = sh
	q.transform = Transform3D(Basis.IDENTITY, pos + Vector3(0, 0.9, 0))
	q.collision_mask = 1
	return space.intersect_shape(q, 1).is_empty()

func _on_surau_footpath(pos: Vector3) -> bool:
	if _dist_to_path(pos, World.PATH_SURAU) >= 5.5:
		return false
	if _dist_to_path(pos, World.ROAD_MAIN) < 6.5:
		return false
	if _dist_to_path(pos, World.ROAD_SOUTH) < 6.5:
		return false
	if _dist_to_path(pos, World.ROAD_TITI_SOUTH) < 6.5:
		return false
	if _dist_to_path(pos, World.ROAD_PEKAN) < 6.5:
		return false
	return true

func _dist_to_path(pos: Vector3, pts: Array) -> float:
	var p := Vector2(pos.x, pos.z)
	var best := 1e9
	for i in range(pts.size() - 1):
		var a: Vector2 = pts[i]
		var b: Vector2 = pts[i + 1]
		var ab := b - a
		var t := clampf((p - a).dot(ab) / maxf(ab.length_squared(), 0.0001), 0.0, 1.0)
		best = minf(best, p.distance_to(a + ab * t))
	return best

func _nearest_parking_name(pos: Vector3) -> String:
	var best := "Jalan"
	var bd := 60.0
	for sp in Data.PARKING_SPOTS:
		var d: float = _dist2(pos, sp["pos"])
		if d < bd:
			bd = d
			best = str(sp["name"])
	return best

func _physics_process(delta: float) -> void:
	if screen != "playing" or player.riding == "" or not _clock_running():
		return
	var vkey: String = player.riding
	var body: CharacterBody3D = vehicles[vkey]
	var axis := _read_move_axis()
	var max_speed: float = Data.BIKE_SPEED if vkey == "bike" else Data.KAPCAI_SPEED
	var is_kapcai: bool = vkey == "kapcai"
	# Shortcut: the surau footpath is for walking and a pushed bicycle only.
	var on_footpath: bool = _on_surau_footpath(body.global_position)
	if on_footpath:
		if is_kapcai:
			max_speed = 0.0
			if not foot_warned:
				foot_warned = true
				hud.show_toast("Laluan surau ialah laluan pejalan kaki — kapcai tidak boleh masuk. Turun dan tolak atau ikut jalan utama.", "info")
		else:
			max_speed = minf(max_speed, 2.0)
			if not foot_warned and body.global_position.distance_to(Data.loc_pos("LOC_KEDAI")) > 12.0:
				foot_warned = true
			if not str(hud.hint_label.text).begins_with("Tolak basikal"):
				hud.set_hint("Tolak basikal di laluan sempit (laluan surau).")
	elif str(hud.hint_label.text).begins_with("Tolak basikal"):
		_update_hint()
	if max_speed == 0.0:
		ride_speed = move_toward(ride_speed, 0.0, 8.0 * delta)
	var front_u: int = gs.cargo_used("bike", "front")
	var rear_u: int = gs.cargo_used("bike", "rear")
	var imbalance := absi(front_u - rear_u) if vkey == "bike" else 0
	var steer_mult := 1.0
	var speed_mult := 1.0
	if imbalance >= 2:
		steer_mult *= 0.7
	if imbalance >= 3:
		steer_mult *= 0.78
		speed_mult *= 0.55
	if is_kapcai and gs.is_wet() and bool(gs.upgrades.get("UPG_KAPCAI_HANDLING", false)):
		steer_mult *= 1.3
	if imbalance >= 2 and not ride_warned:
		ride_warned = true
		hud.show_toast("Muatan tidak seimbang — stereng berat%s." % (" dan laju berkurang" if imbalance >= 3 else ""), "info")
	if gs.is_wet() and world.on_dirt(body.position):
		speed_mult *= 0.8
	if axis.length() > 0.08:
		var dir_w: Vector3 = _camera_forward() * (-axis.y) + _camera_right() * axis.x
		if dir_w.length() > 0.05:
			var want_yaw: float = atan2(-dir_w.x, -dir_w.z)
			var diff: float = wrapf(want_yaw - body.rotation.y, -PI, PI)
			var turn_rate: float = (2.9 if vkey == "bike" else 2.3) * steer_mult
			var step: float = clampf(diff, -turn_rate * delta, turn_rate * delta)
			body.rotation.y += step
			ride_steer_accum = ride_steer_accum + absf(step) if absf(diff) > 0.48 else 0.0
			var throttle: float = clampf(axis.length(), 0.0, 1.0) * clampf(1.0 - absf(diff) * 0.55, 0.25, 1.0)
			ride_speed = move_toward(ride_speed, max_speed * throttle * speed_mult, (3.2 if vkey == "bike" else 5.5) * delta)
	else:
		ride_speed = move_toward(ride_speed, 0.0, 6.0 * delta)
	# bicycle spill rule on wet dirt with imbalance 3 and a sharp turn
	if vkey == "bike":
		ride_sharp_clock = maxf(ride_sharp_clock - delta, 0.0)
		var sharp := ride_steer_accum > 0.36 and ride_sharp_clock <= 0.0
		if sharp:
			ride_sharp_clock = 1.2
			ride_steer_accum = 0.0
		if sharp and ride_speed > 3.0 and world.on_dirt(body.position) and GsSpill(gs, front_u, rear_u, ride_speed):
			var rack: String = "front" if front_u >= rear_u else "rear"
			var lst: Array = gs.cargo_list("bike", rack)
			if not lst.is_empty():
				var idx := gs.rng.randi_range(0, lst.size() - 1)
				var item: String = lst[idx]
				lst.remove_at(idx)
				gs.spill_stamp = gs.now_stamp()
				gs.add_pickup(item, body.global_position + Vector3(0.6, 0, 0.4), "Muatan tercicir")
				hud.show_toast("Muatan tercicir! %s jatuh di jalan — kutip semula." % Data.item_name(item), "bad")
				audio.play("fail", -6.0)
				world.sync_pickups(gs)
				_autosave()
	if axis.length() < 0.08:
		ride_steer_accum = maxf(ride_steer_accum - delta * 0.6, 0.0)
	var fwd := Vector3(-sin(body.rotation.y), 0.0, -cos(body.rotation.y))
	body.velocity = fwd * ride_speed + Vector3(0, -2.0, 0)
	body.move_and_slide()
	# keep vehicles inside the map & on ground
	body.global_position.x = clampf(body.global_position.x, -160.0, 160.0)
	body.global_position.z = clampf(body.global_position.z, -158.0, 352.0)
	body.global_position.y = 0.0
	if body.is_on_wall():
		# gentle bump: lose some speed
		ride_speed *= 0.86
	player.global_position = body.global_position
	player.facing_yaw = body.rotation.y
	player.current_speed = ride_speed
	player.human.rotation.y = body.rotation.y
	if ride_speed > 6.0:
		cam.add_shake(0.03)
	chain_timer -= delta
	if chain_timer <= 0.0 and ride_speed > 1.0 and not is_kapcai:
		chain_timer = 1.8 / ride_speed
		audio.play("reel", -30.0, 0.5)

func GsSpill(state, front: int, rear: int, _spd: float) -> bool:
	if not Rules.spill_eligible(front, rear, state.is_wet(), true, state.now_stamp() - int(state.spill_stamp)):
		return false
	# randomly decide whether this sharp turn actually spills (keeps it occasional)
	return state.rng.randf() < 0.6

# ================================================================ sleeping & waking
func _do_sleep(auto: bool) -> void:
	if kenduri_event:
		return
	hud.release_all()
	hud.input_enabled = false
	hud.set_actions([])
	current_actions = []
	player.pose_override = ""
	var res: Dictionary = gs.sleep_until_morning()
	if auto and not bool(res.get("interrupted", false)):
		hud.show_toast("Pukul 23:00 — Mat tertidur.", "info")
	_process_time_result(res)

func _on_woke(res: Dictionary) -> void:
	# wake at home porch
	if player.riding != "":
		_stop_riding(true)
	player.teleport(START_POS, START_YAW)
	player.pose_override = ""
	cam.snap_behind(START_POS, START_YAW)
	gs.player_pos = [START_POS.x, 0.0, START_POS.z]
	gs.player_yaw = START_YAW
	gs.transport = "walk"
	gs.overheard_today = 0
	gs.overheard_day = gs.day
	clock_accum = 0.0
	world.refresh_npc_slots(gs)
	world.sync_state(gs, true)
	_sync_vehicles(true)
	audio.set_weather(gs.is_rainy(), gs.is_heavy())
	_refresh_hud()
	_autosave()
	# build morning summary
	var events: Array = []
	for pid in res.get("missed", []):
		var p: Dictionary = gs.promise_by_instance(str(pid))
		events.append({
			"kind": "bad",
			"title": "Janji terlepas",
			"text": "Janji dengan %s terlepas. Kepercayaan −%d. Cari dia dan minta maaf bila sempat." % [Data.npc_name(p.get("source_npc", "NPC_ZALEHA")), int(p.get("missed_loss", 0))],
		})
	if not (res.get("expired_notes", []) as Array).is_empty():
		events.append({"kind": "info", "title": "Catatan luput", "text": "Catatan lama yang tidak disahkan telah luput. Tiada penalti."})
	var act: Dictionary = gs.active_fish_promise()
	if not act.is_empty():
		events.append({
			"kind": "info",
			"title": "Janji masih aktif",
			"text": "Hantar 1 ikan kepada Mak Cik Zaleha sebelum %s." % Data.deadline_text(int(act["deadline_day"]), int(act["deadline_minute"])),
		})
	for task: Dictionary in gs.promises:
		if task.template_id!=Data.PROMISE_FISH and task.state in ["accepted","rescheduled"]:
			events.append({"kind":"info","title":Data.npc_name(task.source_npc),"text":"%s · %s"%[Data.item_name(task.required_item),Data.deadline_text(task.deadline_day,task.deadline_minute)]})
	if gs.day == Data.KENDURI_DAY:
		events.append({"kind": "info", "title": "Hari kenduri!", "text": "Kenduri keluarga di pekan bermula pukul 12:00 tengah hari. Mat sentiasa dijemput."})
	if gs.day >= 15 and gs.day <= 20:
		events.append({"kind": "info", "title": "Menuju hari kenduri", "text": "Kenduri pada Hari 21. Mak Cik Timah mungkin menghargai bantuan, tetapi ia pilihan sahaja."})
	var env_text := "%s · %s" % ["Jalan basah" if gs.is_wet() else "Jalan kering", "Air tinggi" if gs.is_high_water() else "Air normal"]
	var summary := {
		"day": gs.day,
		"weather": gs.weather_label(),
		"env": env_text,
		"events": events,
		"text_scale": float(gs.settings.get("text_size", 1.0)),
	}
	active_modal = "wake"
	menus.safe = Vector4(menus.safe.x, menus.safe.y, menus.safe.z, menus.safe.w)
	menus.show_wake(summary)
	hud.root.visible = false
	hud.input_enabled = false
	_update_hint()

func _on_wake_dismissed() -> void:
	if active_modal == "wake":
		active_modal = ""
	if menus.mode == "wake":
		menus.hide_all()
	hud.root.visible = true
	hud.input_enabled = true
	hud.set_paused_chip(false)
	_refresh_hud()
	_update_hint()
	_refresh_actions()

# ================================================================ kenduri
func _trigger_kenduri(from_time_jump: bool) -> void:
	if kenduri_event:
		return
	kenduri_event = true
	hud.release_all()
	hud.input_enabled = false
	hud.set_actions([])
	current_actions = []
	current_actions.clear()
	overlay.deactivate()
	dialogue.close_silently()
	player.pose_override = ""
	player.set_move(Vector3.ZERO, 0.0)
	if player.riding != "":
		_stop_riding(true)
	# bring Mat to the kenduri entrance if he is elsewhere
	if _dist2(player.global_position, Vector3(126, 0, 320)) > 14.0:
		player.teleport(Vector3(126.5, 0, 318.5), PI)
		cam.snap_behind(Vector3(126.5, 0, 318.5), PI)
	world.sync_state(gs, true)
	audio.play("kenduri", -4.0)
	# optional setup contribution before the welcome
	if bool(gs.kenduri["contrib_setup_pledged"]) and not bool(gs.kenduri["contrib_setup_done"]):
		activity_ctx = "kenduri_setup"
		overlay.start_setup(gs, gs.settings)
		return
	_kenduri_attend_and_welcome(from_time_jump)

func _kenduri_attend_and_welcome(_early: bool) -> void:
	var was_attended: bool = bool(gs.kenduri["attended"])
	gs.kenduri_attend()
	if not was_attended:
		audio.play("success", -6.0)
	gs.refresh_rng_state()
	_autosave()
	hud.root.visible = true
	hud.set_paused_chip(false)
	world.refresh_npc_slots(gs)
	world.sync_kenduri(gs)
	var early: bool = gs.minute >= Data.KENDURI_FORCE and gs.minute < 1140
	_show_dialogue_block(Dialogue.kenduri_welcome_block(gs, early))

func _finish_kenduri_flow() -> void:
	kenduri_event = false
	activity_ctx = ""
	hud.input_enabled = true
	_refresh_hud()
	world.refresh_npc_slots(gs)
	world.sync_state(gs, true)
	if int(gs.pending_target) >= 0:
		_resume_after_kenduri()
	else:
		_refresh_actions()
		_update_hint()
		_autosave()

# ================================================================ pause & menus
func _open_pause() -> void:
	if screen != "playing" or kenduri_event or overlay.active or dialogue.is_open():
		return
	if active_modal != "":
		return
	hud.release_all()
	active_modal = "pause"
	hud.input_enabled = false
	hud.set_paused_chip(true)
	hud.root.visible = false
	var at_home: bool = player.riding == "" and _dist2(player.global_position, Vector3(-126.0, 0, -2.4)) < 12.0
	menus.show_pause(at_home)

func _on_pause_action(action: String) -> void:
	audio.play("tap", -6.0)
	match action:
		"resume":
			active_modal = ""
			menus.hide_all()
			hud.root.visible = true
			hud.input_enabled = true
			hud.set_paused_chip(false)
		"save":
			if _autosave(true):
				hud.show_toast("Permainan disimpan.", "good")
			else:
				hud.show_toast("Simpanan gagal! Cuba lagi.", "bad")
			menus.hide_all()
			active_modal = ""
			hud.root.visible = true
			hud.input_enabled = true
			hud.set_paused_chip(false)
		"settings":
			menus.show_settings(gs.settings, true, true)
		"guide":
			menus.show_guide_from("pause")
		"recover":
			_recover_to_road()
		"call_bike":
			_call_vehicle_home("bike")
		"call_kapcai":
			_call_vehicle_home("kapcai")
		"quit_to_title":
			_autosave()
			menus.hide_all()
			active_modal = ""
			_show_title()

func _on_settings_changed() -> void:
	_apply_settings_live()
	if screen == "title":
		title_changes = gs.settings.duplicate(true)
	if screen == "playing" and not overlay.active and not harvest_active:
		_autosave()

func _apply_settings_live() -> void:
	if gs == null or cam == null or hud == null or audio == null or world == null:
		return
	var s: Dictionary = gs.settings
	menus.text_scale = float(s.text_size)
	cam.configure(s, player.get_rid())
	hud.set_accessibility(s)
	dialogue.apply_settings(s)
	audio.apply_settings(s)
	preload("res://game/world/render_profile.gd").apply(get_viewport(),world,bool(s.battery_saver))
	world.sun.shadow_enabled = bool(s.get("shadows", true))
	world.set_effects_enabled(bool(s.get("effects", true)))
	if not bool(s.get("direction_marker", true)):
		hud.direction_target = null
	else:
		_update_direction_state()

func _recover_to_road() -> void:
	# "Bantu saya" → "Kembali ke jalan": move Mat and current vehicle to the nearest safe parking point, +10 min.
	if harvest_active:
		_finish_harvest(false)
	var p: Vector3 = player.global_position
	var best: Dictionary = Data.PARKING_SPOTS[0]
	var bd := 1e9
	for sp in Data.PARKING_SPOTS:
		var d: float = _dist2(p, sp["pos"])
		if d < bd:
			bd = d
			best = sp
	var target: Vector3 = best["pos"]
	var yaw: float = float(best.get("yaw", 0.0))
	menus.hide_all()
	active_modal = ""
	hud.root.visible = true
	hud.input_enabled = true
	hud.set_paused_chip(false)
	if player.riding != "":
		var vkey: String = player.riding
		_place_vehicle(vkey, target, yaw)
		player.global_position = target
		gs.vehicle_set_pos(vkey, target, yaw)
		gs.vehicles[vkey]["parked_at"] = str(best["name"])
	else:
		player.teleport(target, yaw)
	cam.snap_behind(target, yaw)
	gs.player_pos = [target.x, 0.0, target.z]
	gs.player_yaw = yaw
	hud.show_toast("Mat dipindahkan ke tempat selamat berhampiran: %s (+10 min)." % str(best["name"]), "info")
	var res: Dictionary = gs.advance_time(10)
	_process_time_result(res)

func _call_vehicle_home(vkey: String) -> void:
	var at_home: bool = player.riding == "" and _dist2(player.global_position, Vector3(-126.0, 0, -2.4)) < 12.0
	if not at_home:
		hud.show_toast("Pulang ke rumah dahulu untuk panggil kenderaan.", "info")
		return
	if player.riding == vkey:
		hud.show_toast("Turun dahulu sebelum panggil kenderaan ini.", "info")
		return
	menus.hide_all()
	active_modal = ""
	hud.root.visible = true
	hud.input_enabled = true
	hud.set_paused_chip(false)
	var target: Vector3 = Data.HOME_PARKING + (Vector3(2.2, 0, 0.4) if vkey == "kapcai" else Vector3.ZERO)
	gs.vehicle_set_pos(vkey, target, PI * 0.5)
	gs.vehicles[vkey]["parked_at"] = "Rumah"
	_sync_vehicles(true)
	hud.show_toast("%s dibawa pulang ke tempat letak rumah (+30 min)." % ("Basikal" if vkey == "bike" else "Kapcai"), "info")
	var res: Dictionary = gs.advance_time(30)
	_process_time_result(res)

func _on_confirm_result(ok: bool) -> void:
	var cb := confirm_cb
	confirm_cb = Callable()
	if active_modal == "confirm":
		active_modal = ""
	if cb.is_valid():
		cb.call(ok)
	if screen == "title" and not menus.is_open():
		cam.fov = 47.
	cam.position = Vector3(-126,2.15,4.9)
	cam.look_at(Vector3(-135,2.29,-6),Vector3.UP)
	menus.show_title(save.peek(), float(gs.settings.get("text_size", 1.0)))

# ================================================================ hints & direction
func _set_direction(pos: Vector3, label: String, seconds: float = -1.0, tag: String = "") -> void:
	direction = {"pos": pos, "label": label, "until": (Time.get_ticks_msec() / 1000.0 + seconds) if seconds > 0.0 else -1.0, "tag": tag}
	_update_direction_state()

func _set_custom_hint(text: String, seconds: float, dir_pos: Variant = null, dir_label: String = "") -> void:
	custom_hint = {"text": text, "until": Time.get_ticks_msec() / 1000.0 + seconds}
	if dir_pos != null:
		_set_direction(dir_pos, dir_label, seconds, "custom")

func _update_direction_state() -> void:
	if not bool(gs.settings.get("direction_marker", true)):
		hud.direction_target = null
		return
	var now := Time.get_ticks_msec() / 1000.0
	if not direction.is_empty() and float(direction["until"]) > 0.0 and now >= float(direction["until"]):
		direction = {}
	if direction.is_empty():
		hud.direction_target = null
		return
	var dp: Vector3 = direction["pos"]
	if _dist2(player.global_position, dp) < 6.0:
		if str(direction.get("tag", "")) != "tutorial_kedai":
			direction = {}
		hud.direction_target = null
		return
	hud.direction_target = dp
	hud.direction_label = str(direction["label"])
	hud.cam_yaw_ref = cam.yaw
	hud.player_pos_ref = player.global_position

func _update_hint() -> void:
	if screen != "playing":
		return
	if harvest_active:
		hud.set_hint(_harvest_hint_text())
		return
	if kenduri_event:
		hud.set_hint("")
		return
	var now := Time.get_ticks_msec() / 1000.0
	var hints_on: bool = bool(gs.settings.get("tutorial_hints", true))
	var text := ""
	var dir_pos: Variant = null
	var dir_label := ""
	var dir_tag := ""
	var gated := false   # gated by tutorial_hints setting
	# did Mat reach the titi on day 1?
	if gs.day == 1 and bool(gs.get_flag("tutorial_kedai", false)) and not bool(gs.get_flag("tutorial_titi", false)) and _dist2(player.global_position, Data.loc_pos("LOC_TITI")) < 12.0:
		gs.set_flag("tutorial_titi", true)
	# priority: custom hint → promise → kenduri day → tutorial
	if not custom_hint.is_empty() and float(custom_hint["until"]) > now:
		text = str(custom_hint["text"])
		gated = true
	elif not gs.active_fish_promise().is_empty():
		var p: Dictionary = gs.active_fish_promise()
		if gs.day == int(p["deadline_day"]):
			text = "Janji ikan dengan Mak Cik Zaleha: sebelum %s. Dia menunggu di kedai." % Data.time_text(int(p["deadline_minute"]))
		else:
			text = "Ikan untuk Mak Cik Zaleha  ·  %s" % Data.deadline_text(int(p["deadline_day"]), int(p["deadline_minute"]))
		var slot: String = Data.npc_slot("NPC_ZALEHA", gs.day, gs.minute)
		dir_pos = Data.npc_slot_pos("NPC_ZALEHA", slot) if slot != "" else Data.loc_pos("LOC_ZALEHA_HOME")
		dir_label = "Mak Cik Zaleha"
		dir_tag = "promise"
	elif gs.day == Data.KENDURI_DAY and gs.minute >= Data.KENDURI_OPEN and not bool(gs.kenduri["attended"]):
		text = "Kenduri keluarga di pekan sedang berlangsung. Hadir bila-bila masa sebelum 18:00."
		dir_pos = Data.loc_pos("LOC_KENDURI")
		dir_label = "Kenduri"
		dir_tag = "kenduri"
	elif gs.day == 1 and not bool(gs.get_flag("tutorial_kedai", false)):
		text = ""
		dir_pos = Data.loc_pos("LOC_KEDAI")
		dir_label = "Kedai Runcit"
		dir_tag = "tutorial_kedai"
		gated = true
	elif gs.day == 1 and not bool(gs.get_flag("tutorial_titi", false)) and gs.minute < 720:
		text = "Tahan Dengar untuk dengar khabar." if _listen_available() else ""
		dir_pos = Data.loc_pos("LOC_TITI")
		dir_label = "Titi"
		dir_tag = "tutorial_titi"
		gated = true
	elif gs.day >= 15 and gs.day <= 20 and gs.minute >= 720 and not bool(gs.kenduri["contrib_fish"]) and not bool(gs.kenduri["contrib_setup_pledged"]):
		text = "Kenduri keluarga pada Hari 21. Bercakap dengan Mak Cik Timah di rumah jika mahu membantu."
		gated = true
	if gated and not hints_on and dir_tag in ["tutorial_kedai", "tutorial_titi", "custom"]:
		text = ""
		dir_pos = null
	hud.set_hint(text)
	if direction.get("tag","")=="ledger":
		_update_direction_state()
		return
	if dir_pos != null:
		if not direction.is_empty() and str(direction.get("tag", "")) == dir_tag and direction["label"] == dir_label:
			direction["pos"] = dir_pos
		else:
			_set_direction(dir_pos, dir_label, -1.0, dir_tag)
	elif str(direction.get("tag", "")) in ["tutorial_kedai", "tutorial_titi", "promise", "kenduri"]:
		direction = {}
	_update_direction_state()

func _harvest_hint_text() -> String:
	if harvest_carried:
		return "Bawa guni ke bendera hijau, tekan “Letak”. (%d/3)" % harvest_stacked
	if harvest_taken >= 3:
		return "Tekan “Letak” di tempat susun. (%d/3)" % harvest_stacked
	return "Tuai padi: angkat guni di bendera merah, bawa ke bendera hijau. (%d/3)" % harvest_stacked

# ================================================================ save / load / lifecycle
func _autosave(announce: bool = false) -> bool:
	if screen != "playing":
		return false
	if player.riding != "":
		var vkey: String = player.riding
		gs.vehicle_set_pos(vkey, vehicles[vkey].global_position, vehicles[vkey].rotation.y)
		gs.player_pos = [player.global_position.x, 0.0, player.global_position.z]
		gs.player_yaw = vehicles[vkey].rotation.y
		gs.transport = vkey
	else:
		gs.player_pos = [player.global_position.x, 0.0, player.global_position.z]
		gs.player_yaw = player.facing_yaw
		gs.transport = "walk"
	gs.clock_fraction = clock_accum
	gs.refresh_rng_state()
	var ok: bool = save.save_state(gs)
	if not ok:
		hud.show_toast("Simpanan gagal. Cuba lagi.", "bad")
		push_warning("save failed: " + save.last_error)
	return ok

func _notification(what: int) -> void:
	if what == NOTIFICATION_WM_GO_BACK_REQUEST:
		# Android hardware/gesture Back. "quit_on_go_back" is turned off in project.godot, so the
		# system back gesture can never close the app; the request is handled as navigation here.
		_on_back_requested()
		return
	if disable_focus_pause:
		return
	if what == NOTIFICATION_APPLICATION_PAUSED or what == NOTIFICATION_APPLICATION_FOCUS_OUT or what == NOTIFICATION_WM_WINDOW_FOCUS_OUT:
		_on_app_background()
	elif what == NOTIFICATION_APPLICATION_RESUMED or what == NOTIFICATION_APPLICATION_FOCUS_IN or what == NOTIFICATION_WM_WINDOW_FOCUS_IN:
		_on_app_resume()

## Android Back button / back gesture: step back through menus and activities; never quit the app.
func _on_back_requested() -> void:
	if screen == "title":
		match menus.mode:
			"settings", "guide":
				menus.show_title(save.peek(), _title_text_scale())
			"confirm":
				_back_cancel_confirm()
		return
	if backgrounded:
		return
	if menus.is_open() or active_modal == "pause":
		_back_from_pause_layer()
		return
	if overlay.active:
		overlay.back_cancel()
		return
	if harvest_active:
		_finish_harvest(false)
		return
	if dialogue.is_open() or kenduri_event:
		return
	match active_modal:
		"ledger", "bag", "map":
			_close_panel(active_modal)
			return
		"shop", "cargo":
			if panels.has(active_modal):
				panels[active_modal].hide_panel()
			return
		"wake":
			_on_wake_dismissed()
			return
		"confirm":
			_back_cancel_confirm()
			return
	if active_modal == "":
		# Free gameplay: the stick and camera are dragged from the screen edges, and on gesture
		# navigation devices an inward swipe from a screen edge is Android's Back gesture.
		# Ignore those so a thumb sliding in from the edge never interrupts play; a deliberate
		# Back press (hardware / 3-button navigation, or a gesture with no finger at the edge) pauses.
		if hud.recent_edge_touch():
			return
		_open_pause()

func _title_text_scale() -> float:
	return float(gs.settings.get("text_size", 1.0))

func _back_cancel_confirm() -> void:
	menus.hide_all()
	menus.confirm_result.emit(false)
	if screen == "playing" and active_modal == "" and not menus.is_open():
		_open_pause()

func _back_from_pause_layer() -> void:
	match menus.mode:
		"pause":
			_on_pause_action("resume")
		"settings":
			if menus.settings_back_to_pause:
				menus.show_pause(menus.pause_at_home)
			else:
				menus.show_title(save.peek(), _title_text_scale())
		"guide":
			if menus._guide_back == "pause":
				menus.show_pause(menus.pause_at_home)
			else:
				menus.show_title(save.peek(), _title_text_scale())
		"confirm":
			_back_cancel_confirm()
		"wake":
			_on_wake_dismissed()
		_:
			pass

func _on_app_background() -> void:
	if screen != "playing" or backgrounded:
		return
	backgrounded = true
	field_work.finish(player)
	# interruption: roll back any unsettled activity with no reward and no time cost
	if overlay.active:
		player.teleport(activity_origin, activity_yaw)
		gs.rng.state = activity_rng
		overlay.deactivate()
		player.pose_override = ""
		activity_ctx = ""
		hud.set_hud_visible(true)
		hud.set_paused_chip(false)
		hud.input_enabled = true
		hud.show_toast("Aktiviti dibatalkan kerana aplikasi dijeda. Tiada ganjaran separa diberikan.", "info")
	if harvest_active:
		player.teleport(activity_origin, activity_yaw)
		harvest_active = false
		harvest_carried = false
		player.set_carrying(false)
		world.set_harvest_mode("")
		hud.set_paused_chip(false)
		hud.input_enabled = true
	hud.release_all()
	_autosave()

func _on_app_resume() -> void:
	if not backgrounded:
		return
	backgrounded = false
	if screen == "playing" and kenduri_event and not dialogue.is_open() and not overlay.active:
		_trigger_kenduri(false)
		return
	if screen == "playing" and not menus.is_open() and not dialogue.is_open():
		if panels.has(active_modal):
			panels[active_modal].hide_panel()
		# show the pause menu on resume
		active_modal = ""
		hud.root.visible = true
		_open_pause()
