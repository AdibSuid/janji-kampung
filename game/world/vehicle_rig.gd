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
	wheel_radius = .34 if kind=="bike" else .27
	MK.model(self,"basikal" if kind=="bike" else "kapcai")
	var wheel := "roda_besi" if kind=="bike" else "roda_moto"
	wheel_front = MK.model(self,wheel,Vector3(0,wheel_radius,-.56))
	wheel_rear = MK.model(self,wheel,Vector3(0,wheel_radius,.56))
	cargo_root = Node3D.new()
	cargo_root.name = "Cargo"
	add_child(cargo_root)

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
		_place_cargo(main_cargo, Vector3(0, 0.805, 0.81), 2, 0.4)

func _place_cargo(items: Array, base: Vector3, per_row: int, span: float) -> void:
	if items.is_empty():
		return
	var mb := MK.MB.new()
	var idx := 0
	var sack_count := 0
	for it in items:
		if it == "ITEM_SAWIT_SACK":
			var off := Vector3(0,sack_count*.45,0)
			MK.model(cargo_root,"guni",base+off).scale = Vector3.ONE*.8
			sack_count += 1
			continue
		var col_i := idx % per_row
		var row := idx / per_row
		var off2 := Vector3((col_i - (per_row - 1) * 0.5) * span * 0.55, 0.08, (row - 0.3) * 0.24)
		match it:
			"ITEM_PUYU", "ITEM_HARUAN", "ITEM_SEPAT", "ITEM_LAMPAM":
				mb.sphere(base+off2,.091,7,5,MK.col(0x869998),Vector3(.74,.62,1.71))
				mb.tri(base+off2+Vector3.BACK*.1,base+off2+Vector3(.072,0,.2),base+off2+Vector3(-.072,0,.2),MK.col(0x53656a))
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
