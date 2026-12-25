extends "res://game/ui/panels/modal_base.gd"
## Full map modal: shows the compact kampung, live markers and known shortcuts.

const Data = preload("res://game/core/game_data.gd")
const MapCanvas = preload("res://game/ui/panels/map_canvas.gd")

var canvas

func open(state, text_scale_val: float = 1.0) -> void:
	text_scale = text_scale_val
	_build_frame("Peta Kampung", "Mat sudah tahu semua jalan dan pintas. Tekan “Tunjuk arah” dalam Buku Janji untuk panduan.", 800.0)
	if canvas == null:
		canvas = MapCanvas.new()
		canvas.custom_minimum_size = Vector2(750, 520)
		canvas.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		content.add_child(canvas)
	canvas.size = Vector2(752, 520)
	refresh(state)
	visible = true

func refresh(state) -> void:
	if canvas == null:
		return
	canvas.gs = state
	canvas.player_pos = Vector3(state.player_pos[0], state.player_pos[1], state.player_pos[2])
	canvas.player_yaw = state.player_yaw
	canvas.show_batas_open = not state.is_high_water()
	canvas.npc_dots = []
	for id in Data.NPC_ORDER:
		var slot: String = Data.npc_slot(id, state.day, state.minute)
		if slot == "":
			continue
		var pos: Vector3 = Data.npc_slot_pos(id, slot)
		canvas.npc_dots.append({"name": Data.npc_name(id), "pos": pos})
	canvas.queue_redraw()
