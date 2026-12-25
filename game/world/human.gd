extends Node3D
## One weighted skin per actor. A manually advanced tree blends the stride and
## breathing cycles. Activity constraints adjust the resulting local joint poses.
const MK = preload("res://game/world/mesh_kit.gd")
const JOINTS := ["Spine","Head","ArmL","ArmR","ElbowL","ElbowR","LegL","LegR","KneeL","KneeR","FootL","FootR"]
var rig: Node3D
var skeleton: Skeleton3D
var tree: AnimationTree
var skin: MeshInstance3D
var sack: MeshInstance3D
var bones: Dictionary = {}
var pose: Dictionary = {}
var elapsed := 0.0
var stride := 0.0
var blend := 0.0
var cadence := 0.0
var mode := "idle"
var actor := ""
var gesture := ""
var kick := 0.0
var lean := 0.0

func build(person: String, height: float, width: float) -> void:
	actor = person
	scale = Vector3(width,height,width)
	var resource: PackedScene = load("res://game/art/"+person+".glb")
	rig = resource.instantiate()
	add_child(rig)
	skeleton = rig.find_children("*","Skeleton3D")[0]
	skin = rig.find_children("*","MeshInstance3D")[0]
	var dye := StandardMaterial3D.new()
	dye.vertex_color_use_as_albedo = true
	dye.roughness = .83
	dye.metallic_specular = .12
	dye.cull_mode = BaseMaterial3D.CULL_DISABLED
	skin.material_override = dye
	skin.visibility_range_end = 74 if person!="mat" else 0
	for joint: String in JOINTS:
		bones[joint] = skeleton.find_bone(joint)
		pose[joint] = Quaternion.IDENTITY
	var clips := AnimationLibrary.new()
	var player := AnimationPlayer.new()
	add_child(player)
	var graph := AnimationNodeBlendTree.new()
	for clip: String in ["Tenang","Langkah"]:
		clips.add_animation(clip, _cycle(clip=="Langkah"))
		var anim := AnimationNodeAnimation.new()
		anim.animation = clip
		graph.add_node(clip,anim)
	player.add_animation_library("",clips)
	graph.add_node("Gerak",AnimationNodeBlend2.new())
	graph.connect_node("Gerak",0,"Tenang")
	graph.connect_node("Gerak",1,"Langkah")
	graph.connect_node("output",0,"Gerak")
	tree = AnimationTree.new()
	tree.tree_root = graph
	tree.callback_mode_process = AnimationMixer.ANIMATION_CALLBACK_MODE_PROCESS_MANUAL
	add_child(tree)
	tree.anim_player = tree.get_path_to(player)
	tree.active = true
	tree.advance(float(person.hash()%31)/31.0)
	var contact := MeshInstance3D.new()
	var disk := PlaneMesh.new()
	disk.size = Vector2(.95,.69)
	contact.mesh = disk
	contact.position.y = .065
	var material := ShaderMaterial.new()
	var shader := Shader.new()
	shader.code = "shader_type spatial; render_mode unshaded; void fragment(){ ALBEDO=vec3(.023,.016,.008); ALPHA=.51*(1.-smoothstep(.06,.5,length(UV-.5))); }"
	material.shader = shader
	contact.material_override = material
	contact.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	contact.visibility_range_end = 24
	add_child(contact)
	if actor=="mat":
		sack = MK.model(self,"guni",Vector3(.273,1.488,.29))
		sack.rotation.x = -PI*.5
		sack.visible = false

func _cycle(walk: bool) -> Animation:
	var clip := Animation.new()
	clip.length = .59 if walk else 3.3
	clip.loop_mode = Animation.LOOP_LINEAR
	for joint: String in JOINTS:
		var track := clip.add_track(Animation.TYPE_ROTATION_3D)
		clip.track_set_path(track,NodePath(str(get_path_to(skeleton))+":"+joint))
		for k in 17:
			var phase := TAU*k/16.
			var sign_f := -1.0 if joint.ends_with("L") else 1.0
			var swing := sin(phase)*sign_f
			var flex := maxf(0.,cos(phase)*sign_f)
			var r := Vector3.ZERO
			match joint.left(-1):
				"Arm":
					r.x = -.21-.56*swing if walk else -.12+.056*swing
					r.z = sign_f*.076
				"Elbow": r.x = .78-.22*swing if walk else .24
				"Leg": r.x = .21+.64*swing if walk else .034
				"Knee": r.x = -.19-.95*flex if walk else -.07
				"Foot": r.x = -.15-.29*swing+.68*flex if walk else .036
			if joint=="Spine":
				r = Vector3(-.16,.16*sin(phase),cos(phase)*.052) if walk else Vector3(.018*cos(phase),.04*sin(phase),.015*sin(phase))
			if joint=="Head":
				r = Vector3(.104,-.088*sin(phase),0) if walk else Vector3(.037*sin(phase),.115*cos(phase),0)
			clip.rotation_track_insert_key(track,k*clip.length/16.,Quaternion.from_euler(r))
	return clip

func set_sack(on: bool) -> void:
	if sack != null: sack.visible = on

func hand_world() -> Vector3:
	return skeleton.global_transform * (skeleton.get_bone_global_pose(bones.ElbowR)*Vector3(.007,-.3,-.05))

func animate(delta: float, speed: float = 0., action: String = "idle") -> void:
	elapsed += delta
	mode = gesture if gesture!="" else action
	var walk := speed>.15 and mode in ["walk","carry"]
	blend = move_toward(blend,clampf(speed*.35,.36,1.) if walk else 0.,delta*6.8)
	tree.set("parameters/Gerak/blend_amount",blend)
	var step := delta*(clampf(speed*.22+.15,.53,1.28) if walk else 1.)
	tree.advance(step)
	stride += step*TAU/.59
	var angles: Dictionary = {}
	var lift := blend*(.044*absf(cos(stride))-.028)
	var z := 0.
	var wave := sin(elapsed*3.)
	match mode:
		"talk","wave":
			angles.Head = Vector3(.065*sin(5.*elapsed),.1*wave,0)
			angles.ArmR = Vector3(.35+.27*wave,0,.25)
			angles.ElbowR = Vector3(1.12+.24*wave,0,-.26)
			if mode=="wave": angles.ArmR = Vector3(1.62,0,.62)
		"hold","cast","reel","work":
			var tug := .12*sin(elapsed*12.) if mode=="reel" else .04*wave
			angles.Spine = Vector3(.07 if mode=="reel" else -.13,-.17,0)
			angles.ArmR = Vector3(.84+tug,.13,.09)
			angles.ArmL = Vector3(.73,-.45,-.06)
			angles.ElbowR = Vector3(.95+tug,.24,0)
			angles.ElbowL = Vector3(.87-tug,-.41,0)
			angles.Head = Vector3(-.13,.12,0)
			if mode=="work":
				angles.ArmR.x += .48*wave
				angles.Spine.x = -.29+.13*wave
		"carry":
			angles.ArmR = Vector3(1.69,0,.17)
			angles.ElbowR = Vector3(1.47,0,-.24)
			angles.Head = Vector3(0,0,.17)
		"bike","kapcai","sit":
			var bike := mode=="bike"
			cadence += delta*speed*1.47
			lift = .217 if bike else (.134 if mode=="kapcai" else -.432)
			z = .2 if bike else .09
			angles.Spine = Vector3(-.33 if bike else -.13,0,lean)
			for side: String in ["L","R"]:
				var a := (cadence if side=="L" else cadence+PI)
				var pedal := sin(a)*.43 if bike else 0.
				var s := 1 if side=="R" else -1
				angles["Leg"+side] = Vector3(1.20+pedal if bike else 1.44,0,.17*s)
				angles["Knee"+side] = Vector3(-1.3-.5*sin(a)+.26*cos(a) if bike else -1.43,0,0)
				angles["Foot"+side] = Vector3(.1-.25*cos(a) if bike else 0.,0,0)
				angles["Arm"+side] = Vector3(1.09 if mode!="sit" else .44,0,.07*s)
				angles["Elbow"+side] = Vector3(.39,0,0)
	if kick>0.:
		kick = maxf(0.,kick-delta)
		var angle := sin(PI*kick/.5)
		angles.LegR = Vector3(angle*1.76,.45,.23)
		angles.KneeR = Vector3(-.55*angle,0.,.14)
		angles.Spine = Vector3(.13*angle,0.,angle*.21)
	var k := 1.-exp(-delta*19.)
	for joint: String in JOINTS:
		var id: int = bones[joint]
		var q: Quaternion = Quaternion.from_euler(angles[joint]) if angles.has(joint) else skeleton.get_bone_pose_rotation(id)
		pose[joint] = (pose[joint] as Quaternion).slerp(q,k if angles.has(joint) else minf(1.,k*2.4))
		skeleton.set_bone_pose_rotation(id,pose[joint])
	rig.position = rig.position.lerp(Vector3(0,lift,z),k)
