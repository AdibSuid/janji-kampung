extends CanvasLayer
## Full-screen menu layer: title screen, pause menu, settings, guide, wake summary and confirm dialog.
## Emits intent signals; main.gd owns game flow and state changes.

const UK = preload("res://game/ui/ui_kit.gd")
const Data = preload("res://game/core/game_data.gd")

signal title_action(action: String)
signal pause_action(action: String)
signal settings_changed()
signal wake_dismissed()
signal confirm_result(ok: bool)

var root: Control
var mode: String = ""       # "title" | "pause" | "settings" | "guide" | "wake" | "confirm" | ""
var settings_target: Dictionary = {}
var settings_in_game: bool = false
var settings_back_to_pause: bool = false
var wake_summary: Dictionary = {}
var confirm_title: String = ""
var confirm_text: String = ""
var confirm_yes: String = "Ya"
var confirm_no: String = "Tidak"
var title_peek: Dictionary = {}
var text_scale: float = 1.0
var safe := Vector4(0, 0, 0, 0)
var _card_parent: Control
var _title_art: TitleArt

func _ready() -> void:
	layer = 30
	root = Control.new()
	root.name = "MenusRoot"
	root.mouse_filter = Control.MOUSE_FILTER_IGNORE
	UK.full_rect(root)
	add_child(root)

func _clear() -> void:
	for ch in root.get_children():
		root.remove_child(ch)
		ch.queue_free()
	_card_parent = null
	_title_art = null

func is_open() -> bool:
	return mode != ""

func hide_all() -> void:
	mode = ""
	_clear()

func _ts(base: int) -> int:
	return int(round(base * text_scale))

# ---------------------------------------------------------------- shared card builder
func _card(width: float, bg: Color = UK.CREAM, dim_alpha: float = 0.55) -> VBoxContainer:
	_clear()
	root.add_child(UK.dim(dim_alpha))
	var cc := CenterContainer.new()
	UK.full_rect(cc)
	cc.mouse_filter = Control.MOUSE_FILTER_IGNORE
	cc.offset_left = safe.x
	cc.offset_top = safe.y
	cc.offset_right = -safe.z
	cc.offset_bottom = -safe.w
	root.add_child(cc)
	_card_parent = cc
	var p := UK.panel(bg, 26, 0, Color(0, 0, 0, 0), 24, true)
	p.custom_minimum_size = Vector2(width, 0)
	cc.add_child(p)
	var vb := VBoxContainer.new()
	vb.add_theme_constant_override("separation", 12)
	p.add_child(vb)
	return vb

# ---------------------------------------------------------------- title screen
func show_title(peek: Dictionary, p_text_scale: float = 1.0) -> void:
	text_scale = p_text_scale
	title_peek = peek
	mode = "title"
	_clear()
	_title_art = TitleArt.new()
	UK.full_rect(_title_art)
	root.add_child(_title_art)
	var margin := MarginContainer.new()
	UK.full_rect(margin)
	margin.add_theme_constant_override("margin_left", int(64 + safe.x))
	margin.add_theme_constant_override("margin_right", int(46 + safe.z))
	margin.add_theme_constant_override("margin_top", int(26 + safe.y))
	margin.add_theme_constant_override("margin_bottom", int(26 + safe.w))
	margin.mouse_filter = Control.MOUSE_FILTER_IGNORE
	root.add_child(margin)
	var hb := HBoxContainer.new()
	hb.mouse_filter = Control.MOUSE_FILTER_IGNORE
	margin.add_child(hb)
	var left := VBoxContainer.new()
	left.add_theme_constant_override("separation", 4)
	left.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	left.alignment = BoxContainer.ALIGNMENT_CENTER
	hb.add_child(left)
	var kicker := UK.label_outline("SIMULASI KEHIDUPAN KAMPUNG · KEDAH", _ts(20), UK.CURRY_L, 8)
	left.add_child(kicker)
	var title := UK.label_outline("JANJI", _ts(104), UK.CREAM, 18, Color(0.1, 0.16, 0.15, 0.95))
	left.add_child(title)
	var title2 := UK.label_outline("KAMPUNG", _ts(104), UK.CURRY_L, 18, Color(0.1, 0.16, 0.15, 0.95))
	left.add_child(title2)
	var tag := UK.label_outline("Satu pagi selepas hujan. Satu janji yang Mat sendiri pilih untuk pegang.", _ts(24), UK.CREAM, 8)
	left.add_child(tag)
	left.add_child(UK.spacer(0, 18))
	var right := VBoxContainer.new()
	right.add_theme_constant_override("separation", 12)
	right.alignment = BoxContainer.ALIGNMENT_CENTER
	right.custom_minimum_size = Vector2(360, 0)
	hb.add_child(right)
	var card := UK.panel(UK.CREAM, 24, 0, Color(0, 0, 0, 0), 22, true)
	right.add_child(card)
	var vb := VBoxContainer.new()
	vb.add_theme_constant_override("separation", 12)
	card.add_child(vb)
	var b_new := UK.button("Main Baru", _ts(26), "primary", 62)
	b_new.pressed.connect(func(): title_action.emit("new"))
	vb.add_child(b_new)
	var has_valid: bool = bool(peek.get("exists", false)) and bool(peek.get("valid", false))
	var cont_text := "Sambung"
	if bool(peek.get("exists", false)) and bool(peek.get("valid", false)):
		cont_text = "Sambung — Hari %d, %s" % [int(peek["day"]), Data.time_text(int(peek["minute"]))]
	elif bool(peek.get("exists", false)):
		cont_text = "Sambung (simpanan rosak)"
	var b_cont := UK.button(cont_text, _ts(24), "accent", 62)
	b_cont.disabled = not has_valid
	b_cont.pressed.connect(func(): title_action.emit("continue"))
	vb.add_child(b_cont)
	var b_set := UK.button("Tetapan", _ts(24), "secondary", 54)
	b_set.pressed.connect(func(): title_action.emit("settings"))
	vb.add_child(b_set)
	var b_guide := UK.button("Cara Bermain", _ts(24), "secondary", 54)
	b_guide.pressed.connect(func(): title_action.emit("guide"))
	vb.add_child(b_guide)
	var b_quit := UK.button("Keluar", _ts(24), "secondary", 54)
	b_quit.pressed.connect(func(): title_action.emit("quit"))
	vb.add_child(b_quit)
	var credit := UK.label_outline("Aset 3D & audio asli dijana dalam enjin · Luar talian", _ts(16), Color(0.95, 0.93, 0.86, 0.9), 6)
	right.add_child(credit)

func refresh_title_continue() -> void:
	if mode == "title":
		show_title(title_peek, text_scale)

# ---------------------------------------------------------------- pause
func show_pause(at_home: bool) -> void:
	mode = "pause"
	var vb := _card(560.0)
	var t := UK.label("Jeda", _ts(36), UK.TEAL_D)
	t.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	vb.add_child(t)
	var sub := UK.label("Jam permainan berhenti semasa menu ini dibuka.", _ts(18), UK.INK_SOFT)
	sub.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	vb.add_child(sub)
	vb.add_child(UK.hsep())
	var b := UK.button("Sambung", _ts(24), "primary", 56)
	b.pressed.connect(func(): pause_action.emit("resume"))
	vb.add_child(b)
	b = UK.button("Simpan", _ts(24), "accent", 56)
	b.pressed.connect(func(): pause_action.emit("save"))
	vb.add_child(b)
	b = UK.button("Tetapan", _ts(23), "secondary", 50)
	b.pressed.connect(func(): pause_action.emit("settings"))
	vb.add_child(b)
	b = UK.button("Cara Bermain", _ts(23), "secondary", 50)
	b.pressed.connect(func(): pause_action.emit("guide"))
	vb.add_child(b)
	vb.add_child(UK.hsep())
	var help_label := UK.label("Bantu saya", _ts(20), UK.TEAL_D)
	vb.add_child(help_label)
	b = UK.button("Kembali ke jalan (+10 min)", _ts(22), "secondary", 50)
	b.pressed.connect(func(): pause_action.emit("recover"))
	vb.add_child(b)
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 8)
	vb.add_child(row)
	b = UK.button("Panggil basikal", _ts(20), "secondary", 50)
	b.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	b.disabled = not at_home
	b.pressed.connect(func(): pause_action.emit("call_bike"))
	row.add_child(b)
	b = UK.button("Panggil kapcai", _ts(20), "secondary", 50)
	b.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	b.disabled = not at_home
	b.pressed.connect(func(): pause_action.emit("call_kapcai"))
	row.add_child(b)
	var call_note := UK.label("Panggil kenderaan hanya tersedia di rumah (+30 min)." if not at_home else "Kenderaan akan dibawa pulang ke tempat letak rumah (+30 min).", _ts(16), UK.INK_SOFT)
	call_note.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	vb.add_child(call_note)
	vb.add_child(UK.hsep())
	b = UK.button("Keluar ke Menu Utama", _ts(22), "danger", 50)
	b.pressed.connect(func(): pause_action.emit("quit_to_title"))
	vb.add_child(b)

# ---------------------------------------------------------------- settings
func show_settings(settings: Dictionary, in_game: bool = false, back_to_pause: bool = false) -> void:
	mode = "settings"
	settings_target = settings
	settings_in_game = in_game
	settings_back_to_pause = back_to_pause
	text_scale = float(settings.get("text_size", 1.0))
	var vb := _card(820.0)
	var head := HBoxContainer.new()
	vb.add_child(head)
	var t := UK.label("Tetapan", _ts(34), UK.TEAL_D)
	t.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	head.add_child(t)
	var back := UK.button("Kembali", _ts(20), "secondary", 44)
	back.pressed.connect(func(): settings_changed.emit(); _settings_back())
	head.add_child(back)
	vb.add_child(UK.hsep())
	var sc := ScrollContainer.new()
	sc.custom_minimum_size = Vector2(0, 470)
	sc.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	vb.add_child(sc)
	var list := VBoxContainer.new()
	list.add_theme_constant_override("separation", 10)
	list.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	sc.add_child(list)
	# camera sensitivity slider
	_slider(list, "Kepekaan kamera", "sensitivity", 0.4, 2.5, 0.1, false)
	_slider(list, "Jarak kamera", "camera_distance", 4.0, 9.5, 0.5, false)
	_slider(list, "Saiz teks", "text_size", 0.85, 1.4, 0.05, false)
	_slider(list, "Kelantangan kesan bunyi", "sfx", 0.0, 1.0, 0.1, false)
	_slider(list, "Kelantangan ambien", "ambience", 0.0, 1.0, 0.1, false)
	list.add_child(UK.hsep())
	list.add_child(UK.label("Kebolehcapaian", _ts(21), UK.TEAL_D))
	_toggle(list, "Tukar kiri/kanan kawalan", "swap_controls")
	_toggle(list, "Butang lebih besar", "large_buttons")
	_toggle(list, "Kurangkan gerakan kamera", "reduced_motion")
	_toggle(list, "Bantuan kamera ikut watak", "follow_assist")
	_toggle(list, "Tarik ikan lebih perlahan", "slow_tension")
	list.add_child(UK.hsep())
	list.add_child(UK.label("Paparan & bimbingan", _ts(21), UK.TEAL_D))
	_toggle(list, "Petunjuk tutorial", "tutorial_hints")
	_toggle(list, "Penunjuk arah", "direction_marker")
	_toggle(list, "Bayang-bayang", "shadows")
	_toggle(list, "Kesan hujan & percikan", "effects")

func _settings_back() -> void:
	if settings_back_to_pause:
		show_pause(false)
	else:
		show_title(title_peek, text_scale)

func _slider(parent: Control, title: String, key: String, mn: float, mx: float, step: float, _is_int: bool) -> void:
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 12)
	parent.add_child(row)
	var l := UK.label(title, _ts(20), UK.INK)
	l.custom_minimum_size = Vector2(290, 0)
	row.add_child(l)
	var s := HSlider.new()
	s.min_value = mn
	s.max_value = mx
	s.step = step
	s.value = float(settings_target.get(key, mn))
	s.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	s.custom_minimum_size = Vector2(300, 34)
	s.focus_mode = Control.FOCUS_NONE
	row.add_child(s)
	var val := UK.label("%.2f" % s.value if step < 0.2 else "%.1f" % s.value, _ts(18), UK.INK_SOFT)
	val.custom_minimum_size = Vector2(64, 0)
	row.add_child(val)
	s.value_changed.connect(func(v: float):
		settings_target[key] = v
		val.text = ("%.2f" % v) if step < 0.2 else ("%.1f" % v)
		settings_changed.emit())

func _toggle(parent: Control, title: String, key: String) -> void:
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 12)
	parent.add_child(row)
	var l := UK.label(title, _ts(20), UK.INK)
	l.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	row.add_child(l)
	var b := CheckButton.new()
	b.button_pressed = bool(settings_target.get(key, false))
	b.focus_mode = Control.FOCUS_NONE
	b.text = "Buka" if b.button_pressed else "Tutup"
	b.add_theme_font_size_override("font_size", _ts(18))
	b.add_theme_color_override("font_color", UK.TEAL_D)
	b.add_theme_color_override("font_pressed_color", UK.TEAL_D)
	b.add_theme_color_override("font_hover_color", UK.TEAL_D)
	b.add_theme_color_override("font_hover_pressed_color", UK.TEAL_D)
	b.toggled.connect(func(on: bool):
		settings_target[key] = on
		b.text = "Buka" if on else "Tutup"
		settings_changed.emit())
	row.add_child(b)

# ---------------------------------------------------------------- guide (onboarding)
func show_guide() -> void:
	mode = "guide"
	var vb := _card(900.0)
	var t := UK.label("Cara Bermain", _ts(34), UK.TEAL_D)
	vb.add_child(t)
	vb.add_child(UK.hsep())
	var sc := ScrollContainer.new()
	sc.custom_minimum_size = Vector2(0, 470)
	sc.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	vb.add_child(sc)
	var list := VBoxContainer.new()
	list.add_theme_constant_override("separation", 10)
	list.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	sc.add_child(list)
	var sections := [
		["Bergerak & kamera", "Stik kiri untuk berjalan. Seret bahagian kanan skrin untuk melihat sekeliling (kedua-dua jari boleh serentak). Di komputer: WASD/anak panah, klik-kanan atau seret untuk kamera, roda tetikus untuk zum."],
		["Berinteraksi", "Butang bulat di kanan bawah muncul apabila Mat hampir dengan orang, kenderaan, tempat memancing atau pokok. Tekan “Cakap” untuk berbual. Sesetengah butang perlu ditahan (contohnya “Dengar” selama 3 saat)."],
		["Masa", "Satu minit permainan = satu saat sebenar. Jam berhenti semasa berbual, membuka menu dan melakukan aktiviti. Pukul 23:00 Mat tidur sendiri. Tidur di rumah untuk melompat ke pagi esok."],
		["Bisik warung & janji", "Berdiri dekat dua orang yang berbual dan tahan “Dengar” untuk mencatat khabar (maksimum 2 catatan sehari). Catatan bukan janji. Janji hanya wujud bila Mat sendiri bersetuju dengan tarikh akhir yang ditunjukkan."],
		["Wang & hasil", "Mat bermula dengan RM20, joran kekal, basikal dan kapcai di rumah. Jual ikan, buah, lateks dan guni sawit di kedai. Naik taraf dibeli di kedai (beg) dan bengkel (kenderaan)."],
		["Hari kenduri", "Kenduri keluarga di pekan pada Hari 21. Mat sentiasa boleh hadir walaupun tidak menerima sebarang janji. Selepas itu permainan diteruskan secara bebas."],
		["Simpanan", "Permainan disimpan secara automatik selepas tidur, janji, pembelian, aktiviti dan apabila aplikasi dibawa ke latar belakang. Satu slot tempatan dengan salinan sandaran."],
		["Kawalan papan kekunci", "E / Enter: tindakan utama atau teruskan dialog · 1–9: pilih jawapan · Tab: Buku Janji · B: Beg · M: Peta · Esc: Jeda · F12: tangkap layar."],
	]
	for sec in sections:
		var h := UK.label(sec[0], _ts(22), UK.TEAL_D)
		list.add_child(h)
		var p := UK.label(sec[1], _ts(19), UK.INK)
		p.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		p.custom_minimum_size = Vector2(820, 0)
		list.add_child(p)
		list.add_child(UK.spacer(0, 4))
	var b := UK.button("Faham", _ts(24), "primary", 54)
	b.pressed.connect(func():
		var was_guide: bool = mode == "guide"
		if settings_in_game and mode == "guide":
			pass
		hide_all()
		if _guide_back == "settings":
			show_title(title_peek, text_scale)
		elif _guide_back == "pause":
			show_pause(false)
		_guide_back = "")
	vb.add_child(b)

var _guide_back: String = ""

func show_guide_from(back_to: String) -> void:
	_guide_back = back_to
	show_guide()

# ---------------------------------------------------------------- wake summary
func show_wake(summary: Dictionary) -> void:
	mode = "wake"
	wake_summary = summary
	text_scale = float(summary.get("text_scale", 1.0))
	var vb := _card(680.0)
	var day_i: int = int(summary.get("day", 1))
	var t := UK.label("Hari %d" % day_i, _ts(40), UK.TEAL_D)
	t.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	vb.add_child(t)
	var sub := UK.label("07:00 · %s" % str(summary.get("weather", "")), _ts(24), UK.INK)
	sub.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	vb.add_child(sub)
	var env := UK.label(str(summary.get("env", "")), _ts(19), UK.INK_SOFT)
	env.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	vb.add_child(env)
	vb.add_child(UK.hsep())
	var events: Array = summary.get("events", [])
	if events.is_empty():
		var calm := UK.label("Pagi yang tenang di kampung.", _ts(21), UK.INK_SOFT)
		calm.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		vb.add_child(calm)
	for ev in events:
		var kind: String = str(ev.get("kind", "info"))
		var bg := Color(0.93, 0.9, 0.82)
		var fg := UK.INK
		var title := str(ev.get("title", ""))
		if kind == "bad":
			bg = Color(0.96, 0.84, 0.8)
			fg = Color(0.45, 0.12, 0.1)
		elif kind == "good":
			bg = Color(0.84, 0.93, 0.86)
			fg = Color(0.1, 0.33, 0.26)
		var p := UK.panel(bg, 14, 0, Color(0, 0, 0, 0), 10, false)
		vb.add_child(p)
		var pv := VBoxContainer.new()
		pv.add_theme_constant_override("separation", 2)
		p.add_child(pv)
		var tl := UK.label(title, _ts(22), fg)
		pv.add_child(tl)
		var body := str(ev.get("text", ""))
		if body != "":
			var bl := UK.label(body, _ts(18), fg)
			bl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
			bl.custom_minimum_size = Vector2(600, 0)
			pv.add_child(bl)
	var b := UK.button("Mulakan hari", _ts(24), "primary", 56)
	b.pressed.connect(func():
		hide_all()
		wake_dismissed.emit())
	vb.add_child(b)

# ---------------------------------------------------------------- confirm dialog
func show_confirm(p_title: String, p_text: String, yes_text: String = "Ya", no_text: String = "Tidak") -> void:
	mode = "confirm"
	confirm_title = p_title
	confirm_text = p_text
	confirm_yes = yes_text
	confirm_no = no_text
	var vb := _card(600.0)
	var t := UK.label(p_title, _ts(30), UK.TEAL_D)
	t.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	vb.add_child(t)
	var body := UK.label(p_text, _ts(21), UK.INK)
	body.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	body.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	body.custom_minimum_size = Vector2(540, 0)
	vb.add_child(body)
	vb.add_child(UK.spacer(0, 6))
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 12)
	vb.add_child(row)
	var no := UK.button(no_text, _ts(22), "secondary", 54)
	no.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	no.pressed.connect(func():
		hide_all()
		confirm_result.emit(false))
	row.add_child(no)
	var yes := UK.button(yes_text, _ts(22), "primary", 54)
	yes.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	yes.pressed.connect(func():
		hide_all()
		confirm_result.emit(true))
	row.add_child(yes)

# ---------------------------------------------------------------- title art
class TitleArt extends Control:
	const UK2 = preload("res://game/ui/ui_kit.gd")
	var t: float = 0.0

	func _ready() -> void:
		mouse_filter = Control.MOUSE_FILTER_IGNORE
		set_process(true)

	func _process(delta: float) -> void:
		t += delta
		queue_redraw()

	func _draw() -> void:
		var w := size.x
		var h := size.y
		# overcast morning sky gradient (banded low-poly style)
		var bands := 14
		for i in bands:
			var f := float(i) / float(bands - 1)
			var c := Color(0.45, 0.62, 0.68).lerp(Color(0.93, 0.84, 0.68), pow(f, 1.4))
			draw_rect(Rect2(0, (h * 0.72) * float(i) / bands, w, h * 0.72 / bands + 1), c, true)
		# sun glow
		var sun_pos := Vector2(w * 0.76, h * 0.30)
		for r in [150.0, 112.0, 80.0]:
			draw_circle(sun_pos, r, Color(0.98, 0.84, 0.5, 0.07))
		draw_circle(sun_pos, 46.0, Color(0.98, 0.88, 0.62, 0.92))
		# distant hills
		var hill := PackedVector2Array([Vector2(0, h * 0.72), Vector2(w * 0.16, h * 0.6), Vector2(w * 0.32, h * 0.68), Vector2(w * 0.5, h * 0.56), Vector2(w * 0.7, h * 0.67), Vector2(w * 0.86, h * 0.6), Vector2(w, h * 0.68), Vector2(w, h), Vector2(0, h)])
		draw_colored_polygon(hill, Color(0.36, 0.52, 0.46))
		# bendang bands (golden paddy)
		for i in 6:
			var y0 := h * (0.72 + i * 0.05)
			var col := Color(0.82, 0.68, 0.26).lerp(Color(0.42, 0.56, 0.28), float(i) / 6.0)
			draw_colored_polygon(PackedVector2Array([Vector2(0, y0), Vector2(w, y0 - 30 + i * 6), Vector2(w, y0 + h * 0.06 + 8), Vector2(0, y0 + h * 0.06)]), col)
		# kampung house silhouette on the right
		var hx := w * 0.66
		var hy := h * 0.7
		draw_rect(Rect2(hx, hy, 190, 86), Color(0.24, 0.2, 0.16), true)
		draw_rect(Rect2(hx + 8, hy + 8, 174, 78), Color(0.86, 0.79, 0.64), true)
		# roof (curry)
		draw_colored_polygon(PackedVector2Array([Vector2(hx - 30, hy + 6), Vector2(hx + 95, hy - 70), Vector2(hx + 220, hy + 6), Vector2(hx + 196, hy + 14), Vector2(hx + 95, hy - 46), Vector2(hx - 6, hy + 14)]), Color(0.878, 0.647, 0.149))
		draw_colored_polygon(PackedVector2Array([Vector2(hx - 22, hy + 2), Vector2(hx + 95, hy - 64), Vector2(hx + 212, hy + 2)]), Color(0.86, 0.5, 0.2))
		# windows / door
		draw_rect(Rect2(hx + 36, hy + 34, 34, 30), Color(0.24, 0.43, 0.42), true)
		draw_rect(Rect2(hx + 120, hy + 34, 34, 30), Color(0.24, 0.43, 0.42), true)
		draw_rect(Rect2(hx + 80, hy + 30, 30, 56), Color(0.2, 0.3, 0.3), true)
		# utility poles with sagging wires
		for i in 5:
			var px := w * 0.08 + i * w * 0.13
			var top := h * 0.44 + (i % 2) * 10.0
			draw_line(Vector2(px, h * 0.72), Vector2(px, top), Color(0.2, 0.17, 0.15, 0.9), 5.0)
			draw_line(Vector2(px - 22, top + 8), Vector2(px + 22, top + 8), Color(0.2, 0.17, 0.15, 0.9), 4.0)
			if i < 4:
				var nxp := w * 0.08 + (i + 1) * w * 0.13
				var top2 := h * 0.44 + ((i + 1) % 2) * 10.0
				for off in [-16.0, 0.0, 16.0]:
					var a := Vector2(px + off, top + 8)
					var b := Vector2(nxp + off, top2 + 8)
					var mid := (a + b) * 0.5 + Vector2(0, 26)
					draw_polyline(PackedVector2Array([a, mid, b]), Color(0.16, 0.15, 0.14, 0.8), 2.0, true)
		# rain drips from a roof line (animated)
		for i in 7:
			var dx := w * 0.06 + i * 30.0
			var phase := fmod(t * 1.4 + i * 0.37, 1.0)
			var dy := h * 0.47 + phase * 90.0
			draw_line(Vector2(dx, dy), Vector2(dx, dy + 12), Color(0.86, 0.93, 0.95, 0.55 * (1.0 - phase)), 2.5)
		# foreground vignette bottom
		draw_rect(Rect2(0, h * 0.86, w, h * 0.14), Color(0.08, 0.12, 0.11, 0.45), true)
