extends RefCounted
## Versioned single local save slot with validated temporary writes and a recoverable backup.
## Files: <prefix>.json (good slot), <prefix>.tmp.json (temporary), <prefix>.bak.json (previous good slot).

const GameState = preload("res://game/core/game_state.gd")
const FORMAT := "janji_kampung_save"

var prefix: String
var slot_path: String
var backup_path: String
var temp_path: String
var last_error: String = ""

func _init(slot_prefix: String = "user://janji_kampung_save") -> void:
	prefix = slot_prefix
	slot_path = prefix + ".json"
	backup_path = prefix + ".bak.json"
	temp_path = prefix + ".tmp.json"

func _abs(p: String) -> String:
	return ProjectSettings.globalize_path(p)

func _read_text(path: String) -> String:
	if not FileAccess.file_exists(path):
		return ""
	var f := FileAccess.open(path, FileAccess.READ)
	if f == null:
		return ""
	var text := f.get_as_text()
	f.close()
	return text

func _encode(gs: GameState) -> String:
	var payload: Dictionary = gs.to_dict()
	var payload_json := JSON.stringify(payload)
	# The checksum is taken over the exact payload text so re-serialising parsed floats cannot break it.
	var envelope := {
		"format": FORMAT,
		"version": int(gs.SAVE_VERSION),
		"checksum": payload_json.sha256_text(),
		"payload_json": payload_json,
	}
	return JSON.stringify(envelope)

func _decode(text: String, scratch: GameState = null) -> Dictionary:
	## Returns {"ok": bool, "payload": Dictionary, "error": String}
	if text.strip_edges() == "":
		return {"ok": false, "error": "empty"}
	var json := JSON.new()
	if json.parse(text) != OK:
		return {"ok": false, "error": "parse"}
	var env: Variant = json.data
	if not (env is Dictionary):
		return {"ok": false, "error": "format"}
	var e: Dictionary = env
	if str(e.get("format", "")) != FORMAT:
		return {"ok": false, "error": "format"}
	var version := int(e.get("version", -1))
	if version not in [1, GameState.SAVE_VERSION]:
		return {"ok": false, "error": "version"}
	var payload_json := str(e.get("payload_json", ""))
	if payload_json == "":
		return {"ok": false, "error": "payload"}
	var expected := str(e.get("checksum", ""))
	if expected == "" or expected != payload_json.sha256_text():
		return {"ok": false, "error": "checksum"}
	var pj := JSON.new()
	if pj.parse(payload_json) != OK or not (pj.data is Dictionary):
		return {"ok": false, "error": "payload"}
	var payload: Dictionary = pj.data
	if int(payload.get("version", -1)) != version:
		return {"ok": false, "error": "version"}
	# Only migrate after verifying the original byte string. The next successful
	# save keeps the unchanged v1 envelope as the rollback copy.
	if version == 1:
		payload["clock_fraction"] = 0.0
		payload["rng_seed"] = str(int(payload.get("rng_seed", GameState.DEFAULT_SEED)))
		payload["version"] = GameState.SAVE_VERSION
	var probe: GameState = scratch if scratch != null else GameState.new()
	if not probe.from_dict(payload):
		return {"ok": false, "error": "invalid"}
	return {"ok": true, "payload": payload, "error": ""}

## Save the state. Returns true only when the temporary file was written, validated and swapped in.
func save_state(gs: GameState) -> bool:
	last_error = ""
	var text := _encode(gs)
	# 1. Write the temporary file.
	var f := FileAccess.open(temp_path, FileAccess.WRITE)
	if f == null:
		last_error = "open_tmp"
		return false
	f.store_string(text)
	f.flush()
	f.close()
	# 2. Read back and validate the temporary file before touching a good save.
	var written := _read_text(temp_path)
	var check := _decode(written)
	if not bool(check["ok"]):
		last_error = "verify_" + str(check["error"])
		DirAccess.remove_absolute(_abs(temp_path))
		return false
	# 3. Keep the previous good save as a backup.
	if FileAccess.file_exists(slot_path):
		var old := _read_text(slot_path)
		if bool(_decode(old)["ok"]):
			var bf := FileAccess.open(backup_path, FileAccess.WRITE)
			if bf != null:
				bf.store_string(old)
				bf.flush()
				bf.close()
	# 4. Swap the validated temporary file into the slot.
	var err := DirAccess.rename_absolute(_abs(temp_path), _abs(slot_path))
	if err != OK:
		# Fallback: direct copy through the temp text (still validated content).
		var sf := FileAccess.open(slot_path, FileAccess.WRITE)
		if sf == null:
			last_error = "swap"
			return false
		sf.store_string(written)
		sf.flush()
		sf.close()
		DirAccess.remove_absolute(_abs(temp_path))
		if not bool(_decode(_read_text(slot_path))["ok"]):
			last_error = "swap_verify"
			return false
	return true

## Load the slot into gs. Falls back to the backup when the main file is missing or corrupt.
## Returns {"ok": bool, "source": "slot"|"backup"|"none", "error": String}
func load_state(gs: GameState) -> Dictionary:
	last_error = ""
	var main_text := _read_text(slot_path)
	if main_text != "":
		var r := _decode(main_text, gs)
		if bool(r["ok"]):
			return {"ok": true, "source": "slot", "error": ""}
		last_error = "slot_" + str(r["error"])
		if r["error"] == "version":
			return {"ok": false, "source": "none", "error": last_error}
	var bak_text := _read_text(backup_path)
	if bak_text != "":
		var r2 := _decode(bak_text, gs)
		if bool(r2["ok"]):
			# Restore the good backup as the main slot.
			var sf := FileAccess.open(slot_path, FileAccess.WRITE)
			if sf != null:
				sf.store_string(bak_text)
				sf.flush()
				sf.close()
			return {"ok": true, "source": "backup", "error": ""}
		last_error += "_bak_" + str(r2["error"])
	return {"ok": false, "source": "none", "error": last_error}

## Peek at slot metadata without touching a live state.
func peek() -> Dictionary:
	## {"exists": bool, "day": int, "minute": int, "valid": bool, "source": String}
	var main_text := _read_text(slot_path)
	for src in ["slot", "backup"]:
		var text := main_text if src == "slot" else _read_text(backup_path)
		if text == "":
			continue
		var preview := GameState.new()
		var r := _decode(text,preview)
		if r["error"] == "version":
			break
		if bool(r["ok"]):
			var p: Dictionary = r["payload"]
			return {"exists": true, "valid": true, "source": src, "settings":preview.settings, "day": int(p.get("day", 1)), "minute": int(p.get("minute", 420))}
	var exists := main_text != "" or FileAccess.file_exists(backup_path)
	return {"exists": exists, "valid": false, "source": "", "day": 1, "minute": 420}

func has_save() -> bool:
	var p := peek()
	return bool(p["exists"])

func delete_save() -> void:
	for p in [slot_path, backup_path, temp_path]:
		if FileAccess.file_exists(p):
			DirAccess.remove_absolute(_abs(p))

func delete_temp_only() -> void:
	if FileAccess.file_exists(temp_path):
		DirAccess.remove_absolute(_abs(temp_path))
