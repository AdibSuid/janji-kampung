extends "res://game/ui/panels/modal_base.gd"
## Mat's bag, permanent tools, vehicle cargo and owned upgrades.

const Data = preload("res://game/core/game_data.gd")

var gs
var body: VBoxContainer

func open(state, text_scale_val: float = 1.0) -> void:
	gs = state
	text_scale = text_scale_val
	_build_frame("Beg Mat", "Jam dijeda semasa beg dibuka.", 820.0)
	if body == null:
		body = VBoxContainer.new()
		body.add_theme_constant_override("separation", 8)
		content.add_child(body)
	for ch in body.get_children():
		body.remove_child(ch)
		ch.queue_free()
	_fill()
	visible = true

func _fill() -> void:
	var sc := ScrollContainer.new()
	sc.custom_minimum_size = Vector2(0, 430)
	sc.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	body.add_child(sc)
	var vb := VBoxContainer.new()
	vb.add_theme_constant_override("separation", 10)
	vb.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	sc.add_child(vb)
	# cash row
	var cash_row := HBoxContainer.new()
	vb.add_child(cash_row)
	cash_row.add_child(UK.label("Tunai", int(20 * text_scale), UK.INK_SOFT))
	cash_row.add_child(UK.spacer(12, 0))
	cash_row.add_child(UK.label(Data.format_rm(gs.cash_sen), int(30 * text_scale), UK.TEAL_D))
	cash_row.add_child(UK.spacer(24, 0))
	cash_row.add_child(UK.label("Beg %d/%d ruang" % [gs.bag_used(), gs.bag_capacity()], int(20 * text_scale), UK.INK))
	vb.add_child(UK.hsep())
	# bag slots grid
	var grid := GridContainer.new()
	grid.columns = 2
	grid.add_theme_constant_override("h_separation", 10)
	grid.add_theme_constant_override("v_separation", 8)
	vb.add_child(grid)
	for i in gs.bag_capacity():
		var slot := UK.panel(Color(0.97, 0.95, 0.9), 12, 2, Color(0.18, 0.43, 0.42, 0.3), 10, false)
		slot.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		slot.custom_minimum_size = Vector2(360, 62)
		grid.add_child(slot)
		var sb := HBoxContainer.new()
		slot.add_child(sb)
		if i < gs.bag.size():
			var it: String = gs.bag[i]
			sb.add_child(UK.label(Data.item_name(it), int(21 * text_scale), UK.INK))
			var sp := Control.new()
			sp.size_flags_horizontal = Control.SIZE_EXPAND_FILL
			sb.add_child(sp)
			var val := Data.sell_sen(it)
			sb.add_child(UK.label(Data.format_rm(val) if val > 0 else "—", int(19 * text_scale), UK.INK_SOFT))
			var icon := ColorRect.new()
			icon.color = _item_color(it)
			icon.custom_minimum_size = Vector2(14, 34)
			sb.add_child(icon)
		else:
			sb.add_child(UK.label("Kosong", int(20 * text_scale), Color(0.5, 0.48, 0.44)))
	# tools
	vb.add_child(UK.label("Peralatan kekal: Joran pancing (tidak makan ruang beg)", int(18 * text_scale), UK.INK_SOFT))
	vb.add_child(UK.hsep())
	# vehicles
	for vkey in ["bike", "kapcai"]:
		var vname := "Basikal" if vkey == "bike" else "Kapcai"
		var where := str(gs.vehicles[vkey].get("parked_at", "Rumah"))
		var head := "%s — %s · %s" % [vname, gs.vehicle_cargo_summary(vkey), where]
		vb.add_child(UK.label(head, int(21 * text_scale), UK.INK))
		var items_text := ""
		if vkey == "bike":
			var f: Array = gs.cargo_list("bike", "front")
			var r: Array = gs.cargo_list("bike", "rear")
			items_text = "Bakul depan: %s · Rak belakang: %s" % [_names(f), _names(r)]
		else:
			items_text = "Rak: %s" % _names(gs.cargo_list("kapcai", ""))
		vb.add_child(UK.label(items_text, int(17 * text_scale), UK.INK_SOFT))
	# upgrades
	vb.add_child(UK.hsep())
	var owned: Array = []
	for u in Data.UPGRADE_ORDER:
		if bool(gs.upgrades.get(u, false)):
			owned.append(Data.UPGRADES[u]["name"])
	vb.add_child(UK.label("Naik taraf dimiliki: " + (", ".join(owned) if not owned.is_empty() else "belum ada"), int(18 * text_scale), UK.INK_SOFT))

func _names(items: Array) -> String:
	if items.is_empty():
		return "kosong"
	var parts: Array = []
	for it in items:
		parts.append(Data.item_name(it))
	return ", ".join(parts)

func _item_color(it: String) -> Color:
	match it:
		"ITEM_PUYU": return Color(0.45, 0.52, 0.5)
		"ITEM_SEPAT": return Color(0.72, 0.76, 0.78)
		"ITEM_HARUAN": return Color(0.42, 0.36, 0.26)
		"ITEM_LAMPAM": return Color(0.8, 0.72, 0.62)
		"ITEM_LATEX": return Color(0.95, 0.94, 0.88)
		"ITEM_FRUIT": return Color(0.85, 0.35, 0.22)
		"ITEM_SAWIT_SACK": return Color(0.8, 0.65, 0.4)
	return Color(0.6, 0.6, 0.6)
