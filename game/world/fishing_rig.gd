extends Node3D
## The 3D line and projected gesture targets use the same bank, grip and float.
const MK = preload("res://game/world/mesh_kit.gd")
var filament := ImmediateMesh.new()
var bobber: MeshInstance3D
var catch_mesh: MeshInstance3D
var thread := StandardMaterial3D.new()
var bank := Vector3.ZERO
var target := Vector3.ZERO
var forward := Vector3.FORWARD
var right := Vector3.RIGHT

func _ready() -> void:
	var mi := MeshInstance3D.new()
	mi.mesh = filament
	thread.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	thread.vertex_color_use_as_albedo = true
	thread.cull_mode = BaseMaterial3D.CULL_DISABLED
	mi.material_override = thread
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(mi)
	var b := MK.MB.new()
	b.sphere(Vector3.UP*.05,.065,10,6,MK.col(0xd13824),Vector3(1,1.43,1))
	b.cyl(Vector3.UP*.067,.065,.055,.044,10,Color.WHITE)
	b.cyl(Vector3.UP*.118,.012,.011,.096,6,MK.col(0xffb639))
	bobber = b.commit(self,"Pelampung")
	var fish := MK.MB.new()
	fish.sphere(Vector3.ZERO,.105,12,7,MK.col(0x798b62),Vector3(.68,.98,2.1))
	fish.sphere(Vector3(0,-.04,0),.085,10,6,MK.col(0xe3c792),Vector3(.69,.72,2.16))
	fish.tri(Vector3(0,0,.162),Vector3(0,.1,.31),Vector3(0,-.1,.31),MK.col(0xc99654))
	fish.tri(Vector3(0,.081,-.097),Vector3(0,.16,.088),Vector3(0,.036,.16),MK.col(0x658965))
	for side in [-1,1]:
		fish.sphere(Vector3(.048*side,.02,-.147),.017,6,4,MK.col(0x201e19))
	catch_mesh = fish.commit(self,"Ikan")
	visible = false

func frame(camera: Camera3D, mat: Node3D, water: Vector3, level: float) -> void:
	visible = true
	bank = mat.global_position
	target = Vector3(water.x,.043+level*.23,water.z)
	forward = (target-bank).slide(Vector3.UP).normalized()
	if forward.is_zero_approx(): forward = Vector3.FORWARD
	right = forward.cross(Vector3.UP)
	var span := bank.distance_to(target)
	camera.fov = 49.
	camera.position = bank-forward*2.32+right*(2.05+span*.24)+Vector3.UP*(2.32+span*.24)
	camera.look_at(bank.lerp(target,.47)+Vector3.UP*.83,Vector3.UP)

func segment(a: Vector3,b: Vector3,w: float,color: Color,eye: Vector3) -> void:
	var edge := (b-a).cross(eye-a).normalized()*w
	filament.surface_set_color(color)
	for p: Vector3 in [a-edge,b-edge,b+edge,a-edge,b+edge,a+edge]:
		filament.surface_add_vertex(p)

func update(camera: Camera3D, mat: Node3D, ui: Control) -> void:
	var start: Vector3 = mat.human.hand_world()
	var phase: String = ui.fish_phase
	var now: float = ui.t
	var raise := .49
	var pull := 0.
	if phase=="aim": raise = .91 if ui.dragging else .76
	if phase=="casting": raise = lerpf(.96,.36,clampf(ui.phase_t/.28,0.,1.))
	if phase=="tension":
		raise = .77 if ui.holding else .47
		pull = .24+ui.strain_t*.28+.054*sin(now*15.)
	var axis := (forward*cos(raise)+Vector3.UP*sin(raise)).normalized()
	var end := start+axis*2.32-Vector3.UP*pull
	var pos := target+Vector3.UP*(sin(now*5.)*.018)
	if phase=="casting":
		var cast := clampf(ui.phase_t/.45,0.,1.)
		pos = end.lerp(target,cast)+Vector3.UP*sin(cast*PI)*.68
	if phase=="bite": pos.y -= .105*absf(sin(now*17.))
	if phase=="tension":
		pos += right*sin(now*4.1)*.31 - forward*ui.control_t*.135
		pos.y += sin(now*15.)*.052
	bobber.visible = phase not in ["aim","result"]
	bobber.position = pos
	catch_mesh.visible = phase=="result" and ui.result_payload.get("kind")=="landed"
	if catch_mesh.visible:
		pos = start + forward*.83+Vector3.UP*.13
		catch_mesh.position = pos
		catch_mesh.rotation = Vector3(-1.31,now*3.,sin(now*8.)*.18)
		var fid: String = ui.result_payload.fish
		catch_mesh.scale = Vector3.ONE*(1.3 if fid=="ITEM_HARUAN" else .76 if fid=="ITEM_SEPAT" else 1.)
	ui.rod_c = camera.unproject_position(start)
	ui.zone_c = camera.unproject_position(target)
	filament.clear_surfaces()
	filament.surface_begin(Mesh.PRIMITIVE_TRIANGLES)
	var last := start-axis*.24
	for i in range(10):
		var f := (i+1)*.1
		var next := start+axis*(f*2.32)-Vector3.UP*pull*f*f
		segment(last,next,.023-.016*f,Color(.12,.052,.019) if i%3 else Color(.46,.232,.039),camera.position)
		last = next
	if bobber.visible or catch_mesh.visible:
		for j in range(8):
			var f := (j+1)*.125
			var next := end.lerp(pos,f)-Vector3.UP*sin(f*PI)*(.02 if phase=="tension" else .13)
			segment(last,next,.0055,Color(.88,.91,.77),camera.position)
			last = next
	filament.surface_end()
