extends Node3D
## Stage each gesture at the actual tree or court. The picking targets follow
## projected geometry. Objects are pooled for subsequent visits.
const MK = preload("res://game/world/mesh_kit.gd")
const Data = preload("res://game/core/game_data.gd")
var produce: Array[MeshInstance3D] = []
var ball: MeshInstance3D
var original: Node3D
var previous_kicks := 0

func _ready() -> void:
	for j in 5:
		var mesh := MK.MB.new()
		for k in 7:
			var p := Vector3(.092*cos(k*2.4),.093*sin(k*2.4),.031*k)
			mesh.sphere(p,.106,7,5,MK.col([0xcc4920,0xe17a17,0x9e3520][k%3]),Vector3(.82,1.11,.78))
		plant_leaf(mesh)
		produce.append(mesh.commit(self,"Tandan"))
	var net := MK.MB.new()
	for j in 5:
		var d := Vector3(cos(j*1.26),0,sin(j*1.26))
		for i in 10:
			var a := i*TAU*.1
			var b := (i+1)*TAU*.1
			net.beam((d*cos(a)+Vector3.UP*sin(a))*.129,(d*cos(b)+Vector3.UP*sin(b))*.129,.017,MK.col(0xe6ae3a))
	ball = net.commit(self,"Raga")
	visible = false

func plant_leaf(mesh: MK.MB) -> void:
	mesh.quad(Vector3.UP*.11,Vector3(.06,.24,.04),Vector3(.28,.3,.05),Vector3(.17,.19,.1),MK.col(0x627d29))

func start(kind: String, center: Vector3, camera: Camera3D, ui: Control, mat: Node3D, source: Node3D=null) -> void:
	visible = true
	original = source
	ball.visible = kind=="takraw"
	previous_kicks=0
	for fruit in produce: fruit.visible = false
	mat.human.visible = ball.visible
	if ball.visible:
		camera.position = center+Vector3(2.9,1.45,-3.25)
		camera.fov = 43.
		camera.look_at(center+Vector3(0,1.,-.64))
		mat.human.rotation.y = 0.
		return
	if kind=="rubber":
		camera.position = center+Vector3(0,1.,-1.11)
		camera.fov = 44.
		camera.look_at(center+Vector3.UP)
		return
	var oil := kind=="sawit"
	camera.position = center+Vector3(0,1.19,3.14 if oil else 4.77)
	camera.fov = 50.
	camera.look_at(center+Vector3.UP*2.05)
	var points := [Vector3(-.61,2.23,.47),Vector3(.58,2.34,.35),Vector3(.06,1.89,.68)] if oil else [Vector3(-1.24,2.43,1.29),Vector3(-.31,2.72,1.87),Vector3(.98,2.69,1.59),Vector3(-.67,1.78,1.17),Vector3(.49,2.03,1.38)]
	for i in points.size():
		produce[i].position = center+points[i]
		produce[i].visible = true
		ui.targets[i].pos = camera.unproject_position(produce[i].position)
		ui.targets[i].r = 53. if oil else 45.

func update(ui: Control, mat: Node3D, camera: Camera3D) -> void:
	if not visible: return
	if original: original.visible = false
	if ball.visible:
		var height: float = absf(ui.takraw_marker-ui.takraw_zone_c)
		ball.position = mat.position+Vector3(.24,.58+height*3.14,-.63)
		ball.rotate_x(.09)
		if previous_kicks!=ui.takraw_attempts:
			previous_kicks = ui.takraw_attempts
			mat.human.kick = .5
	elif original:
		for i in ui.targets.size():
			produce[i].visible = not ui.targets[i].hit
			ui.targets[i].pos = camera.unproject_position(produce[i].position)

func finish(mat: Node3D) -> void:
	if not visible: return
	visible = false
	mat.human.visible = true
	mat.human.rotation.y = mat.facing_yaw
	if original:
		original.visible = true
		original=null
