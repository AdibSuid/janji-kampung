extends RefCounted
## Shared palette and control factories for the Malay UI (cream / dusty teal / curry / sambal).

const CREAM := Color(0.965, 0.929, 0.851)
const CREAM_D := Color(0.89, 0.84, 0.71)
const INK := Color(0.149, 0.137, 0.122)
const INK_SOFT := Color(0.34, 0.31, 0.28)
const TEAL := Color(0.184, 0.435, 0.416)
const TEAL_D := Color(0.105, 0.204, 0.196)
const TEAL_L := Color(0.243, 0.557, 0.525)
const CURRY := Color(0.878, 0.647, 0.149)
const CURRY_L := Color(0.949, 0.757, 0.306)
const SAMBAL := Color(0.722, 0.227, 0.18)
const LEAF := Color(0.353, 0.561, 0.29)
const WHITE := Color(1, 1, 1)
const GLASS := Color(0.07, 0.11, 0.105, 0.86)

static func sb(bg: Color, radius: int = 16, border: int = 0, border_col: Color = Color(0, 0, 0, 0), pad: int = 0, shadow: bool = false) -> StyleBoxFlat:
	var s := StyleBoxFlat.new()
	s.bg_color = bg
	s.set_corner_radius_all(mini(4,radius))
	if radius>12:
		s.corner_radius_bottom_right = 13
		s.corner_radius_top_left = 13
	s.set_border_width_all(border)
	s.border_color = border_col
	s.set_content_margin_all(pad)
	if shadow:
		s.shadow_color = Color(0, 0, 0, 0.25)
		s.shadow_size = 8
		s.shadow_offset = Vector2(0, 3)
	s.anti_aliasing = true
	return s

static func panel(bg: Color = CREAM, radius: int = 18, border: int = 0, border_col: Color = Color(0, 0, 0, 0), pad: int = 16, shadow: bool = true) -> PanelContainer:
	var p := PanelContainer.new()
	p.add_theme_stylebox_override("panel", sb(bg, radius, border, border_col, pad, shadow))
	return p

static func label(text: String, size: int = 22, color: Color = INK) -> Label:
	var l := Label.new()
	if size>=26:
		l.add_theme_font_override("font",weight(.47))
	l.text = text
	l.add_theme_font_size_override("font_size", size)
	l.add_theme_color_override("font_color", color)
	l.mouse_filter = Control.MOUSE_FILTER_IGNORE
	return l

static func weight(strength: float, tracking: int = 0) -> FontVariation:
	var font := FontVariation.new()
	font.base_font = ThemeDB.fallback_font
	font.variation_embolden = strength
	font.spacing_glyph = tracking
	return font

static func label_outline(text: String, size: int = 22, color: Color = CREAM, outline: int = 6, outline_col: Color = Color(0.06, 0.09, 0.09, 0.85)) -> Label:
	var l := label(text, size, color)
	l.add_theme_constant_override("outline_size", outline)
	l.add_theme_color_override("font_outline_color", outline_col)
	return l

static func button(text: String, size: int = 24, kind: String = "primary", min_h: int = 54, wrap: bool = false) -> Button:
	var b := Button.new()
	b.text = text
	b.add_theme_font_override("font", weight(.31))
	b.add_theme_font_size_override("font_size", size)
	b.custom_minimum_size = Vector2(0, min_h)
	b.focus_mode = Control.FOCUS_NONE
	b.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	if wrap:
		b.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		b.alignment = HORIZONTAL_ALIGNMENT_LEFT
	var bg := TEAL
	var fg := CREAM
	var border := 0
	var bcol := Color(0, 0, 0, 0)
	match kind:
		"secondary":
			bg = CREAM; fg = INK; border = 2; bcol = TEAL
		"accent":
			bg = CURRY; fg = INK
		"danger":
			bg = SAMBAL; fg = CREAM
		"ghost":
			bg = Color(1, 1, 1, 0.08); fg = CREAM
		"light":
			bg = CREAM; fg = TEAL_D
		"disabled":
			bg = Color(0.62, 0.6, 0.56); fg = Color(0.92, 0.9, 0.86)
		_:
			bg = TEAL; fg = CREAM
	b.add_theme_stylebox_override("normal", _btn_sb(bg, border, bcol))
	b.add_theme_stylebox_override("hover", _btn_sb(bg.lightened(0.1), border, bcol))
	b.add_theme_stylebox_override("pressed", _btn_sb(bg.darkened(0.14), border, bcol))
	b.add_theme_stylebox_override("disabled", _btn_sb(Color(0.62, 0.6, 0.56), 0, Color(0, 0, 0, 0)))
	b.add_theme_stylebox_override("focus", StyleBoxEmpty.new())
	b.add_theme_color_override("font_color", fg)
	b.add_theme_color_override("font_hover_color", fg)
	b.add_theme_color_override("font_pressed_color", fg)
	b.add_theme_color_override("font_focus_color", fg)
	b.add_theme_color_override("font_disabled_color", Color(0.93, 0.91, 0.87))
	b.add_theme_constant_override("outline_size", 0)
	return b

static func _btn_sb(bg: Color, border: int, bcol: Color) -> StyleBoxFlat:
	var s := sb(bg, 14, border, bcol, 0)
	s.content_margin_left = 15
	s.content_margin_right = 15
	s.content_margin_top = 6
	s.content_margin_bottom = 6
	return s

static func hsep(color: Color = Color(0.15, 0.13, 0.12, 0.16), h: int = 2) -> ColorRect:
	var c := ColorRect.new()
	c.color = color
	c.custom_minimum_size = Vector2(0, h)
	c.mouse_filter = Control.MOUSE_FILTER_IGNORE
	return c

static func spacer(w: float = 8, h: float = 0) -> Control:
	var c := Control.new()
	c.custom_minimum_size = Vector2(w, h)
	c.mouse_filter = Control.MOUSE_FILTER_IGNORE
	return c

static func full_rect(c: Control) -> void:
	c.set_anchors_preset(Control.PRESET_FULL_RECT)
	c.anchor_right = 1.0
	c.anchor_bottom = 1.0
	c.offset_left = 0
	c.offset_top = 0
	c.offset_right = 0
	c.offset_bottom = 0

static func dim(alpha: float = 0.55) -> ColorRect:
	var d := ColorRect.new()
	d.color = Color(0.04, 0.07, 0.07, alpha)
	full_rect(d)
	d.mouse_filter = Control.MOUSE_FILTER_STOP
	return d
