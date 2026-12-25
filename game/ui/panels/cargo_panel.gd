extends "res://game/ui/panels/modal_base.gd"
## "Pindah muatan": transfer cargo between Mat's bag, a parked vehicle's racks and a grove pickup point.
## Sawit sacks occupy two rack slots and must fit whole in one location.

const Data = preload("res://game/core/game_data.gd")

signal changed_state
signal notice(text: String, kind: String)

var gs
var vkey: String = "bike"
var pickup_available: bool = false
var body: VBoxContainer

func open(state, p_vkey: String, p_pickup: bool, text_scale_val: float = 1.0) -> void:
	gs = state
	vkey = p_vkey
	pickup_available = p_pickup
	text_scale = text_scale_val
	var vname := "Basikal" if vkey == "bike" else "Kapcai"
	_build_frame("Pindah Muatan — %s" % vname, "Bag Mat dan muatan kenderaan berasingan. Guni sawit (2 ruang) mesti muat dalam satu rak dan tidak boleh masuk beg.", 900.0)
	if body == null:
		body = VBoxContainer.new()
		body.add_theme_constant_override("separation", 8)
		content.add_child(body)
	_rebuild()
	visible = true

func _rebuild() -> void:
	for ch in body.get_children():
		body.remove_child(ch)
		ch.queue_free()
	var sc := ScrollContainer.new()
	sc.custom_minimum_size = Vector2(0, 430)
	sc.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	body.add_child(sc)
	var cols := HBoxContainer.new()
	cols.add_theme_constant_override("separation", 14)
	cols.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	sc.add_child(cols)
	# --- left: bag
	var left := VBoxContainer.new()
	left.add_theme_constant_override("separation", 6)
	left.custom_minimum_size = Vector2(400, 0)
	left.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	cols.add_child(left)
	left.add_child(UK.label("Beg Mat (%d/%d)" % [gs.bag_used(), gs.bag_capacity()], int(22 * text_scale), UK.TEAL_D))
	if gs.bag.is_empty():
		left.add_child(UK.label("Beg kosong.", int(18 * text_scale), UK.INK_SOFT))
	for i in gs.bag.size():
		var it: String = gs.bag[i]
		var row := UK.panel(Color(0.97, 0.95, 0.9), 12, 2, Color(0.18, 0.43, 0.42, 0.25), 8, false)
		left.add_child(row)
		var hb := HBoxContainer.new()
		hb.add_theme_constant_override("separation", 6)
		row.add_child(hb)
		var nl := UK.label(Data.item_name(it), int(19 * text_scale), UK.INK)
		nl.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		hb.add_child(nl)
		var item_id: String = it
		if vkey == "bike":
			for rk in [["front", "Depan"], ["rear", "Belakang"]]:
				var b := UK.button(rk[1], int(16 * text_scale), "primary", 40)
				b.custom_minimum_size = Vector2(84, 40)
				var rack: String = rk[0]
				b.disabled = gs.cargo_free("bike", rack) < Data.item_slots(item_id)
				b.pressed.connect(func(): _bag_to_vehicle(item_id, rack))
				hb.add_child(b)
		else:
			var b2 := UK.button("Pindah", int(17 * text_scale), "primary", 40)
			b2.disabled = gs.cargo_free("kapcai", "") < Data.item_slots(item_id)
			b2.pressed.connect(func(): _bag_to_vehicle(item_id, ""))
			hb.add_child(b2)
	# --- right: vehicle racks
	var right := VBoxContainer.new()
	right.add_theme_constant_override("separation", 6)
	right.custom_minimum_size = Vector2(400, 0)
	right.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	cols.add_child(right)
	if vkey == "bike":
		_rack_column(right, "Bakul depan", "front")
		_rack_column(right, "Rak belakang", "rear")
	else:
		_rack_column(right, "Rak kapcai", "")
	# --- pickup waiting sacks
	if pickup_available and int(gs.sawit["waiting"]) > 0:
		var p := UK.panel(Color(0.99, 0.94, 0.8), 12, 2, Color(0.878, 0.647, 0.149, 0.5), 10, false)
		body.add_child(p)
		var hb2 := HBoxContainer.new()
		p.add_child(hb2)
		var lbl := UK.label("Guni sawit menunggu di titik kutipan: %d" % int(gs.sawit["waiting"]), int(19 * text_scale), UK.INK)
		lbl.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		hb2.add_child(lbl)
		var load_btn := UK.button("Muat ke kenderaan", int(18 * text_scale), "accent", 44)
		load_btn.pressed.connect(func(): _load_waiting_sack())
		hb2.add_child(load_btn)

func _rack_column(parent: Control, title: String, rack: String) -> void:
	var cap: int = gs.cargo_cap(vkey, rack)
	parent.add_child(UK.label("%s (%d/%d ruang)" % [title, gs.cargo_used(vkey, rack), cap], int(22 * text_scale), UK.TEAL_D))
	var items: Array = gs.cargo_list(vkey, rack)
	if items.is_empty():
		parent.add_child(UK.label("Kosong.", int(18 * text_scale), UK.INK_SOFT))
	for it in items.duplicate():
		var row := UK.panel(Color(0.97, 0.95, 0.9), 12, 2, Color(0.18, 0.43, 0.42, 0.25), 8, false)
		parent.add_child(row)
		var hb := HBoxContainer.new()
		row.add_child(hb)
		var nl := UK.label(Data.item_name(it), int(19 * text_scale), UK.INK)
		nl.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		hb.add_child(nl)
		var item_id: String = it
		var b := UK.button("Ke beg", int(16 * text_scale), "secondary", 40)
		b.custom_minimum_size = Vector2(84, 40)
		b.disabled = gs.bag_free() < Data.item_slots(item_id)
		b.pressed.connect(func(): _vehicle_to_bag(item_id, rack))
		hb.add_child(b)

func _bag_to_vehicle(item_id: String, rack: String) -> void:
	var bidx: int = gs.bag.find(item_id)
	if bidx == -1:
		_rebuild()
		return
	if gs.cargo_add(vkey, rack, item_id):
		gs.bag.remove_at(bidx)
		gs.emit_signal("changed")
		notice.emit("%s dipindah ke kenderaan." % Data.item_name(item_id), "good")
		changed_state.emit()
	else:
		notice.emit("Ruang rak tidak cukup.", "bad")
	_rebuild()

func _vehicle_to_bag(item_id: String, rack: String) -> void:
	if Data.item_slots(item_id) > 1:
		notice.emit("Guni tidak muat dalam beg.", "bad")
		_rebuild()
		return
	if gs.bag_free() < Data.item_slots(item_id):
		notice.emit("Ruang beg penuh.", "bad")
		_rebuild()
		return
	if gs.cargo_remove(vkey, rack, item_id):
		gs.bag.append(item_id)
		gs.emit_signal("changed")
		notice.emit("%s dipindah ke beg." % Data.item_name(item_id), "good")
		changed_state.emit()
	_rebuild()

func _load_waiting_sack() -> void:
	if int(gs.sawit["waiting"]) <= 0:
		return
	# capacity check before taking
	var can := false
	if vkey == "bike":
		can = gs.cargo_free("bike", "front") >= 2 or gs.cargo_free("bike", "rear") >= 2
	else:
		can = gs.cargo_free("kapcai", "") >= 2
	if not can:
		notice.emit("Ruang penuh — guni sawit belum muat dalam satu rak.", "bad")
		_rebuild()
		return
	gs.sawit_take_waiting()
	var res: String = gs.load_sack_to_vehicle(vkey)
	if res == "":
		gs.sawit["waiting"] = int(gs.sawit["waiting"]) + 1
		notice.emit("Ruang penuh — guni sawit kekal di titik kutipan.", "bad")
	else:
		notice.emit("Guni sawit dimuatkan ke kenderaan.", "good")
		changed_state.emit()
	_rebuild()
