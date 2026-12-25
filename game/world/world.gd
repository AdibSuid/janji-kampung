extends Node3D
## Builds the whole kampung procedurally: terrain, roads, water, buildings, groves, paddy fields,
## pekan, rain and lighting, and keeps dynamic props in sync with GameState.

const MK = preload("res://game/world/mesh_kit.gd")
const Data = preload("res://game/core/game_data.gd")
const Rules = preload("res://game/core/kampung_rules.gd")
const Human = preload("res://game/world/human.gd")

# ---------------------------------------------------------------- layout data
const ROAD_MAIN := [Vector2(-160, -6), Vector2(-140, -1), Vector2(-128, 0), Vector2(-90, 1.5), Vector2(-50, 1), Vector2(12, 0), Vector2(60, 0.5), Vector2(112, 0), Vector2(158, 0)]
const ROAD_SOUTH := [Vector2(12, -2), Vector2(12, 50), Vector2(12, 98.4)]
const ROAD_TITI_SOUTH := [Vector2(12, 101.6), Vector2(12, 104), Vector2(24, 108), Vector2(48, 116), Vector2(68, 130), Vector2(74, 146.5), Vector2(96, 146.5), Vector2(110, 160), Vector2(128, 188), Vector2(128, 240)]
const ROAD_PEKAN := [Vector2(128, 240), Vector2(128, 300), Vector2(128, 352)]
const PATH_SURAU := [Vector2(12, 96), Vector2(-10, 96), Vector2(-28, 88), Vector2(-50, 76), Vector2(-68, 62), Vector2(-80, 48), Vector2(-96, 32), Vector2(-116, 14), Vector2(-126, 4)]
const PATH_BENDANG := [Vector2(12, 104), Vector2(18, 112), Vector2(18, 132), Vector2(10, 139.3), Vector2(-20, 140.2), Vector2(-44, 140.8), Vector2(-56, 143)]
const PATH_BATAS := [Vector2(2, 106), Vector2(-16, 120), Vector2(-30, 131), Vector2(-34, 135), Vector2(-34, 142)]
const PATH_TAKRAW := [Vector2(14, 104), Vector2(30, 105), Vector2(50, 106), Vector2(66, 106)]
const PATH_RUBBER := [Vector2(-128, 2), Vector2(-128, -20), Vector2(-128, -100), Vector2(-122, -112)]
const PATH_RUBBER_FRUIT := [Vector2(-122, -114), Vector2(-122, -128), Vector2(-80, -128), Vector2(-28, -128)]
const PATH_FRUIT_SAWIT := [Vector2(-28, -128), Vector2(30, -128), Vector2(70, -124), Vector2(92, -117)]
const STREAM := [Vector2(112, 58), Vector2(100, 86), Vector2(94, 112), Vector2(88, 132), Vector2(86, 143), Vector2(86, 150), Vector2(84, 162), Vector2(76, 182), Vector2(70, 198)]
const STREAM_HALF_W := 2.3

const PARIT_X0 := -86.0
const PARIT_X1 := 74.0
const PARIT_Z0 := 98.6
const PARIT_Z1 := 101.4
const PARIT_BRIDGE_X0 := 9.2
const PARIT_BRIDGE_X1 := 14.8
const TALI_X0 := -150.0
const TALI_X1 := -6.0
const TALI_Z0 := 136.3
const TALI_Z1 := 138.9
const BATAS_X0 := -37.0
const BATAS_X1 := -31.0
const SUNGAI_X0 := 30.0
const SUNGAI_X1 := 340.0
const SUNGAI_Z0 := 198.0
const SUNGAI_Z1 := 222.0
const SUNGAI_BRIDGE_X0 := 124.6
const SUNGAI_BRIDGE_X1 := 131.4
const STREAM_BRIDGE_Z0 := 144.0
const STREAM_BRIDGE_Z1 := 149.0

# ---------------------------------------------------------------- node refs
var lanterns: Array[OmniLight3D] = []
var env: WorldEnvironment
var env_res: Environment
var landscape := preload("res://game/world/landscape.gd").new()
var sun: DirectionalLight3D
var world_root: Node3D
var rain: CPUParticles3D
var water_meshes: Array = []
const StreetLife = preload("res://game/world/street_life.gd")
var street := StreetLife.new()
var economy := false
var puddles: Node3D
var field_meshes: Dictionary = {}       # field -> MultiMeshInstance3D
var field_stage_cache: Dictionary = {}
var fruit_clusters: Dictionary = {}     # tree id -> Node3D
var sawit_clusters: Node3D
var sawit_sacks: Array = []             # MeshInstance3D waiting sacks
var rubber_cups: Dictionary = {}        # tree id -> Node3D
var rubber_cuts: Dictionary = {}        # tree id -> MeshInstance3D
var rubber_markers: Dictionary = {}     # tree id -> Node3D
var kenduri_root: Node3D
var kenduri_chairs_ready: Node3D
var kenduri_chairs_stack: Node3D
var pasar_root: Node3D
var pickup_nodes: Dictionary = {}       # pickup id -> Node3D
var jentuai: Node3D
var harvest_root: Node3D
var harvest_field: String = ""
var batas_gate: StaticBody3D
var batas_bund: MeshInstance3D
var npcs: Dictionary = {}               # npc_id -> {node, slot, target, yaw, moving, visible}
var ripple_pool: Array = []
var ripple_live: Array = []
var effects_enabled: bool = true
var last_env_key: String = ""
var last_kenduri_key: String = ""
var last_pasar_key: String = ""
var water_mat: ShaderMaterial
var river_boat: Node3D
var time: float = 0.0
var scatter_check_cache: Array = []     # list of [kind, data...] for clearance
var plot_rects: Array = []              # Vector4 x0,z0,x1,z1 that scatter must avoid
var path_defs: Array = []

func _ready() -> void:
	_build_environment()
	world_root = Node3D.new()
	world_root.name = "World"
	add_child(world_root)
	landscape.root = world_root
	_build_ground_and_roads()
	_build_water()
	_build_home()
	_build_kedai_and_warung()
	_build_bengkel()
	_build_surau_and_zaleha()
	_build_takraw_and_padang()
	_build_bendang()
	_build_groves()
	_build_pekan()
	street.build(world_root,pasar_root,kenduri_root)
	_build_poles_and_borders()
	landscape.populate(self)
	for pos: Vector3 in [Vector3(-130,2.8,-3.8),Vector3(12,2.52,-1.65),Vector3(27,2.4,5.4),Vector3(111,2.8,-2),Vector3(128,3.9,295),Vector3(128,3.4,323)]:
		var glow := OmniLight3D.new()
		glow.position = pos
		glow.light_color = Color("ffb55b")
		glow.omni_range = 9.5
		glow.light_energy = 5.1
		glow.distance_fade_enabled = true
		glow.distance_fade_begin = 32.
		glow.visible = false
		lanterns.append(glow)
		add_child(glow)
	_build_water_anim()
	_build_effects()
	_build_npcs()
	_build_ripples()

# ================================================================ environment
func _build_environment() -> void:
	env_res = Environment.new()
	var sky := Sky.new()
	sky.sky_material = landscape.sky
	sky.radiance_size = Sky.RADIANCE_SIZE_32
	env_res.background_mode = Environment.BG_SKY
	env_res.sky = sky
	env_res.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	env_res.ambient_light_color = Color(0.74, 0.78, 0.84)
	env_res.ambient_light_energy = 0.5
	env_res.ambient_light_sky_contribution = 0.0
	env_res.tonemap_mode = Environment.TONE_MAPPER_LINEAR
	env_res.tonemap_exposure = 1.0
	env_res.fog_enabled = true
	env_res.fog_light_color = Color(0.72, 0.78, 0.78)
	env_res.fog_density = 0.0012
	env_res.fog_sky_affect = 0.06
	env_res.glow_enabled = false
	env_res.adjustment_enabled = true
	env_res.adjustment_saturation = 1.12
	env_res.adjustment_contrast = 1.06
	env = WorldEnvironment.new()
	env.environment = env_res
	add_child(env)
	sun = DirectionalLight3D.new()
	sun.rotation_degrees = Vector3(-52, 42, 0)
	sun.light_energy = 1.0
	sun.shadow_enabled = true
	sun.directional_shadow_mode = DirectionalLight3D.SHADOW_PARALLEL_2_SPLITS
	sun.directional_shadow_max_distance = 42.0
	sun.directional_shadow_blend_splits = true
	sun.shadow_bias = 0.06
	sun.shadow_normal_bias = 0.67
	sun.light_color = Color(1.0, 0.95, 0.86)
	add_child(sun)

func _polyline_dist(x: float, z: float, pts: Array) -> float:
	var best := 1e9
	var p := Vector2(x, z)
	for i in range(pts.size() - 1):
		var a: Vector2 = pts[i]
		var b: Vector2 = pts[i + 1]
		var ab := b - a
		var t := clampf((p - a).dot(ab) / maxf(ab.length_squared(), 0.0001), 0.0, 1.0)
		var d := p.distance_to(a + ab * t)
		if d < best:
			best = d
	return best

func on_dirt(p: Vector3) -> bool:
	if p.z > -5.0:
		return false
	for path: Array in [PATH_RUBBER, PATH_RUBBER_FRUIT, PATH_FRUIT_SAWIT]:
		if _polyline_dist(p.x, p.z, path) < 1.65:
			return true
	return false

func _polyline_to_v3(pts: Array, y: float) -> Array:
	var out: Array = []
	for p in pts:
		out.append(Vector3(p.x, y, p.y))
	return out

func _rect_clear(x: float, z: float, margin: float) -> bool:
	for r in plot_rects:
		var rr: Vector4 = r
		if x > rr.x - margin and x < rr.z + margin and z > rr.y - margin and z < rr.w + margin:
			return false
	return true

func _scatter_clear(x: float, z: float, radius: float = 1.6) -> bool:
	if not _rect_clear(x, z, radius):
		return false
	for pd in path_defs:
		var pts: Array = pd[0]
		var half_w: float = pd[1]
		if _polyline_dist(x, z, pts) < half_w + radius:
			return false
	# water channels
	if x > PARIT_X0 - 3 and x < PARIT_X1 + 3 and z > PARIT_Z0 - 2.5 and z < PARIT_Z1 + 2.5:
		return false
	if x > TALI_X0 - 3 and x < TALI_X1 + 3 and z > TALI_Z0 - 2.5 and z < TALI_Z1 + 2.5:
		return false
	if z > SUNGAI_Z0 - 5 and z < SUNGAI_Z1 + 5 and x > SUNGAI_X0 - 5:
		return false
	if _polyline_dist(x, z, STREAM) < STREAM_HALF_W + 2.5:
		return false
	return true

# ================================================================ ground and roads
func _build_ground_and_roads() -> void:
	path_defs = [
		[ROAD_MAIN, 2.7], [ROAD_SOUTH, 2.5], [ROAD_TITI_SOUTH, 2.4], [ROAD_PEKAN, 4.6],
		[PATH_SURAU, 1.4], [PATH_BENDANG, 1.5], [PATH_BATAS, 1.0], [PATH_TAKRAW, 1.4],
		[PATH_RUBBER, 1.6], [PATH_RUBBER_FRUIT, 1.5], [PATH_FRUIT_SAWIT, 1.4],
	]
	plot_rects = []
	# Ground: big grass plane with a few tonal zones merged into one mesh.
	var g := MK.MB.new()
	var grass := MK.col(0x5f8f43)
	var grass_dark := MK.col(0x517f3c)
	var grass_light := MK.col(0x6f9a48)
	var earth := MK.col(0x8f7a58)
	# base plate
	g.plane(Vector3(0, -0.04, 95), Vector2(360, 560), grass)
	# Home yard earth
	g.plane(Vector3(-132, 0.012, -5), Vector2(30, 22), earth)
	# Kedai/warung centre yard
	g.plane(Vector3(20, 0.012, 0), Vector2(44, 22), MK.col(0xa8977c))
	g.plane(Vector3(27, 0.02, 6), Vector2(18, 9), MK.col(0xb6a688))
	# Bengkel yard
	g.plane(Vector3(112, 0.012, -5), Vector2(26, 20), MK.col(0x9a9a92))
	# Surau yard
	g.plane(Vector3(-82, 0.012, 41), Vector2(26, 22), MK.col(0xb0aa94))
	# Zaleha yard
	g.plane(Vector3(-50, 0.012, 63), Vector2(18, 16), earth)
	# Bendang farm lane & Suri yard
	g.plane(Vector3(-84, 0.022, 141.2), Vector2(110, 5.5), MK.col(0xa79070))
	g.plane(Vector3(-137, 0.012, 179), Vector2(20, 16), earth)
	# Takraw court area handled in _build_takraw
	# Pekan ground
	g.plane(Vector3(128, 0.012, 296), Vector2(46, 116), MK.col(0xa9a596))
	g.commit(world_root, "Ground",landscape.ground,false)

	# Roads
	var r := MK.MB.new()
	var dirt := MK.col(0xa58462)
	var dirt_alt := MK.col(0xab9070)
	var dirt_dark := MK.col(0xa78662)
	var pekan_tar := MK.col(0x6e6e6c)
	r.ribbon(_polyline_to_v3(ROAD_MAIN, 0.03), 5.0, dirt, 0.03, dirt_alt)
	r.ribbon(_polyline_to_v3(ROAD_SOUTH, 0.03), 4.6, dirt_dark, 0.03, dirt_alt)
	r.ribbon(_polyline_to_v3(ROAD_TITI_SOUTH, 0.03), 4.6, dirt_dark, 0.03, dirt_alt)
	r.ribbon(_polyline_to_v3(ROAD_PEKAN, 0.035), 8.6, pekan_tar, 0.035, MK.col(0x676765))
	r.ribbon(_polyline_to_v3(PATH_SURAU, 0.03), 2.5, MK.col(0xbfa987), 0.03, MK.col(0xb49e7c))
	r.ribbon(_polyline_to_v3(PATH_BENDANG, 0.03), 2.5, MK.col(0xa8906e), 0.03, MK.col(0x9e8766))
	r.ribbon(_polyline_to_v3(PATH_BATAS, 0.03), 1.5, MK.col(0x7f8f52), 0.03, MK.col(0x6f8a4a))
	r.ribbon(_polyline_to_v3(PATH_TAKRAW, 0.03), 2.4, MK.col(0xb59a78), 0.03, MK.col(0xab9070))
	r.ribbon(_polyline_to_v3(PATH_RUBBER, 0.03), 3.0, MK.col(0xa48c6c), 0.03, MK.col(0x9a8262))
	r.ribbon(_polyline_to_v3(PATH_RUBBER_FRUIT, 0.03), 2.6, MK.col(0xa48c6c), 0.03, MK.col(0x9a8262))
	r.ribbon(_polyline_to_v3(PATH_FRUIT_SAWIT, 0.03), 2.4, MK.col(0x9f8767), 0.03, MK.col(0x958060))
	# pekan lane markings
	for i in range(14):
		var z := 244.0 + i * 7.5
		if z > 296 and z < 344:
			continue
		r.plane(Vector3(128, 0.05, z), Vector2(0.18, 2.6), MK.col(0xe7dfc2))
	# pekan five-foot walkway strips
	r.plane(Vector3(118.5, 0.045, 296), Vector2(4.0, 112), MK.col(0xbdb7a5))
	r.plane(Vector3(137.5, 0.045, 296), Vector2(4.0, 112), MK.col(0xbdb7a5))
	r.commit(world_root, "Roads",landscape.road,false)

	# Static ground collision: flat plane covering the map.
	MK.collider(world_root, Vector3(0, -1.0, 95), Vector3(900, 2.0, 900), 0.0, "GroundCol")

# ================================================================ water
func _make_water_material() -> ShaderMaterial:
	if water_mat != null:
		return water_mat
	var sh := Shader.new()
	sh.code = """
shader_type spatial;
render_mode cull_disabled, specular_schlick_ggx;
uniform vec4 shallow : source_color = vec4(0.40, 0.66, 0.62, 1.0);
uniform vec4 deep : source_color = vec4(0.16, 0.40, 0.44, 1.0);
uniform vec4 foam : source_color = vec4(0.86, 0.94, 0.90, 1.0);
uniform vec4 muddy : source_color = vec4(0.52, 0.55, 0.38, 1.0);
uniform float high = 0.0;
uniform sampler2D waves : repeat_enable, filter_linear_mipmap;
varying vec3 wpos;
void vertex() {
	wpos = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	VERTEX.y += sin(TIME * 1.7 + wpos.x * 1.3 + wpos.z * 1.9) * 0.012;
}
void fragment() {
	vec2 flow=wpos.xz*vec2(.034,.13);
	float wave=texture(waves,flow+TIME*vec2(.013,.032)).r;
	float fine=texture(waves,flow.yx*1.6-TIME*.016).r;
	float glint=smoothstep(.71,.78,wave*.6+fine*.4);
	vec3 base=mix(deep.rgb,shallow.rgb,wave*.58+fine*.26);
	base=mix(base,muddy.rgb,high*.48);
	ALBEDO=mix(base,foam.rgb,glint*.57);
	NORMAL=normalize(NORMAL+vec3((wave-.5)*.14,0.,(fine-.5)*.12));
	ROUGHNESS = 0.16;
	METALLIC = 0.05;
	SPECULAR = 0.65;
}
"""
	water_mat = ShaderMaterial.new()
	water_mat.shader = sh
	water_mat.set_shader_parameter("waves",landscape.sky.get_shader_parameter("vapour"))
	return water_mat

func _water_quad(mesh_name: String, center: Vector3, size: Vector2, y: float) -> MeshInstance3D:
	var q := PlaneMesh.new()
	q.size = size
	q.subdivide_width = 4
	q.subdivide_depth = 2
	var mi := MeshInstance3D.new()
	mi.name = mesh_name
	mi.mesh = q
	mi.material_override = _make_water_material()
	mi.position = Vector3(center.x, y, center.z)
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	world_root.add_child(mi)
	water_meshes.append(mi)
	return mi

func _build_water() -> void:
	var w := MK.MB.new()
	var kerb := MK.col(0xb3aea0)
	var kerb_dark := MK.col(0x8f8b80)
	var bed := MK.col(0x3c4a44)
	var mud := MK.col(0x6b6146)
	var sand := MK.col(0xc2b280)
	var earth := MK.col(0x7a6a4e)
	var plank := MK.col(0x9a7a52)
	var plank_d := MK.col(0x836743)
	var rail := MK.col(0x6e5438)

	# --- Parit (roadside drain beside the titi)
	var px0 := PARIT_X0
	var px1 := PARIT_BRIDGE_X0
	var px2 := PARIT_BRIDGE_X1
	var px3 := PARIT_X1
	for seg in [[px0, px1], [px2, px3]]:
		var a: float = seg[0]
		var b: float = seg[1]
		var cx := (a + b) * 0.5
		var ln := b - a
		w.box(Vector3(cx, 0.13, PARIT_Z0 + 0.14), Vector3(ln, 0.26, 0.30), kerb, 0.0, MK.shade(kerb, 0.1))
		w.box(Vector3(cx, 0.13, PARIT_Z1 - 0.14), Vector3(ln, 0.26, 0.30), kerb, 0.0, MK.shade(kerb, 0.1))
		w.plane(Vector3(cx, 0.012, 100.0), Vector2(ln, PARIT_Z1 - PARIT_Z0 - 0.5), bed)
	# end caps
	w.box(Vector3(px0 - 0.15, 0.13, 100), Vector3(0.3, 0.26, PARIT_Z1 - PARIT_Z0), kerb_dark)
	w.box(Vector3(px3 + 0.15, 0.13, 100), Vector3(0.3, 0.26, PARIT_Z1 - PARIT_Z0), kerb_dark)
	# titi bridge (planks + railings)
	w.box(Vector3(12, 0.065, 100), Vector3(5.8, 0.07, 3.5), plank)
	for i in range(9):
		w.box(Vector3(9.6 + i * 0.6, 0.012, 100), Vector3(0.07, 0.03, 3.5), plank_d)
		w.box(Vector3(12, 0.102, 98.55 + i * 0.36), Vector3(5.6, 0.012, 0.05), plank_d)
	for sx in [9.25, 14.75]:
		for sz in [98.45, 100.0, 101.55]:
			w.box(Vector3(sx, 0.48, sz), Vector3(0.16, 0.88, 0.16), rail)
		w.box(Vector3(sx, 0.9, 100.0), Vector3(0.14, 0.12, 3.4), rail)
		w.box(Vector3(sx, 0.52, 100.0), Vector3(0.08, 0.08, 3.2), plank)
	# parit end rail near takraw side
	# parit colliders (water rects, leaving the bridge open)
	MK.collider(world_root, Vector3((px0 + px1) * 0.5, 0.6, 100.0), Vector3(px1 - px0, 1.2, 3.0), 0.0, "ParitColA")
	MK.collider(world_root, Vector3((px2 + px3) * 0.5, 0.6, 100.0), Vector3(px3 - px2, 1.2, 3.0), 0.0, "ParitColB")

	# --- Tali air (irrigation channel beside the bendang)
	for seg in [[TALI_X0, BATAS_X0], [BATAS_X1, TALI_X1]]:
		var a2: float = seg[0]
		var b2: float = seg[1]
		var cx2 := (a2 + b2) * 0.5
		var ln2 := b2 - a2
		w.box(Vector3(cx2, 0.13, TALI_Z0 + 0.13), Vector3(ln2, 0.26, 0.28), MK.col(0xa8a290), 0.0, MK.shade(kerb, 0.06))
		w.box(Vector3(cx2, 0.13, TALI_Z1 - 0.13), Vector3(ln2, 0.26, 0.28), MK.col(0xa8a290), 0.0, MK.shade(kerb, 0.06))
		w.plane(Vector3(cx2, 0.012, 137.6), Vector2(ln2, TALI_Z1 - TALI_Z0 - 0.5), mud)
	w.box(Vector3(TALI_X0 - 0.15, 0.13, 137.6), Vector3(0.3, 0.26, TALI_Z1 - TALI_Z0), kerb_dark)
	w.box(Vector3(TALI_X1 + 0.15, 0.13, 137.6), Vector3(0.3, 0.26, TALI_Z1 - TALI_Z0), kerb_dark)
	# earth bund at the batas crossing (submerged in high water)
	var bund := MK.MB.new()
	bund.box(Vector3(-34, 0.075, 137.6), Vector3(5.6, 0.15, TALI_Z1 - TALI_Z0 + 0.2), earth, 0.0, MK.col(0x8b7a58))
	bund.box(Vector3(-34, 0.12, 137.6), Vector3(1.4, 0.1, TALI_Z1 - TALI_Z0 - 0.4), MK.col(0x8a7c5c))
	batas_bund = bund.commit(world_root, "BatasBund")
	MK.collider(world_root, Vector3((TALI_X0 + BATAS_X0) * 0.5, 0.6, 137.6), Vector3(BATAS_X0 - TALI_X0, 1.2, 3.2), 0.0, "TaliColA")
	MK.collider(world_root, Vector3((BATAS_X1 + TALI_X1) * 0.5, 0.6, 137.6), Vector3(TALI_X1 - BATAS_X1, 1.2, 3.2), 0.0, "TaliColB")
	batas_gate = MK.collider(world_root, Vector3(-34, 0.6, 137.6), Vector3(6.4, 1.2, 3.2), 0.0, "BatasGate")
	# gate posts
	w.box(Vector3(-37.3, 0.55, 136.2), Vector3(0.14, 1.1, 0.14), rail)
	w.box(Vector3(-37.3, 0.55, 139.0), Vector3(0.14, 1.1, 0.14), rail)
	w.box(Vector3(-30.7, 0.55, 136.2), Vector3(0.14, 1.1, 0.14), rail)
	w.box(Vector3(-30.7, 0.55, 139.0), Vector3(0.14, 1.1, 0.14), rail)

	# --- Anak sungai (natural stream crossed by the south road)
	w.ribbon(_polyline_to_v3(STREAM, 0.03), 7.8, MK.col(0x6f6a4c), 0.03)
	for i in range(STREAM.size() - 1):
		var a3: Vector2 = STREAM[i]
		var b3: Vector2 = STREAM[i + 1]
		var p0 := Vector2(a3.x, a3.y)
		var p1 := Vector2(b3.x, b3.y)
		var dir := p1 - p0
		var ln3 := dir.length()
		var yaw := atan2(dir.x, dir.y)
		var mid := (p0 + p1) * 0.5
		if i == 5:
			# segment under the small bridge: the stream stays open there for crossing
			continue
		MK.collider(world_root, Vector3(mid.x, 0.6, mid.y), Vector3(4.8, 1.2, ln3 + 0.6), yaw, "AnakSungaiCol")
	# small bridge at (86, 146.5)
	w.box(Vector3(86, 0.065, 146.5), Vector3(7.8, 0.07, 5.6), plank)
	for i in range(11):
		w.box(Vector3(82.6 + i * 0.66, 0.015, 146.5), Vector3(0.07, 0.03, 5.6), plank_d)
	for sx2 in [82.35, 89.65]:
		for sz2 in [143.85, 146.5, 149.15]:
			w.box(Vector3(sx2, 0.48, sz2), Vector3(0.15, 0.88, 0.15), rail)
		w.box(Vector3(sx2, 0.88, 146.5), Vector3(0.12, 0.1, 5.5), rail)

	# --- Sungai (river with the big bridge)
	w.plane(Vector3(190, 0.03, 196.2), Vector2(330, 4.0), sand)
	w.plane(Vector3(190, 0.03, 223.8), Vector2(330, 4.0), sand)
	MK.collider(world_root, Vector3((SUNGAI_X0 + SUNGAI_BRIDGE_X0) * 0.5, 0.6, 210.0), Vector3(SUNGAI_BRIDGE_X0 - SUNGAI_X0, 1.2, SUNGAI_Z1 - SUNGAI_Z0), 0.0, "SgColA")
	MK.collider(world_root, Vector3((SUNGAI_BRIDGE_X1 + SUNGAI_X1) * 0.5, 0.6, 210.0), Vector3(SUNGAI_X1 - SUNGAI_BRIDGE_X1, 1.2, SUNGAI_Z1 - SUNGAI_Z0), 0.0, "SgColB")
	w.box(Vector3(128, 0.06, 209.5), Vector3(6.8, 0.09, 35.0), plank)
	for i in range(46):
		w.box(Vector3(124.8 + (i % 10) * 0.7, 0.01, 192.4 + i * 0.76), Vector3(0.07, 0.03, 34.8) if i % 10 == 0 else Vector3(0.03, 0.02, 34.8), plank_d)
	for i in range(10):
		w.box(Vector3(128, 0.108, 193.0 + i * 3.7), Vector3(6.6, 0.015, 0.08), plank_d)
	for sx3 in [124.85, 131.15]:
		for i in range(9):
			w.box(Vector3(sx3, 0.5, 192.8 + i * 4.2), Vector3(0.18, 0.95, 0.18), rail)
		w.box(Vector3(sx3, 0.92, 209.5), Vector3(0.14, 0.12, 34.4), rail)
		w.box(Vector3(sx3, 0.5, 209.5), Vector3(0.08, 0.08, 34.2), MK.col(0x9a8a6c))
	w.commit(world_root, "WaterWorks")

	# water surfaces (separate meshes so the level can rise with high water)
	_water_quad("ParitWater", Vector3((PARIT_X0 + PARIT_X1) * 0.5, 0, 100.0), Vector2(PARIT_X1 - PARIT_X0, PARIT_Z1 - PARIT_Z0 - 0.5), 0.03)
	_water_quad("TaliAirWater", Vector3((TALI_X0 + TALI_X1) * 0.5, 0, 137.6), Vector2(TALI_X1 - TALI_X0, TALI_Z1 - TALI_Z0 - 0.5), 0.03)
	# stream water: ribbon mesh
	var sw := MK.MB.new()
	sw.ribbon(_polyline_to_v3(STREAM, 0.0), STREAM_HALF_W * 2.0, Color(1, 1, 1), 0.0)
	var sw_mi := sw.commit(world_root, "AnakSungaiWater", _make_water_material(), false)
	sw_mi.position.y = 0.03
	water_meshes.append(sw_mi)
	_water_quad("SungaiWater", Vector3((SUNGAI_X0 + SUNGAI_X1) * 0.5, 0, 210.0), Vector2(SUNGAI_X1 - SUNGAI_X0, SUNGAI_Z1 - SUNGAI_Z0), 0.03)

func _build_water_anim() -> void:
	# A small perahu drifting on the sungai as gentle motion.
	river_boat = Node3D.new()
	river_boat.name = "Perahu"
	var b := MK.MB.new()
	b.box(Vector3(0, 0.12, 0), Vector3(1.3, 0.35, 3.4), MK.col(0x8a5a34))
	b.box(Vector3(0, 0.30, -0.3), Vector3(1.0, 0.12, 1.2), MK.col(0x6f9a8a))
	b.box(Vector3(0, 0.62, 1.0), Vector3(0.08, 1.3, 0.08), MK.col(0x5a4630))
	b.gable(Vector3(0.35, 0.75, 0.35), Vector3(1.2, 0.25, 1.3), MK.col(0xd9c08a), PI * 0.5)
	b.commit(river_boat, "BoatMesh")
	river_boat.position = Vector3(170, 0.12, 206)
	world_root.add_child(river_boat)

# ================================================================ building helpers
func _window(mb: MK.MB, center: Vector3, w: float, h: float, facing: String, frame_col: Color, glass: Color) -> void:
	# facing: "N" (-Z), "S" (+Z), "E" (+X), "W" (-X)
	if facing == "N" or facing == "S":
		var zoff := -0.045 if facing == "N" else 0.045
		mb.box(center + Vector3(0, 0, zoff), Vector3(w + 0.16, h + 0.16, 0.06), frame_col)
		mb.box(center + Vector3(0, 0, zoff * 1.6), Vector3(w, h, 0.05), glass)
		mb.box(center + Vector3(0, 0, zoff * 2.1), Vector3(0.06, h, 0.05), frame_col)
		mb.box(center + Vector3(0, 0, zoff * 2.1), Vector3(w, 0.06, 0.05), frame_col)
	else:
		var xoff := -0.045 if facing == "W" else 0.045
		mb.box(center + Vector3(xoff, 0, 0), Vector3(0.06, h + 0.16, w + 0.16), frame_col)
		mb.box(center + Vector3(xoff * 1.6, 0, 0), Vector3(0.05, h, w), glass)
		mb.box(center + Vector3(xoff * 2.1, 0, 0), Vector3(0.05, h, 0.06), frame_col)
		mb.box(center + Vector3(xoff * 2.1, 0, 0), Vector3(0.05, 0.06, w), frame_col)

func _sign(text: String, pos: Vector3, rot_y: float = 0.0, size: int = 56, color: Color = Color(0.98, 0.95, 0.86), pixel: float = 0.0075) -> Label3D:
	return MK.label(world_root, text, pos, rot_y, size, color, pixel, 12)

# ================================================================ home
func _build_home() -> void:
	plot_rects.append(Vector4(-150, -22, -118, 8))
	var mb := MK.MB.new()
	landscape.house(Vector3(-131.2,0,-10.2),-.07,0,1.14)
	landscape.house(Vector3(-153,0,10.8),PI+.19,1)
	# Batik and towels drying between the rain barrel and the banana clump.
	var wood := MK.col(0x6e4831)
	for x in [-121.8,-117.2]:
		mb.beam(Vector3(x,0,-8), Vector3(x,2.23,-8), .073,wood)
	mb.beam(Vector3(-121.8,2.11,-8),Vector3(-117.2,2.11,-8),.014,wood)
	for j in 5:
		var p := Vector3(-121.5+.81*j,2.11,-8)
		var tint := MK.col([0xda8147,0x4f9895,0xf4dfbf,0x8a4046,0x4f718d][j])
		for k in 5:
			var a := p+Vector3(k*.137,0,sin(k*2.1)*.045)
			var b := p+Vector3((k+1)*.137,0,sin((k+1)*2.1)*.045)
			var down := Vector3(0,-1.05+j*.08,.16)
			mb.quad(a,b,b+down,a+down,tint)
			mb.quad(a+down*.82+Vector3.BACK*.01,b+down*.82+Vector3.BACK*.01,b+down*.9+Vector3.BACK*.01,a+down*.9+Vector3.BACK*.01,MK.col(0xfde4b2))
	for x in [-135.3,-127.5,-126.8]:
		mb.cyl(Vector3(x,0,-3.4),.21,.33,.48,11,MK.col(0xb45532))
		for j in 9:
			var p := Vector3(x,.42,-3.4)
			var d := Vector3(cos(j*2.4),0,sin(j*2.4))
			var side := d.cross(Vector3.UP)*.12
			var mid := p+d*.26+Vector3.UP*.45
			mb.quad(p,mid-side,mid+d*.3+Vector3.UP*.19,mid+side,MK.col(0x60913c))
			if j%2==0: mb.sphere(mid+Vector3.UP*.19,.084,5,3,MK.col(0xd75234))
	mb.commit(world_root,"HalamanTimah")

# ================================================================ kedai and warung
func _build_kedai_and_warung() -> void:
	plot_rects.append(Vector4(-2, -18, 38, 14))
	var mb := MK.MB.new()
	var wall := MK.col(0xefe3c8)
	var trim := MK.col(0x2f7d74)
	var roof := MK.col(0x7f95a3)
	var roof_d := MK.col(0x6a7f8c)
	var wood := MK.col(0x7a5a3c)
	var cx := 12.0
	var cz := -9.0
	var w := 18.0
	var d := 10.4
	# floor slab
	mb.box(Vector3(cx, 0.1, cz), Vector3(w + 0.8, 0.2, d + 0.8), MK.col(0xb9b3a3))
	# walls
	mb.box(Vector3(cx, 1.65, cz), Vector3(w, 3.0, d), wall, 0.0, MK.shade(wall, 0.04))
	mb.box(Vector3(cx, 0.65, cz), Vector3(w + 0.06, 0.8, d + 0.06), MK.col(0xd8c8a8))
	# gable roof (zinc grey-blue), ridge along X
	mb.gable(Vector3(cx, 3.15, cz), Vector3(w + 1.6, 2.0, d + 1.8), roof, 0.0, wall, 0.1)
	mb.box(Vector3(cx, 5.12, cz), Vector3(w + 1.8, 0.14, 0.26), roof_d)
	# front face at z = -3.8; open shop counter + awning
	var fz := cz + d * 0.5
	# door + windows
	mb.box(Vector3(5.2, 1.35, fz + 0.04), Vector3(1.2, 2.3, 0.1), trim)
	mb.box(Vector3(5.2, 1.3, fz + 0.08), Vector3(1.0, 2.0, 0.08), MK.col(0x415f5c))
	for wx in [7.5, 18.8]:
		_window(mb, Vector3(wx, 1.75, fz + 0.03), 1.9, 1.3, "S", trim, MK.col(0x4c6f74))
	# shop open counter (front right) with shelves and goods visible
	mb.box(Vector3(13.2, 0.62, fz + 0.75), Vector3(7.6, 1.05, 0.85), MK.col(0x9a7a52), 0.0, MK.col(0xb08c60))
	mb.box(Vector3(13.2, 1.2, fz + 0.75), Vector3(7.9, 0.1, 1.0), wood)
	var goods := [MK.col(0xb83a2e), MK.col(0xe0a526), MK.col(0x3e8e86), MK.col(0xd9c08a), MK.col(0x54769a)]
	mb.box(Vector3(13.2,1.73,fz+.1),Vector3(7.8,2.45,.15),MK.col(0x382d26))
	for shelf in 3:
		var y := 1.21+shelf*.48
		mb.box(Vector3(13.2,y,fz+.32),Vector3(7.78,.066,.45),wood)
		for i in 29:
			var p := Vector3(9.68+.25*i,y+.034,fz+.32)
			var c: Color = goods[(i/3+shelf*2)%5]
			mb.cyl(p,.104,.1,.32,7,c)
			mb.cyl(p+Vector3.UP*.12,.108,.108,.072,7,MK.col(0xffedc2))
	for j in 4:
		for i in 6:
			var p := Vector3(7.85+j*2.93+i*.153,2.87,fz+2.1)
			mb.beam(p,p-Vector3.UP*.8,.012,wood)
			for k in 3:
				var a := p-Vector3.UP*(k*.233)
				mb.quad(a,a+Vector3.RIGHT*.14,a+Vector3(.14,-.21,.04),a+Vector3(0,-.21,.04),goods[(i/2+j)%5])
	for i in 34:
		var x := 2.8+i*.54
		var p := Vector3(x,2.8,-.82)
		var c: Color = MK.col(0xf7ce8d) if i%2==0 else MK.col(0x9f3830)
		mb.quad(p+Vector3(0,.45,-1.24),p+Vector3(.545,.45,-1.24),p+Vector3(.545,0,0),p,c)
		mb.quad(p,p+Vector3(.545,0,0),p+Vector3(.49,-.18,0),p+Vector3(.05,-.18,0),c)
		mb.tri(p+Vector3(.05,-.18,0),p+Vector3(.49,-.18,0),p+Vector3(.27,-.24,0),c)
	# awning roof in front (corrugated, teal edge) from z=fz to fz+2.6
	mb.box(Vector3(cx, 2.95, fz + 1.35), Vector3(w + 0.4, 0.1, 2.9), roof_d, 0.0, MK.col(0x8fa5b3))
	mb.box(Vector3(cx, 2.88, fz + 2.8), Vector3(w + 0.6, 0.22, 0.14), trim)
	for px in [-8.76,-4.7, 5.45,8.76]:
		mb.box(Vector3(cx + px, 1.44, fz + 2.65), Vector3(0.14, 2.88, 0.14), trim)
	# bench in front
	mb.box(Vector3(21.4, 0.42, fz + 1.9), Vector3(1.8, 0.1, 0.45), wood)
	mb.box(Vector3(20.8, 0.2, fz + 1.9), Vector3(0.12, 0.4, 0.42), wood)
	mb.box(Vector3(22.0, 0.2, fz + 1.9), Vector3(0.12, 0.4, 0.42), wood)
	# crates by the door
	mb.box(Vector3(21.6, 0.3, fz + 0.6), Vector3(1.1, 0.6, 0.9), MK.col(0xa48a5e))
	mb.box(Vector3(21.6, 0.66, fz + 0.6), Vector3(1.0, 0.14, 0.8), MK.col(0x7fa657))
	mb.box(Vector3(22.9, 0.3, fz + 0.5), Vector3(1.0, 0.6, 0.9), MK.col(0x9a7a52))
	# drinks fridge (blue) by the door
	mb.box(Vector3(3.9, 0.95, fz + 0.5), Vector3(0.9, 1.7, 0.75), MK.col(0x3f7fa8), 0.0, MK.col(0x5b9cc4))
	# roof sign board
	mb.box(Vector3(cx, 3.55, fz + 1.6), Vector3(8.6, 0.95, 0.14), MK.col(0xb83a2e))
	mb.commit(world_root, "Kedai")
	MK.collider(world_root, Vector3(cx, 1.8, cz), Vector3(w + 0.5, 3.4, d + 0.5), 0.0, "KedaiCol")
	MK.collider(world_root, Vector3(13.2, 0.7, fz + 0.75), Vector3(7.8, 1.3, 1.0), 0.0, "KedaiCounterCol")
	_sign("KEDAI RUNCIT  •  PAK DIN", Vector3(cx, 3.55, fz + 1.7), 0.0, 64, Color(0.99, 0.95, 0.82), 0.0085)


	# --- Warung (open stall south of the lane)
	var wb := MK.MB.new()
	var wy := 0.0
	var wcx := 27.0
	var wcz := 6.2
	# slab
	wb.box(Vector3(wcx, 0.06, wcz + 0.4), Vector3(11.0, 0.12, 7.4), MK.col(0xb9b3a3))
	# counter
	wb.box(Vector3(wcx, 0.52, 4.9), Vector3(9.0, 1.0, 1.0), MK.col(0x8f6e48), 0.0, MK.col(0xa98558))
	wb.box(Vector3(wcx, 1.06, 4.9), Vector3(9.4, 0.1, 1.2), wood)
	# pots, kettle, stacked cups on the counter
	wb.cyl(Vector3(24.0, 1.11, 4.9), 0.36, 0.3, 0.34, 8, MK.col(0x4a4a4a), 0.0, true, MK.col(0x6a6a6a))
	MK.model(world_root,"teko",Vector3(24.94,1.11,4.92))
	MK.model(world_root,"teko",Vector3(28.45,1.11,4.84)).rotation.y = PI*.86
	wb.cyl(Vector3(30.0, 1.11, 4.9), 0.22, 0.2, 0.25, 8, MK.col(0xb83a2e))
	for i in range(3):
		wb.cyl(Vector3(27.5 + i * 0.34, 1.11, 4.9), 0.11, 0.13, 0.16, 7, MK.col(0xf6edd9))
	# jars (kuih) with glass cloche
	wb.cyl(Vector3(28.9, 1.11, 4.9), 0.26, 0.2, 0.32, 8, MK.col(0xe0a526))
	# posts + roof
	for px in [-4.6, 0.0, 4.6]:
		wb.box(Vector3(wcx + px, 1.5, 4.2), Vector3(0.16, 3.0, 0.16), MK.col(0x6e5438))
		wb.box(Vector3(wcx + px, 1.5, 9.6), Vector3(0.16, 3.0, 0.16), MK.col(0x6e5438))
	wb.gable(Vector3(wcx, 2.95, 7.0), Vector3(11.4, 1.25, 6.9), MK.col(0xb83a2e), 0.0, MK.col(0xd9c08a), 0.1)
	wb.box(Vector3(wcx, 2.96, 3.5), Vector3(11.6, 0.5, 0.1), MK.col(0xe0a526))
	# tables and benches under the stall
	for x in [wcx-2.88,wcx+2.88]:
		MK.model(world_root,"meja",Vector3(x,.12,8.12))
		MK.collider(world_root,Vector3(x,.52,8.12),Vector3(2.24,.84,1.91),0.,"Meja")
	for j in 28:
		var x := wcx-5.55+j*.405
		wb.tri(Vector3(x,2.76,3.47),Vector3(x+.4,2.76,3.47),Vector3(x+.2,2.49,3.471),MK.col(0xffedbe if j%2 else 0x147877))
	for x in [wcx-3.64,wcx+3.64]:
		wb.beam(Vector3(x,3.42,6.17),Vector3(x,2.5,6.17),.018,MK.col(0x543425))
		wb.cyl(Vector3(x,2.36,6.17),.273,.068,.139,12,MK.col(0x146965))
		wb.sphere(Vector3(x,2.336,6.17),.08,7,5,MK.col(0xffdb95))
	# Keep the camera below the fascia on the customer side.
	MK.collider(world_root,Vector3(wcx,2.39,3.78),Vector3(10.6,1.04,.13),0.,"WarungFascia").collision_layer=16
	wb.commit(world_root, "Warung")
	MK.collider(world_root, Vector3(wcx, 0.6, 4.9), Vector3(9.2, 1.3, 1.2), 0.0, "WarungCounterCol")
	_sign("WARUNG KOPI", Vector3(wcx, 2.98, 3.42), PI, 40, Color(0.99, 0.94, 0.8), 0.0062)

# ================================================================ bengkel
func _build_bengkel() -> void:
	plot_rects.append(Vector4(98, -20, 128, 8))
	var mb := MK.MB.new()
	var cx := 112.0
	var cz := -9.5
	var wall := MK.col(0xd7d2c2)
	var steel := MK.col(0x5b6b74)
	var trim := MK.col(0xb83a2e)
	var wood := MK.col(0x7a5a3c)
	# slab
	mb.box(Vector3(cx, 0.06, cz), Vector3(16.0, 0.12, 12.6), MK.col(0xa7a399))
	# back wall + side walls (open front shed)
	mb.box(Vector3(cx, 1.7, cz - 6.0), Vector3(15.6, 3.2, 0.3), wall)
	mb.box(Vector3(cx - 7.8, 1.7, cz - 2.2), Vector3(0.3, 3.2, 7.6), wall)
	mb.box(Vector3(cx + 7.8, 1.7, cz - 2.2), Vector3(0.3, 3.2, 7.6), MK.col(0xc7c2b2))
	# roof (mono-pitch corrugated steel) with red trim
	mb.box(Vector3(cx, 3.65, cz + 0.2), Vector3(17.4, 0.16, 13.8), steel, 0.0, MK.col(0x6f808a))
	mb.box(Vector3(cx, 3.55, cz + 7.1), Vector3(17.6, 0.3, 0.16), trim)
	for px in [-8.2, -2.8, 2.8, 8.2]:
		mb.box(Vector3(cx + px, 1.8, cz + 6.6), Vector3(0.2, 3.6, 0.2), MK.col(0x3f4a52))
	# workbench (left) with vice and tools
	mb.box(Vector3(cx - 4.6, 0.9, cz - 4.4), Vector3(4.2, 0.14, 1.3), wood, 0.0, MK.col(0x9a7a52))
	mb.box(Vector3(cx - 6.3, 0.45, cz - 4.4), Vector3(0.16, 0.9, 1.1), MK.col(0x5a4630))
	mb.box(Vector3(cx - 2.9, 0.45, cz - 4.4), Vector3(0.16, 0.9, 1.1), MK.col(0x5a4630))
	mb.box(Vector3(cx - 5.4, 1.1, cz - 4.4), Vector3(0.4, 0.28, 0.36), MK.col(0x3f4a52))
	mb.box(Vector3(cx - 3.6, 1.08, cz - 4.5), Vector3(0.7, 0.22, 0.3), trim)
	mb.box(Vector3(cx - 4.2, 1.05, cz - 4.0), Vector3(0.9, 0.05, 0.08), MK.col(0xa8a8a0))
	# tool board on back wall
	mb.box(Vector3(cx - 4.2, 2.2, cz - 5.82), Vector3(4.6, 1.3, 0.08), MK.col(0x9a7a52))
	for i in range(5):
		mb.box(Vector3(cx - 6.0 + i * 0.9, 2.2, cz - 5.74), Vector3(0.12, 0.6 + (i % 2) * 0.25, 0.08), MK.col(0x3f4a52 if i % 2 == 0 else 0xa8a8a0))
	# tyres stack (right)
	for i in range(4):
		mb.cyl(Vector3(cx + 5.4, i * 0.24, cz - 4.6), 0.55, 0.55, 0.24, 10, MK.col(0x2a2a2a), 0.0, true, MK.col(0x3a3a3a))
	mb.cyl(Vector3(cx + 6.5, 0.24, cz - 3.4), 0.55, 0.55, 0.24, 10, MK.col(0x2a2a2a), 0.0, true, MK.col(0x3a3a3a))
	# oil drums
	mb.cyl(Vector3(cx + 6.8, 0.0, cz - 5.2), 0.42, 0.42, 1.05, 9, MK.col(0xb83a2e), 0.0, true, MK.col(0xca4a3c))
	mb.cyl(Vector3(cx + 6.8, 0.0, cz - 4.1), 0.42, 0.42, 1.05, 9, MK.col(0x3e8e86), 0.0, true, MK.col(0x4fa096))
	# a kapcai being repaired on the lift (decor)
	var rx := cx + 1.4
	var rz := cz - 3.2
	mb.box(Vector3(rx, 0.4, rz), Vector3(2.6, 0.16, 1.1), MK.col(0x3f4a52))
	for wx in [-0.8, 0.8]:
		mb.cyl(Vector3(rx + wx, 0.86, rz), 0.34, 0.34, 0.12, 10, MK.col(0x232323), PI * 0.5, true, MK.col(0x3a3a3a))
	mb.box(Vector3(rx, 0.86, rz), Vector3(1.5, 0.34, 0.34), MK.col(0xe0a526))
	mb.box(Vector3(rx - 0.35, 1.12, rz), Vector3(0.6, 0.18, 0.3), MK.col(0x2a2a2a))
	mb.beam(Vector3(rx + 0.55, 0.86, rz), Vector3(rx + 0.85, 1.4, rz), 0.08, MK.col(0x5b6b74))
	mb.box(Vector3(rx + 0.9, 1.42, rz), Vector3(0.08, 0.08, 0.7), MK.col(0x2a2a2a))
	# sign
	mb.box(Vector3(cx, 4.15, cz + 6.7), Vector3(9.4, 1.0, 0.14), MK.col(0x264b49))
	mb.commit(world_root, "Bengkel")
	MK.collider(world_root, Vector3(cx, 1.7, cz - 6.0), Vector3(15.8, 3.4, 0.5), 0.0, "BengkelBackCol")
	MK.collider(world_root, Vector3(cx - 7.8, 1.7, cz - 2.2), Vector3(0.5, 3.4, 7.8), 0.0, "BengkelLCol")
	MK.collider(world_root, Vector3(cx + 7.8, 1.7, cz - 2.2), Vector3(0.5, 3.4, 7.8), 0.0, "BengkelRCol")
	MK.collider(world_root, Vector3(cx - 4.6, 0.55, cz - 4.4), Vector3(4.3, 1.1, 1.4), 0.0, "BengkelBenchCol")
	MK.collider(world_root, Vector3(cx + 5.4, 0.5, cz - 4.6), Vector3(1.3, 1.0, 1.3), 0.0, "BengkelTayarCol")
	MK.collider(world_root, Vector3(rx, 0.6, rz), Vector3(2.4, 1.2, 1.1), 0.0, "BengkelLiftCol")
	_sign("BENGKEL RAHIM", Vector3(cx, 4.15, cz + 6.8), 0.0, 64, Color(0.98, 0.93, 0.78), 0.0085)

# ================================================================ surau and Zaleha's home
func _build_surau_and_zaleha() -> void:
	plot_rects.append(Vector4(-98, 26, -66, 56))
	var mb := MK.MB.new()
	var cx := -83.0
	var cz := 36.0
	var wall := MK.col(0xf3efe2)
	var trim := MK.col(0x2f7d74)
	var roof := MK.col(0x3e8e86)
	var roof_d := MK.col(0x2f6f6a)
	# plinth + steps
	mb.box(Vector3(cx, 0.2, cz), Vector3(11.6, 0.4, 10.6), MK.col(0xc9c2b0))
	mb.box(Vector3(cx, 0.12, cz + 5.9), Vector3(3.4, 0.24, 1.2), MK.col(0xb9b2a0))
	# walls
	mb.box(Vector3(cx, 1.85, cz), Vector3(10.0, 2.9, 9.0), wall, 0.0, MK.shade(wall, 0.03))
	mb.box(Vector3(cx, 0.75, cz), Vector3(10.06, 0.7, 9.06), MK.col(0xd9d2c0))
	# arched doorway (south face) + windows
	mb.box(Vector3(cx, 1.75, cz + 4.55), Vector3(1.8, 2.5, 0.12), trim)
	mb.box(Vector3(cx, 1.65, cz + 4.6), Vector3(1.4, 2.2, 0.1), MK.col(0x2c4a48))
	mb.cyl(Vector3(cx, 2.9, cz + 4.55), 0.9, 0.9, 0.14, 10, trim, 0.0, true, trim)
	# rotation for the cylinder cap is horizontal; add half-round arch via rotated cylinder
	var arch := MK.MB.new()
	arch.cyl(Vector3(0, 0, 0), 0.9, 0.9, 0.14, 10, trim)
	# (kept simple: box arch top)
	_window(mb, Vector3(cx - 3.2, 2.0, cz + 4.53), 1.1, 1.6, "S", trim, MK.col(0x4c6f74))
	_window(mb, Vector3(cx + 3.2, 2.0, cz + 4.53), 1.1, 1.6, "S", trim, MK.col(0x4c6f74))
	# pyramid roof (4-sided) + drum + dome
	mb.cyl(Vector3(cx, 3.3, cz), 7.6, 0.4, 3.2, 4, roof, PI * 0.25, true, roof_d)
	mb.cyl(Vector3(cx, 6.3, cz), 1.5, 1.4, 0.8, 10, wall)
	mb.sphere(Vector3(cx, 7.15, cz), 1.45, 10, 6, MK.col(0xe0a526), Vector3(1.0, 0.82, 1.0))
	mb.cyl(Vector3(cx, 8.25, cz), 0.1, 0.02, 0.9, 6, MK.col(0xe0a526))
	mb.sphere(Vector3(cx, 9.2, cz), 0.16, 6, 4, MK.col(0xe0a526))
	# minaret-like tower on the west corner
	mb.box(Vector3(cx - 5.6, 3.4, cz - 4.6), Vector3(1.7, 6.8, 1.7), wall)
	mb.box(Vector3(cx - 5.6, 4.4, cz - 4.6), Vector3(1.9, 0.3, 1.9), trim)
	mb.cyl(Vector3(cx - 5.6, 6.8, cz - 4.6), 1.5, 0.1, 1.5, 4, roof, PI * 0.25)
	# shoe rack & fence
	mb.box(Vector3(cx + 4.5, 0.5, cz + 5.2), Vector3(1.8, 0.8, 0.5), MK.col(0x8f6e48))
	mb.commit(world_root, "Surau")
	MK.collider(world_root, Vector3(cx, 2.2, cz), Vector3(10.4, 4.4, 9.4), 0.0, "SurauCol")
	MK.collider(world_root, Vector3(cx - 5.6, 3.4, cz - 4.6), Vector3(1.9, 6.8, 1.9), 0.0, "SurauMenaraCol")
	_sign("SURAU", Vector3(cx, 3.05, cz + 4.62), 0.0, 46, Color(0.98, 0.95, 0.85), 0.007)

	# Zaleha's home near the surau
	plot_rects.append(Vector4(-62, 58, -38, 78))
	landscape.house(Vector3(-50,0,69),PI,1,1.05)

# ================================================================ takraw court and padang
func _build_takraw_and_padang() -> void:
	plot_rects.append(Vector4(38, 78, 96, 124))
	var mb := MK.MB.new()
	var cx := 78.0
	var cz := 107.0
	# court apron
	mb.plane(Vector3(cx, 0.02, cz), Vector2(16, 20), MK.col(0x7fa08c))
	mb.plane(Vector3(cx, 0.04, cz), Vector2(11.4, 16.4), MK.col(0x4f7a6c))
	# court lines
	for lz in [cz - 8.0, cz + 8.0]:
		mb.plane(Vector3(cx, 0.06, lz), Vector2(11.0, 0.14), MK.col(0xf3efe2))
	for lx in [cx - 5.4, cx + 5.4]:
		mb.plane(Vector3(lx, 0.06, cz), Vector2(0.14, 16.1), MK.col(0xf3efe2))
	mb.plane(Vector3(cx, 0.06, cz - 2.6), Vector2(11.0, 0.12), MK.col(0xf3efe2))
	mb.plane(Vector3(cx, 0.06, cz + 2.6), Vector2(11.0, 0.12), MK.col(0xf3efe2))
	mb.plane(Vector3(cx, 0.06, cz), Vector2(11.0, 0.08), MK.col(0xf3efe2))
	# net posts + net
	for nx in [cx - 5.6, cx + 5.6]:
		mb.cyl(Vector3(nx, 0.0, cz), 0.09, 0.07, 1.6, 6, MK.col(0xd9d2c0))
	mb.box(Vector3(cx, 1.2, cz), Vector3(11.2, 0.75, 0.05), MK.col(0xe6e2d6), 0.0, MK.col(0xf3efe2))
	mb.box(Vector3(cx, 1.24, cz), Vector3(11.3, 0.08, 0.1), MK.col(0xe0a526))
	# sepak takraw ball on the court
	mb.sphere(Vector3(cx + 1.6, 0.15, cz + 3.4), 0.16, 6, 4, MK.col(0xd9b56a))
	# bench + shade tree by the court
	mb.box(Vector3(cx - 8.6, 0.42, cz + 9.2), Vector3(2.4, 0.09, 0.42), MK.col(0x8f6e48))
	mb.box(Vector3(cx - 9.5, 0.2, cz + 9.2), Vector3(0.14, 0.4, 0.4), MK.col(0x5a4630))
	mb.box(Vector3(cx - 7.7, 0.2, cz + 9.2), Vector3(0.14, 0.4, 0.4), MK.col(0x5a4630))
	# padang: two simple goal posts west of the court and a flagpole
	for gz in [cz - 3.2, cz + 3.2]:
		mb.box(Vector3(52, 1.0, gz), Vector3(0.14, 2.0, 0.14), MK.col(0xf3efe2))
	mb.box(Vector3(52, 2.0, cz), Vector3(0.14, 0.14, 6.6), MK.col(0xf3efe2))
	mb.cyl(Vector3(64, 0, 86), 0.08, 0.06, 5.0, 6, MK.col(0xd9d2c0))
	mb.box(Vector3(64.7, 4.6, 86), Vector3(1.3, 0.8, 0.04), MK.col(0xb83a2e))
	mb.commit(world_root, "TakrawCourt")
	MK.collider(world_root, Vector3(cx - 5.6, 0.8, cz), Vector3(0.3, 1.6, 0.3), 0.0, "NetColA")
	MK.collider(world_root, Vector3(cx + 5.6, 0.8, cz), Vector3(0.3, 1.6, 0.3), 0.0, "NetColB")
	MK.collider(world_root, Vector3(cx, 1.2, cz), Vector3(11.2, 1.0, 0.25), 0.0, "NetCol")
	MK.collider(world_root, Vector3(64, 2.0, 86), Vector3(0.3, 4.0, 0.3), 0.0, "TiangBenderaCol")

# ================================================================ bendang (paddy fields)
func _field_colors(stage: String) -> Array:
	match stage:
		"young":
			return [MK.col(0x63b83c), 0.62, MK.col(0x6f8060)]   # plant colour, height scale, water/mud tint
		"growing":
			return [MK.col(0x3f9233), 0.9, MK.col(0x6f8060)]
		"ready":
			return [MK.col(0xd9a62e), 1.1, MK.col(0x8a8450)]
	return [MK.col(0x63b83c), 0.6, MK.col(0x6f8060)]

func _build_bendang() -> void:
	plot_rects.append(Vector4(-152, 132, -8, 172))
	plot_rects.append(Vector4(-150, 172, -126, 192))
	var mb := MK.MB.new()
	var tuft_mesh := landscape.sheaf(true)
	var tuft_mat := landscape.wind
	for fname in Data.FIELD_ORDER:
		var f: Dictionary = Data.FIELDS[fname]
		var c: Vector3 = f["center"]
		var half: Vector2 = f["half"]
		# dikes (earth ring)
		mb.box(Vector3(c.x, 0.1, c.z - half.y - 0.35), Vector3(half.x * 2 + 1.4, 0.2, 0.7), MK.col(0x8a7a58), 0.0, MK.col(0x9a8a62))
		mb.box(Vector3(c.x, 0.1, c.z + half.y + 0.35), Vector3(half.x * 2 + 1.4, 0.2, 0.7), MK.col(0x8a7a58), 0.0, MK.col(0x9a8a62))
		mb.box(Vector3(c.x - half.x - 0.35, 0.1, c.z), Vector3(0.7, 0.2, half.y * 2 + 0.4), MK.col(0x8a7a58), 0.0, MK.col(0x9a8a62))
		mb.box(Vector3(c.x + half.x + 0.35, 0.1, c.z), Vector3(0.7, 0.2, half.y * 2 + 0.4), MK.col(0x8a7a58), 0.0, MK.col(0x9a8a62))
		# mud/water bed plane
		var bed := MK.MB.new()
		bed.plane(Vector3(c.x, 0.045, c.z), Vector2(half.x * 2, half.y * 2), MK.col(0x6f8060))
		var bed_mi := bed.commit(world_root, "FieldBed_" + fname)
		bed_mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		# rice clumps
		var mm := MultiMesh.new()
		mm.transform_format = MultiMesh.TRANSFORM_3D
		mm.use_colors = true
		mm.mesh = tuft_mesh
		var cols := 49
		var rows := 37
		mm.instance_count = cols * rows
		var rng := RandomNumberGenerator.new()
		rng.seed = 700 + fname.hash() % 100
		var idx := 0
		for ix in cols:
			for iz in rows:
				var px := c.x - half.x + 0.9 + float(ix) * (half.x * 2 - 1.8) / float(cols - 1) + rng.randf_range(-0.25, 0.25)
				var pz := c.z - half.y + 0.9 + float(iz) * (half.y * 2 - 1.8) / float(rows - 1) + rng.randf_range(-0.25, 0.25)
				var sc := rng.randf_range(0.85, 1.2)
				var basis := Basis(Vector3.UP, rng.randf() * TAU).scaled(Vector3(sc, sc, sc))
				mm.set_instance_transform(idx, Transform3D(basis, Vector3(px, 0.06, pz)))
				mm.set_instance_color(idx, Color(1, 1, 1))
				idx += 1
		var mmi := MultiMeshInstance3D.new()
		mmi.name = "Rice_" + fname
		mmi.visibility_range_end = 97.0
		mmi.multimesh = mm
		mmi.material_override = tuft_mat
		mmi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		world_root.add_child(mmi)
		field_meshes[fname] = mmi
		field_stage_cache[fname] = ""
	# Suri's house near the bendang (west)
	landscape.house(Vector3(-140,0,189),PI-.09,2)
	mb.commit(world_root,"Batas")
	# jentuai (harvester) — hidden until the harvest activity starts
	jentuai = Node3D.new()
	jentuai.name = "Jentuai"
	jentuai.visible = false
	MK.model(jentuai,"jentuai")
	world_root.add_child(jentuai)
	# harvest props root (collection point + stack)
	harvest_root = Node3D.new()
	harvest_root.name = "HarvestProps"
	harvest_root.visible = false
	world_root.add_child(harvest_root)

# ================================================================ groves
func _build_groves() -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = 4242
	# ---------------- Rubber grove
	plot_rects.append(Vector4(-150, -150, -96, -100))
	var mb := MK.MB.new()
	var trunk := MK.col(0x8a7a66)
	var leaf := MK.col(0x3f7a46)
	# marked trees (tap-able)
	for t in Data.RUBBER_TREES:
		var p: Vector3 = t["pos"]
		# tapping panel: slanted cut strip facing the path (north-ish)
		var panel := MK.MB.new()
		for j in 12:
			var a := (j-6)*.183
			var b := a+.184
			var u := Vector3(sin(a),0,-cos(a))*.347
			var v := Vector3(sin(b),0,-cos(b))*.347
			for k in 7:
				var low := Vector3.UP*(.28+k*.201)
				var col := MK.shade(MK.col(0x926647),.046*sin(j*14.2+k*.39))
				panel.quad(u+low,v+low,v+low+Vector3.UP*.203,u+low+Vector3.UP*.203,col)
			panel.beam(u+Vector3.UP*.3,u+Vector3.UP*1.68,.006,MK.col(0x71513e))
		var holder := Node3D.new()
		holder.name = "RubberTree_" + str(t["id"])
		holder.position = p
		holder.rotation.y = 0.0
		panel.commit(holder, "Tree")
		world_root.add_child(holder)
		MK.cylinder_collider(world_root, p + Vector3(0, 1.5, 0), 0.42, 3.0, "RubberCol_" + str(t["id"]))
		# cut guide line (pale curved cut) on the panel
		var cut := MK.MB.new()
		cut.box(Vector3(0, 1.15, -0.345), Vector3(0.34, 0.05, 0.03), MK.col(0xf0e6d2), 0.25)
		cut.box(Vector3(0.02, 0.92, -0.345), Vector3(0.3, 0.05, 0.03), MK.col(0xd8cdb8), 0.35)
		var cut_mi := cut.commit(holder, "Cut")
		cut_mi.visible = false
		rubber_cuts[t["id"]] = cut_mi
		# latex cup + container
		var cup := Node3D.new()
		var cb := MK.MB.new()
		cb.cyl(Vector3(0, 0.78, -0.46), 0.11, 0.14, 0.2, 7, MK.col(0xd9d2c0))
		cb.cyl(Vector3(0, 0.94, -0.46), 0.1, 0.1, 0.05, 7, MK.col(0xf3efe2))
		cb.cyl(Vector3(0, 0.4, -0.47), 0.2, 0.16, 0.3, 7, MK.col(0xe9e2cf))
		cb.cyl(Vector3(0, 0.7, -0.47), 0.14, 0.14, 0.04, 7, MK.col(0xf3efe2))
		cb.beam(Vector3(0,.54,-.18),Vector3(0,.54,-.49),.055,MK.col(0x483729))
		cb.commit(cup, "Cup")
		cup.visible = false
		holder.add_child(cup)
		rubber_cups[t["id"]] = cup
	# little tapping shed
	mb.box(Vector3(-102, 1.1, -106), Vector3(3.4, 2.2, 2.8), MK.col(0xc9b48e))
	mb.gable(Vector3(-102, 2.2, -106), Vector3(4.2, 1.2, 3.6), MK.col(0x7f95a3))
	MK.collider(world_root, Vector3(-102, 1.2, -106), Vector3(3.6, 2.4, 3.0), 0.0, "ShedGetahCol")
	# latex collection buckets by the shed
	for i in range(3):
		mb.cyl(Vector3(-99.6 + i * 0.5, 0, -104.6), 0.2, 0.17, 0.34, 7, MK.col(0xe9e2cf))
	mb.commit(world_root, "RubberGrove")

	# ---------------- Fruit grove
	plot_rects.append(Vector4(-50, -146, -6, -108))
	mb = MK.MB.new()
	var ftrunk := MK.col(0x7a6248)
	var fleaf := MK.col(0x4c8a3a)
	for t in Data.FRUIT_TREES:
		var p: Vector3 = t["pos"]
		var holder := Node3D.new()
		holder.name = "FruitTree_" + str(t["id"])
		holder.position = p
		world_root.add_child(holder)
		MK.cylinder_collider(world_root, p + Vector3(0, 1.2, 0), 0.4, 2.4, "FruitCol_" + str(t["id"]))
		# ripe fruit clusters
		var cl := Node3D.new()
		var cb2 := MK.MB.new()
		var spots := [Vector3(1.35, 2.35, 0.7), Vector3(-1.2, 2.45, 0.6), Vector3(0.2, 3.05, -0.95), Vector3(0.6, 2.05, 1.55), Vector3(-0.5, 2.2, -1.6)]
		for s in spots:
			cb2.sphere(s, 0.2, 6, 4, MK.col(0xd8452f))
			cb2.sphere(s + Vector3(0.16, 0.14, 0.05), 0.16, 6, 4, MK.col(0xe8a23a))
		cb2.commit(cl, "RipeFruit")
		holder.add_child(cl)
		fruit_clusters[t["id"]] = cl
	# fruit stand (pickup / selling point)
	mb.box(Vector3(-28, 0.4, -120.8), Vector3(2.6, 0.14, 1.0), MK.col(0x9a7a52))
	mb.box(Vector3(-29.1, 0.2, -120.8), Vector3(0.12, 0.4, 0.9), MK.col(0x6e5438))
	mb.box(Vector3(-26.9, 0.2, -120.8), Vector3(0.12, 0.4, 0.9), MK.col(0x6e5438))
	for i in range(5):
		mb.sphere(Vector3(-29.0 + i * 0.5, 0.58, -120.8 + (i % 2) * 0.2), 0.16, 6, 4, MK.col(0xd8452f) if i % 2 == 0 else MK.col(0xe8a23a))
	mb.gable(Vector3(-28, 2.1, -121.2), Vector3(3.2, 0.5, 2.0), MK.col(0xb83a2e))
	mb.box(Vector3(-29.4, 1.1, -120.8), Vector3(0.1, 2.0, 0.1), MK.col(0x6e5438))
	mb.box(Vector3(-26.6, 1.1, -120.8), Vector3(0.1, 2.0, 0.1), MK.col(0x6e5438))
	mb.commit(world_root, "FruitGrove")
	MK.collider(world_root, Vector3(-28, 0.4, -120.8), Vector3(2.8, 0.9, 1.2), 0.0, "StandBuahCol")

	# ---------------- Sawit grove
	plot_rects.append(Vector4(74, -146, 110, -106))
	mb = MK.MB.new()
	var ptrunk := MK.col(0x7d6a52)
	var pleaf := MK.col(0x4f8a3a)
	# central marked palm with clusters (the picking tree)
	var holder := Node3D.new()
	holder.name = "SawitPalm"
	holder.position = Data.SAWIT_PALM
	world_root.add_child(holder)
	sawit_clusters = Node3D.new()
	var scb := MK.MB.new()
	var cspots := [Vector3(0.55, 2.25, -0.3), Vector3(-0.55, 2.1, -0.2), Vector3(0.05, 1.95, 0.55)]
	for s in cspots:
		scb.sphere(s, 0.42, 7, 5, MK.col(0xc4652a), Vector3(1.0, 1.15, 1.0))
		scb.sphere(s + Vector3(0.1, 0.32, 0.05), 0.26, 6, 4, MK.col(0xd98a2e))
	scb.commit(sawit_clusters, "Clusters")
	holder.add_child(sawit_clusters)
	MK.cylinder_collider(world_root, Data.SAWIT_PALM + Vector3(0, 1.3, 0), 0.5, 2.6, "SawitPalmCol")
	for t in [0.0, 1.0]:
		var smi := MK.model(world_root,"guni")
		smi.position = Data.SAWIT_PICKUP + Vector3(-0.6 + t * 1.3, 0.1, 0.5 - t * 0.3)
		smi.rotation.y = t * 0.5
		smi.visible = false
		sawit_sacks.append(smi)
	# pickup pallet
	mb.box(Vector3(92, 0.05, -114.5), Vector3(4.2, 0.1, 2.6), MK.col(0x8f6e48), 0.0, MK.col(0xa98558))
	mb.box(Vector3(95.0, 1.1, -114.5), Vector3(0.1, 2.2, 0.1), MK.col(0x6e5438))
	mb.box(Vector3(95.35, 2.05, -114.5), Vector3(0.8, 0.55, 0.05), MK.col(0xe0a526))
	mb.commit(world_root, "SawitGrove")

# ================================================================ pekan (town street)
func _shop_row(mb: MK.MB, x0: float, z0: float, side: int, count: int, rng: RandomNumberGenerator) -> void:
	# side = -1: west row (faces east, +X); side = +1: east row (faces west, -X)
	var walls := [MK.col(0xe9dcc0), MK.col(0xd9e3d6), MK.col(0xf0d6bf), MK.col(0xd6d9c9), MK.col(0xe6cfd2)]
	var roofs := [MK.col(0xb85a3a), MK.col(0x3e8e86), MK.col(0xe0a526), MK.col(0x7b4b8f), MK.col(0x5b6b74)]
	var awning := [MK.col(0xb83a2e), MK.col(0x2f7d74), MK.col(0xe0a526), MK.col(0x3f7fa8)]
	var depth := 9.5
	var width := 8.4
	for i in count:
		var zc := z0 + i * (width + 0.5) + width * 0.5

		# x0 is the street-facing front line; the building extends away from the street
		var bx := x0 + side * depth * 0.5
		var wc: Color = walls[(i + (3 if side > 0 else 0)) % walls.size()]
		var rc: Color = roofs[(i * 2 + (1 if side > 0 else 0)) % roofs.size()]
		var ac: Color = awning[(i + (2 if side > 0 else 0)) % awning.size()]
		var h := 3.3 + (i % 2) * 1.3
		mb.box(Vector3(bx, h * 0.5 + 0.1, zc), Vector3(depth, h + 0.2, width), wc)
		# upper band colour
		mb.box(Vector3(bx, h + 0.35, zc), Vector3(depth + 0.3, 0.5, width + 0.2), MK.shade(wc, -0.12))
		mb.gable(Vector3(bx, h + 0.55, zc), Vector3(depth + 1.0, 1.4, width + 0.7), rc, PI * 0.5, wc, 0.08)
		# front face details
		var fx := x0
		var dir := -side  # direction from front into the street
		# door + windows on the front plane
		mb.box(Vector3(fx + dir * 0.06, 1.15, zc - 1.6), Vector3(0.1, 2.1, 1.2), MK.shade(wc, -0.45))
		mb.box(Vector3(fx + dir * 0.1, 1.15, zc - 1.6), Vector3(0.08, 1.9, 1.0), MK.shade(ac, -0.2))
		for wz in [0.9, 2.6]:
			mb.box(Vector3(fx + dir * 0.06, 1.75, zc + wz), Vector3(0.08, 1.2, 0.95), MK.shade(wc, -0.4))
			mb.box(Vector3(fx + dir * 0.1, 1.75, zc + wz), Vector3(0.06, 1.05, 0.8), MK.col(0x4c6f74))
		if h > 4.0:
			for wz in [-2.2, 0.0, 2.2]:
				mb.box(Vector3(fx + dir * 0.06, h - 0.9, zc + wz), Vector3(0.08, 0.95, 0.9), MK.shade(wc, -0.4))
				mb.box(Vector3(fx + dir * 0.1, h - 0.9, zc + wz), Vector3(0.06, 0.8, 0.75), MK.col(0x4c6f74))
		# awning over the five-foot way
		mb.box(Vector3(fx + dir * 1.0, 2.75, zc), Vector3(2.2, 0.1, width - 0.3), ac, 0.0, MK.shade(ac, 0.1))
		mb.box(Vector3(fx + dir * 2.05, 2.6, zc), Vector3(0.1, 0.3, width - 0.2), MK.shade(ac, -0.15))
		for pz in [zc - width * 0.5 + 0.3, zc + width * 0.5 - 0.3]:
			mb.box(Vector3(fx + dir * 2.0, 1.35, pz), Vector3(0.12, 2.7, 0.12), MK.col(0x5a4630))
		# signboard band
		mb.box(Vector3(fx + dir * 0.14, 3.15, zc), Vector3(0.12, 0.6, width - 1.6), MK.shade(rc, -0.25))
		street.facade(mb,world_root,Vector3(fx,0,zc),dir,i+(11 if side>0 else 0),ac)

func _build_pekan() -> void:
	plot_rects.append(Vector4(108, 236, 148, 352))
	var rng := RandomNumberGenerator.new()
	rng.seed = 909
	var mb := MK.MB.new()
	# shophouse rows on both sides of the street (street runs x 123.7..132.3)
	_shop_row(mb, 121.6, 244.0, -1, 11, rng)   # west side faces east
	_shop_row(mb, 134.4, 246.0, 1, 10, rng)    # east side faces west
	mb.commit(world_root, "PekanShops")
	MK.collider(world_root, Vector3(116.85, 2.5, 290), Vector3(9.6, 5.0, 100.0), 0.0, "PekanWestCol")
	MK.collider(world_root, Vector3(139.15, 2.5, 290), Vector3(9.6, 5.0, 92.0), 0.0, "PekanEastCol")
	# decorative street lamps & benches
	var sb := MK.MB.new()
	for i in range(6):
		var lz := 250.0 + i * 18.0
		for lx in [122.6, 133.4]:
			sb.box(Vector3(lx, 1.9, lz), Vector3(0.12, 3.8, 0.12), MK.col(0x3a3a3a))
			sb.box(Vector3(lx - 0.5 if lx > 128 else lx + 0.5, 3.8, lz), Vector3(0.65, 0.1, 0.1), MK.col(0x3a3a3a))
			sb.box(Vector3(lx - 0.85 if lx > 128 else lx + 0.85, 3.7, lz), Vector3(0.3, 0.2, 0.3), MK.col(0xf2e6b8))
	for bz in [256.0, 280.0, 292.0]:
		sb.box(Vector3(122.8, 0.42, bz), Vector3(0.45, 0.09, 1.8), MK.col(0x8f6e48))
		sb.box(Vector3(122.8, 0.2, bz - 0.7), Vector3(0.4, 0.4, 0.1), MK.col(0x5a4630))
		sb.box(Vector3(122.8, 0.2, bz + 0.7), Vector3(0.4, 0.4, 0.1), MK.col(0x5a4630))
	# pasar malam arch
	sb.box(Vector3(122.2, 2.6, 294.0), Vector3(0.2, 5.2, 0.2), MK.col(0x6e5438))
	sb.box(Vector3(133.8, 2.6, 294.0), Vector3(0.2, 5.2, 0.2), MK.col(0x6e5438))
	sb.box(Vector3(128.0, 5.0, 294.0), Vector3(12.2, 0.9, 0.14), MK.col(0xb83a2e))
	sb.commit(world_root, "PekanStreetFurniture")
	_sign("PASAR MALAM", Vector3(128.0, 5.0, 294.12), 0.0, 54, Color(0xf8e9c4), 0.008)
	MK.collider(world_root, Vector3(122.2, 2.6, 294.0), Vector3(0.4, 5.2, 0.4), 0.0, "ArchA")
	MK.collider(world_root, Vector3(133.8, 2.6, 294.0), Vector3(0.4, 5.2, 0.4), 0.0, "ArchB")

	# --- pasar malam stalls (visible on pasar nights)
	pasar_root = Node3D.new()
	pasar_root.name = "PasarMalam"
	var pm := MK.MB.new()
	var stall_defs := [
		{"pos": Vector3(123.4, 0, 304), "yaw": PI * 0.5, "col": MK.col(0xb83a2e), "kind": "food"},
		{"pos": Vector3(132.6, 0, 304), "yaw": -PI * 0.5, "col": MK.col(0xe0a526), "kind": "goods"},
		{"pos": Vector3(123.4, 0, 316), "yaw": PI * 0.5, "col": MK.col(0x2f7d74), "kind": "food"},
		{"pos": Vector3(132.6, 0, 322), "yaw": -PI * 0.5, "col": MK.col(0x7b4b8f), "kind": "goods"},
	]
	for sd in stall_defs:
		var p: Vector3 = sd["pos"]
		var c: Color = sd["col"]
		pm.set_xf(p,sd.yaw)
		pm.box(Vector3(0,.88,.15),Vector3(3.,.09,1.32),MK.col(0xe9c08a))
		for px in [-1.38,1.38]:
			for pz in [-.62,.73]:
				pm.beam(Vector3(px,0,pz),Vector3(px,2.55,pz),.052,MK.col(0x815b36))
		for j in 12:
			var x := (j-6)*.295
			var dye: Color = c if j%3 else MK.col(0xffdfa1)
			pm.quad(Vector3(x,.87,.82),Vector3(x+.295,.87,.82),Vector3(x+.295,.1,.835),Vector3(x,.1,.835),dye.darkened(.18))
			for side in [-1.,1.]:
				pm.quad(Vector3(x,3.33,0),Vector3(x+.295,3.33,0),Vector3(x+.295,2.47,side*1.27),Vector3(x,2.47,side*1.27),dye)
			pm.tri(Vector3(x,2.47,1.27),Vector3(x+.295,2.47,1.27),Vector3(x+.148,2.26,1.25),dye)
		var food: bool = sd.kind=="food"
		for j in 4:
			var x := -.99+j*.66
			pm.cyl(Vector3(x,.958,.33),.288,.249,.075,12,MK.col(0xeac89a))
			for k in 7:
				var item := Vector3(x+cos(k*2.4)*.15,1.023+.016*(k%3),.33+sin(k*2.4)*.15)
				pm.sphere(item,.094,6,4,MK.col(([0xfef0cc,0xb5732e,0x9f3324,0x708c31] if food else [0xe998a5,0xeecc8a,0xaccf60,0xa77446])[j]),Vector3(.82,.77,1.))
		for side in [-1.,1.]:
			pm.beam(Vector3(1.26*side,2.84,.66),Vector3(1.26*side,2.25,.66),.016,MK.col(0x422d26))
			pm.sphere(Vector3(1.26*side,2.19,.66),.133,8,5,MK.col(0xffe08d))
		pm.reset_xf()
		var glow := OmniLight3D.new()
		glow.position = p+Vector3(0,2.,1.06).rotated(Vector3.UP,sd.yaw)
		glow.omni_range = 4.5
		glow.light_energy = 3.72
		glow.light_color = Color("ffbb70")
		glow.distance_fade_enabled = true
		glow.distance_fade_begin = 24.
		pasar_root.add_child(glow)
		var board := MK.label(pasar_root,"NASI LAUK" if food else "KUIH MUIH",p+Vector3(0,.55,.85).rotated(Vector3.UP,sd.yaw),sd.yaw,48,Color("fff3ca"),.0048,6)
		board.visibility_range_end = 32.
	pm.commit(pasar_root, "Stalls")
	pasar_root.visible = false
	world_root.add_child(pasar_root)
	MK.collider(pasar_root, Vector3(123.4, 0.6, 304), Vector3(1.8, 1.3, 3.2), 0.0, "StallCol1")
	MK.collider(pasar_root, Vector3(132.6, 0.6, 304), Vector3(1.8, 1.3, 3.2), 0.0, "StallCol2")
	MK.collider(pasar_root, Vector3(123.4, 0.6, 316), Vector3(1.8, 1.3, 3.2), 0.0, "StallCol3")
	MK.collider(pasar_root, Vector3(132.6, 0.6, 322), Vector3(1.8, 1.3, 3.2), 0.0, "StallCol4")

	# --- kenduri canopy at the pekan (day 21 from noon)
	kenduri_root = Node3D.new()
	kenduri_root.name = "Kenduri"
	var km := MK.MB.new()
	var kc := Vector3(128.0, 0, 330.0)
	# canopy tent 13 x 18, white with curry trim
	for px in [-6.0, 0.0, 6.0]:
		for pz in [-8.5, 0.0, 8.5]:
			if px == 0.0 and pz == 0.0:
				continue
			km.box(kc + Vector3(px, 2.35, pz), Vector3(0.16, 4.7, 0.16), MK.col(0xe9e2cf))
	km.gable(kc + Vector3(0, 4.7, 0), Vector3(13.6, 1.5, 18.6), MK.col(0xf3ead2), PI * 0.5, MK.col(0xf3ead2), 0.1)
	km.box(kc + Vector3(0, 4.66, -9.2), Vector3(13.4, 0.5, 0.12), MK.col(0xe0a526))
	km.box(kc + Vector3(0, 4.66, 9.2), Vector3(13.4, 0.5, 0.12), MK.col(0xb83a2e))
	# banner arch at the north entrance
	km.box(kc + Vector3(-3.4, 2.2, -10.2), Vector3(0.2, 4.4, 0.2), MK.col(0x2f7d74))
	km.box(kc + Vector3(3.4, 2.2, -10.2), Vector3(0.2, 4.4, 0.2), MK.col(0x2f7d74))
	km.box(kc + Vector3(0, 4.0, -10.2), Vector3(7.6, 0.95, 0.14), MK.col(0x2f7d74))
	# long tables with food trays (two rows)
	for tx in [-3.2, 3.2]:
		km.box(kc + Vector3(tx, 0.78, 1.0), Vector3(1.7, 0.12, 11.0), MK.col(0xe9dcc0), 0.0, MK.col(0xf3ead2))
		for tz in [-4.5, 4.5]:
			km.box(kc + Vector3(tx, 0.38, 1.0 + tz), Vector3(1.5, 0.76, 0.16), MK.col(0x8f6e48))
		# trays & dishes
		for i in range(5):
			var fz := 1.0 - 4.4 + i * 2.2
			km.cyl(kc + Vector3(tx, 0.86, fz), 0.5, 0.5, 0.07, 8, MK.col(0x9a7a52))
			km.sphere(kc + Vector3(tx - 0.15, 1.02, fz - 0.1), 0.24, 6, 4, [MK.col(0xd98a2e), MK.col(0xb83a2e), MK.col(0xe0c24a), MK.col(0x6e9a3c), MK.col(0xc9793a)][i], Vector3(1.0, 0.7, 1.0))
			km.sphere(kc + Vector3(tx + 0.22, 1.0, fz + 0.16), 0.2, 6, 4, MK.col(0xf3efe2), Vector3(1.0, 0.7, 1.0))
	# big rice pot (kawah) & drink dispenser at the side
	MK.model(kenduri_root,"kawah",kc+Vector3(-1.23,.06,7.15))
	km.box(kc + Vector3(-5.2, 0.8, 3.0), Vector3(0.9, 1.6, 0.9), MK.col(0x3f7fa8), 0.0, MK.col(0x5b9cc4))
	km.box(kc + Vector3(-5.2, 1.7, 3.0), Vector3(0.95, 0.2, 0.95), MK.col(0xe0a526))
	km.commit(kenduri_root, "KenduriCanopy")
	# chairs: stacked (before setup help) vs arranged around tables (after)
	kenduri_chairs_stack = Node3D.new()
	var cs := MK.MB.new()
	for i in range(2):
		cs.box(kc + Vector3(-5.0 + i * 0.7, 0.3, -7.4), Vector3(0.6, 0.6, 0.6), MK.col(0xb83a2e), 0.2 * i)
		cs.box(kc + Vector3(-5.0 + i * 0.7, 0.72, -7.4), Vector3(0.6, 0.3, 0.08), MK.col(0xb83a2e), 0.2 * i)
		cs.box(kc + Vector3(5.4, 0.3, -7.2), Vector3(0.6, 0.6, 0.6), MK.col(0xb83a2e))
		cs.box(kc + Vector3(5.4, 0.72, -7.2), Vector3(0.6, 0.3, 0.08), MK.col(0xb83a2e))
	cs.commit(kenduri_chairs_stack, "StackedChairs")
	kenduri_root.add_child(kenduri_chairs_stack)
	kenduri_chairs_ready = Node3D.new()
	var cr := MK.MB.new()
	for tx in [-4.6, 4.6]:
		for i in range(6):
			var cz2 := 1.0 - 4.5 + i * 1.8
			cr.box(kc + Vector3(tx, 0.42, cz2), Vector3(0.5, 0.08, 0.5), MK.col(0xb83a2e))
			cr.box(kc + Vector3(tx + (0.24 if tx > 0 else -0.24), 0.72, cz2), Vector3(0.08, 0.6, 0.5), MK.col(0xb83a2e))
			cr.box(kc + Vector3(tx, 0.21, cz2), Vector3(0.42, 0.42, 0.42), MK.col(0x8f6e48))
	cr.commit(kenduri_chairs_ready, "ArrangedChairs")
	kenduri_chairs_ready.visible = false
	kenduri_root.add_child(kenduri_chairs_ready)
	kenduri_root.visible = false
	world_root.add_child(kenduri_root)
	for i in range(3):
		MK.collider(kenduri_root, kc + Vector3(0, 1.2, -8.5 + i * 8.5), Vector3(0.4, 2.4, 0.4), 0.0, "KenduriPole%d" % i)
	MK.collider(kenduri_root, kc + Vector3(-3.2, 0.45, 1.0), Vector3(1.9, 0.95, 11.0), 0.0, "KenduriTableA")
	MK.collider(kenduri_root, kc + Vector3(3.2, 0.45, 1.0), Vector3(1.9, 0.95, 11.0), 0.0, "KenduriTableB")
	MK.collider(kenduri_root, kc + Vector3(-1.23, 0.44, 7.15), Vector3(1.67, .88, 1.67), 0.0, "KenduriKawah")
	var ksign := MK.label(kenduri_root, "KENDURI KELUARGA", kc + Vector3(0, 4.0, -10.32), PI, 60, Color(0xf8e9c4), 0.008, 12)
	ksign.name = "KenduriSign"

# ================================================================ utility poles & borders
func _build_poles_and_borders() -> void:
	var mb := MK.MB.new()
	var wood := MK.col(0x5c4a3a)
	var wire := MK.col(0x262626)
	var pole_positions: Array = []
	# along main lane (south side, z = 3.2) and south lane (east side x = 15.0)
	var main_x := [-152.0, -130.0, -96.0, -68.0, -40.0, -12.0, 16.0, 44.0, 72.0, 100.0, 128.0, 156.0]
	for px in main_x:
		pole_positions.append(Vector3(px, 0, 3.1 if px < 10 or px > 22 else 11.5))
	# bend at the kedai/titi lane
	pole_positions.append(Vector3(15.2, 0, 18.0))
	pole_positions.append(Vector3(15.2, 0, 46.0))
	pole_positions.append(Vector3(15.2, 0, 74.0))
	pole_positions.append(Vector3(34.0, 0, 112.0))
	pole_positions.append(Vector3(62.0, 0, 134.0))
	pole_positions.append(Vector3(84.0, 0, 154.0))
	pole_positions.append(Vector3(104.0, 0, 170.0))
	for i in pole_positions.size():
		var p: Vector3 = pole_positions[i]
		mb.cyl(p, 0.14, 0.1, 7.2, 6, wood)
		mb.box(p + Vector3(0, 6.6, 0), Vector3(1.9, 0.12, 0.12), wood)
		mb.box(p + Vector3(0, 6.1, 0), Vector3(1.5, 0.1, 0.1), wood)
		for ix in [-0.85, 0.0, 0.85]:
			mb.cyl(p + Vector3(ix, 6.66, 0), 0.06, 0.05, 0.18, 5, MK.col(0xe9e2cf))
		MK.cylinder_collider(world_root, p + Vector3(0, 1.5, 0), 0.25, 3.0, "PoleCol%d" % i)
	# wires between consecutive poles (with sag)
	for i in range(pole_positions.size() - 1):
		var a: Vector3 = pole_positions[i]
		var b: Vector3 = pole_positions[i + 1]
		var dist := Vector2(a.x - b.x, a.z - b.z).length()
		if dist > 46.0:
			continue
		for ix in [-0.8, 0.0, 0.8]:
			var ax := a + Vector3(ix, 6.7, 0)
			var bx := b + Vector3(ix, 6.7, 0)
			var mid := (ax + bx) * 0.5 + Vector3(0, -0.55 * (dist / 30.0), 0)
			mb.beam(ax, mid, 0.035, wire)
			mb.beam(mid, bx, 0.035, wire)
	mb.commit(world_root, "UtilityPoles")

	# border fences/boundaries (invisible walls)
	MK.collider(world_root, Vector3(-164, 2, 95), Vector3(1, 6, 540), 0.0, "BoundWest")
	MK.collider(world_root, Vector3(164, 2, 95), Vector3(1, 6, 540), 0.0, "BoundEast")
	MK.collider(world_root, Vector3(0, 2, -162), Vector3(340, 6, 1), 0.0, "BoundNorth")
	MK.collider(world_root, Vector3(0, 2, 356), Vector3(340, 6, 1), 0.0, "BoundSouth")

# ================================================================ decorative vegetation scatter
# ================================================================ effects: rain, wetness, ripples
func _build_effects() -> void:
	# puddles (visible when the ground is wet)
	puddles = Node3D.new()
	puddles.name = "Puddles"
	world_root.add_child(puddles)
	var pm := StandardMaterial3D.new()
	pm.albedo_color = Color(0.48, 0.55, 0.53, 0.41)
	pm.cull_mode = BaseMaterial3D.CULL_DISABLED
	pm.roughness = 0.06
	pm.metallic_specular = 0.8
	pm.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	var pdefs := [
		[-124.0, 1.2, 1.5, 0.55], [-108.0, 1.6, 1.2, 0.45], [-84.0, -1.2, 1.8, 0.5], [-60.0, 1.9, 1.3, 0.4],
		[-30.0, 1.4, 1.6, 0.5], [-6.0, 1.2, 1.2, 0.42], [4.5, 1.4, 1.4, 0.45], [22.0, 2.4, 1.9, 0.5],
		[48.0, 1.6, 1.5, 0.42], [82.0, -1.3, 1.6, 0.45], [104.0, 1.4, 1.3, 0.4], [12.6, 14.0, 1.4, 0.42],
		[12.4, 36.0, 1.3, 0.45], [12.8, 64.0, 1.5, 0.4], [12.3, 84.0, 1.3, 0.4], [-36.0, 96.5, 1.3, 0.38],
		[-70.0, 70.0, 1.2, 0.36], [-98.0, 44.0, 1.2, 0.34], [40.0, 112.0, 1.4, 0.36], [128.0, 262.0, 2.0, 0.45],
		[128.0, 284.0, 2.2, 0.45], [-128.0, -10.0, 1.5, 0.42], [-128.0, -60.0, 1.4, 0.38],
	]
	for pd in pdefs:
		var edge := MK.MB.new()
		var last := Vector3.ZERO
		for j in 33:
			var a := j*TAU/32.
			var wave := 1.+.14*sin(3*a+pd[1])+.076*cos(7*a+pd[0])+.07*sin(11*a)
			var point := Vector3(cos(a)*pd[2],0,sin(a)*pd[3])*wave
			if j>0: edge.tri(Vector3.ZERO,last,point,Color.WHITE,Vector3.UP)
			last = point
		var mi := edge.commit(puddles,"Takung",pm,false)
		mi.position = Vector3(pd[0],.049,pd[1])
		mi.rotation.y = float(pd[0])*.37
		mi.visibility_range_end = 29.
	puddles.visible = false

	# rain particles
	rain = CPUParticles3D.new()
	rain.name = "Rain"
	rain.amount = 900
	rain.lifetime = 0.75
	rain.preprocess = 0.5
	rain.emitting = false
	rain.local_coords = false
	rain.emission_shape = CPUParticles3D.EMISSION_SHAPE_BOX
	rain.emission_box_extents = Vector3(17, 0.5, 17)
	rain.direction = Vector3(0.08, -1, 0.04)
	rain.spread = 3.0
	rain.gravity = Vector3(0, -14.0, 0)
	rain.initial_velocity_min = 14.0
	rain.initial_velocity_max = 18.0
	rain.scale_amount_min = 0.6
	rain.scale_amount_max = 1.3
	var streak := BoxMesh.new()
	streak.size = Vector3(0.025, 0.62, 0.025)
	rain.mesh = streak
	rain.material_override = MK.mat(Color(0.78, 0.86, 0.92, 0.55), 0.4)
	rain.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	rain.position = Vector3(0, 12, 0)
	rain.visibility_aabb = AABB(Vector3(-20, -14, -20), Vector3(40, 16, 40))
	add_child(rain)

func _build_ripples() -> void:
	var ring_mesh := TorusMesh.new()
	ring_mesh.inner_radius = 0.377
	ring_mesh.outer_radius = 0.4
	ring_mesh.rings = 12
	ring_mesh.ring_segments = 6
	var rm := StandardMaterial3D.new()
	rm.albedo_color = Color(0.92, 0.97, 0.95, 0.85)
	rm.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	rm.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	rm.roughness = 0.4
	for i in range(8):
		var mi := MeshInstance3D.new()
		mi.mesh = ring_mesh
		mi.material_override = rm
		mi.visible = false
		mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		world_root.add_child(mi)
		ripple_pool.append(mi)

func spawn_ripple(pos: Vector3, duration: float = 1.4, max_scale: float = 3.2) -> void:
	var mi: MeshInstance3D = null
	if ripple_pool.is_empty():
		return
	mi = ripple_pool.pop_back()
	mi.visible = true
	mi.position = pos
	mi.scale = Vector3(0.3, 1.0, 0.3)
	var tw := create_tween()
	tw.set_parallel(true)
	tw.tween_property(mi, "scale", Vector3(max_scale, 1.0, max_scale), duration).from(Vector3(0.3, 1.0, 0.3))
	tw.tween_property(mi, "transparency", 1.0, duration).from(0.0)
	tw.chain().tween_callback(func():
		mi.visible = false
		mi.transparency = 0.0
		ripple_pool.append(mi))

func splash(pos: Vector3) -> void:
	spawn_ripple(pos, 1.1, 3.8)
	spawn_ripple(pos, 1.6, 2.2)

# ================================================================ NPCs
func _build_npcs() -> void:
	for id in Data.NPC_ORDER:
		var h := Human.new()
		h.name = id
		var shapes := {"NPC_TIMAH":Vector2(.91,1.12),"NPC_DIN":Vector2(.97,1.20),"NPC_LAN":Vector2(.99,.95),"NPC_ZALEHA":Vector2(.94,1.07),"NPC_RAHIM":Vector2(1.04,1.12),"NPC_SURI":Vector2(.96,.96)}
		var shape: Vector2 = shapes[id]
		h.build(str(id).trim_prefix("NPC_").to_lower(),shape.x,shape.y)
		h.visible = false
		add_child(h)
		npcs[id] = {"node": h, "slot": "", "target": Vector3.ZERO, "yaw": 0.0, "visible": false, "moving": false}
## Refresh NPC slots/targets from state (call when minute or day changes).
func refresh_npc_slots(gs) -> void:
	for id in Data.NPC_ORDER:
		var slot: String = Data.npc_slot(id, gs.day, gs.minute)
		var rec: Dictionary = npcs[id]
		if slot == rec["slot"]:
			continue
		var h: Human = rec["node"]
		var was_visible: bool = rec["visible"]
		rec["slot"] = slot
		if slot == "":
			rec["visible"] = false
			h.visible = false
			rec["moving"] = false
			continue
		var target: Vector3 = Data.npc_slot_pos(id, slot)
		var yaw: float = Data.npc_facing(id, slot)
		rec["target"] = target
		rec["yaw"] = yaw
		if not was_visible or h.position.distance_to(target) > 45.0:
			h.position = target
			h.rotation.y = yaw
			rec["moving"] = false
		else:
			rec["moving"] = h.position.distance_to(target) > 0.6
		rec["visible"] = true
		h.visible = true
		# walking NPCs show a small luggage-less silhouette; they face their path while moving
		if rec["moving"]:
			rec["arrive_yaw"] = yaw

func tick_npcs(delta: float, observer: Vector3) -> void:
	street.tick(delta,observer)
	for id in Data.NPC_ORDER:
		var rec: Dictionary = npcs[id]
		if not rec["visible"]:
			continue
		var h: Human = rec["node"]
		if h.gesture != "":
			h.animate(delta,0.,"idle")
			continue
		var nearby := observer.distance_to(h.position)<4.
		if not rec.moving and not nearby:
			rec.rest = float(rec.get("rest",6.+Data.NPC_ORDER.find(id)*1.76))-delta
			if rec.rest<=0.:
				rec.rest = 8.+Data.NPC_ORDER.find(id)*1.65
				var base := Data.npc_slot_pos(id,rec.slot)
				var reach := 1.42 if rec.slot in ["kedai","bengkel","bendang","takraw","fruit_grove","home"] else .48
				var dir := Vector3.RIGHT if rec.slot!="home" else Vector3.BACK
				rec.target = base+dir*reach if h.position.distance_to(base)<.24 else base
				rec.moving = true
		if rec["moving"]:
			var target: Vector3 = rec["target"]
			var to := target - h.position
			to.y = 0
			var d := to.length()
			if d < 0.25:
				h.position = Vector3(target.x, target.y, target.z)
				h.rotation.y = rec["yaw"]
				rec["moving"] = false
				h.animate(delta, 0.0, "idle")
			else:
				var step := minf(1.38 * delta, d)
				h.position += to / d * step
				h.rotation.y = lerp_angle(h.rotation.y, atan2(-to.x, -to.z), clampf(delta * 8.0, 0.0, 1.0))
				h.animate(delta, 1.38, "walk")
		else:
			var move := "idle"
			if nearby:
				var d := observer-h.position
				if d.length()>.4: h.rotation.y=lerp_angle(h.rotation.y,atan2(-d.x,-d.z),minf(1.,delta*4.))
			elif rec.slot in ["bengkel","kedai","bendang"] and sin(time*1.4+Data.NPC_ORDER.find(id))>.12:
				move="work"
			h.animate(delta, 0.0, move)

func npc_node(id: String) -> Human:
	return npcs[id]["node"]

func npc_visible(id: String) -> bool:
	return npcs[id]["visible"]

func npc_pos(id: String) -> Vector3:
	var h: Human = npcs[id]["node"]
	return h.position

func npc_slot(id: String) -> String:
	return npcs[id]["slot"]

# ================================================================ dynamic props
func sync_pickups(gs) -> void:
	var seen := {}
	for p in gs.pickups:
		var id: String = p["id"]
		seen[id] = true
		if not pickup_nodes.has(id):
			var holder := Node3D.new()
			holder.name = "Pickup_" + id
			var mb := MK.MB.new()
			mb.box(Vector3(0, 0.16, 0), Vector3(0.62, 0.32, 0.46), MK.col(0x8f6e48), 0.0, MK.col(0xa98558))
			mb.box(Vector3(0, 0.34, 0), Vector3(0.66, 0.05, 0.5), MK.col(0xe9e2cf))
			for i in range(3):
				mb.box(Vector3(-0.16 + i * 0.16, 0.43, 0), Vector3(0.1, 0.12, 0.26), MK.col(0xd98a6a))
			mb.cyl(Vector3(0, 0.36, 0), 0.03, 0.03, 1.1, 5, MK.col(0xe0a526))
			mb.sphere(Vector3(0, 1.6, 0), 0.16, 6, 4, MK.col(0xf2c14e))
			mb.commit(holder, "Mesh")
			holder.position = gs.pickup_pos(p)
			world_root.add_child(holder)
			pickup_nodes[id] = holder
		else:
			(pickup_nodes[id] as Node3D).position = gs.pickup_pos(p)
	for id in pickup_nodes.keys():
		if not seen.has(id):
			pickup_nodes[id].queue_free()
			pickup_nodes.erase(id)

func sync_rubber(gs, force: bool = false) -> void:
	for t in Data.RUBBER_TREES:
		var tid: String = t["id"]
		var rec: Dictionary = gs.rubber_tree(tid)
		if rubber_cups.has(tid):
			(rubber_cups[tid] as Node3D).visible = bool(rec["container"])
		if rubber_cuts.has(tid):
			(rubber_cuts[tid] as MeshInstance3D).visible = bool(rec["container"]) or int(rec["tapped_day"]) == gs.day

func sync_fields(gs, force: bool = false) -> void:
	for fname in Data.FIELD_ORDER:
		var stage: String = Rules.field_stage(fname, gs.day)
		if not force and field_stage_cache.get(fname, "") == stage and field_stage_cache.get(fname + "_w", "") == str(gs.is_wet()):
			continue
		field_stage_cache[fname] = stage
		field_stage_cache[fname + "_w"] = str(gs.is_wet())
		var mmi: MultiMeshInstance3D = field_meshes[fname]
		var mm := mmi.multimesh
		var cols := _field_colors(stage)
		var bed: MeshInstance3D = world_root.get_node("FieldBed_"+fname)
		bed.material_override = MK.mat(cols[2] if stage=="young" else cols[0].darkened(.31),.36)
		var plant_col: Color = cols[0]
		var hscale: float = cols[1]
		var rng := RandomNumberGenerator.new()
		rng.seed = 900 + fname.hash() % 50 + gs.day
		for i in mm.instance_count:
			var tr := mm.get_instance_transform(i)
			var p := tr.origin
			# keep the deterministic per-instance variation from the build transform's yaw
			var yaw := tr.basis.get_euler().y
			var vary := 0.86 + float((i * 37 + gs.day * 13) % 100) / 100.0 * 0.34
			mm.set_instance_transform(i, Transform3D(Basis(Vector3.UP, yaw).scaled(Vector3(vary, vary * hscale, vary)), p))
			var c := plant_col.lerp(MK.shade(plant_col, 0.12), float((i * 17) % 10) / 10.0)
			mm.set_instance_color(i, c)

func sync_fruit(gs) -> void:
	var can: bool = gs.fruit_can_collect()
	for tid in fruit_clusters.keys():
		(fruit_clusters[tid] as Node3D).visible = can

func sync_sawit(gs) -> void:
	if sawit_clusters != null:
		sawit_clusters.visible = gs.sawit_can_generate()
	for i in sawit_sacks.size():
		(sawit_sacks[i] as MeshInstance3D).visible = i < int(gs.sawit["waiting"])

func _set_event_open(event: Node3D, enabled: bool) -> void:
	var mode := Node.PROCESS_MODE_INHERIT if enabled else Node.PROCESS_MODE_DISABLED
	if event.process_mode == mode and event.visible == enabled: return
	event.visible = enabled
	event.process_mode = mode
	for item in event.get_children():
		if item is StaticBody3D:
			item.collision_layer = 1 if enabled else 0

func sync_kenduri(gs) -> void:
	street.fed = gs.daily_count("ayam")>0
	var show_tent: bool = gs.day == Data.KENDURI_DAY and gs.minute >= Data.KENDURI_OPEN
	var show_pasar: bool = (gs.day % 3 == 0) and gs.minute >= Data.PASAR_FROM and gs.minute < Data.PASAR_UNTIL
	if pasar_root != null:
		_set_event_open(pasar_root, show_pasar)
	if kenduri_root != null:
		_set_event_open(kenduri_root, show_tent)
		kenduri_chairs_ready.visible = bool(gs.kenduri["contrib_setup_done"])
		kenduri_chairs_stack.visible = not bool(gs.kenduri["contrib_setup_done"])
	# Lathe gate for the batas: open for walking only in normal water.
	if batas_gate != null:
		var blocked: bool = gs.is_high_water() or gs.transport != "walk"
		batas_gate.process_mode = Node.PROCESS_MODE_INHERIT if blocked else Node.PROCESS_MODE_DISABLED
		batas_gate.collision_layer = 1 if blocked else 0
		if batas_bund != null:
			batas_bund.visible = not gs.is_high_water()

func set_water_level(gs) -> void:
	var lvl: float = gs.water_level()
	for mi in water_meshes:
		(mi as MeshInstance3D).position.y = 0.03 + lvl * 0.23
	if water_mat != null:
		water_mat.set_shader_parameter("high", 1.0 if gs.is_high_water() else 0.0)
	if puddles != null:
		puddles.visible = gs.is_wet()
	landscape.ground.set_shader_parameter("wet",float(gs.is_wet()))
	landscape.road.set_shader_parameter("wet",float(gs.is_wet()))

## Update sky, sun, rain and fog for the current weather + hour of day.
func sync_environment(gs, force: bool = false) -> void:
	var w: String = gs.weather()
	var h: float = float(gs.minute) / 60.0
	var key := "%s|%d" % [w, int(h * 4.0)]
	if not force and key == last_env_key:
		return
	last_env_key = key
	for lantern in lanterns:
		lantern.visible = h>=18.5
	var top := Color(0.30, 0.50, 0.72)
	var horizon := Color(0.74, 0.84, 0.90)
	var sun_col := Color(1.0, 0.95, 0.84)
	var sun_e := 1.15
	var amb := 0.85
	var fog_c := Color(0.74, 0.82, 0.86)
	var fog_d := 0.0008
	match w:
		"sunny":
			top = Color(0.20, 0.46, 0.78); horizon = Color(0.68, 0.83, 0.93); sun_col = Color(1.0, 0.94, 0.80); sun_e = 1.0; amb = 0.46; fog_c = Color(0.70, 0.82, 0.90); fog_d = 0.0006
		"overcast":
			top = Color(0.44, 0.54, 0.60); horizon = Color(0.76, 0.80, 0.80); sun_col = Color(0.95, 0.96, 0.98); sun_e = 0.66; amb = 0.72; fog_c = Color(0.76, 0.80, 0.80); fog_d = 0.0013
		"rain":
			top = Color(0.34, 0.41, 0.48); horizon = Color(0.58, 0.64, 0.69); sun_col = Color(0.84, 0.90, 0.96); sun_e = 0.50; amb = 0.70; fog_c = Color(0.60, 0.66, 0.71); fog_d = 0.0026
		"heavy":
			top = Color(0.25, 0.30, 0.36); horizon = Color(0.47, 0.53, 0.58); sun_col = Color(0.78, 0.84, 0.92); sun_e = 0.38; amb = 0.62; fog_c = Color(0.48, 0.54, 0.59); fog_d = 0.0042
	# time of day: golden dusk from 17:30, night blue from 19:15
	var dusk := 0.0
	if h >= 17.5 and h < 19.25:
		dusk = clampf((h - 17.5) / 1.75, 0.0, 1.0)
	elif h >= 19.25:
		dusk = 1.0
	if dusk > 0.0:
		var is_night := h >= 19.25
		var dusk_tint := Color(0.95, 0.62, 0.40) if not is_night else Color(0.28, 0.34, 0.50)
		top = top.lerp(dusk_tint.darkened(0.35) if not is_night else Color(0.06, 0.09, 0.18), dusk)
		horizon = horizon.lerp(Color(0.98, 0.68, 0.44) if not is_night else Color(0.12, 0.16, 0.26), dusk)
		sun_col = sun_col.lerp(Color(1.0, 0.72, 0.5) if not is_night else Color(0.6, 0.7, 0.95), dusk)
		sun_e *= lerpf(1.0, 0.8 if not is_night else 0.22, dusk)
		amb *= lerpf(1.0, 0.95 if not is_night else 0.78, dusk)
		fog_c = fog_c.lerp(Color(0.9, 0.66, 0.5) if not is_night else Color(0.08, 0.1, 0.18), dusk)
	if h < 9.0:
		var dawn := (9.-h)*.5
		horizon = horizon.lerp(Color("ffce94"),dawn*.42)
		sun_col = sun_col.lerp(Color("ffcf91"),dawn*.68)
		amb *= 1.-.24*dawn
		sun_e *= 1.+.48*dawn
		fog_c = horizon
	landscape.sky.set_shader_parameter("top",top)
	landscape.sky.set_shader_parameter("haze",horizon)
	landscape.sky.set_shader_parameter("foothill",Color(.12,.32,.31)*(.34 if h>=19.25 else 1.0))
	landscape.sky.set_shader_parameter("grey",0.0 if w=="sunny" else 0.76)
	fog_d += .0046
	env_res.ambient_light_color = Color(.7,.79,.87) if h < 19.25 else Color(.59,.68,.84)
	env_res.ambient_light_energy = amb
	env_res.fog_light_color = fog_c
	env_res.fog_density = fog_d
	sun.light_color = sun_col
	sun.light_energy = sun_e
	# sun direction: rises east, sets west
	var t01 := clampf((h - 7.0) / 13.0, 0.0, 1.0)
	var elev := -30.0 - sin(t01 * PI) * 44.0
	var azim := lerpf(-70.0, 70.0, t01)
	if h >= 17.5:
		elev = -12.0
	sun.rotation_degrees = Vector3(elev, 40.0 - azim * 0.4, 0)
	# rain
	if rain != null:
		var on := (w == "rain" or w == "heavy") and effects_enabled
		rain.emitting = on
		rain.amount = (550 if w=="heavy" else 320) if economy else (1100 if w=="heavy" else 650)
		env_res.fog_density = fog_d * (1.6 if on else 1.0)
	# passing showers in the distance on sunny days (rain visual only)

## Called every few frames to keep dynamic world props in sync with state.
func sync_state(gs, force: bool = false) -> void:
	sync_environment(gs, force)
	set_water_level(gs)
	sync_fields(gs, force)
	sync_fruit(gs)
	sync_sawit(gs)
	sync_kenduri(gs)
	sync_rubber(gs, force)
	sync_pickups(gs)

func set_effects_enabled(on: bool) -> void:
	effects_enabled = on
	if rain != null and not on:
		rain.emitting = false
	last_env_key = ""

func update_rain_follow(pos: Vector3) -> void:
	if rain != null:
		rain.position = Vector3(pos.x, 12.0, pos.z)
	if river_boat != null:
		river_boat.position.x = 170.0 + sin(time * 0.08) * 14.0
		river_boat.rotation.y = sin(time * 0.11) * 0.15

func _process(delta: float) -> void:
	time += delta
	if river_boat != null:
		river_boat.position.x = 170.0 + sin(time * 0.07) * 16.0
		river_boat.position.y = 0.12 + sin(time * 1.6) * 0.03
		river_boat.rotation.y = sin(time * 0.09) * 0.12

# ================================================================ harvest props
func set_harvest_mode(field: String) -> void:
	harvest_field = field
	harvest_root.visible = field != ""
	for old in harvest_root.get_children():
		harvest_root.remove_child(old)
		old.queue_free()
	if field == "":
		jentuai.visible = false
		return
	var c: Vector3 = Data.FIELDS[field]["center"]
	var collect := Data.field_collect_pos(field)
	var stack := Data.field_stack_pos(field)
	# collection point: table with sacks + flag
	var mb := MK.MB.new()
	mb.box(collect + Vector3(0, 0.3, 0.9), Vector3(3.0, 0.12, 1.6), MK.col(0x9a7a52), 0.0, MK.col(0xb08c60))
	mb.box(collect + Vector3(-1.3, 0.15, 0.9), Vector3(0.14, 0.3, 1.4), MK.col(0x5a4630))
	mb.box(collect + Vector3(1.3, 0.15, 0.9), Vector3(0.14, 0.3, 1.4), MK.col(0x5a4630))
	mb.box(collect + Vector3(-1.9, 1.0, 0.9), Vector3(0.1, 2.0, 0.1), MK.col(0x6e5438))
	mb.box(collect + Vector3(-1.9, 1.85, 0.9), Vector3(0.02, 0.5, 0.8), MK.col(0xb83a2e))
	mb.box(stack + Vector3(0, 0.06, 0.9), Vector3(3.4, 0.12, 2.0), MK.col(0x8f6e48), 0.0, MK.col(0xa98558))
	mb.box(stack + Vector3(1.9, 1.0, 0.9), Vector3(0.1, 2.0, 0.1), MK.col(0x6e5438))
	mb.box(stack + Vector3(1.9, 1.85, 0.9), Vector3(0.02, 0.5, 0.8), MK.col(0x2f7d74))
	# machine lane barrier posts & tape (inaccessible lane)
	for i in range(9):
		var bx := c.x - 16.0 + i * 4.0
		mb.box(Vector3(bx, 0.35, Data.SURPLUS_LANE_Z), Vector3(0.12, 0.7, 0.12), MK.col(0xe0a526))
	mb.box(Vector3(c.x, 0.62, Data.SURPLUS_LANE_Z), Vector3(34.0, 0.06, 0.04), MK.col(0xd94a3a))
	mb.box(Vector3(c.x, 0.42, Data.SURPLUS_LANE_Z), Vector3(34.0, 0.06, 0.04), MK.col(0xf3efe2))
	mb.commit(harvest_root, "HarvestPropsMesh")
	# barrier collider along machine lane
	var barrier := StaticBody3D.new()
	barrier.name = "MachineLaneBarrier"
	barrier.collision_layer = 1
	var cs := CollisionShape3D.new()
	var bs := BoxShape3D.new()
	bs.size = Vector3(38.0, 1.6, 0.5)
	cs.shape = bs
	barrier.add_child(cs)
	barrier.position = Vector3(c.x, 0.8, Data.SURPLUS_LANE_Z)
	harvest_root.add_child(barrier)
	# jentuai
	jentuai.visible = true
	jentuai.position = Vector3(c.x - 14.0, 0.0, c.z + 3.0)
	jentuai.set_meta("lane_z", c.z + 3.0)
	jentuai.set_meta("lane_x0", c.x - 15.0)
	jentuai.set_meta("lane_x1", c.x + 15.0)

func set_harvest_carry(on: bool, stacked: int = 0, picked: int = 0) -> void:
	if harvest_field == "":
		return
	var field: String = harvest_field
	var stack := Data.field_stack_pos(field)
	# redraw stack sacks using a dedicated child node
	var stack_node := harvest_root.get_node_or_null("StackSacks")
	if stack_node == null:
		stack_node = Node3D.new()
		stack_node.name = "StackSacks"
		harvest_root.add_child(stack_node)
	for ch in stack_node.get_children():
		ch.queue_free()
	for i in stacked:
		MK.model(stack_node,"guni",stack+Vector3(-.65+i*.65,.12,.9))
	var collect := Data.field_collect_pos(field)
	for i in range(picked,3):
		MK.model(stack_node,"guni",collect+Vector3(-.65+i*.65,.36,.9))

func tick_harvest_anim(delta: float) -> void:
	if not jentuai.visible:
		return
	var t := fmod(time, 36.0) / 36.0
	var x0: float = jentuai.get_meta("lane_x0", 0.0)
	var x1: float = jentuai.get_meta("lane_x1", 0.0)
	var lz: float = jentuai.get_meta("lane_z", 0.0)
	var dir := 1.0 if t < 0.5 else -1.0
	var f := (t * 2.0) if t < 0.5 else (2.0 - t * 2.0)
	jentuai.position = Vector3(lerpf(x0, x1, f), 0.02 + sin(time * 14.0) * 0.012, lz)
	jentuai.rotation.y = -PI * 0.5 * dir
