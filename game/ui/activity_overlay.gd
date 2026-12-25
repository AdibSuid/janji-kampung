extends Control
## Hands-on activity overlay. One Control handles every mini-activity with custom-drawn stages,
## touch/mouse gestures and a "Batal" control that is always visible while an activity runs.
## The overlay pauses the clock and runs the real-time interaction; it emits `finished(result)`
## and main.gd settles state, rewards and game-time costs exactly once.

const UK = preload("res://game/ui/ui_kit.gd")
const Data = preload("res://game/core/game_data.gd")
const MK = preload("res://game/world/mesh_kit.gd")

signal finished(result: Dictionary)

enum Mode { NONE, FISHING, RUBBER, SAWIT, FRUIT, TAKRAW, SETUP }

var mode: int = Mode.NONE
var active: bool = false
var gs
var world
var audio_ref = null
var settings: Dictionary = {}
var t: float = 0.0
var stage: Rect2 = Rect2(260, 130, 760, 440)
var batal_rect: Rect2 = Rect2()
var text_scale: float = 1.0
var safe := Vector4(0, 0, 0, 0)

# pointer
var ptr_id: int = -1
var ptr_pos: Vector2 = Vector2.ZERO
var dragging: bool = false

# ---- fishing
var fish_spot: Dictionary = {}
var fish_roll: Dictionary = {}
var fish_phase: String = "aim"       # aim | casting | wait | bite | tension | result
var phase_t: float = 0.0
var zone_c: Vector2 = Vector2.ZERO
var zone_r: float = 112.0
var rod_c: Vector2 = Vector2.ZERO
var float_pos: Vector2 = Vector2.ZERO
var cast_from: Vector2 = Vector2.ZERO
var cast_to: Vector2 = Vector2.ZERO
var ripple_t: float = 0.0
var tension_t: float = 0.0
var last_green: bool = true
var control_t: float = 0.0
var strain_t: float = 0.0
var holding: bool = false
var hint_text: String = ""
var result_title: String = ""
var result_body: String = ""
var result_good: bool = true
var result_payload: Dictionary = {}
var hold_btn_rect: Rect2 = Rect2()

# ---- rubber
var rubber_tree_id: String = ""
var stroke_count: int = 0
var stroke_points: Array = []
var stroke_started: bool = false
var stroke_progress: float = 0.0
var stroke_time_left: float = 6.0
var stroke_failed_flash: float = 0.0
var stroke_done_anim: float = 0.0
var latexp_drip: float = 0.0

# ---- sawit / fruit / takraw / setup
var targets: Array = []          # [{pos: Vector2, r: float, hit: bool, anim: float, kind: String}]
var round_time: float = 10.0
var round_t: float = 0.0
var picked: int = 0
var round_over: bool = false
var takraw_hits: int = 0
var takraw_attempts: int = 0
var takraw_marker: float = 0.0   # 0..1 along bar
var takraw_dir: float = 1.0
var takraw_speed: float = 0.55
var takraw_speed_mult: float = 1.0
var takraw_zone_c: float = 0.5
var takraw_zone_half: float = 0.14
var takraw_flash: float = 0.0
var takraw_flash_hit: bool = false
var fruit_tree_id: String = ""

func _ready() -> void:
	UK.full_rect(self)
	mouse_filter = Control.MOUSE_FILTER_STOP
	visible = false
	set_process(false)
	text_scale = 1.0

func configure_text(p_settings: Dictionary, p_safe: Vector4 = Vector4(0, 0, 0, 0)) -> void:
	settings = p_settings
	text_scale = float(p_settings.get("text_size", 1.0))
	safe = p_safe
	_layout()

func _layout() -> void:
	var vs := get_viewport().get_visible_rect().size
	var w := minf(vs.x - safe.x - safe.z - 40.0, 1120.0)
	var h := minf(vs.y - safe.y - safe.w - 150.0, 600.0)
	var top := safe.y + 70.0 + maxf((vs.y - safe.y - safe.w - 90.0 - h) * 0.5, 0.0)
	stage = Rect2(vs.x * 0.5 - w * 0.5, minf(top, vs.y - safe.w - h - 70.0), w, h)
	batal_rect = Rect2(vs.x - safe.z - 178, safe.y + 14, 132, 50)
	zone_c = Vector2(stage.position.x + stage.size.x * 0.68, stage.position.y + stage.size.y * 0.46)
	zone_r = 69.0
	rod_c = Vector2(stage.position.x + 120, stage.position.y + stage.size.y - 110)
	hold_btn_rect = Rect2(vs.x-safe.z-313,vs.y-safe.w-158,230,88)

func _activate() -> void:
	active = true
	visible = true
	set_process(true)
	ptr_id = -1
	dragging = false
	holding = false
	t = 0.0
	_layout()
	queue_redraw()

func deactivate() -> void:
	active = false
	visible = false
	set_process(false)
	mode = Mode.NONE
	holding = false
	ptr_id = -1

func _finish(result: Dictionary) -> void:
	if not active:
		return
	deactivate()
	finished.emit(result)

## Android Back while an activity overlay is open behaves exactly like tapping "Batal".
func back_cancel() -> void:
	if active:
		_batal_requested()

func _batal_requested() -> void:
	match mode:
		Mode.FISHING:
			if fish_phase == "result":
				_finish(result_payload)
			elif fish_phase == "bite" or fish_phase == "tension":
				_finish({"kind": "cancel_after"})
			else:
				_finish({"kind": "cancel_before"})
		Mode.RUBBER:
			_finish({"kind": "cancel"})
		Mode.SAWIT:
			_finish({"kind": "cancel"})
		Mode.FRUIT:
			_finish({"kind": "cancel"})
		Mode.TAKRAW:
			_finish({"kind": "cancel"})
		Mode.SETUP:
			_finish({"kind": "cancel"})
		_:
			_finish({"kind": "cancel"})

# ================================================================ start functions
func start_fishing(spot_def: Dictionary, state, p_settings: Dictionary) -> void:
	gs = state
	settings = p_settings
	text_scale = float(settings.get("text_size", 1.0))
	slow_t = 1.55 if bool(settings.get("slow_tension", false)) else 1.0
	fish_spot = spot_def
	phase_t = 0.0
	result_payload = {}
	control_t = 0.0
	strain_t = 0.0
	var water_loc: String = spot_def["water"]
	fish_roll = gs.roll_cast(water_loc)
	mode = Mode.FISHING
	_activate()
	if bool(fish_roll.get("empty", false)):
		result_title = "Tiada ikan di sini sekarang"
		result_body = _empty_water_explanation(water_loc)
		result_good = false
		result_payload = {"kind": "blocked"}
		fish_phase = "result"
		return
	fish_phase = "aim"
	hint_text = "Seret dari joran ke zon air, kemudian lepaskan untuk membaling."
	zone_r = 69.0

var slow_t: float = 1.0

func _empty_water_explanation(water_loc: String) -> String:
	var w: String = gs.weather()
	if water_loc == "LOC_SUNGAI" and gs.is_high_water():
		return "Air sungai sedang tinggi kerana hujan. Tiada spesies yang sesuai di sini buat masa ini. Cuba parit, tali air atau anak sungai. Tiada masa dicaj."
	return "Keadaan air (%s) tidak sesuai untuk memancing di sini sekarang. Tiada masa dicaj." % gs.weather_label()

func start_rubber(tree_id: String, state, p_settings: Dictionary) -> void:
	gs = state
	settings = p_settings
	text_scale = float(settings.get("text_size", 1.0))
	rubber_tree_id = tree_id
	mode = Mode.RUBBER
	stroke_count = 0
	stroke_started = false
	stroke_progress = 0.0
	stroke_failed_flash = 0.0
	stroke_done_anim = 0.0
	_new_guide()
	_activate()

func _new_guide() -> void:
	# curved guide: quadratic bezier from start to end
	var s := Vector2(stage.position.x + stage.size.x * 0.32, stage.position.y + stage.size.y * (0.42 + 0.1 * stroke_count))
	var e := Vector2(stage.position.x + stage.size.x * 0.68, stage.position.y + stage.size.y * (0.56 - 0.1 * stroke_count))
	var ctrl := Vector2(stage.position.x + stage.size.x * 0.5, stage.position.y + stage.size.y * (0.16 + 0.06 * stroke_count))
	stroke_points = []
	for i in 41:
		var u := float(i) / 40.0
		var p := s.lerp(ctrl, u).lerp(ctrl.lerp(e, u), u)
		stroke_points.append(p)
	stroke_time_left = 6.0
	stroke_started = false
	stroke_progress = 0.0

func start_sawit(state, p_settings: Dictionary) -> void:
	gs = state
	settings = p_settings
	text_scale = float(settings.get("text_size", 1.0))
	mode = Mode.SAWIT
	picked = 0
	round_time = 10.0
	round_t = 0.0
	round_over = false
	targets = []
	var cx := stage.position.x + stage.size.x * 0.5
	var cy := stage.position.y + stage.size.y * 0.5
	var offs := [Vector2(-190, -70), Vector2(120, -30), Vector2(-20, 105)]
	for i in 3:
		targets.append({"pos": Vector2(cx, cy) + offs[i], "r": 62.0, "hit": false, "anim": 0.0, "kind": "sawit"})
	_activate()

func start_fruit(tree_id: String, state, p_settings: Dictionary) -> void:
	gs = state
	settings = p_settings
	text_scale = float(settings.get("text_size", 1.0))
	mode = Mode.FRUIT
	fruit_tree_id = tree_id
	picked = 0
	round_over = false
	round_time = 0.0
	targets = []
	var cx := stage.position.x + stage.size.x * 0.5
	var cy := stage.position.y + stage.size.y * 0.48
	var offs := [Vector2(-200, -40), Vector2(-40, -100), Vector2(150, -50), Vector2(-150, 70), Vector2(90, 80)]
	for i in 5:
		targets.append({"pos": Vector2(cx, cy) + offs[i], "r": 46.0, "hit": false, "anim": 0.0, "kind": "fruit"})
	_activate()

func start_takraw(state, p_settings: Dictionary) -> void:
	gs = state
	settings = p_settings
	text_scale = float(settings.get("text_size", 1.0))
	mode = Mode.TAKRAW
	takraw_hits = 0
	takraw_attempts = 0
	takraw_marker = 0.12
	takraw_dir = 1.0
	takraw_speed_mult = 1.0
	takraw_zone_c = 0.5
	takraw_zone_half = 0.14
	takraw_flash = 0.0
	round_over = false
	_activate()

func start_setup(state, p_settings: Dictionary) -> void:
	gs = state
	settings = p_settings
	text_scale = float(settings.get("text_size", 1.0))
	mode = Mode.SETUP
	picked = 0
	round_over = false
	targets = []
	var cx := stage.position.x + stage.size.x * 0.5
	var cy := stage.position.y + stage.size.y * 0.5
	var offs := [Vector2(-220, -60), Vector2(0, -90), Vector2(210, -40), Vector2(-140, 90), Vector2(140, 90), Vector2(0, 20)]
	# three marked spots per round: tables/chairs (0,1), plates (2), decorations (3,4,5) -> use 3 spots
	var names := ["Meja panjang", "Kerusi tetamu", "Pinggan & gelas"]
	var offs3 := [Vector2(-230, -40), Vector2(0, 60), Vector2(230, -40)]
	for i in 3:
		targets.append({"pos": Vector2(cx, cy) + offs3[i], "r": 66.0, "hit": false, "anim": 0.0, "kind": "setup", "name": names[i]})
	_activate()

# ================================================================ input
func _input(event: InputEvent) -> void:
	if not active:
		return
	if event is InputEventScreenTouch:
		if event.pressed:
			_pointer_down(event.index, event.position)
		else:
			_pointer_up(event.index, event.position)
	elif event is InputEventScreenDrag:
		_pointer_move(event.index, event.position, event.relative)
	elif event is InputEventMouseButton:
		if event.device == -1:
			return
		var id: int = 6000 + int(event.button_index)
		if event.pressed:
			_pointer_down(id, event.position)
		else:
			_pointer_up(id, event.position)
	elif event is InputEventMouseMotion and ptr_id == 6001 and event.device != -1:
		_pointer_move(ptr_id, event.position, event.relative)
	elif event is InputEventKey and event.pressed:
		if event.keycode == KEY_ESCAPE:
			_batal_requested()
			get_viewport().set_input_as_handled()
		elif event.keycode == KEY_SPACE or event.keycode == KEY_ENTER:
			_pointer_down(7000, stage.position + stage.size * 0.5)
			_pointer_up(7000, stage.position + stage.size * 0.5)

func _pointer_down(id: int, pos: Vector2) -> void:
	if batal_rect.grow(8).has_point(pos):
		if id < 6000 or id == 6001:
			_batal_requested()
		return
	if ptr_id != -1 and id != ptr_id:
		return
	ptr_id = id
	ptr_pos = pos
	dragging = true
	match mode:
		Mode.FISHING:
			_fish_down(pos)
		Mode.RUBBER:
			_rubber_down(pos)
		Mode.SAWIT, Mode.FRUIT, Mode.SETUP:
			_tap_target(pos)
		Mode.TAKRAW:
			_takraw_kick()

func _pointer_move(id: int, pos: Vector2, _rel: Vector2) -> void:
	if id != ptr_id:
		return
	ptr_pos = pos
	if mode == Mode.SAWIT and dragging:
		_tap_target(pos)
	if mode == Mode.FISHING and dragging:
		_fish_move(pos)
	if mode == Mode.RUBBER and dragging:
		_rubber_move(pos)
	queue_redraw()

func _pointer_up(id: int, pos: Vector2) -> void:
	if id != ptr_id:
		return
	ptr_pos = pos
	if dragging:
		match mode:
			Mode.FISHING:
				_fish_up(pos)
			Mode.RUBBER:
				_rubber_up(pos)
	dragging = false
	ptr_id = -1
	queue_redraw()

func _btn_at(pos: Vector2) -> bool:
	return batal_rect.grow(8).has_point(pos)

# ================================================================ fishing logic
func _fish_down(pos: Vector2) -> void:
	if fish_phase == "result":
		_finish(result_payload)
		return
	if fish_phase != "aim" and fish_phase != "tension":
		dragging = false
		return
	if fish_phase == "tension" and hold_btn_rect.has_point(pos):
		holding = true
		return
	if fish_phase == "aim":
		dragging = pos.distance_to(rod_c)<112.
		cast_to = pos

func _fish_move(pos: Vector2) -> void:
	if fish_phase == "aim":
		cast_to = pos

func _fish_up(pos: Vector2) -> void:
	if fish_phase == "tension":
		holding = false
		return
	if fish_phase != "aim":
		return
	cast_to = pos
	if pos.distance_to(zone_c) <= zone_r + 24.0:
		# cast!
		fish_phase = "casting"
		phase_t = 0.0
		hint_text = ""
		_sfx("reel",-10.)
	else:
		hint_text = "Lepaskan dalam zon air untuk membaling."

func _tension_period() -> float:
	return 2.0 * slow_t

func _tension_green() -> bool:
	var period := _tension_period()
	var cyc := fmod(tension_t, period) / period
	return cyc < 0.58

# ================================================================ rubber logic
func _rubber_down(pos: Vector2) -> void:
	if stroke_points.is_empty() or stroke_done_anim > 0.0:
		return
	var start: Vector2 = stroke_points[0]
	if pos.distance_to(start) <= 70.0 and not stroke_started:
		stroke_started = true
		stroke_time_left = 6.0
		stroke_progress = 0.0
		_rubber_move(pos)
	elif not stroke_started:
		# be forgiving: allow starting anywhere near the first third
		var p3: Vector2 = stroke_points[int(stroke_points.size() * 0.12)]
		if pos.distance_to(p3) <= 90.0:
			stroke_started = true
			stroke_time_left = 6.0
			stroke_progress = 0.0
			_rubber_move(pos)

func _nearest_guide_index(pos: Vector2) -> int:
	var best := 0
	var bd := 1e9
	for i in stroke_points.size():
		var d: float = pos.distance_to(stroke_points[i])
		if d < bd:
			bd = d
			best = i
	return best

func _rubber_move(pos: Vector2) -> void:
	if not stroke_started or stroke_done_anim > 0.0:
		return
	var idx := _nearest_guide_index(pos)
	var on_curve: float = pos.distance_to(stroke_points[idx])
	if on_curve > 56.0:
		return
	var prog := float(idx) / float(stroke_points.size() - 1)
	if prog >= stroke_progress - 0.02:
		stroke_progress = maxf(stroke_progress, prog)
	if stroke_progress >= 0.96:
		# stroke complete
		stroke_count += 1
		stroke_started = false
		stroke_done_anim = 0.45
		latexp_drip = 0.0
		_sfx("chop", -5.0, 1.0 + 0.1 * stroke_count)
		if stroke_count >= 2:
			pass  # completion is emitted from _process after the brief drip animation

func _rubber_up(_pos: Vector2) -> void:
	if stroke_started and stroke_progress < 0.96:
		# released before the end: inaccurate stroke, retry allowed with the same guide
		stroke_started = false
		stroke_progress = 0.0
		stroke_time_left = 6.0
		stroke_failed_flash = 1.0
		hint_text = "Torehan tidak tepat. Cuba lagi dari titik hijau."
		_sfx("fail", -14.0, 1.3)

# ================================================================ tap targets
func _tap_target(pos: Vector2) -> void:
	if round_over or mode == Mode.TAKRAW:
		return
	for tg in targets:
		if bool(tg["hit"]):
			continue
		var p: Vector2 = tg["pos"]
		var r: float = tg["r"]
		if pos.distance_to(p) <= r + 14.0:
			tg["hit"] = true
			tg["anim"] = 0.35
			picked += 1
			_sfx("pluck", -7.0, 1.0 + 0.08 * picked)
			if mode == Mode.SETUP:
				hint_text = "%s disusun." % str(tg.get("name", ""))
			var needed: int = 3 if mode == Mode.FRUIT else targets.size()
			if picked >= needed:
				_round_complete()
			return

func _round_complete() -> void:
	round_over = true
	match mode:
		Mode.SAWIT:
			_finish({"kind": "done"})
		Mode.FRUIT:
			_finish({"kind": "done"})
		Mode.SETUP:
			_finish({"kind": "done"})

func _takraw_kick() -> void:
	if round_over:
		return
	takraw_attempts += 1
	var hit: bool = absf(takraw_marker - takraw_zone_c) <= takraw_zone_half
	if hit:
		takraw_hits += 1
	takraw_flash = 0.6
	takraw_flash_hit = hit
	if takraw_attempts >= 3:
		round_over = true
		_finish({"kind": "done", "hits": takraw_hits})
		return
	# new target zone and a little faster
	takraw_speed_mult = 1.0 + takraw_attempts * 0.28
	takraw_zone_c = randf_range(0.28, 0.72)

# ================================================================ process
func _process(delta: float) -> void:
	if not active:
		return
	t += delta
	match mode:
		Mode.FISHING:
			_proc_fishing(delta)
		Mode.RUBBER:
			_proc_rubber(delta)
		Mode.SAWIT:
			_proc_round(delta, 10.0, true)
		Mode.TAKRAW:
			if not round_over:
				takraw_marker += takraw_dir * takraw_speed * takraw_speed_mult * delta
				if takraw_marker >= 0.96:
					takraw_marker = 0.96
					takraw_dir = -1.0
				elif takraw_marker <= 0.04:
					takraw_marker = 0.04
					takraw_dir = 1.0
				if takraw_flash > 0.0:
					takraw_flash = maxf(takraw_flash - delta, 0.0)
		Mode.SETUP:
			for tg in targets:
				if float(tg["anim"]) > 0.0:
					tg["anim"] = maxf(float(tg["anim"]) - delta, 0.0)
		Mode.FRUIT:
			for tg in targets:
				if float(tg["anim"]) > 0.0:
					tg["anim"] = maxf(float(tg["anim"]) - delta, 0.0)
	queue_redraw()

func _proc_round(delta: float, limit: float, timed: bool) -> void:
	for tg in targets:
		if float(tg["anim"]) > 0.0:
			tg["anim"] = maxf(float(tg["anim"]) - delta, 0.0)
	if round_over:
		return
	if timed:
		round_t += delta
		if round_t >= limit:
			round_over = true
			if mode == Mode.SAWIT:
				_finish({"kind": "timeout"})

func _proc_fishing(delta: float) -> void:
	phase_t += delta
	match fish_phase:
		"aim":
			pass
		"casting":
			if phase_t >= 0.45:
				fish_phase = "wait"
				phase_t = 0.0
				_sfx("splash",-6.0)
				ripple_t = 0.0
				if world != null:
					var wp1: Vector3 = fish_spot["water_pos"]
					world.splash(Vector3(wp1.x, 0.16, wp1.z))
		"wait":
			ripple_t += delta
			if ripple_t >= 0.85:
				ripple_t = 0.0
				if world != null:
					var wp: Vector3 = fish_spot["water_pos"]
					world.spawn_ripple(Vector3(wp.x + randf_range(-0.5, 0.5), 0.16, wp.z + randf_range(-0.4, 0.4)), 1.3, 1.6)
			if phase_t >= float(fish_roll.get("wait", 5.0)):
				if bool(fish_roll.get("bite", false)):
					fish_phase = "bite"
					phase_t = 0.0
					_sfx("splash", -4.0, 1.15)
					if world != null:
						var wp2: Vector3 = fish_spot["water_pos"]
						world.splash(Vector3(wp2.x, 0.16, wp2.z))
				else:
					fish_phase = "result"
					result_title = "Tiada sambaran"
					result_body = "Umpan tidak disambar. Masa berlalu 10 minit permainan."
					result_good = false
					result_payload = {"kind": "nobite"}
		"bite":
			if phase_t >= 0.55:
				fish_phase = "tension"
				phase_t = 0.0
				tension_t = 0.0
				control_t = 0.0
				strain_t = 0.0
				holding = false
				last_green = _tension_green()
				_sfx("reel", -6.0, 1.0)
		"tension":
			tension_t += delta
			var green := _tension_green()
			if green != last_green:
				last_green = green
				_sfx("tap", -14.0, 1.5 if green else 0.9)
			if holding:
				if green:
					control_t += delta
					strain_t = maxf(strain_t - delta * 0.5, 0.0)
				else:
					strain_t += delta
			else:
				if green:
					control_t = maxf(control_t - delta * 0.3, 0.0)
				strain_t = maxf(strain_t - delta * 1.2, 0.0)
			if control_t >= 5.0:
				fish_phase = "result"
				var fid: String = str(fish_roll.get("fish", "ITEM_PUYU"))
				result_title = "Dapat! %s" % Data.item_name(fid)
				result_body = "%s · bernilai %s. Aktiviti mengambil masa 30 minit permainan." % [Data.FISH_HINT.get(fid, ""), Data.format_rm(Data.sell_sen(fid))]
				result_good = true
				result_payload = {"kind": "landed", "fish": fid}
				holding = false
			elif strain_t >= 1.25:
				fish_phase = "result"
				result_title = "Talian putus!"
				result_body = "Ikan terlepas. Umpan tidak hilang. Masa berlalu 20 minit permainan."
				result_good = false
				result_payload = {"kind": "fail"}
				holding = false
		"result":
			pass

func _proc_rubber(delta: float) -> void:
	if stroke_failed_flash > 0.0:
		stroke_failed_flash = maxf(stroke_failed_flash - delta, 0.0)
	if stroke_done_anim > 0.0:
		stroke_done_anim = maxf(stroke_done_anim - delta, 0.0)
		latexp_drip += delta
		if stroke_done_anim <= 0.0:
			if stroke_count >= 2:
				_finish({"kind": "done"})
			else:
				_new_guide()
				hint_text = "Torehan pertama siap. Buat satu lagi."
		return
	if stroke_started:
		stroke_time_left -= delta
		if stroke_time_left <= 0.0:
			stroke_started = false
			stroke_progress = 0.0
			stroke_time_left = 6.0
			stroke_failed_flash = 1.0
			hint_text = "Masa tamat untuk torehan itu. Cuba lagi dari titik hijau."

# ================================================================ drawing
func _font() -> Font:
	return ThemeDB.fallback_font

func _sfx(name: String, db: float = -8.0, pitch: float = 1.0) -> void:
	if audio_ref != null:
		audio_ref.play(name, db, pitch)

func _text(pos: Vector2, s: String, sz: int, col: Color = UK.CREAM, align: int = HORIZONTAL_ALIGNMENT_LEFT, width: float = -1.0) -> void:
	var f := _font()
	var p := pos
	if align == HORIZONTAL_ALIGNMENT_CENTER:
		if width < 0.0:
			var tw := f.get_string_size(s, HORIZONTAL_ALIGNMENT_LEFT, -1, sz).x
			p.x -= tw * 0.5
	draw_string(f, p + Vector2(1.5, 1.5), s, align, width, sz, Color(0, 0, 0, 0.6))
	draw_string(f, p, s, align, width, sz, col)

func _draw() -> void:
	if not active:
		return
	var vs := get_viewport().get_visible_rect().size
	var f := _font()
	# stage backdrop
	var sb := StyleBoxFlat.new()
	sb.bg_color = Color(0.06, 0.1, 0.095, 0.82)
	sb.set_corner_radius_all(26)
	sb.set_border_width_all(3)
	sb.border_color = Color(0.878, 0.647, 0.149, 0.6)
	if mode == Mode.SETUP:
		draw_style_box(sb, stage)
	# batal pill
	var bs := StyleBoxFlat.new()
	bs.bg_color = Color(0.72, 0.23, 0.18, 0.95)
	bs.set_corner_radius_all(5)
	draw_style_box(bs, batal_rect)
	var bt := "Terus" if mode==Mode.FISHING and fish_phase=="result" else "Batal"
	var bw := f.get_string_size(bt, HORIZONTAL_ALIGNMENT_LEFT, -1, 24).x
	_text(Vector2(batal_rect.position.x + batal_rect.size.x * 0.5 - bw * 0.5, batal_rect.position.y + 34), bt, 24, UK.CREAM)

	match mode:
		Mode.FISHING:
			_draw_fishing()
		Mode.RUBBER:
			_draw_rubber()
		Mode.SAWIT:
			_draw_sawit()
		Mode.FRUIT:
			_draw_fruit()
		Mode.TAKRAW:
			_draw_takraw()
		Mode.SETUP:
			_draw_setup()

func _title(txt: String, sub: String = "") -> void:
	_text(Vector2(stage.position.x + 28, stage.position.y + 42), txt, int(28 * text_scale), UK.CURRY_L)
	if sub != "":
		_text(Vector2(stage.position.x + 28, stage.position.y + 74), sub, int(19 * text_scale), Color(0.9, 0.88, 0.8))

# ---------------------------------------------------------------- fishing drawing
func _draw_fishing() -> void:
	var vs := get_viewport_rect().size
	var p := Vector2(safe.x+48,safe.y+26)
	var message := "Seret joran ke riak air"
	if fish_phase=="result":
		var title := result_title
		var kind: String = result_payload.kind
		var data := {"fail":"Tali putus  ·  20 min","nobite":"Tiada sambaran  ·  10 min","blocked":"Air tinggi. Cuba di parit."}
		var line := str(data.get(kind,""))
		if kind=="landed":
			line = Data.format_rm(Data.sell_sen(result_payload.fish))+"   ·   30 min"
			if gs.bag_used()>=gs.bag_capacity(): line += "   ·   Beg penuh"
		draw_rect(Rect2(p,Vector2(520,115)),UK.GLASS)
		_text(p+Vector2(22,43),title,27,UK.CURRY_L)
		_text(p+Vector2(22,85),line,21)
		return
	if fish_phase=="aim":
		var valid := dragging and ptr_pos.distance_to(zone_c)<=zone_r+24
		var col := UK.CURRY_L if not valid else Color("a8efa2")
		draw_circle(rod_c,31,UK.GLASS)
		draw_arc(rod_c,27,0,TAU,40,UK.CURRY_L,3,true)
		draw_circle(rod_c,8,UK.CREAM)
		for j in 3:
			var radius := zone_r*(.32+j*.31)+sin(t*3.+j)*3.
			draw_set_transform(zone_c,0,Vector2(1,.55))
			draw_arc(Vector2.ZERO,radius,0,TAU,48,col,3.,true)
		draw_set_transform(Vector2.ZERO)
		if dragging:
			draw_dashed_line(rod_c,ptr_pos,col,3.,10.)
			draw_circle(ptr_pos,7.,col)
			message = "Lepaskan" if valid else "Halakan ke riak air"
	elif fish_phase=="tension":
		var color := Color("197158") if _tension_green() else UK.SAMBAL
		message = "Tarik perlahan" if _tension_green() else "Longgarkan tali"
		draw_style_box(UK.sb(color,6,2,UK.CREAM),hold_btn_rect)
		_text(hold_btn_rect.get_center()+Vector2(0,10),"✓   TARIK" if _tension_green() else "✕   LEPAS",28,UK.CREAM,HORIZONTAL_ALIGNMENT_CENTER)
		var b := Vector2(60+safe.x,vs.y-safe.w-107)
		draw_rect(Rect2(b-Vector2(14,39),Vector2(338,87)),UK.GLASS)
		_text(b-Vector2(0,10),"Kawalan",19)
		draw_rect(Rect2(b,Vector2(308,12)),UK.TEAL)
		draw_rect(Rect2(b,Vector2(308*control_t/5.,12)),UK.CURRY_L)
		draw_rect(Rect2(b+Vector2.DOWN*20,Vector2(308*strain_t/1.25,8)),UK.SAMBAL)
	elif fish_phase=="bite": message = "Ikan makan umpan!"
	else: message = "Tunggu pelampung…"
	draw_rect(Rect2(p,Vector2(354,80)),UK.GLASS)
	_text(p+Vector2(15,26),str(fish_spot.name).to_upper(),16,UK.CURRY_L)
	_text(p+Vector2(15,60),message,int(23*minf(text_scale,1.18)))

# ---------------------------------------------------------------- rubber drawing
func _draw_rubber() -> void:
	var cx := stage.get_center().x
	var cy := stage.get_center().y
	var panel := Rect2(stage.position.x+70,stage.position.y+24,stage.size.x-140,stage.size.y-54)
	draw_rect(Rect2(46+safe.x,22+safe.y,329,60),UK.GLASS)
	_text(Vector2(64+safe.x,61+safe.y),"Getah   /   Ikut garisan",22)
	# guide curve
	if not stroke_points.is_empty() and stroke_done_anim <= 0.0:
		var shown := int(stroke_progress * float(stroke_points.size() - 1))
		for i in range(0, stroke_points.size() - 1):
			var a: Vector2 = stroke_points[i]
			var b: Vector2 = stroke_points[i + 1]
			var col := Color(0.96, 0.93, 0.85, 0.32)
			if i <= shown:
				col = Color(0.96, 0.4, 0.3, 0.95)
			draw_line(a, b, col, 10.0 if i <= shown else 5.0, true)
		for i in range(0, stroke_points.size(), 4):
			draw_circle(stroke_points[i], 3.5, Color(0.95, 0.93, 0.85, 0.7))
		var sp: Vector2 = stroke_points[0]
		var ep: Vector2 = stroke_points[stroke_points.size() - 1]
		draw_circle(sp, 18.0, Color(0.3, 0.8, 0.45))
		draw_circle(sp, 8.0, UK.CREAM)
		draw_circle(ep, 18.0, Color(0.9, 0.32, 0.26))
		draw_circle(ep, 8.0, UK.CREAM)
		if stroke_started:
			var cur: Vector2 = stroke_points[clampi(shown, 0, stroke_points.size() - 1)]
			draw_circle(cur, 15.0, UK.CURRY_L)
		_text(Vector2(cx, panel.position.y + 30), "Torehan %d / 2" % (stroke_count + 1), int(24 * text_scale), UK.CREAM, HORIZONTAL_ALIGNMENT_CENTER)
		if stroke_started:
			_text(Vector2(cx, panel.end.y - 20), "Masa: %.1f s" % maxf(stroke_time_left, 0.0), int(24 * text_scale), UK.CURRY_L, HORIZONTAL_ALIGNMENT_CENTER)
		# guide dots start hint ring
		if not stroke_started:
			var pulse := 26.0 + sin(t * 5.0) * 5.0
			draw_arc(sp, pulse, 0, TAU, 28, Color(0.95, 0.76, 0.3, 0.9), 3.5, true)
	else:
		# stroke completed: show latex drip along the cut
		draw_polyline(PackedVector2Array(stroke_points),UK.CREAM,6.0,true)
		# latex drip
		var drip_x := cx
		var drip_y := cy + 24 + minf(latexp_drip * 60.0, 60.0)
		draw_circle(Vector2(drip_x, drip_y), 9.0, Color(0.97, 0.96, 0.9))
		draw_circle(Vector2(drip_x, drip_y - 14), 5.0, Color(0.97, 0.96, 0.9, 0.8))
		_text(Vector2(cx, cy + 92), "Torehan siap! Lateks mula menitis.", int(26 * text_scale), UK.CURRY_L, HORIZONTAL_ALIGNMENT_CENTER)
	if stroke_failed_flash > 0.0:
		_text(Vector2(cx, stage.position.y + stage.size.y - 34), hint_text, int(21 * text_scale), Color(0.95, 0.6, 0.52), HORIZONTAL_ALIGNMENT_CENTER)
	elif hint_text != "" and not stroke_started:
		_text(Vector2(cx, stage.position.y + stage.size.y - 34), hint_text, int(21 * text_scale), Color(0.95, 0.92, 0.82), HORIZONTAL_ALIGNMENT_CENTER)

# ---------------------------------------------------------------- sawit drawing
func _draw_picking(label: String) -> void:
	var p := Vector2(46+safe.x,20+safe.y)
	draw_rect(Rect2(p, Vector2(385,64)),UK.GLASS)
	_text(p+Vector2(19,41),label+"   ·   %d / 3"%picked,23)
	for item: Dictionary in targets:
		if not item.hit:
			draw_arc(item.pos,item.r+sin(t*3.)*3.,0,TAU,40,UK.CREAM,2.7,true)
			draw_arc(item.pos,item.r+5.,0,TAU,40,UK.TEAL_D,1.1,true)

func _draw_sawit() -> void:
	_draw_picking("Sawit   ·   %.1f s"%maxf(round_time-round_t,0.))

func _draw_fruit() -> void:
	_draw_picking("Petik buah masak")

func _draw_takraw() -> void:
	var p := Vector2(stage.get_center().x,stage.end.y-20)
	draw_rect(Rect2(p-Vector2(264,79),Vector2(528,112)),UK.GLASS)
	var msg := "Sepak dalam zon emas" if takraw_flash<=0. else ("Kena!" if takraw_flash_hit else "Cuba lagi")
	_text(p+Vector2(0,-36),msg+"   ·   %d / 3"%takraw_hits,22,UK.CREAM,HORIZONTAL_ALIGNMENT_CENTER)
	draw_rect(Rect2(p-Vector2(232,6),Vector2(464,13)),UK.TEAL)
	draw_rect(Rect2(p+Vector2((takraw_zone_c-takraw_zone_half-.5)*464,-8),Vector2(takraw_zone_half*928,17)),UK.CURRY_L)
	draw_circle(p+Vector2((takraw_marker-.5)*464,0),11,UK.CREAM)

func _draw_setup() -> void:
	_title("Susun Tempat Kenduri", "Tekan tiga tempat yang bertanda untuk menyusun meja, kerusi dan pinggan sebelum tetamu datang.")
	for tg in targets:
		var p: Vector2 = tg["pos"]
		var r: float = tg["r"]
		if bool(tg["hit"]):
			var a: float = float(tg["anim"]) / 0.35
			draw_circle(p, r, Color(0.3, 0.55, 0.4, 0.55))
			draw_arc(p, r, 0, TAU, 32, Color(0.5, 0.9, 0.6, 0.9), 4.0, true)
			_text(Vector2(p.x, p.y + 8), "✓", int(44 * text_scale), UK.CREAM, HORIZONTAL_ALIGNMENT_CENTER)
			if a > 0.0:
				draw_arc(p, r * (1.0 + (1.0 - a) * 0.5), 0, TAU, 32, Color(0.95, 0.76, 0.3, a), 4.0, true)
			continue
		var pulse := r + sin(t * 4.0) * 5.0
		draw_circle(p, r * 0.8, Color(0.2, 0.3, 0.28, 0.6))
		draw_arc(p, pulse, 0, TAU, 36, Color(0.949, 0.757, 0.306, 0.95), 4.0, true)
		_text(Vector2(p.x, p.y + 8), "+", int(46 * text_scale), UK.CURRY_L, HORIZONTAL_ALIGNMENT_CENTER)
		_text(Vector2(p.x, p.y + r + 28), str(tg.get("name", "")), int(21 * text_scale), UK.CREAM, HORIZONTAL_ALIGNMENT_CENTER)
	_text(Vector2(stage.position.x + stage.size.x * 0.5, stage.position.y + stage.size.y - 30), "Disusun: %d / 3" % picked, int(24 * text_scale), UK.CREAM, HORIZONTAL_ALIGNMENT_CENTER)

# result box clicks for fishing
