extends "res://game/ui/panels/modal_base.gd"
## Janji ledger: tabs Janji (active commitments), Catatan (overheard + confirmed needs),
## Selesai (kept / missed / repaired records). Each entry offers an optional "Tunjuk arah".

const Data = preload("res://game/core/game_data.gd")

signal direction_requested(pos: Vector3, label: String)

var gs
var tab: String = "janji"
var tab_row: HBoxContainer
var body: VBoxContainer
var tab_buttons: Dictionary = {}

func open(state, p_tab: String = "janji", text_scale_val: float = 1.0) -> void:
	gs = state
	text_scale = text_scale_val
	tab = p_tab
	_build_frame("Buku Janji", "Janji yang diterima, catatan bisik warung dan rekod selesai.", 900.0)
	if not _frame_built or tab_row == null:
		pass
	if tab_row == null:
		tab_row = HBoxContainer.new()
		tab_row.add_theme_constant_override("separation", 8)
		content.add_child(tab_row)
		for t in [["janji", "Janji"], ["catatan", "Catatan"], ["selesai", "Selesai"]]:
			var b := UK.button(t[1], 21, "secondary", 46)
			b.size_flags_horizontal = Control.SIZE_EXPAND_FILL
			var tid: String = t[0]
			b.pressed.connect(func():
				tab = tid
				_refresh())
			tab_row.add_child(b)
			tab_buttons[tid] = b
		body = VBoxContainer.new()
		body.add_theme_constant_override("separation", 8)
		content.add_child(body)
	_refresh()
	visible = true

func _row(parent: Control, sep: int = 8) -> VBoxContainer:
	var v := VBoxContainer.new()
	v.add_theme_constant_override("separation", sep)
	parent.add_child(v)
	return v

func _entry_card() -> PanelContainer:
	var p := UK.panel(Color(0.965, 0.945, 0.89), 16, 2, Color(0.18, 0.43, 0.42, 0.25), 12, false)
	return p

func _refresh() -> void:
	gs.process_due_deadlines_now()
	for tid in tab_buttons.keys():
		var b: Button = tab_buttons[tid]
		b.add_theme_stylebox_override("normal", UK.sb(UK.TEAL if tid == tab else UK.CREAM, 14, 2, UK.TEAL, 0))
		b.add_theme_color_override("font_color", UK.CREAM if tid == tab else UK.INK)
		b.add_theme_color_override("font_hover_color", UK.CREAM if tid == tab else UK.INK)
	for ch in body.get_children():
		body.remove_child(ch)
		ch.queue_free()
	match tab:
		"janji":
			_fill_janji()
		"catatan":
			_fill_catatan()
		"selesai":
			_fill_selesai()

func _status_chip(text: String, col: Color) -> PanelContainer:
	var p := UK.panel(col, 10, 0, Color(0, 0, 0, 0), 5, false)
	p.add_child(UK.label(text, int(17 * text_scale), UK.CREAM))
	p.size_flags_horizontal = Control.SIZE_SHRINK_BEGIN
	return p

func _fill_janji() -> void:
	var any := false
	for p in gs.promises:
		if not p["state"] in ["accepted", "rescheduled"]:
			continue
		any = true
		var c := _entry_card()
		body.add_child(c)
		var vb := _row(c, 6)
		var top := HBoxContainer.new()
		top.add_theme_constant_override("separation", 10)
		vb.add_child(top)
		var who: String = Data.npc_name(p["source_npc"])
		top.add_child(UK.label(who, int(24 * text_scale), UK.INK))
		var st_text := "Diterima" if p["state"] == "accepted" else "Dilanjutkan"
		top.add_child(_status_chip(st_text, UK.TEAL_L))
		var req := "Hantar 1 ikan (apa-apa spesies) kepada %s." % who
		var due := "Tarikh akhir: %s" % Data.deadline_text(int(p["deadline_day"]), int(p["deadline_minute"]))
		var resched := "Boleh minta masa lagi (+1 hari, sekali sahaja)." if gs.can_reschedule_promise(p) else ("Masa lanjutan sudah digunakan." if bool(p["reschedule_used"]) else "Masa lanjutan tidak lagi tersedia.")
		vb.add_child(UK.label(req, int(20 * text_scale), UK.INK))
		vb.add_child(UK.label(due, int(20 * text_scale), UK.SAMBAL))
		vb.add_child(UK.label(resched, int(17 * text_scale), UK.INK_SOFT))
		var br := HBoxContainer.new()
		br.add_theme_constant_override("separation", 8)
		vb.add_child(br)
		var b := UK.button("Tunjuk arah", int(19 * text_scale), "accent", 44)
		var npc_id: String = p["source_npc"]
		b.pressed.connect(func(): _show_dir_to_npc(npc_id))
		br.add_child(b)
	if not any:
		body.add_child(UK.label("Tiada janji aktif buat masa ini.", int(21 * text_scale), UK.INK_SOFT))
		body.add_child(UK.label("Bisik warung (Catatan) ialah khabar yang didengar. Janji hanya wujud bila Mat sendiri bersetuju.", int(17 * text_scale), UK.INK_SOFT))

func _fill_catatan() -> void:
	if gs.notes.is_empty():
		body.add_child(UK.label("Belum ada catatan.", int(21 * text_scale), UK.INK_SOFT))
		body.add_child(UK.label("Dekatkan diri dengan dua orang yang sedang berbual, kemudian tahan butang “Dengar” selama 3 saat.", int(17 * text_scale), UK.INK_SOFT))
		return
	for n in gs.notes:
		var c := _entry_card()
		body.add_child(c)
		var vb := _row(c, 6)
		var top := HBoxContainer.new()
		top.add_theme_constant_override("separation", 10)
		vb.add_child(top)
		top.add_child(UK.label(str(n["title"]), int(23 * text_scale), UK.INK))
		if n["state"] == "overheard":
			top.add_child(_status_chip("Didengar", UK.CURRY.darkened(0.15)))
		else:
			top.add_child(_status_chip("Disahkan", UK.TEAL_L))
		vb.add_child(UK.label(str(n["note"]), int(19 * text_scale), UK.INK))
		var src: String = str(n["source_npc"])
		var info := "Sumber: %s · " % Data.npc_name(src)
		if n["state"] == "overheard":
			var left: int = int(n["expires_day"]) - gs.day
			info += "Catatan luput dalam %d pagi lagi jika tidak disahkan." % maxi(left, 0)
		else:
			info += "Sudah disahkan. Tiada kewajipan melainkan Mat sendiri berjanji."
		var il := UK.label(info, int(17 * text_scale), UK.INK_SOFT)
		il.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		vb.add_child(il)
		var br := HBoxContainer.new()
		vb.add_child(br)
		var b := UK.button("Tunjuk arah", int(19 * text_scale), "accent", 44)
		b.pressed.connect(func(): _show_dir_to_npc(src))
		br.add_child(b)

func _fill_selesai() -> void:
	var any := false
	var order := ["kept", "repaired", "missed"]
	for want in order:
		for p in gs.promises:
			if p["state"] != want:
				continue
			any = true
			var c := _entry_card()
			body.add_child(c)
			var vb := _row(c, 6)
			var top := HBoxContainer.new()
			top.add_theme_constant_override("separation", 10)
			vb.add_child(top)
			var who: String = Data.npc_name(p["source_npc"])
			top.add_child(UK.label("%s — 1 ikan" % who, int(23 * text_scale), UK.INK))
			match want:
				"kept":
					top.add_child(_status_chip("Ditepati", UK.LEAF))
				"missed":
					top.add_child(_status_chip("Terlepas", UK.SAMBAL))
				"repaired":
					top.add_child(_status_chip("Dimaafkan", UK.TEAL_L))
			var due := "Tarikh akhir asal: %s" % Data.deadline_text(int(p["deadline_day"]), int(p["deadline_minute"]))
			vb.add_child(UK.label(due, int(18 * text_scale), UK.INK_SOFT))
			var note := ""
			if want == "kept":
				note = "Ikan diserahkan. Kepercayaan +1 (sekali sahaja). Tiada bayaran tunai."
			elif want == "missed":
				note = "Tidak disiapkan sebelum tarikh akhir. Kepercayaan −%d." % int(p["missed_loss"])
			else:
				note = "Minta maaf selepas terlepas. Kepercayaan dipulihkan +%d. Bukan janji yang ditepati." % int(p["missed_loss"])
			var nl := UK.label(note, int(18 * text_scale), UK.INK)
			nl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
			vb.add_child(nl)
	if not any:
		body.add_child(UK.label("Belum ada rekod selesai.", int(21 * text_scale), UK.INK_SOFT))
		body.add_child(UK.label("Janji yang ditepati, terlepas atau dimaafkan akan tersimpan di sini.", int(17 * text_scale), UK.INK_SOFT))

func _show_dir_to_npc(npc_id: String) -> void:
	var pos: Vector3 = Data.npc_slot_pos(npc_id, Data.npc_slot(npc_id, gs.day, gs.minute))
	if npc_id == "NPC_ZALEHA":
		pos = Data.LOCATIONS["LOC_ZALEHA_HOME"]["pos"]
	direction_requested.emit(pos, Data.npc_name(npc_id))
