extends Control
## Bottom dialogue panel with speaker tag, tap-to-advance lines and choice buttons.

const UK = preload("res://game/ui/ui_kit.gd")

signal choice_made(action: Dictionary, next: Dictionary)
signal closed(on_finish: Dictionary)

var panel: PanelContainer
var speaker_tag: PanelContainer
var speaker_label: Label
var text_label: Label
var choices_box: VBoxContainer
var continue_btn: Button
var block: Dictionary = {}
var line_index: int = 0
var showing_choices: bool = false
var text_scale: float = 1.0
var safe_bottom: float = 0.0
var _ui_open: bool = false

func _ready() -> void:
	UK.full_rect(self)
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	visible = false

func panel_mouse_ignore_children() -> void:
	pass

func apply_settings(settings: Dictionary) -> void:
	var ts := float(settings.get("text_size", 1.0))
	if panel == null:
		setup_ui(ts, safe_bottom)
	else:
		text_scale = ts
		text_label.add_theme_font_size_override("font_size", int(26 * text_scale))
		speaker_label.add_theme_font_size_override("font_size", int(21 * text_scale))
		continue_btn.add_theme_font_size_override("font_size", int(22 * text_scale))

func apply_safe() -> void:
	if panel != null:
		panel.offset_top = -safe_bottom - 16
		panel.offset_bottom = -safe_bottom - 16

func setup_ui(text_scale_val: float, safe_bottom: float) -> void:
	text_scale = text_scale_val
	panel = UK.panel(Color(0.07, 0.11, 0.105, 0.94), 20, 2, Color(0.878, 0.647, 0.149, 0.55), 18, true)
	panel.anchor_left = 0.5
	panel.anchor_right = 0.5
	panel.anchor_top = 1.0
	panel.anchor_bottom = 1.0
	panel.offset_left = -520
	panel.offset_right = 520
	panel.offset_top = -safe_bottom - 16
	panel.offset_bottom = -safe_bottom - 16
	panel.grow_vertical = Control.GROW_DIRECTION_BEGIN
	panel.mouse_filter = Control.MOUSE_FILTER_STOP
	add_child(panel)
	var vb := VBoxContainer.new()
	vb.add_theme_constant_override("separation", 10)
	vb.mouse_filter = Control.MOUSE_FILTER_IGNORE
	panel.add_child(vb)
	var top := HBoxContainer.new()
	top.add_theme_constant_override("separation", 10)
	top.mouse_filter = Control.MOUSE_FILTER_IGNORE
	vb.add_child(top)
	speaker_tag = UK.panel(UK.CURRY, 10, 0, Color(0, 0, 0, 0), 6, false)
	top.add_child(speaker_tag)
	speaker_label = UK.label("", int(21 * text_scale), UK.INK)
	speaker_tag.add_child(speaker_label)
	var grow := Control.new()
	grow.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	top.add_child(grow)
	var jam := UK.label("Jam dijeda", 16, Color(0.85, 0.82, 0.72, 0.8))
	jam.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	top.add_child(jam)
	text_label = UK.label("", int(26 * text_scale), UK.CREAM)
	text_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	text_label.custom_minimum_size = Vector2(980, 0)
	vb.add_child(text_label)
	choices_box = VBoxContainer.new()
	choices_box.add_theme_constant_override("separation", 8)
	vb.add_child(choices_box)
	continue_btn = UK.button("Seterusnya  ▸", int(22 * text_scale), "accent", 50)
	continue_btn.size_flags_horizontal = Control.SIZE_SHRINK_END
	continue_btn.pressed.connect(advance)
	vb.add_child(continue_btn)

func open(p_block: Dictionary, speaker_open: String = "") -> void:
	block = p_block
	line_index = 0
	showing_choices = false
	visible = true
	_ui_open = true
	_show_line()

func show_block(p_block: Dictionary) -> void:
	block = p_block
	line_index = 0
	showing_choices = false
	visible = true
	_ui_open = true
	_show_line()

func is_open() -> bool:
	return _ui_open

func _show_line() -> void:
	var lines: Array = block.get("lines", [])
	if lines.is_empty():
		line_index = 0
		_show_end()
		return
	if line_index >= lines.size():
		_show_end()
		return
	var ln: Array = lines[line_index]
	var who: String = str(ln[0])
	var text: String = str(ln[1])
	speaker_tag.visible = who != ""
	speaker_label.text = who
	text_label.text = text
	var last := line_index >= lines.size() - 1
	choices_box.visible = false
	for ch in choices_box.get_children():
		ch.queue_free()
	if last and not block.get("choices", []).is_empty():
		continue_btn.visible = false
		_show_choices()
	else:
		continue_btn.visible = true
		continue_btn.text = "Seterusnya  ▸" if not last else ("Teruskan  ✓" if block.get("choices", []).is_empty() else "Seterusnya  ▸")

func _show_end() -> void:
	var choices: Array = block.get("choices", [])
	if choices.is_empty():
		continue_btn.visible = true
		choices_box.visible = false
		return
	_show_choices()

func _show_choices() -> void:
	showing_choices = true
	choices_box.visible = true
	for ch in choices_box.get_children():
		ch.queue_free()
	var choices: Array = block.get("choices", [])
	for i in choices.size():
		var c: Dictionary = choices[i]
		var b := UK.button("%d.  %s" % [i + 1, str(c.get("text", "..."))], int(23 * text_scale), "secondary", 52, true)
		b.alignment = HORIZONTAL_ALIGNMENT_LEFT
		var idx := i
		b.pressed.connect(func(): choose(idx))
		choices_box.add_child(b)

func advance() -> void:
	if not _ui_open:
		return
	if showing_choices:
		return
	var lines: Array = block.get("lines", [])
	if line_index < lines.size() - 1:
		line_index += 1
		_show_line()
		return
	if block.get("choices", []).is_empty():
		_close()
	else:
		_show_choices()

func choose(index: int) -> void:
	var choices: Array = block.get("choices", [])
	if index < 0 or index >= choices.size():
		return
	var c: Dictionary = choices[index]
	var action: Dictionary = c.get("action", {"type": "close"})
	var nxt: Dictionary = c.get("next", {})
	choice_made.emit(action, nxt)

func _close() -> void:
	_ui_open = false
	visible = false
	var fin: Dictionary = block.get("on_finish", {})
	closed.emit(fin)

func close_silently() -> void:
	_ui_open = false
	visible = false

func _gui_input(event: InputEvent) -> void:
	if not _ui_open:
		return
	# tapping the panel background advances the line
	if event is InputEventMouseButton and event.pressed and event.button_index == MOUSE_BUTTON_LEFT:
		if not showing_choices:
			advance()
			accept_event()
