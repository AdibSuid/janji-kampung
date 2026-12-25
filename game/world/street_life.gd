extends RefCounted
## Small independent movement loops around the lane, market and kenduri.
const MK = preload("res://game/world/mesh_kit.gd")
const Human = preload("res://game/world/human.gd")
const COOPS := [Vector3(-125,0,3.78),Vector3(19,0,-4.14),Vector3(-54,0,-7)]
const SHOPS := ["Dobi Cergas","Kain Batik","Dapur Ina","Gunting Rambut","Jahit Salmah","Kopi Ais","Kedai Kasut","Klinik","Alat Tulis","Kedai Jam","Kedai Buku","Foto Seri","Kedai Emas","Pasar Mini","Kedai Kek","Jahit Hassan","Optik","Ais Kacang","Kedai Ubat","Kasut Sekolah","Roti Panas"]
var birds: Array[MeshInstance3D] = []
var crowd: Array[Human] = []
var clock := 0.
var fed := false

func build(parent: Node3D, market: Node3D, tent: Node3D) -> void:
	for center: Vector3 in COOPS:
		for j in 4:
			var b := MK.model(parent,"ayam" if j==0 else "anak_ayam",center)
			b.scale = Vector3.ONE * [1.06,.49,.39,.53][j]
			b.visibility_range_end = 34.
			birds.append(b)
	for row: Array in [[market,"peniaga",122.2,303.34,-1.57,.96],[market,"penjaja",133.8,304.47,1.57,1.06],[market,"tetamu",122.2,316.,-1.57,1.01],[market,"jiran",133.8,322.,1.57,.91],[tent,"jiran",129.7,328.,-1.65,.98],[tent,"tetamu",126.4,331.,1.25,1.04],[parent,"tetamu",124.1,279.,0.,.97],[parent,"jiran",132.1,290.,PI,.96]]:
		var resident := Human.new()
		row[0].add_child(resident)
		resident.build(row[1],row[5],row[5])
		resident.position = Vector3(row[2],.055,row[3])
		resident.rotation.y = row[4]
		crowd.append(resident)

func tick(dt: float, focus: Vector3) -> void:
	clock += dt
	for i in birds.size():
		var home: Vector3 = COOPS[i/4]
		var near := focus.distance_squared_to(home)
		if near>1444.: continue
		var t := clock*.57+i*1.8
		var b := birds[i]
		var feeding := fed and i<4
		var path := Vector3(cos(t)*1.34,0,sin(t*2)*.49)
		var step := Vector3(-sin(t)*1.34,0,cos(t*2)*.98)
		var avoid := (home+path-focus).limit_length(.84)
		var goal := home+path*(.31 if feeding else 1.)
		if near<5: goal += avoid
		goal.y = .022+absf(sin(t*18))*.016
		b.position = b.position.lerp(goal,minf(dt*4.,1.))
		b.rotation.y = lerp_angle(b.rotation.y,atan2(step.x,step.z),minf(1.,dt*6.))
		b.rotation.x = maxf(0.,sin(t*6.))**4*(.64 if feeding else .28)
	for i in crowd.size():
		var h := crowd[i]
		if not h.is_visible_in_tree() or focus.distance_squared_to(h.position)>3600.: continue
		if i<6:
			h.animate(dt,0.,"work" if sin(clock*1.32+i)>.0 else "idle")
		else:
			var phase := (clock+i*6.7)*.18
			var velocity := 1.08*cos(phase)
			h.position.z = (279. if i==6 else 290.)+sin(phase)*6.
			h.rotation.y = lerp_angle(h.rotation.y,PI if velocity>0 else 0.,minf(dt*6.,1.))
			h.animate(dt,absf(velocity),"walk" if absf(velocity)>.18 else "idle")

func facade(mb: MK.MB, parent: Node3D, front: Vector3, direction: int, index: int, color: Color) -> void:
	var p := front+Vector3(direction*2.125,2.62,0)
	var title := MK.label(parent,SHOPS[index],p,direction*PI*.5,54,Color("fff1c6"),.005,5)
	title.visibility_range_end = 39.
	mb.set_xf(front,direction*PI*.5)
	for j in 20:
		var x := (j-10)*.398
		var c := color if j%2 else MK.col(0xf5daaa)
		mb.quad(Vector3(x,2.82,.0),Vector3(x+.398,2.82,.0),Vector3(x+.398,2.81,2.1),Vector3(x,2.81,2.1),c)
		mb.tri(Vector3(x,2.48,2.11),Vector3(x+.398,2.48,2.11),Vector3(x+.199,2.33,2.105),c)
	for j in 3:
		var x := -3.54+j*.24
		mb.quad(Vector3(x,.08,.038),Vector3(x+.21,.08,.038),Vector3(x+.21,2.52,.038),Vector3(x,2.52,.038),color.darkened(j*.12))
	mb.reset_xf()
	var pot := MK.model(parent,"pasu",front+Vector3(direction*1.56,.084,3.12 if index%3 else -3.1))
	pot.scale = Vector3.ONE*(1.14+index%3*.18)
	pot.visibility_range_end = 44.
