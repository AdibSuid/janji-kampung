extends Node3D
## Original low-poly bicycle and kapcai visuals with spinnable wheels and visible cargo.

const MK = preload("res://game/world/mesh_kit.gd")

var kind: String = "bike"   # "bike" | "kapcai"
var wheel_front: Node3D
var wheel_rear: Node3D
var cargo_root: Node3D
var cargo_sig: String = ""
var wheel_radius := 0.34

func build(p_kind: String) -> void:
	kind = p_kind
	name = "Vehicle_" + kind
	var mb := MK.MB.new()
	if kind == "bike":
		wheel_radius = 0.34
		_build_bike(mb)
	else:
		wheel_radius = 0.27
		_build_kapcai(mb)
	mb.commit(self, "Body")
	wheel_front = _make_wheel(Vector3(0, wheel_radius, -0.56), wheel_radius, kind == "kapcai")
	wheel_rear = _make_wheel(Vector3(0, wheel_radius, 0.56), wheel_radius, kind == "kapcai")
	add_child(wheel_front)
	add_child(wheel_rear)
	cargo_root = Node3D.new()
	cargo_root.name = "Cargo"
	add_child(cargo_root)

func _make_wheel(pos: Vector3, r: float, thick_tire: bool) -> Node3D:
	var w := Node3D.new()
	w.position = pos
	var mb := MK.MB.new()
	var tire_w := 0.11 if thick_tire else 0.055
	var tire_r := r
	var rim_r := r - (0.09 if thick_tire else 0.045)
	# tyre as low-poly ring (cylinder along X)
	mb.set_basis(Basis(Vector3(0, 0, 1), PI * 0.5), Vector3.ZERO)
	mb.cyl(Vector3(0, -tire_w * 0.5, 0), tire_r, tire_r, tire_w, 12, MK.col(0x222222), 0.0, true, MK.col(0x2c2c2c))
	mb.cyl(Vector3(0, tire_w * 0.5 - 0.01, 0), rim_r, rim_r, 0.02, 12, MK.col(0xb9b9b2), 0.0, true, MK.col(0xc9c9c2))
	mb.reset_xf()
	# spokes (thin beams)
	for i in range(4):
		var a := float(i) * PI / 4.0
		var d := Vector3(0, sin(a), cos(a)) * rim_r
		mb.beam(-d, d, 0.025, MK.col(0xd9d9d2))
	mb.cyl(Vector3(0, 0, 0), 0.06, 0.06, 0.14, 6, MK.col(0x8a8a84))
	mb.commit(w, "Wheel")
	return w

func _build_bike(mb: MK.MB) -> void:
	var frame := MK.col(0x2f7d74)
	var frame_l := MK.col(0x3e8e86)
	var dark := MK.col(0x2a2a2a)
	var metal := MK.col(0xb9b9b2)
	var seat := MK.col(0x4a3528)
	var basket := MK.col(0x9a7a52)
	# rear triangle + seat tube + top tube + down tube
	var rear_hub := Vector3(0, 0.34, 0.56)
	var bb := Vector3(0, 0.36, 0.08)
	var seat_top := Vector3(0, 0.98, 0.24)
	var head_top := Vector3(0, 1.02, -0.40)
	var head_bot := Vector3(0, 0.78, -0.46)
	var front_hub := Vector3(0, 0.34, -0.56)
	mb.beam(bb, seat_top, 0.06, frame)
	mb.beam(seat_top, head_top, 0.06, frame_l)
	mb.beam(bb, head_bot, 0.065, frame_l)
	mb.beam(head_bot, head_top, 0.07, frame)
	mb.beam(head_top, front_hub, 0.055, frame)
	mb.beam(bb, rear_hub + Vector3(0.07, 0, 0), 0.045, frame)
	mb.beam(bb, rear_hub + Vector3(-0.07, 0, 0), 0.045, frame)
	mb.beam(seat_top + Vector3(0, -0.08, 0.02), rear_hub + Vector3(0.07, 0, 0), 0.04, frame)
	mb.beam(seat_top + Vector3(0, -0.08, 0.02), rear_hub + Vector3(-0.07, 0, 0), 0.04, frame)
	# chain guard
	mb.box(Vector3(0.09, 0.36, 0.3), Vector3(0.04, 0.16, 0.6), MK.col(0x333333))
	# seat post + saddle
	mb.beam(seat_top, seat_top + Vector3(0, 0.14, 0.02), 0.045, metal)
	mb.box(seat_top + Vector3(0, 0.19, 0.04), Vector3(0.22, 0.08, 0.34), seat, 0.0, MK.shade(seat, 0.12))
	# handlebar stem + bars + grips
	mb.beam(head_top, head_top + Vector3(0, 0.22, 0.02), 0.05, metal)
	mb.beam(head_top + Vector3(-0.32, 0.22, 0.06), head_top + Vector3(0.32, 0.22, 0.06), 0.045, metal)
	mb.box(head_top + Vector3(-0.34, 0.22, 0.07), Vector3(0.1, 0.07, 0.07), dark)
	mb.box(head_top + Vector3(0.34, 0.22, 0.07), Vector3(0.1, 0.07, 0.07), dark)
	# basket on the front (carries 2-3 slots)
	mb.box(Vector3(0, 0.86, -0.72), Vector3(0.42, 0.32, 0.34), basket, 0.0, MK.col(0xb08c60))
	mb.box(Vector3(0, 1.01, -0.72), Vector3(0.46, 0.05, 0.38), MK.col(0x7a5f3c))
	# rear rack (carries 2-3 slots)
	mb.box(Vector3(0, 0.72, 0.72), Vector3(0.36, 0.05, 0.56), metal, 0.0, MK.col(0xd9d9d2))
	mb.beam(Vector3(0.14, 0.72, 0.9), rear_hub + Vector3(0.08, 0, 0), 0.035, metal)
	mb.beam(Vector3(-0.14, 0.72, 0.9), rear_hub + Vector3(-0.08, 0, 0), 0.035, metal)
	mb.beam(Vector3(0.14, 0.72, 0.5), seat_top + Vector3(0.05, -0.35, 0.05), 0.035, metal)
	mb.beam(Vector3(-0.14, 0.72, 0.5), seat_top + Vector3(-0.05, -0.35, 0.05), 0.035, metal)
	# rear mudguard + lamp
	mb.box(Vector3(0, 0.7, 0.56), Vector3(0.12, 0.04, 0.42), frame)
	# kickstand
	mb.beam(Vector3(0.08, 0.32, 0.34), Vector3(0.24, 0.02, 0.42), 0.035, metal)

func _build_kapcai(mb: MK.MB) -> void:
	var body := MK.col(0xb83a2e)
	var body_d := MK.col(0x8f2c24)
	var dark := MK.col(0x262626)
	var metal := MK.col(0xb9b9b2)
	var seat := MK.col(0x2a2622)
	# main body under-seat (cub style)
	mb.box(Vector3(0, 0.62, 0.18), Vector3(0.28, 0.3, 0.86), body, 0.0, MK.shade(body, 0.08))
	mb.box(Vector3(0, 0.5, 0.28), Vector3(0.22, 0.2, 0.62), body_d)
	# leg shield / front fairing
	mb.box(Vector3(0, 0.68, -0.42), Vector3(0.36, 0.62, 0.16), body, 0.0, MK.shade(body, 0.1))
	mb.box(Vector3(0, 0.92, -0.5), Vector3(0.42, 0.2, 0.22), body_d)
	# headlight
	mb.sphere(Vector3(0, 0.86, -0.62), 0.11, 7, 5, MK.col(0xf7f0c6))
	# front fork + fender
	mb.beam(Vector3(0.09, 0.74, -0.52), Vector3(0.09, 0.27, -0.60), 0.05, metal)
	mb.beam(Vector3(-0.09, 0.74, -0.52), Vector3(-0.09, 0.27, -0.60), 0.05, metal)
	mb.box(Vector3(0, 0.56, -0.60), Vector3(0.18, 0.06, 0.56), body_d)
	# engine block + exhaust
	mb.box(Vector3(0, 0.38, 0.0), Vector3(0.3, 0.26, 0.46), MK.col(0x4a4a4a))
	mb.beam(Vector3(0.17, 0.32, 0.1), Vector3(0.2, 0.3, 0.82), 0.09, MK.col(0x8a8a86))
	# handlebar + mirrors
	mb.beam(Vector3(0, 0.98, -0.44), Vector3(0, 1.12, -0.4), 0.05, dark)
	mb.beam(Vector3(-0.34, 1.12, -0.4), Vector3(0.34, 1.12, -0.4), 0.045, dark)
	mb.box(Vector3(-0.36, 1.12, -0.39), Vector3(0.1, 0.07, 0.07), MK.col(0x111111))
	mb.box(Vector3(0.36, 1.12, -0.39), Vector3(0.1, 0.07, 0.07), MK.col(0x111111))
	mb.beam(Vector3(-0.26, 1.12, -0.4), Vector3(-0.3, 1.32, -0.42), 0.03, dark)
	mb.beam(Vector3(0.26, 1.12, -0.4), Vector3(0.3, 1.32, -0.42), 0.03, dark)
	mb.box(Vector3(-0.3, 1.36, -0.42), Vector3(0.12, 0.08, 0.03), MK.col(0x9fd0e6))
	mb.box(Vector3(0.3, 1.36, -0.42), Vector3(0.12, 0.08, 0.03), MK.col(0x9fd0e6))
	# seat
	mb.box(Vector3(0, 0.86, 0.28), Vector3(0.3, 0.12, 0.72), seat, 0.0, MK.shade(seat, 0.1))
	mb.box(Vector3(0, 0.92, 0.56), Vector3(0.3, 0.12, 0.16), seat)
	# rear rack + carrier box (flat rack)
	mb.box(Vector3(0, 0.8, 0.82), Vector3(0.42, 0.05, 0.6), metal, 0.0, MK.col(0xd9d9d2))
	mb.beam(Vector3(0.16, 0.8, 0.98), Vector3(0.13, 0.3, 0.62), 0.035, metal)
	mb.beam(Vector3(-0.16, 0.8, 0.98), Vector3(-0.13, 0.3, 0.62), 0.035, metal)
	# rear fender + tail light + plate
	mb.box(Vector3(0, 0.62, 0.62), Vector3(0.2, 0.06, 0.5), body_d)
	mb.box(Vector3(0, 0.62, 0.88), Vector3(0.14, 0.08, 0.04), MK.col(0xd94a3a))
	mb.box(Vector3(0, 0.5, 0.9), Vector3(0.2, 0.1, 0.02), MK.col(0x1d1d1d))
	# kickstand
	mb.beam(Vector3(0.12, 0.3, 0.2), Vector3(-0.24, 0.02, 0.24), 0.035, metal)

func spin_wheels(delta: float, speed: float) -> void:
	var ang := speed * delta / wheel_radius
	wheel_front.rotation.x -= ang
	wheel_rear.rotation.x -= ang

## Rebuild the visible cargo from state lists. `front`/`rear` for the bicycle, `cargo` for kapcai.
func sync_cargo(gs) -> void:
	var front: Array = []
	var rear: Array = []
	var main_cargo: Array = []
	if kind == "bike":
		front = gs.cargo_list("bike", "front")
		rear = gs.cargo_list("bike", "rear")
		main_cargo = rear
	else:
		main_cargo = gs.cargo_list("kapcai", "")
	var sig := "%s|%s|%s" % [str(front), str(rear), str(main_cargo)]
	if sig == cargo_sig:
		return
	cargo_sig = sig
	for ch in cargo_root.get_children():
		ch.queue_free()
	if kind == "bike":
		_place_cargo(front, Vector3(0, 0.72, -0.72), 2, 0.36)
		_place_cargo(rear, Vector3(0, 0.76, 0.72), 2, 0.34)
	else:
		_place_cargo(main_cargo, Vector3(0, 0.84, 0.82), 2, 0.4)

func _place_cargo(items: Array, base: Vector3, per_row: int, span: float) -> void:
	if items.is_empty():
		return
	var mb := MK.MB.new()
	var idx := 0
	var sack_count := 0
	for it in items:
		if it == "ITEM_SAWIT_SACK":
			var off := Vector3((sack_count - 0.5) * 0.5, 0.26, 0.0)
			mb.box(base + off, Vector3(0.46, 0.52, 0.42), MK.col(0xc9a96a), 0.1 * sack_count, MK.col(0xd9bc80))
			mb.box(base + off + Vector3(0, 0.27, 0), Vector3(0.2, 0.08, 0.18), MK.col(0xa8894f))
			sack_count += 1
			continue
		var col_i := idx % per_row
		var row := idx / per_row
		var off2 := Vector3((col_i - (per_row - 1) * 0.5) * span * 0.55, 0.08, (row - 0.3) * 0.24)
		match it:
			"ITEM_PUYU", "ITEM_HARUAN", "ITEM_SEPAT", "ITEM_LAMPAM":
				mb.box(base + off2, Vector3(0.2, 0.1, 0.3), MK.col(0x8fa3ad), 0.3 * idx, MK.col(0xb9c7cf))
				mb.box(base + off2 + Vector3(0.12, 0.0, 0.12), Vector3(0.1, 0.06, 0.1), MK.col(0x5f7a86))
			"ITEM_FRUIT":
				mb.sphere(base + off2 + Vector3(0, 0.05, 0), 0.11, 6, 4, MK.col(0xd8452f) if idx % 2 == 0 else MK.col(0xe8a23a))
				mb.sphere(base + off2 + Vector3(0.1, 0.06, 0.05), 0.09, 6, 4, MK.col(0xe8a23a))
			"ITEM_LATEX":
				mb.cyl(base + off2 - Vector3(0, 0.06, 0), 0.1, 0.09, 0.26, 7, MK.col(0xf3efe2), 0.0, true, MK.col(0xffffff))
				mb.cyl(base + off2 + Vector3(0, 0.2, 0), 0.05, 0.05, 0.04, 6, MK.col(0x8a8a84))
			_:
				mb.box(base + off2, Vector3(0.2, 0.16, 0.2), MK.col(0xd9c08a))
		idx += 1
	mb.commit(cargo_root, "CargoMesh")
