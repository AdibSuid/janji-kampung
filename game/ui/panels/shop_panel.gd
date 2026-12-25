extends "res://game/ui/panels/modal_base.gd"
## Shop modal: Pak Din's kedai (buy / sell), Rahim's bengkel upgrades, and the pasar malam stalls.

const Data = preload("res://game/core/game_data.gd")

signal changed_state
signal notice(text: String, kind: String)

var gs
var vendor: String = "kedai"
var tab: String = "buy"
var tab_row: HBoxContainer
var tab_buttons: Dictionary = {}
var body: VBoxContainer

func open(state, p_vendor: String = "kedai", p_tab: String = "buy", text_scale_val: float = 1.0) -> void:
	gs = state
	vendor = p_vendor
	tab = p_tab
	text_scale = text_scale_val
	var title := "Kedai Runcit Pak Din"
	var sub := "Pak Din membeli semua hasil kampung (ekonomi ringkas). Jam dijeda semasa berniaga."
	if vendor == "workshop":
		title = "Bengkel Rahim"
		sub = "Naik taraf untuk basikal dan kapcai. Jam dijeda semasa berniaga."
	elif vendor == "pasar":
		title = "Pasar Malam"
		sub = "Gerai makanan dan barang kecil. Jam dijeda semasa membeli-belah."
	_build_frame(title, sub, 860.0)
	if vendor == "kedai" and tab_row == null:
		tab_row = HBoxContainer.new()
		tab_row.add_theme_constant_override("separation", 8)
		content.add_child(tab_row)
		for t in [["buy", "Beli"], ["sell", "Jual hasil"]]:
			var b := UK.button(t[1], 21, "secondary", 46)
			b.size_flags_horizontal = Control.SIZE_EXPAND_FILL
			var tid: String = t[0]
			b.pressed.connect(func():
				tab = tid
				_refresh())
			tab_row.add_child(b)
			tab_buttons[tid] = b
	elif vendor != "kedai" and tab_row != null:
		tab_row.visible = false
	if body == null:
		body = VBoxContainer.new()
		body.add_theme_constant_override("separation", 8)
		content.add_child(body)
	if vendor == "kedai" and tab_row != null:
		tab_row.visible = true
	_refresh()
	visible = true

func _refresh() -> void:
	if tab_row != null and vendor == "kedai":
		for tid in tab_buttons.keys():
			var b: Button = tab_buttons[tid]
			b.add_theme_stylebox_override("normal", UK.sb(UK.TEAL if tid == tab else UK.CREAM, 14, 2, UK.TEAL, 0))
			b.add_theme_color_override("font_color", UK.CREAM if tid == tab else UK.INK)
			b.add_theme_color_override("font_hover_color", UK.CREAM if tid == tab else UK.INK)
	for ch in body.get_children():
		body.remove_child(ch)
		ch.queue_free()
	# cash line
	var cash := HBoxContainer.new()
	body.add_child(cash)
	cash.add_child(UK.label("Tunai Mat: ", int(19 * text_scale), UK.INK_SOFT))
	cash.add_child(UK.label(Data.format_rm(gs.cash_sen), int(26 * text_scale), UK.TEAL_D))
	cash.add_child(UK.spacer(20, 0))
	cash.add_child(UK.label("Beg %d/%d" % [gs.bag_used(), gs.bag_capacity()], int(18 * text_scale), UK.INK_SOFT))
	match vendor:
		"kedai":
			if tab == "buy":
				_fill_kedai_buy()
			else:
				_fill_kedai_sell()
		"workshop":
			_fill_workshop()
		"pasar":
			_fill_pasar()

func _row(parent: Control) -> PanelContainer:
	var p := UK.panel(Color(0.97, 0.95, 0.9), 14, 2, Color(0.18, 0.43, 0.42, 0.25), 10, false)
	parent.add_child(p)
	return p

func _fill_kedai_buy() -> void:
	# meal
	var r := _row(body)
	var hb := HBoxContainer.new()
	r.add_child(hb)
	var v := VBoxContainer.new()
	v.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	hb.add_child(v)
	v.add_child(UK.label("Nasi lauk (makan di kedai)", int(21 * text_scale), UK.INK))
	v.add_child(UK.label("RM3.00 · Makanan pilihan, bukan wajib.", int(16 * text_scale), UK.INK_SOFT))
	var b := UK.button("Beli  RM3", int(19 * text_scale), "accent", 46)
	b.disabled = gs.cash_sen < Data.MEAL_SEN
	b.pressed.connect(func():
		var res: String = gs.buy_meal()
		if res == "ok":
			notice.emit("Sedap! Nasi lauk RM3.00.", "good")
			changed_state.emit()
		else:
			notice.emit("Duit tak cukup.", "bad")
		_refresh())
	hb.add_child(b)
	# bag upgrade
	var owned: bool = bool(gs.upgrades.get("UPG_BAG_6", false))
	r = _row(body)
	hb = HBoxContainer.new()
	r.add_child(hb)
	v = VBoxContainer.new()
	v.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	hb.add_child(v)
	v.add_child(UK.label(Data.UPGRADES["UPG_BAG_6"]["name"], int(21 * text_scale), UK.INK))
	v.add_child(UK.label("RM12.00 · " + str(Data.UPGRADES["UPG_BAG_6"]["desc"]), int(16 * text_scale), UK.INK_SOFT))
	b = UK.button("Dimiliki" if owned else "Beli  RM12", int(19 * text_scale), "accent", 46)
	b.disabled = owned or gs.cash_sen < 1200
	if not owned:
		b.pressed.connect(func():
			var res: String = gs.buy_upgrade("UPG_BAG_6")
			if res == "ok":
				notice.emit("Beg Mat kini 6 ruang!", "good")
				changed_state.emit()
			else:
				notice.emit("Duit tak cukup." if res == "poor" else "Sudah dimiliki.", "bad")
			_refresh())
	hb.add_child(b)
	var note := UK.label("Pak Din juga membeli ikan, buah, lateks dan guni sawit di kaunter kedai (07:00–17:00).", int(16 * text_scale), UK.INK_SOFT)
	note.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	body.add_child(note)

func _fill_kedai_sell() -> void:
	var counts := {}
	var order: Array = []
	for it in gs.bag:
		if Data.sell_sen(it) > 0:
			if not counts.has(it):
				counts[it] = 0
				order.append(it)
			counts[it] = int(counts[it]) + 1
	if order.is_empty():
		var l := UK.label("Tiada hasil untuk dijual dalam beg.\nPancing di parit, petik buah di dusun, korek lateks atau kumpul sawit dahulu.", int(19 * text_scale), UK.INK_SOFT)
		l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		body.add_child(l)
		body.add_child(UK.label("Hasil dalam kenderaan: pindahkan ke beg dahulu melalui “Pindah muatan”.", int(16 * text_scale), UK.INK_SOFT))
		return
	for it in order:
		var r := _row(body)
		var hb := HBoxContainer.new()
		r.add_child(hb)
		var v := VBoxContainer.new()
		v.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		hb.add_child(v)
		v.add_child(UK.label("%s ×%d" % [Data.item_name(it), int(counts[it])], int(21 * text_scale), UK.INK))
		v.add_child(UK.label("%s setiap satu" % Data.format_rm(Data.sell_sen(it)), int(16 * text_scale), UK.INK_SOFT))
		var item_id: String = it
		var b1 := UK.button("Jual 1  (%s)" % Data.format_rm(Data.sell_sen(it)), int(18 * text_scale), "accent", 46)
		b1.pressed.connect(func():
			if gs.sell_item(item_id) == "ok":
				notice.emit("%s dijual: +%s" % [Data.item_name(item_id), Data.format_rm(Data.sell_sen(item_id))], "good")
				changed_state.emit()
			_refresh())
		hb.add_child(b1)
		var b2 := UK.button("Jual semua", int(18 * text_scale), "primary", 46)
		b2.pressed.connect(func():
			var total := 0
			var n := 0
			while gs.bag_remove(item_id):
				gs.earn(Data.sell_sen(item_id))
				total += Data.sell_sen(item_id)
				n += 1
			if n > 0:
				notice.emit("%d × %s dijual: +%s" % [n, Data.item_name(item_id), Data.format_rm(total)], "good")
				changed_state.emit()
			_refresh())
		hb.add_child(b2)

func _fill_workshop() -> void:
	for uid in ["UPG_BICYCLE_6", "UPG_KAPCAI_8", "UPG_KAPCAI_HANDLING"]:
		var up: Dictionary = Data.UPGRADES[uid]
		var owned: bool = bool(gs.upgrades.get(uid, false))
		var r := _row(body)
		var hb := HBoxContainer.new()
		r.add_child(hb)
		var v := VBoxContainer.new()
		v.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		hb.add_child(v)
		v.add_child(UK.label(str(up["name"]), int(21 * text_scale), UK.INK))
		var dl := UK.label("%s · %s" % [Data.format_rm(int(up["price_sen"])), str(up["desc"])], int(16 * text_scale), UK.INK_SOFT)
		dl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		v.add_child(dl)
		var b := UK.button("Dimiliki" if owned else "Beli  %s" % Data.format_rm(int(up["price_sen"])), int(19 * text_scale), "accent", 46)
		b.disabled = owned or gs.cash_sen < int(up["price_sen"])
		var upgrade_id: String = uid
		if not owned:
			b.pressed.connect(func():
				var res: String = gs.buy_upgrade(upgrade_id)
				if res == "ok":
					notice.emit("%s dipasang!" % str(uk_name_for(upgrade_id)), "good")
					changed_state.emit()
				else:
					notice.emit("Duit tak cukup." if res == "poor" else "Sudah dimiliki.", "bad")
				_refresh())
		hb.add_child(b)
	var note := UK.label("Kendalian kapcai yang ditala memberi stereng lebih lincah di jalan basah (kelajuan tertinggi tidak berubah).", int(16 * text_scale), UK.INK_SOFT)
	note.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	body.add_child(note)

func uk_name_for(uid: String) -> String:
	return str(Data.UPGRADES[uid]["name"])

func _fill_pasar() -> void:
	var r := _row(body)
	var hb := HBoxContainer.new()
	r.add_child(hb)
	var v := VBoxContainer.new()
	v.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	hb.add_child(v)
	v.add_child(UK.label("Nasi lauk pasar malam", int(21 * text_scale), UK.INK))
	v.add_child(UK.label("RM3.00 · Gerai makanan panas-panas.", int(16 * text_scale), UK.INK_SOFT))
	var b := UK.button("Beli  RM3", int(19 * text_scale), "accent", 46)
	b.disabled = gs.cash_sen < Data.MEAL_SEN
	b.pressed.connect(func():
		if gs.buy_meal() == "ok":
			gs.add_memory("M_PASAR_MAKAN")
			notice.emit("Nasi lauk pasar malam: sedap!", "good")
			changed_state.emit()
		else:
			notice.emit("Duit tak cukup.", "bad")
		_refresh())
	hb.add_child(b)
	r = _row(body)
	hb = HBoxContainer.new()
	r.add_child(hb)
	v = VBoxContainer.new()
	v.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	hb.add_child(v)
	var bought_kuih: bool = gs.daily_count("pasar_kuih") > 0
	v.add_child(UK.label("Kuih tempatan (gerai barang kecil)", int(21 * text_scale), UK.INK))
	v.add_child(UK.label("RM2.00 · Sebungkus kuih untuk dibawa balik. Satu sehari.", int(16 * text_scale), UK.INK_SOFT))
	b = UK.button("Sudah beli" if bought_kuih else "Beli  RM2", int(19 * text_scale), "accent", 46)
	b.disabled = bought_kuih or gs.cash_sen < 200
	b.pressed.connect(func():
		if gs.spend(200):
			gs.bump_daily("pasar_kuih")
			gs.add_memory("M_PASAR_KUIH")
			notice.emit("Kuih tempatan dibungkus: RM2.00.", "good")
			changed_state.emit()
		else:
			notice.emit("Duit tak cukup.", "bad")
		_refresh())
	hb.add_child(b)
