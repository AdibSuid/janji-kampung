extends CanvasLayer
## In-game HUD: clock/money cards, modal buttons, tutorial hint, toasts, direction arrow and the
## multitouch control layer (virtual stick, camera drag region, context action buttons, hold ring).
## Raw touch/mouse events are tracked by finger id so movement, camera and action presses coexist.

const UK = preload("res://game/ui/ui_kit.gd")
const Data = preload("res://game/core/game_data.gd")

signal action_pressed(id: String)
signal action_down(id: String)
signal action_up(id: String, held_ok: bool)
signal menu_button(name: String)
signal camera_dragged(dx: float, dy: float)
signal camera_zoomed(amount: float)

var root: Control
var draw_layer: ControlsLayer
var clock_panel: PanelContainer
var day_label: Label
var time_label: Label
var weather_label: Label
var status_label: Label
var money_label: Label
var beg_label: Label
var hint_panel: PanelContainer
var hint_label: Label
var toasts_box: VBoxContainer
var subtitle_panel: PanelContainer
var subtitle_label: Label
var top_buttons: Array = []
var paused_chip: PanelContainer

var input_enabled: bool = true
var actions: Array = []
var action_rects: Dictionary = {}
var large_buttons: bool = false
var swap_controls: bool = false
var safe := Vector4(0, 0, 0, 0)   # left, top, right, bottom in logical pixels
var screen_size := Vector2(1280, 720)

# touch state
var joy_id: int = -1
var joy_origin: Vector2 = Vector2.ZERO
var joy_vec: Vector2 = Vector2.ZERO
var cam_id: int = -1
var cam_last: Vector2 = Vector2.ZERO
var press_action: Dictionary = {}      # touch id -> action id
var mouse_buttons: Dictionary = {}     # mouse id -> true
var hold_active_id: String = ""
var hold_elapsed: float = 0.0
var hold_needed: float = 0.0
var hold_cancelled: bool = false
var _touch_starts: Dictionary = {}      # touch id -> start position
var last_edge_touch_ms: int = -1000000

var keyboard_vec: Vector2 = Vector2.ZERO
var direction_target: Variant = null   # Vector3 or null
var direction_label: String = ""
var cam_yaw_ref: float = 0.0
var player_pos_ref: Vector3 = Vector3.ZERO
var visible_hud: bool = true

func _ready() -> void:
	layer = 10
	_build()

func _build() -> void:
	root = Control.new()
	root.name = "HUDRoot"
	root.mouse_filter = Control.MOUSE_FILTER_IGNORE
	UK.full_rect(root)
	add_child(root)
	draw_layer = ControlsLayer.new()
	draw_layer.name = "ControlsDraw"
	draw_layer.hud = self
	draw_layer.mouse_filter = Control.MOUSE_FILTER_IGNORE
	UK.full_rect(draw_layer)
	root.add_child(draw_layer)

	# ---- top-left: clock / weather / status / money
	clock_panel = UK.panel(Color(0.07, 0.11, 0.105, 0.86), 18, 0, Color(0, 0, 0, 0), 12, true)
	clock_panel.position = Vector2(16, 14)
	root.add_child(clock_panel)
	var hb := HBoxContainer.new()
	hb.add_theme_constant_override("separation", 16)
	clock_panel.add_child(hb)
	var vb1 := VBoxContainer.new()
	vb1.add_theme_constant_override("separation", -2)
	hb.add_child(vb1)
	day_label = UK.label("Hari 1", 18, UK.CURRY_L)
	vb1.add_child(day_label)
	time_label = UK.label("07:00", 36, UK.CREAM)
	vb1.add_child(time_label)
	var vb2 := VBoxContainer.new()
	vb2.add_theme_constant_override("separation", 2)
	hb.add_child(vb2)
	weather_label = UK.label("Mendung", 20, UK.CREAM)
	vb2.add_child(weather_label)
	status_label = UK.label("Jalan basah · Air tinggi", 16, Color(0.82, 0.88, 0.84))
	vb2.add_child(status_label)
	var vb3 := VBoxContainer.new()
	vb3.add_theme_constant_override("separation", 2)
	hb.add_child(vb3)
	money_label = UK.label("RM20.00", 28, UK.CURRY_L)
	vb3.add_child(money_label)
	beg_label = UK.label("Beg 0/4", 16, Color(0.82, 0.88, 0.84))
	vb3.add_child(beg_label)

	# ---- top-right: menu buttons
	var tb := HBoxContainer.new()
	tb.name = "TopButtons"
	tb.add_theme_constant_override("separation", 8)
	root.add_child(tb)
	for def in [["Beg", "bag"], ["Janji", "ledger"], ["Peta", "map"], ["Jeda", "pause"]]:
		var b := UK.button(def[0], 20, "light", 46)
		b.custom_minimum_size = Vector2(78, 46)
		var mname: String = def[1]
		b.pressed.connect(func(): menu_button.emit(mname))
		tb.add_child(b)
		top_buttons.append(b)

	# ---- hint
	hint_panel = UK.panel(Color(0.07, 0.11, 0.105, 0.84), 14, 0, Color(0, 0, 0, 0), 10, false)
	hint_panel.visible = false
	root.add_child(hint_panel)
	hint_label = UK.label("", 20, UK.CREAM)
	hint_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	hint_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	hint_label.custom_minimum_size = Vector2(640, 0)
	hint_panel.add_child(hint_label)

	# ---- toasts
	toasts_box = VBoxContainer.new()
	toasts_box.alignment = BoxContainer.ALIGNMENT_BEGIN
	toasts_box.add_theme_constant_override("separation", 6)
	toasts_box.mouse_filter = Control.MOUSE_FILTER_IGNORE
	root.add_child(toasts_box)

	# ---- subtitle (ambient speech line)
	subtitle_panel = UK.panel(Color(0.07, 0.11, 0.105, 0.86), 16, 0, Color(0, 0, 0, 0), 12, false)
	subtitle_panel.visible = false
	subtitle_panel.mouse_filter = Control.MOUSE_FILTER_IGNORE
	root.add_child(subtitle_panel)
	subtitle_label = UK.label("", 22, UK.CREAM)
	subtitle_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	subtitle_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	subtitle_panel.add_child(subtitle_label)

	# ---- paused chip
	paused_chip = UK.panel(Color(0.72, 0.23, 0.18, 0.92), 12, 0, Color(0, 0, 0, 0), 8, false)
	paused_chip.visible = false
	root.add_child(paused_chip)
	paused_chip.add_child(UK.label("Jam dijeda", 18, UK.CREAM))

	get_viewport().size_changed.connect(_layout)
	_layout()

func _layout() -> void:
	var vs := get_viewport().get_visible_rect().size
	screen_size = vs
	var tb: HBoxContainer = root.get_node("TopButtons")
	tb.position = Vector2(vs.x - safe.z - 16 - 4 * 78 - 3 * 8, 14 + safe.y)
	clock_panel.position = Vector2(16 + safe.x, 14 + safe.y)
	hint_panel.position = Vector2(vs.x * 0.5 - 330, 98 + safe.y)
	hint_panel.custom_minimum_size = Vector2(660, 0)
	hint_label.custom_minimum_size = Vector2(640, 0)
	toasts_box.position = Vector2(vs.x * 0.5 - 300, 152 + safe.y)
	toasts_box.custom_minimum_size = Vector2(600, 0)
	subtitle_panel.position = Vector2(vs.x * 0.5 - 420, vs.y - safe.w - 214)
	subtitle_panel.custom_minimum_size = Vector2(840, 0)
	subtitle_label.custom_minimum_size = Vector2(816, 0)
	paused_chip.position = Vector2(vs.x * 0.5 - 70, 14 + safe.y)
	_recalc_action_rects()

func set_safe_area(l: float, t: float, r: float, b: float) -> void:
	safe = Vector4(l, t, r, b)
	_layout()

func set_accessibility(settings: Dictionary) -> void:
	large_buttons = bool(settings.get("large_buttons", false))
	swap_controls = bool(settings.get("swap_controls", false))
	var ts := float(settings.get("text_size", 1.0))
	hint_label.add_theme_font_size_override("font_size", int(20 * ts))
	subtitle_label.add_theme_font_size_override("font_size", int(22 * ts))
	_recalc_action_rects()
	draw_layer.queue_redraw()

func set_hud_visible(v: bool) -> void:
	visible_hud = v
	root.visible = v
	if not v:
		release_all()

func update_top(gs, bag_free_text: String = "") -> void:
	day_label.text = "Hari %d" % gs.day
	time_label.text = Data.time_text(gs.minute)
	weather_label.text = gs.weather_label()
	var bits: Array = []
	bits.append("Jalan basah" if gs.is_wet() else "Jalan kering")
	bits.append("Air tinggi" if gs.is_high_water() else "Air normal")
	status_label.text = " · ".join(bits)
	money_label.text = Data.format_rm(gs.cash_sen)
	if beg_label != null:
		beg_label.text = "Beg %d/%d" % [gs.bag_used(), gs.bag_capacity()]

func set_hint(text: String) -> void:
	hint_label.text = text
	hint_panel.visible = text != ""
	_layout_hint()

func _layout_hint() -> void:
	if hint_panel.visible:
		var vs := screen_size
		var w := 660.0
		hint_panel.size = Vector2(w, 0)
		hint_panel.position = Vector2(vs.x * 0.5 - w * 0.5, 96 + safe.y)

func show_toast(text: String, kind: String = "info") -> void:
	var bg := Color(0.07, 0.11, 0.105, 0.9)
	var fg := UK.CREAM
	var border := UK.CURRY
	if kind == "good":
		bg = Color(0.14, 0.36, 0.3, 0.94)
		border = UK.CURRY_L
	elif kind == "bad":
		bg = Color(0.55, 0.18, 0.14, 0.94)
		border = Color(1.0, 0.8, 0.6)
	var p := UK.panel(bg, 16, 2, border, 10, true)
	p.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var l := UK.label(text, int(22 * float(get_meta("text_scale", 1.0))), fg)
	l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	l.custom_minimum_size = Vector2(500, 0)
	p.add_child(l)
	toasts_box.add_child(p)
	while toasts_box.get_child_count() > 3:
		toasts_box.get_child(0).queue_free()
		toasts_box.remove_child(toasts_box.get_child(0))
	p.modulate.a = 0.0
	var tw := p.create_tween()
	tw.tween_property(p, "modulate:a", 1.0, 0.18)
	tw.tween_interval(2.6)
	tw.tween_property(p, "modulate:a", 0.0, 0.45)
	tw.tween_callback(func():
		if is_instance_valid(p):
			p.queue_free())

func show_subtitle(speaker: String, text: String, seconds: float = 4.5) -> void:
	subtitle_label.text = ("%s: “%s”" % [speaker, text]) if speaker != "" else text
	subtitle_panel.visible = true
	subtitle_panel.reset_size()
	subtitle_panel.position = Vector2(screen_size.x * 0.5 - 420, screen_size.y - safe.w - 214)
	var tw := subtitle_panel.create_tween()
	tw.tween_interval(seconds)
	tw.tween_callback(func(): subtitle_panel.visible = false)

func set_paused_chip(on: bool) -> void:
	paused_chip.visible = on

func set_actions(list: Array) -> void:
	actions = list
	_recalc_action_rects()
	draw_layer.queue_redraw()

func _recalc_action_rects() -> void:
	action_rects.clear()
	var r := 54.0 * (1.22 if large_buttons else 1.0)
	var vs := screen_size
	var n := actions.size()
	for i in n:
		var a: Dictionary = actions[i]
		var cx := vs.x - safe.z - 52 - r
		var cy := vs.y - safe.w - 112 - i * (2.0 * r + 38.0) - r
		action_rects[a["id"]] = {"center": Vector2(cx, cy), "radius": r, "data": a}

func _joy_region() -> Rect2:
	var vs := screen_size
	if swap_controls:
		return Rect2(vs.x * 0.5, vs.y * 0.30, vs.x * 0.5, vs.y * 0.70)
	return Rect2(0, vs.y * 0.30, vs.x * 0.5, vs.y * 0.70)

func _cam_region() -> Rect2:
	var vs := screen_size
	if swap_controls:
		return Rect2(0, safe.y + 64, vs.x * 0.52, vs.y - safe.y - 64)
	return Rect2(vs.x * 0.48, safe.y + 64, vs.x * 0.52, vs.y - safe.y - 64)

func _default_joy_center() -> Vector2:
	var vs := screen_size
	var r := 112.0
	if swap_controls:
		return Vector2(vs.x - safe.z - r - 40, vs.y - safe.w - r - 30)
	return Vector2(safe.x + r + 40, vs.y - safe.w - r - 30)

func get_move_vector() -> Vector2:
	if not input_enabled:
		return Vector2.ZERO
	if joy_id != -1:
		return joy_vec
	return keyboard_vec

func is_touch_active() -> bool:
	return joy_id != -1 or cam_id != -1 or not press_action.is_empty()

## True when a finger touched down within the screen-edge band (Android's system back-gesture
## zone) very recently. Used to tell an accidental edge swipe apart from a deliberate Back press.
func recent_edge_touch(window_ms: int = 550) -> bool:
	return Time.get_ticks_msec() - last_edge_touch_ms <= window_ms

func _is_edge_band(pos: Vector2) -> bool:
	var band := 56.0
	return pos.x <= safe.x + band or pos.x >= screen_size.x - safe.z - band

func release_all() -> void:
	for tid in press_action.keys():
		var aid: String = press_action[tid]
		if aid == hold_active_id:
			hold_active_id = ""
			hold_elapsed = 0.0
		action_up.emit(aid, false)
	press_action.clear()
	_touch_starts.clear()
	joy_id = -1
	joy_vec = Vector2.ZERO
	cam_id = -1
	hold_active_id = ""
	hold_elapsed = 0.0
	draw_layer.queue_redraw()

func _input(event: InputEvent) -> void:
	if not visible_hud or not input_enabled:
		return
	if event is InputEventScreenTouch:
		if event.pressed:
			_on_press(event.index, event.position, false)
		else:
			_on_release(event.index)
	elif event is InputEventScreenDrag:
		_on_drag(event.index, event.position, event.relative)
	elif event is InputEventMouseButton:
		if event.device == -1:
			return   # emulated mouse event from touch: raw touches already handle it
		var mid: int = 5000 + int(event.button_index)
		if event.button_index == MOUSE_BUTTON_LEFT:
			if event.pressed:
				mouse_buttons[mid] = true
				_on_press(mid, event.position, false)
			else:
				mouse_buttons.erase(mid)
				_on_release(mid)
		elif event.button_index == MOUSE_BUTTON_RIGHT or event.button_index == MOUSE_BUTTON_MIDDLE:
			if event.pressed:
				mouse_buttons[mid] = true
				_on_press(mid, event.position, true)
			else:
				mouse_buttons.erase(mid)
				_on_release(mid)
		elif event.pressed and (event.button_index == MOUSE_BUTTON_WHEEL_UP or event.button_index == MOUSE_BUTTON_WHEEL_DOWN):
			camera_zoomed.emit(-0.5 if event.button_index == MOUSE_BUTTON_WHEEL_UP else 0.5)
	elif event is InputEventMouseMotion:
		if event.device == -1:
			return
		for mid in mouse_buttons.keys():
			if mid == 5000 or mid == 5001 or mid == 5002:
				_on_drag(mid, event.position, event.relative)

func _on_press(id: int, pos: Vector2, force_camera: bool) -> void:
	if id == joy_id or id == cam_id or press_action.has(id):
		return
	_touch_starts[id] = pos
	if _is_edge_band(pos):
		last_edge_touch_ms = Time.get_ticks_msec()
	if not force_camera:
		# action buttons first
		for aid in action_rects.keys():
			var rec: Dictionary = action_rects[aid]
			var c: Vector2 = rec["center"]
			var r: float = rec["radius"]
			if pos.distance_to(c) <= r + 10.0:
				var data: Dictionary = rec["data"]
				press_action[id] = aid
				if float(data.get("hold", 0.0)) > 0.0:
					hold_active_id = aid
					hold_elapsed = 0.0
					hold_needed = float(data["hold"])
					hold_cancelled = false
				action_down.emit(aid)
				draw_layer.queue_redraw()
				return
		if _joy_region().has_point(pos) and joy_id == -1:
			joy_id = id
			joy_origin = pos
			joy_vec = Vector2.ZERO
			draw_layer.queue_redraw()
			return
	if (force_camera or _cam_region().has_point(pos)) and cam_id == -1:
		cam_id = id
		cam_last = pos
		return

func _on_drag(id: int, pos: Vector2, rel: Vector2) -> void:
	if id == joy_id:
		var delta := pos - joy_origin
		var radius := 74.0
		if delta.length() > radius:
			# drag the origin along so reversing direction responds immediately
			joy_origin = pos - delta.normalized() * radius
			delta = delta.normalized() * radius
		joy_vec = delta / radius
		draw_layer.queue_redraw()
	elif id == cam_id:
		var d := pos - cam_last
		cam_last = pos
		if d.length() > 0.01:
			camera_dragged.emit(d.x, d.y)
	elif press_action.has(id):
		var aid: String = press_action[id]
		var rec: Dictionary = action_rects.get(aid, {})
		if not rec.is_empty():
			var c: Vector2 = rec["center"]
			var r: float = rec["radius"]
			if pos.distance_to(c) > r + 34.0 and aid == hold_active_id:
				hold_cancelled = true

func _on_release(id: int) -> void:
	_touch_starts.erase(id)
	if id == joy_id:
		joy_id = -1
		joy_vec = Vector2.ZERO
		draw_layer.queue_redraw()
		return
	if id == cam_id:
		cam_id = -1
		return
	if press_action.has(id):
		var aid: String = press_action[id]
		press_action.erase(id)
		var is_hold: bool = aid == hold_active_id
		var held_ok := false
		if is_hold:
			held_ok = hold_elapsed >= hold_needed and not hold_cancelled
			hold_active_id = ""
			hold_elapsed = 0.0
			hold_cancelled = false
		action_up.emit(aid, held_ok)
		if (is_hold and held_ok) or not is_hold:
			action_pressed.emit(aid)
		draw_layer.queue_redraw()

func _process(delta: float) -> void:
	if hold_active_id != "":
		if not hold_cancelled:
			hold_elapsed += delta
		if hold_elapsed >= hold_needed and not hold_cancelled:
			# completed while still held: fire once immediately for snappy feedback
			var aid := hold_active_id
			hold_active_id = ""
			hold_elapsed = 0.0
			press_action.clear()
			action_pressed.emit(aid)
			draw_layer.queue_redraw()
		else:
			draw_layer.queue_redraw()

# ============================================================ drawing layer
class ControlsLayer extends Control:
	var hud

	func _draw() -> void:
		if hud == null:
			return
		var vs: Vector2 = hud.screen_size
		var c := Color(1, 1, 1)
		# ---------- joystick
		var base_c: Vector2 = hud._default_joy_center() if hud.joy_id == -1 else hud.joy_origin
		var act: bool = hud.joy_id != -1
		draw_circle(base_c, 112.0, Color(0.06, 0.1, 0.1, 0.22 if not act else 0.3))
		draw_arc(base_c, 112.0, 0, TAU, 48, Color(0.96, 0.93, 0.85, 0.55 if not act else 0.85), 3.0, true)
		draw_arc(base_c, 54.0, 0, TAU, 32, Color(0.96, 0.93, 0.85, 0.28), 2.0, true)
		# direction hints
		var f := get_theme_default_font()
		draw_string(f, base_c + Vector2(-92, -78), "▲", HORIZONTAL_ALIGNMENT_LEFT, -1, 20, Color(0.96, 0.93, 0.85, 0.45))
		draw_string(f, base_c + Vector2(-92, 108), "▼", HORIZONTAL_ALIGNMENT_LEFT, -1, 20, Color(0.96, 0.93, 0.85, 0.45))
		var knob: Vector2 = base_c + hud.joy_vec * 58.0
		draw_circle(knob, 46.0, Color(0.878, 0.647, 0.149, 0.9))
		draw_arc(knob, 46.0, 0, TAU, 32, Color(0.98, 0.95, 0.86, 0.9), 3.0, true)
		draw_circle(knob, 14.0, Color(0.96, 0.93, 0.85, 0.5))
		# ---------- action buttons
		for aid in hud.action_rects.keys():
			var rec: Dictionary = hud.action_rects[aid]
			var center: Vector2 = rec["center"]
			var r: float = rec["radius"]
			var data: Dictionary = rec["data"]
			var enabled: bool = data.get("enabled", true)
			var is_hold: bool = float(data.get("hold", 0.0)) > 0.0
			var is_down: bool = hud.press_action.values().has(aid)
			var fill := Color(0.11, 0.3, 0.29, 0.88)
			var ring := Color(0.96, 0.93, 0.85, 0.92)
			if data.get("primary", false):
				fill = Color(0.16, 0.42, 0.4, 0.92)
			if not enabled:
				fill = Color(0.3, 0.31, 0.3, 0.6)
				ring = Color(0.7, 0.7, 0.68, 0.5)
			if is_down and enabled:
				fill = Color(0.25, 0.55, 0.5, 0.96)
			if is_hold and enabled:
				fill = Color(0.72, 0.5, 0.12, 0.9) if is_down else Color(0.35, 0.3, 0.16, 0.86)
			draw_circle(center + Vector2(0, 3), r, Color(0, 0, 0, 0.25))
			draw_circle(center, r, fill)
			draw_arc(center, r, 0, TAU, 48, ring, 3.5, true)
			var label: String = data.get("label", aid)
			var fs := int((30 if label.length() <= 6 else 24) * (1.15 if hud.large_buttons else 1.0))
			var tw := f.get_string_size(label, HORIZONTAL_ALIGNMENT_LEFT, -1, fs).x
			if tw > r * 1.85 and label.length() > 6:
				fs = int(fs * (r * 1.85) / tw)
			var asc := f.get_ascent(fs)
			var desc := f.get_descent(fs)
			var ty := center.y + (asc - desc) * 0.5
			draw_string(f, Vector2(center.x - tw * 0.5, ty), label, HORIZONTAL_ALIGNMENT_LEFT, -1, fs, Color(0.98, 0.95, 0.87) if enabled else Color(0.82, 0.82, 0.8))
			var sub: String = data.get("sub", "")
			if sub != "":
				var sfs := 16
				var sw := f.get_string_size(sub, HORIZONTAL_ALIGNMENT_LEFT, -1, sfs).x
				draw_string(f, Vector2(center.x - sw * 0.5, center.y + r + 20), sub, HORIZONTAL_ALIGNMENT_LEFT, -1, sfs, Color(0.97, 0.94, 0.86, 0.95))
			if is_hold and is_down and hud.hold_needed > 0.0:
				var prog := clampf(hud.hold_elapsed / hud.hold_needed, 0.0, 1.0) if hud.hold_active_id == aid else 0.0
				draw_arc(center, r + 9.0, -PI * 0.5, -PI * 0.5 + TAU * prog, 48, Color(0.949, 0.757, 0.306, 0.98), 7.0, true)
		# ---------- camera hint first seconds
		# ---------- direction marker
		if hud.direction_target != null:
			var tgt: Vector3 = hud.direction_target
			var pp: Vector3 = hud.player_pos_ref
			var dx := tgt.x - pp.x
			var dz := tgt.z - pp.z
			var dist := Vector2(dx, dz).length()
			if dist > 6.0:
				# camera forward on ground: (-sin(yaw), -cos(yaw))
				var fwd_ang := atan2(-sin(hud.cam_yaw_ref), -cos(hud.cam_yaw_ref))
				var target_ang := atan2(dx, dz)  # world angle where +Z = 0
				# relative angle from camera forward to target direction (0 = straight ahead)
				var cam_fwd_ang := atan2(-sin(hud.cam_yaw_ref), -cos(hud.cam_yaw_ref))
				var tdir := Vector2(dx, dz).normalized()
				var fdir := Vector2(-sin(hud.cam_yaw_ref), -cos(hud.cam_yaw_ref))
				var rel := atan2(fdir.x * tdir.y - fdir.y * tdir.x, fdir.x * tdir.x + fdir.y * tdir.y)
				var anchor := Vector2(vs.x * 0.5, 186.0 + hud.safe.y)
				var dirv := Vector2(sin(rel), -cos(rel))
				# draw a little arrow: circle + triangle + label
				var tip := anchor + dirv * 30.0
				var left := anchor + dirv.rotated(2.5) * 30.0
				var right := anchor + dirv.rotated(-2.5) * 30.0
				draw_circle(anchor, 26.0, Color(0.07, 0.11, 0.105, 0.72))
				draw_arc(anchor, 26.0, 0, TAU, 32, Color(0.949, 0.757, 0.306, 0.95), 3.0, true)
				draw_colored_polygon(PackedVector2Array([tip, left, right]), Color(0.949, 0.757, 0.306, 0.98))
				var txt := "%s · %d m" % [hud.direction_label, int(round(dist))]
				var lw := f.get_string_size(txt, HORIZONTAL_ALIGNMENT_LEFT, -1, 18).x
				draw_string(f, Vector2(anchor.x - lw * 0.5, anchor.y + 46), txt, HORIZONTAL_ALIGNMENT_LEFT, -1, 18, Color(0.98, 0.95, 0.87, 0.95))
