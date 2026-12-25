extends Control
## Stylised 2D map of the kampung drawn with _draw: roads, shortcuts, water, landmarks,
## live player / NPC / vehicle markers.

const UK = preload("res://game/ui/ui_kit.gd")
const Data = preload("res://game/core/game_data.gd")

const WORLD_RECT := Rect2(-172, -168, 344, 530)   # x0, z0, w, h in world metres

# simplified road network for the map
const MAP_ROADS := [
	[Vector2(-160, -6), Vector2(-140, -1), Vector2(-128, 0), Vector2(-90, 1.5), Vector2(-50, 1), Vector2(12, 0), Vector2(60, 0.5), Vector2(112, 0), Vector2(158, 0)],
	[Vector2(12, 0), Vector2(12, 100)],
	[Vector2(12, 100), Vector2(12, 104), Vector2(24, 108), Vector2(48, 116), Vector2(68, 130), Vector2(74, 146.5), Vector2(96, 146.5), Vector2(110, 160), Vector2(128, 188), Vector2(128, 240), Vector2(128, 352)],
	[Vector2(12, 96), Vector2(-10, 96), Vector2(-28, 88), Vector2(-50, 76), Vector2(-68, 62), Vector2(-80, 48), Vector2(-96, 32), Vector2(-116, 14), Vector2(-126, 4)],
	[Vector2(12, 104), Vector2(18, 112), Vector2(18, 132), Vector2(10, 139.3), Vector2(-20, 140.2), Vector2(-44, 140.8), Vector2(-56, 143)],
	[Vector2(14, 104), Vector2(30, 105), Vector2(50, 106), Vector2(66, 106)],
	[Vector2(-128, 2), Vector2(-128, -20), Vector2(-128, -100), Vector2(-122, -112)],
	[Vector2(-122, -114), Vector2(-122, -128), Vector2(-80, -128), Vector2(-28, -128), Vector2(30, -128), Vector2(70, -124), Vector2(92, -117)],
]
const MAP_BATAS := [Vector2(2, 106), Vector2(-16, 120), Vector2(-30, 131), Vector2(-34, 135), Vector2(-34, 142)]

var gs
var player_pos := Vector3.ZERO
var player_yaw := 0.0
var npc_dots: Array = []    # [{name, pos}]
var show_batas_open := true
var _scale := 1.0
var _off := Vector2.ZERO

func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE

func _to_map(x: float, z: float) -> Vector2:
	return _off + Vector2((x - WORLD_RECT.position.x) * _scale, (z - WORLD_RECT.position.y) * _scale)

func _compute_fit() -> void:
	var s := size
	if s.x < 10 or s.y < 10:
		return
	_scale = minf((s.x - 20.0) / WORLD_RECT.size.x, (s.y - 20.0) / WORLD_RECT.size.y)
	_off = Vector2((s.x - WORLD_RECT.size.x * _scale) * 0.5, (s.y - WORLD_RECT.size.y * _scale) * 0.5)

func _poly(pts: Array, col: Color, width: float, dashed: bool = false) -> void:
	var arr := PackedVector2Array()
	for p in pts:
		arr.append(_to_map(p.x, p.y))
	if dashed:
		for i in range(arr.size() - 1):
			var a := arr[i]
			var b := arr[i + 1]
			var n := int(a.distance_to(b) / 9.0)
			for j in range(0, n, 2):
				var p0 := a.lerp(b, float(j) / maxf(n, 1))
				var p1 := a.lerp(b, float(mini(j + 1, n)) / maxf(n, 1))
				draw_line(p0, p1, col, width, true)
		return
	draw_polyline(arr, col, width, true)

func _rect_world(x: float, z: float, w: float, d: float, col: Color) -> void:
	var a := _to_map(x - w * 0.5, z - d * 0.5)
	var b := _to_map(x + w * 0.5, z + d * 0.5)
	draw_rect(Rect2(a, b - a), col, true)

func _draw() -> void:
	_compute_fit()
	# parchment-green base
	var full := Rect2(Vector2.ZERO, size)
	draw_rect(full, Color(0.86, 0.9, 0.78), true)
	# zone tints
	_rect_world(-126, -128, 76, 56, Color(0.72, 0.82, 0.66))    # rubber
	_rect_world(-28, -128, 52, 46, Color(0.78, 0.86, 0.64))     # fruit
	_rect_world(92, -126, 46, 56, Color(0.74, 0.82, 0.6))       # sawit
	_rect_world(-70, 156, 126, 34, Color(0.9, 0.86, 0.56))      # bendang
	_rect_world(58, 100, 62, 50, Color(0.78, 0.86, 0.64))       # padang
	_rect_world(128, 296, 40, 106, Color(0.82, 0.82, 0.8))      # pekan
	# water
	_poly([Vector2(-86, 100), Vector2(74, 100)], Color(0.4, 0.66, 0.74), 5.0)
	_poly([Vector2(-150, 137.6), Vector2(-6, 137.6)], Color(0.4, 0.66, 0.74), 4.0)
	_poly([Vector2(112, 58), Vector2(100, 86), Vector2(94, 112), Vector2(88, 132), Vector2(86, 143), Vector2(86, 150), Vector2(84, 162), Vector2(76, 182), Vector2(70, 198)], Color(0.4, 0.66, 0.74), 5.0)
	_rect_world(190, 210, 300, 24, Color(0.4, 0.66, 0.74))
	# roads
	for rd in MAP_ROADS:
		_poly(rd, Color(0.72, 0.64, 0.5), 5.0)
	# batas shortcut (dashed; grey when closed by high water)
	if show_batas_open:
		_poly(MAP_BATAS, Color(0.35, 0.55, 0.32), 3.0, true)
	else:
		_poly(MAP_BATAS, Color(0.62, 0.4, 0.36), 3.0, true)
	# landmark dots + labels
	var f := get_theme_default_font()
	var marks := [
		["LOC_HOME", "Rumah", 16.0], ["LOC_KEDAI", "Kedai", 16.0], ["LOC_TITI", "Titi", 16.0], ["LOC_PARIT", "Parit", 13.0],
		["LOC_SURAU", "Surau", 14.0], ["LOC_BENGKEL", "Bengkel", 14.0], ["LOC_TAKRAW", "Takraw", 13.0],
		["LOC_BENDANG", "Bendang", 15.0], ["LOC_RUBBER", "Getah", 15.0], ["LOC_FRUIT", "Dusun", 15.0], ["LOC_SAWIT", "Sawit", 15.0],
		["LOC_SUNGAI", "Sg. Bridge", 13.0], ["LOC_PEKAN", "Pekan", 16.0], ["LOC_ZALEHA_HOME", "Zaleha", 13.0], ["LOC_ANAK_SUNGAI", "Anak sg.", 13.0],
	]
	for mk in marks:
		var id: String = mk[0]
		var p: Vector3 = Data.LOCATIONS[id]["pos"]
		var mp := _to_map(p.x, p.z)
		var fs: int = int(mk[2])
		draw_circle(mp, 5.0, UK.TEAL_D)
		draw_circle(mp, 2.5, UK.CURRY_L)
		var tw := f.get_string_size(mk[1], HORIZONTAL_ALIGNMENT_LEFT, -1, fs).x
		var lp := mp + Vector2(8, 5)
		draw_string(f, lp + Vector2(1, 1), mk[1], HORIZONTAL_ALIGNMENT_LEFT, -1, fs, Color(1, 1, 1, 0.85))
		draw_string(f, lp, mk[1], HORIZONTAL_ALIGNMENT_LEFT, -1, fs, UK.INK)
	# vehicles
	if gs != null:
		for vkey in ["bike", "kapcai"]:
			var vp: Vector3 = gs.vehicle_pos(vkey)
			var m := _to_map(vp.x, vp.z)
			var col: Color = UK.TEAL_L if vkey == "bike" else UK.SAMBAL
			draw_rect(Rect2(m - Vector2(4, 4), Vector2(8, 8)), col, true)
			draw_rect(Rect2(m - Vector2(4, 4), Vector2(8, 8)), Color(0.1, 0.12, 0.12), false, 1.5)
	# NPC dots
	for nd in npc_dots:
		var np: Vector3 = nd["pos"]
		var m2 := _to_map(np.x, np.z)
		draw_circle(m2, 4.5, UK.CURRY)
		draw_arc(m2, 5.5, 0, TAU, 16, UK.INK, 1.5, true)
	# player arrow
	var pm := _to_map(player_pos.x, player_pos.z)
	var dir := Vector2(-sin(player_yaw), -cos(player_yaw))
	draw_circle(pm, 10.0, Color(1, 1, 1, 0.85))
	var tri := PackedVector2Array([pm + dir * 11.0, pm + dir.rotated(2.5) * 8.0, pm + dir.rotated(-2.5) * 8.0])
	draw_colored_polygon(tri, UK.SAMBAL)
	draw_arc(pm, 10.0, 0, TAU, 20, UK.INK, 2.0, true)
	# legend
	var lg := Rect2(8, size.y - 46, 330, 38)
	draw_rect(lg, Color(0.97, 0.95, 0.9, 0.86), true)
	draw_circle(Vector2(lg.position.x + 16, lg.position.y + 19), 7.0, Color(1, 1, 1, 0.9))
	draw_colored_polygon(PackedVector2Array([Vector2(lg.position.x + 16, lg.position.y + 9), Vector2(lg.position.x + 22, lg.position.y + 20), Vector2(lg.position.x + 10, lg.position.y + 20)]), UK.SAMBAL)
	draw_string(f, Vector2(lg.position.x + 30, lg.position.y + 24), "Mat", HORIZONTAL_ALIGNMENT_LEFT, -1, 14, UK.INK)
	draw_circle(Vector2(lg.position.x + 74, lg.position.y + 19), 5.0, UK.CURRY)
	draw_string(f, Vector2(lg.position.x + 84, lg.position.y + 24), "Orang kampung", HORIZONTAL_ALIGNMENT_LEFT, -1, 14, UK.INK)
	draw_line(Vector2(lg.position.x + 196, lg.position.y + 19), Vector2(lg.position.x + 232, lg.position.y + 19), Color(0.35, 0.55, 0.32), 3.0)
	draw_string(f, Vector2(lg.position.x + 238, lg.position.y + 24), "Batas (jln kaki)", HORIZONTAL_ALIGNMENT_LEFT, -1, 13, UK.INK)
