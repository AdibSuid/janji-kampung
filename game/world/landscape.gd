extends RefCounted
## Local GLB library, deterministic planting and distance-bounded instance batches.
const MK = preload("res://game/world/mesh_kit.gd")
const Data = preload("res://game/core/game_data.gd")
const WIND = preload("res://game/shaders/padi.gdshader")
const GROUND = preload("res://game/shaders/ground.gdshader")
const SKY_SHADER = preload("res://game/shaders/horizon.gdshader")

var rng := RandomNumberGenerator.new()
var meshes: Dictionary = {}
var groups: Dictionary = {}
var wind := ShaderMaterial.new()
var ground := ShaderMaterial.new()
var road := ShaderMaterial.new()
var sky := ShaderMaterial.new()
var root: Node3D
var pigment := StandardMaterial3D.new()

func _init() -> void:
	rng.seed = 12319
	pigment.vertex_color_use_as_albedo = true
	pigment.roughness = .89
	pigment.metallic_specular = .16
	pigment.cull_mode = BaseMaterial3D.CULL_DISABLED
	var noise := FastNoiseLite.new()
	noise.frequency = 0.065
	noise.fractal_octaves = 5
	noise.seed = 8514
	var im := noise.get_seamless_image(256,256)
	im.generate_mipmaps()
	var texture := ImageTexture.create_from_image(im)
	wind.shader = WIND
	sky.shader = SKY_SHADER
	sky.set_shader_parameter("vapour", texture)
	for mat: ShaderMaterial in [ground,road]:
		mat.shader = GROUND
		mat.set_shader_parameter("mottling", texture)
	road.set_shader_parameter("road", true)
	for name: String in ["rumah0","rumah1","rumah2","kelapa","mangga","sawit","pisang","getah"]:
		var scene: PackedScene = load("res://game/art/" + name + ".glb")
		var temp := scene.instantiate()
		var model: MeshInstance3D = temp if temp is MeshInstance3D else temp.find_children("*","MeshInstance3D")[0]
		meshes[name] = model.mesh
		model.mesh.surface_set_material(0,pigment)
		temp.free()

func house(pos: Vector3, yaw: float, index: int, size: float = 1.0) -> void:
	var m := MeshInstance3D.new()
	m.mesh = meshes["rumah%d" % index]
	m.position = pos
	m.rotation.y = yaw
	m.scale = Vector3(size,size,size)
	m.visibility_range_end = 164.0
	root.add_child(m)
	var center := pos + Vector3(0,1.9,1.0*size).rotated(Vector3.UP,yaw)
	MK.collider(root, center, Vector3(8.2*size,4.4,8.2*size),yaw,"Rumah")
	var step := pos + Vector3(0,0.5,5.8*size).rotated(Vector3.UP,yaw)
	MK.collider(root, step,Vector3(1.93*size,1.0,1.4*size),yaw,"Tangga")

func plant(kind: String, x: float, z: float, size: float, y: float = 0.0) -> void:
	var cell := 32 if kind == "rumput" else 58
	var key := "%s_%d_%d" % [kind,floori(x/cell),floori(z/cell)]
	if not groups.has(key):
		groups[key] = []
	var sc := Vector3(size,size*rng.randf_range(.86,1.18),size)
	var basis := Basis(Vector3.UP,rng.randf()*TAU).scaled(sc)
	groups[key].append(Transform3D(basis,Vector3(x,y,z)))

func sheaf(rice: bool) -> ArrayMesh:
	var mb := MK.MB.new()
	for j in range(10 if rice else 8):
		var a := j*2.399
		var d := Vector3(cos(a),0,sin(a))
		var w := d.cross(Vector3.UP) * (0.062 if rice else 0.046)
		var p := d * rng.randf_range(.02,.28)
		var h := rng.randf_range(.58,.99) if rice else rng.randf_range(.12,.48)
		var bend := d*.16
		var mid := p + Vector3.UP*h*.64+bend*.51
		var top := p + Vector3.UP*h + bend*1.55
		var c := Color(.95,1,.9) if rice else MK.col([0x679638,0x93b342,0x95ac48,0x498244][j%4])
		mb.quad(p-w,p+w,mid+w*.7,mid-w*.7,c.darkened(.28))
		mb.tri(mid-w*.7,mid+w*.7,top,c)
		if rice and j%3 == 0:
			mb.quad(top-w*.55,top+w*.55,top+w*.42+d*.15-Vector3.UP*.14,top-w*.42+d*.15-Vector3.UP*.14,Color(1,.92,.63))
	return mb.st.commit()

func populate(world: Node3D) -> void:
	meshes["rumput"] = sheaf(false)
	# Plantations use staggered rows and keep the work side and shared track clear.
	for oil in [false,true]:
		for row in 8:
			for col in 9:
				var x: float = (62.0 if oil else -154.0)+col*7.6+row%2*2.9+rng.randf_range(-.8,.8)
				var z := -154.0+row*7.55+rng.randf_range(-.6,.6)
				if world.on_dirt(Vector3(x,0,z)) or absf(z+128)<3.6 or absf(x+128)<3.6:
					continue
				if oil and Vector2(x,z).distance_to(Vector2(92,-116))<7: continue
				if not oil and x > -126 and x < -97 and z > -124 and z < -103: continue
				plant("sawit" if oil else "getah",x,z,rng.randf_range(.88,1.39))
				MK.cylinder_collider(root,Vector3(x,1.3,z),.34,2.6)
	for tree: Dictionary in Data.RUBBER_TREES:
		plant("getah",tree.pos.x,tree.pos.z,1.0)
	for tree: Dictionary in Data.FRUIT_TREES:
		plant("mangga",tree.pos.x,tree.pos.z,.76)
	plant("sawit",92,-118,1.0)
	for garden in [[-102,-14,1],[-76,18,2],[-53,-19,0],[-23,-13,1],[47,-16,2],[66,18,1],[128,20,0],[-4,34,2],[30,53,1],[-3,81,0],[34,87,1],[49,169,2]]:
		var x: float = garden[0]
		var z: float = garden[1]
		var yaw := (PI if z>0 else 0.0)+rng.randf_range(-.21,.21)
		if z>30: yaw=PI*.5 if x<12 else -PI*.5
		house(Vector3(x,0,z),yaw,garden[2],rng.randf_range(.81,1.07))
		world.plot_rects.append(Vector4(x-6,z-7,x+6,z+7))
		plant("pisang", x+5.7,z+1,.92)
		plant("kelapa",x-6.5,z-1,1.06)
	for p in [[-119,-6],[-112,6.9],[-92,-6],[-86,9],[-73,-10],[-123,10],[-136,-2],[-142,8],[.5,-4],[22,-6],[35,5],[5,14],[20,22],[5,38],[20,74],[6,92],[17,108],[41,94],[-9,107],[-48,130],[-62,132],[80,120],[121,178],[139,196],[112,282],[141,301]]:
		plant("kelapa",p[0],p[1],rng.randf_range(.78,1.38))
		plant("pisang",p[0]+1.7,p[1]+.3,rng.randf_range(.57,.95))
		MK.cylinder_collider(root,Vector3(p[0],1.5,p[1]),.22,3)
	for j in 600:
		var x := rng.randf_range(-179,179)
		var z := rng.randf_range(-165,359)
		if not world._scatter_clear(x,z,2.8): continue
		plant(["mangga","kelapa","mangga","pisang"][j%4],x,z,rng.randf_range(.7,1.55))
		if j%4!=3: MK.cylinder_collider(root,Vector3(x,1.1,z),.24,2.2)
	# Rough grass in clumps, dense at the lane shoulders and drainage banks.
	for route: Array in world.path_defs:
		var pts: Array = route[0]
		for i in range(1,pts.size()):
			var start: Vector2 = pts[i-1]
			var edge: Vector2 = pts[i]-start
			for j in int(edge.length()*3):
				var side := 1 if j%2==0 else -1
				var point: Vector2 = start+edge*rng.randf()+edge.normalized().orthogonal()*side*(route[1]+rng.randf_range(.1,2.55))
				if world._scatter_clear(point.x,point.y,.03):
					plant("rumput",point.x,point.y,rng.randf_range(.64,1.6))
	for bank in [[-86,74,100],[-148,-8,137.6],[36,166,210]]:
		for j in 410:
			var x := rng.randf_range(bank[0],bank[1])
			if absf(x-12)<3.7 or absf(x-128)<5 or absf(x-26)<1.9: continue
			var dist := (12.4 if bank[2]==210 else 1.5)+rng.randf()*.82
			plant("rumput",x,bank[2]+dist*(1 if j%2==0 else -1),rng.randf_range(.8,2.1))
	for key: String in groups:
		var kind := key.get_slice("_",0)
		var grass := kind=="rumput"
		var batch := MultiMesh.new()
		batch.transform_format = MultiMesh.TRANSFORM_3D
		batch.mesh = meshes[kind]
		batch.instance_count = groups[key].size()
		for i in batch.instance_count:
			batch.set_instance_transform(i,groups[key][i])
		var mi := MultiMeshInstance3D.new()
		mi.multimesh = batch
		mi.name = key
		mi.visibility_range_end = 48 if grass else 119
		if grass:
			mi.material_override = wind
			mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		root.add_child(mi)
	groups.clear()
