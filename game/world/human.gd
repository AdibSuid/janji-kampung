extends Node3D
## Original low-poly humanoid with procedural walk / idle / talk / sit / cast / carry poses.
## Faces -Z at yaw 0. Root origin sits on the ground.

const MK = preload("res://game/world/mesh_kit.gd")

var look: Dictionary = {}
var body_scale: float = 1.0
var width_scale: float = 1.0

var body: Node3D
var head_pivot: Node3D
var arm_l: Node3D
var arm_r: Node3D
var leg_l: Node3D
var leg_r: Node3D
var rod: Node3D
var sack: Node3D
var prop_attach: Node3D

var mode: String = "idle"
var move_speed: float = 0.0
var phase: float = 0.0
var t: float = 0.0
var talk_t: float = 0.0
var _cur_arm_l := 0.0
var _cur_arm_r := 0.0
var _cur_leg_l := 0.0
var _cur_leg_r := 0.0
var _cur_bob := 0.0

func build(p_look: Dictionary) -> void:
	look = p_look
	body_scale = float(look.get("height", 1.0))
	width_scale = float(look.get("width", 1.0))
	scale = Vector3(width_scale, body_scale, width_scale)
	_build_parts()

func _c(key: String, fallback: int) -> Color:
	return MK.col(int(look.get(key, fallback)))

func _build_parts() -> void:
	var shirt := _c("shirt", 0x3e8e86)
	var pants := _c("pants", 0x2d3440)
	var skin := _c("skin", 0xb07a52)
	var shoes := _c("shoes", 0x2a2622)
	var hat_col := _c("hat", 0x1d1f22)

	body = Node3D.new()
	body.name = "Body"
	add_child(body)

	# torso mesh
	var mb := MK.MB.new()
	mb.box(Vector3(0, 0.90, 0), Vector3(0.42, 0.20, 0.25), pants)
	mb.box(Vector3(0, 1.20, 0), Vector3(0.46, 0.52, 0.27), shirt, 0.0, MK.shade(shirt, 0.05))
	# chest accent (pocket / collar)
	mb.box(Vector3(0, 1.42, -0.13), Vector3(0.24, 0.07, 0.04), MK.shade(shirt, 0.18))
	body.add_child(_mesh(mb, "Torso"))

	# legs
	leg_l = _make_leg(-0.12, pants, skin, shoes)
	leg_r = _make_leg(0.12, pants, skin, shoes)
	body.add_child(leg_l)
	body.add_child(leg_r)

	# arms
	arm_l = _make_arm(-1.0, shirt, skin)
	arm_r = _make_arm(1.0, shirt, skin)
	body.add_child(arm_l)
	body.add_child(arm_r)

	# head
	head_pivot = Node3D.new()
	head_pivot.position = Vector3(0, 1.46, 0)
	body.add_child(head_pivot)
	var hb := MK.MB.new()
	hb.box(Vector3(0, 0.04, 0), Vector3(0.14, 0.10, 0.14), skin)  # neck
	hb.box(Vector3(0, 0.21, 0), Vector3(0.27, 0.30, 0.27), skin)
	# simple face features (nose + eyes as small dark facets)
	hb.box(Vector3(0, 0.20, -0.145), Vector3(0.05, 0.06, 0.05), MK.shade(skin, -0.08))
	hb.box(Vector3(-0.07, 0.25, -0.14), Vector3(0.045, 0.03, 0.02), MK.col(0x1d1b18))
	hb.box(Vector3(0.07, 0.25, -0.14), Vector3(0.045, 0.03, 0.02), MK.col(0x1d1b18))
	hb.box(Vector3(0, 0.13, -0.14), Vector3(0.09, 0.02, 0.02), MK.shade(skin, -0.25))
	head_pivot.add_child(_mesh(hb, "Head"))

	var wear: String = look.get("headwear", "cap")
	var wear_mb := MK.MB.new()
	match wear:
		"cap":
			# hair band + baseball cap with brim
			wear_mb.box(Vector3(0, 0.30, 0.04), Vector3(0.285, 0.10, 0.27), MK.col(0x23201d))
			wear_mb.box(Vector3(0, 0.37, 0.0), Vector3(0.29, 0.10, 0.30), hat_col)
			wear_mb.box(Vector3(0, 0.345, -0.20), Vector3(0.26, 0.035, 0.16), MK.shade(hat_col, -0.1))
		"kopiah":
			wear_mb.box(Vector3(0, 0.29, 0.03), Vector3(0.285, 0.10, 0.27), MK.col(0x2b2a28))
			wear_mb.cyl(Vector3(0, 0.36, 0.0), 0.155, 0.145, 0.15, 8, hat_col, 0.0, true, MK.shade(hat_col, 0.1))
		"hijab":
			wear_mb.sphere(Vector3(0, 0.22, 0.015), 0.185, 8, 6, hat_col, Vector3(1.0, 1.08, 1.05))
			wear_mb.box(Vector3(0, 0.02, 0.02), Vector3(0.40, 0.34, 0.26), hat_col, 0.0, MK.shade(hat_col, 0.08))
			wear_mb.box(Vector3(0, -0.20, -0.09), Vector3(0.34, 0.30, 0.14), hat_col)
			# face opening
			wear_mb.box(Vector3(0, 0.22, -0.135), Vector3(0.20, 0.24, 0.08), skin)
		"scarf":
			wear_mb.sphere(Vector3(0, 0.24, 0.02), 0.175, 8, 6, hat_col, Vector3(1.0, 0.95, 1.02))
			wear_mb.box(Vector3(0, 0.29, 0.03), Vector3(0.285, 0.10, 0.27), MK.col(0x2b2724))
			# selendang drape over left shoulder
			wear_mb.box(Vector3(-0.20, 0.02, -0.03), Vector3(0.16, 0.52, 0.30), hat_col)
			wear_mb.box(Vector3(-0.19, 0.26, -0.02), Vector3(0.19, 0.14, 0.33), hat_col)
		"caping":
			wear_mb.box(Vector3(0, 0.30, 0.04), Vector3(0.285, 0.10, 0.27), MK.col(0x2b2724))
			wear_mb.cyl(Vector3(0, 0.40, 0), 0.44, 0.03, 0.16, 10, hat_col, 0.0, false)
			wear_mb.cyl(Vector3(0, 0.50, 0), 0.24, 0.02, 0.14, 8, MK.shade(hat_col, 0.12), 0.0, false)
			wear_mb.cyl(Vector3(0, 0.33, 0), 0.17, 0.16, 0.10, 8, hat_col)
		"apron":
			wear_mb.box(Vector3(0, 0.30, 0.04), Vector3(0.285, 0.10, 0.27), MK.col(0x2b2724))
			wear_mb.box(Vector3(0, 0.37, 0.0), Vector3(0.29, 0.09, 0.30), hat_col)
			# tool belt / apron on the torso
			wear_mb.box(Vector3(0, -0.22, -0.145), Vector3(0.42, 0.50, 0.05), MK.col(0x3a4a5a))
			wear_mb.box(Vector3(0, -0.00, -0.145), Vector3(0.16, 0.12, 0.06), MK.shade(hat_col, 0.15))
		_:
			wear_mb.box(Vector3(0, 0.31, 0.04), Vector3(0.285, 0.11, 0.27), MK.col(0x23201d))
	if wear != "none":
		head_pivot.add_child(_mesh(wear_mb, "Headwear"))

	# Mat's sling bag for a readable silhouette
	if look.get("bag", false):
		var bb := MK.MB.new()
		var bagc := _c("bag_color", 0xe0a526)
		bb.beam(Vector3(-0.24, 1.44, -0.15), Vector3(0.26, 0.98, 0.5), 0.055, MK.shade(bagc, -0.15), 0.03)
		bb.box(Vector3(0.31, 0.92, 0.06), Vector3(0.16, 0.28, 0.34), bagc)
		bb.box(Vector3(0.36, 1.0, 0.06), Vector3(0.04, 0.08, 0.30), MK.shade(bagc, 0.22))
		body.add_child(_mesh(bb, "SlingBag"))
	if look.get("towel", false):
		var tb := MK.MB.new()
		tb.box(Vector3(0.23, 1.30, -0.02), Vector3(0.08, 0.42, 0.30), MK.col(0xe9e2cf))
		body.add_child(_mesh(tb, "Towel"))

	# fishing rod (hidden until needed), attached to right arm pivot
	rod = Node3D.new()
	rod.position = Vector3(0, -0.66, 0)
	rod.visible = false
	var rb := MK.MB.new()
	rb.beam(Vector3(0, 0, 0.2), Vector3(0, 1.55, -1.25), 0.035, MK.col(0x6b4a2b))
	rb.beam(Vector3(0, 0, 0.25), Vector3(0, 0, -0.22), 0.05, MK.col(0x3a2f27))
	rod.add_child(_mesh(rb, "RodMesh"))
	arm_r.add_child(rod)

	# carried paddy sack on the shoulder (hidden by default)
	sack = Node3D.new()
	sack.position = Vector3(0.05, 1.62, 0.05)
	sack.visible = false
	var sb := MK.MB.new()
	sb.box(Vector3(0, 0.08, 0.05), Vector3(0.36, 0.62, 0.46), MK.col(0xd9c08a))
	sb.box(Vector3(0, 0.38, 0.05), Vector3(0.20, 0.10, 0.20), MK.col(0xb89a63))
	sack.add_child(_mesh(sb, "SackMesh"))
	body.add_child(sack)

	prop_attach = Node3D.new()
	prop_attach.name = "PropAttach"
	arm_r.add_child(prop_attach)

func _mesh(mb: MK.MB, n: String) -> MeshInstance3D:
	var mi := mb.commit(self, n)
	# reparent-safe: commit added to self; move to caller's parent via return and manual add is messy.
	# Instead build via a detached holder.
	remove_child(mi)
	return mi

func _make_leg(x: float, pants: Color, _skin: Color, shoes: Color) -> Node3D:
	var pivot := Node3D.new()
	pivot.position = Vector3(x, 0.92, 0)
	var mb := MK.MB.new()
	mb.box(Vector3(0, -0.24, 0), Vector3(0.19, 0.48, 0.21), pants)
	mb.box(Vector3(0, -0.66, 0), Vector3(0.16, 0.42, 0.18), MK.shade(pants, -0.08))
	mb.box(Vector3(0, -0.88, -0.055), Vector3(0.185, 0.11, 0.30), shoes)
	pivot.add_child(_mesh(mb, "Leg"))
	return pivot

func _make_arm(side: float, shirt: Color, skin: Color) -> Node3D:
	var pivot := Node3D.new()
	pivot.position = Vector3(0.30 * side, 1.40, 0)
	var mb := MK.MB.new()
	mb.box(Vector3(0, -0.12, 0), Vector3(0.15, 0.28, 0.16), shirt)
	mb.box(Vector3(0, -0.40, 0), Vector3(0.115, 0.36, 0.125), skin)
	mb.sphere(Vector3(0, -0.62, 0), 0.072, 6, 4, MK.shade(skin, -0.04))
	pivot.add_child(_mesh(mb, "Arm"))
	return pivot

func set_rod(on: bool) -> void:
	rod.visible = on

func set_sack(on: bool) -> void:
	sack.visible = on

## Per-frame procedural animation. `speed` is ground speed in m/s, `anim_mode` overrides base mode when non-empty.
func animate(delta: float, speed: float = 0.0, anim_mode: String = "") -> void:
	t += delta
	move_speed = speed
	var m := anim_mode if anim_mode != "" else ("walk" if speed > 0.15 else "idle")
	var target_leg_l := 0.0
	var target_leg_r := 0.0
	var target_arm_l := 0.0
	var target_arm_r := 0.0
	var target_bob := 0.0
	var lean := 0.0
	match m:
		"walk", "run":
			phase += delta * clampf(3.2 + speed * 1.45, 4.0, 12.5)
			var amp := clampf(speed * 0.19, 0.25, 0.85) if m == "walk" else 0.95
			var s := sin(phase)
			target_leg_l = s * amp
			target_leg_r = -s * amp
			target_arm_l = -s * amp * 0.8
			target_arm_r = s * amp * 0.8
			target_bob = absf(cos(phase)) * (0.035 + amp * 0.03)
			lean = -0.08 if m == "run" else -0.04
		"talk":
			target_arm_r = -0.9 + sin(t * 3.1) * 0.22
			target_arm_l = -1.15 + sin(t * 2.7 + 1.0) * 0.15
			target_bob = sin(t * 1.6) * 0.008
		"cast":
			target_arm_r = -2.25 + sin(t * 1.8) * 0.08
			target_arm_l = -1.15
			lean = 0.06
		"reel":
			target_arm_r = -1.55 + sin(t * 9.0) * 0.10
			target_arm_l = -1.3 + cos(t * 9.0) * 0.08
			lean = -0.05
		"carry":
			target_arm_r = -2.6
			target_arm_l = -2.4
			if speed > 0.15:
				phase += delta * clampf(3.0 + speed * 1.5, 4.0, 9.0)
				var s2 := sin(phase)
				target_leg_l = s2 * 0.45
				target_leg_r = -s2 * 0.45
				target_bob = absf(cos(phase)) * 0.03
			lean = 0.05
		"sit":
			target_leg_l = 1.45
			target_leg_r = 1.45
			target_arm_l = 0.35
			target_arm_r = 0.35
			target_bob = -0.42
		"ride":
			target_leg_l = 0.95
			target_leg_r = 0.80
			target_arm_l = 1.05
			target_arm_r = 1.05
			target_bob = -0.14
			lean = -0.16
		"cheer":
			target_arm_r = -2.7 + sin(t * 7.0) * 0.2
			target_arm_l = -2.5 + cos(t * 7.0) * 0.2
			target_bob = absf(sin(t * 6.0)) * 0.06
		"hold":
			target_arm_r = -1.0
			target_arm_l = -0.9
		"tired":
			target_bob = sin(t * 1.2) * 0.012 - 0.04
			lean = -0.12
		_:  # idle
			target_bob = sin(t * 1.7) * 0.010
			target_arm_l = sin(t * 1.3) * 0.04
			target_arm_r = -sin(t * 1.3) * 0.04
			lean = 0.0
	var k := clampf(delta * 14.0, 0.0, 1.0)
	_cur_leg_l = lerpf(_cur_leg_l, target_leg_l, k)
	_cur_leg_r = lerpf(_cur_leg_r, target_leg_r, k)
	_cur_arm_l = lerpf(_cur_arm_l, target_arm_l, k)
	_cur_arm_r = lerpf(_cur_arm_r, target_arm_r, k)
	_cur_bob = lerpf(_cur_bob, target_bob, k)
	leg_l.rotation.x = _cur_leg_l
	leg_r.rotation.x = _cur_leg_r
	if m == "ride":
		leg_l.rotation.x = _cur_leg_l
		arm_l.rotation.x = _cur_arm_l
		arm_r.rotation.x = _cur_arm_r
	else:
		arm_l.rotation.x = _cur_arm_l
		arm_r.rotation.x = _cur_arm_r
	arm_l.rotation.z = 0.08
	arm_r.rotation.z = -0.08
	body.position.y = _cur_bob
	body.rotation.x = lerpf(body.rotation.x, lean, k)
	head_pivot.rotation.x = lerpf(head_pivot.rotation.x, -lean * 0.5 if m != "carry" else -0.4, k)
	if mode == "sit":
		body.position.y = -0.42
