extends Control
## Base for centered modal panels: dim backdrop, cream card, title and close button.

const UK = preload("res://game/ui/ui_kit.gd")

signal closed(result: Variant)

var card: PanelContainer
var content: VBoxContainer
var title_label: Label
var subtitle_label: Label
var close_button: Button
var _frame_built: bool = false
var text_scale: float = 1.0
var closable: bool = true

func _ready() -> void:
	UK.full_rect(self)
	mouse_filter = Control.MOUSE_FILTER_STOP
	visible = false
	set_process_unhandled_key_input(true)

func _build_frame(title_text: String, sub: String = "", width: float = 880.0, p_closable: bool = true) -> void:
	closable = p_closable
	if _frame_built:
		title_label.text = title_text
		title_label.add_theme_font_size_override("font_size", int(32 * text_scale))
		subtitle_label.text = sub
		subtitle_label.visible = sub != ""
		subtitle_label.add_theme_font_size_override("font_size", int(18 * text_scale))
		close_button.visible = closable
		return
	_frame_built = true
	add_child(UK.dim(0.58))
	var cc := CenterContainer.new()
	UK.full_rect(cc)
	cc.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(cc)
	card = UK.panel(UK.CREAM, 24, 0, Color(0, 0, 0, 0), 22, true)
	card.custom_minimum_size = Vector2(width, 0)
	cc.add_child(card)
	content = VBoxContainer.new()
	content.add_theme_constant_override("separation", 10)
	card.add_child(content)
	var head := HBoxContainer.new()
	head.add_theme_constant_override("separation", 12)
	content.add_child(head)
	var hv := VBoxContainer.new()
	hv.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	hv.add_theme_constant_override("separation", 0)
	head.add_child(hv)
	title_label = UK.label(title_text, int(32 * text_scale), UK.TEAL_D)
	hv.add_child(title_label)
	subtitle_label = UK.label(sub, int(18 * text_scale), UK.INK_SOFT)
	subtitle_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	hv.add_child(subtitle_label)
	subtitle_label.visible = sub != ""
	close_button = UK.button("Tutup", int(20 * text_scale), "secondary", 44)
	close_button.custom_minimum_size = Vector2(96, 44)
	close_button.pressed.connect(func(): _on_close_pressed())
	head.add_child(close_button)
	close_button.visible = closable
	content.add_child(UK.hsep())

func _on_close_pressed() -> void:
	hide_panel()

func hide_panel() -> void:
	if not visible:
		return
	visible = false
	closed.emit(null)

func _unhandled_key_input(event: InputEvent) -> void:
	if not visible:
		return
	if event is InputEventKey and event.pressed and event.keycode == KEY_ESCAPE:
		if closable:
			hide_panel()
			get_viewport().set_input_as_handled()

func clear_content(keep: int = 3) -> void:
	# keep head (0), head internals handled separately; remove children after the separator
	for i in range(content.get_child_count() - 1, keep - 1, -1):
		var ch := content.get_child(i)
		content.remove_child(ch)
		ch.queue_free()

func make_scroll(min_height: float, max_height: float) -> ScrollContainer:
	var sc := ScrollContainer.new()
	sc.custom_minimum_size = Vector2(0, max_height)
	sc.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	sc.size_flags_vertical = Control.SIZE_EXPAND_FILL
	sc.follow_focus = false
	content.add_child(sc)
	return sc
