extends RefCounted
## Static content for Janji Kampung: stable IDs, places, people, schedules, items and prices.
## Pure data + pure helper functions. No scene-tree dependencies.

const Rules = preload("res://game/core/kampung_rules.gd")

# ---------------------------------------------------------------- time / limits
const DAY_START := 420          # 07:00
const DAY_END := 1380           # 23:00
const NOON := 720
const KENDURI_DAY := 21
const KENDURI_OPEN := 720       # 12:00
const KENDURI_FORCE := 1080     # 18:00
const LATEX_DELAY := 180
const SAWIT_LIMIT_PER_DAY := 2
const SAWIT_MAX_WAITING := 2
const FRUIT_LIMIT_PER_DAY := 2
const TAKRAW_FROM := 1020       # 17:00
const PASAR_FROM := 1080        # 18:00
const PASAR_UNTIL := 1320       # 22:00
const SHOP_OPEN := 420
const SHOP_CLOSE := 1020        # 17:00
const MEAL_SEN := 300
const SAWIT_SEN := 600
const LATEX_SEN := 400
const FRUIT_SEN := 200
const PADI_PAY_SEN := 800
const WALK_SPEED := 4.0
const CARRY_SLOW := 2.1
const BIKE_SPEED := 7.0
const KAPCAI_SPEED := 11.7

# ---------------------------------------------------------------- items
const ITEMS := {
	"ITEM_PUYU": {"name": "Ikan Puyu", "kind": "fish", "slots": 1},
	"ITEM_SEPAT": {"name": "Ikan Sepat", "kind": "fish", "slots": 1},
	"ITEM_HARUAN": {"name": "Ikan Haruan", "kind": "fish", "slots": 1},
	"ITEM_LAMPAM": {"name": "Ikan Lampam", "kind": "fish", "slots": 1},
	"ITEM_LATEX": {"name": "Lateks", "kind": "latex", "slots": 1},
	"ITEM_FRUIT": {"name": "Buah Tempatan", "kind": "fruit", "slots": 1},
	"ITEM_SAWIT_SACK": {"name": "Guni Sawit", "kind": "sack", "slots": 2},
	"ITEM_PADI_SACK": {"name": "Guni Padi", "kind": "sack", "slots": 2},
}
const FISH_ORDER := ["ITEM_PUYU", "ITEM_SEPAT", "ITEM_HARUAN", "ITEM_LAMPAM"]
const FISH_HINT := {
	"ITEM_PUYU": "Ada di parit dan tali air, bila-bila cuaca.",
	"ITEM_SEPAT": "Parit dan tali air bila air normal.",
	"ITEM_HARUAN": "Parit dan anak sungai bila air tinggi atau hujan.",
	"ITEM_LAMPAM": "Anak sungai dan sungai bila air normal.",
}

static func item_name(id: String) -> String:
	if ITEMS.has(id):
		return ITEMS[id]["name"]
	return id

static func is_fish(id: String) -> bool:
	return ITEMS.has(id) and ITEMS[id]["kind"] == "fish"

static func item_slots(id: String) -> int:
	if ITEMS.has(id):
		return int(ITEMS[id]["slots"])
	return 1

static func sell_sen(id: String) -> int:
	if Rules.FISH_SEN.has(id):
		return int(Rules.FISH_SEN[id])
	match id:
		"ITEM_LATEX": return LATEX_SEN
		"ITEM_FRUIT": return FRUIT_SEN
		"ITEM_SAWIT_SACK": return SAWIT_SEN
	return 0

static func sellable(id: String) -> bool:
	return sell_sen(id) > 0

static func format_rm(sen: int) -> String:
	var negative := sen < 0
	var v := absi(sen)
	var ringgit := v / 100
	var cents := v % 100
	return "%sRM%d.%02d" % ["-" if negative else "", ringgit, cents]

# ---------------------------------------------------------------- upgrades
const UPGRADES := {
	"UPG_BAG_6": {"name": "Beg 6 ruang", "desc": "Tambah beg Mat daripada 4 kepada 6 ruang.", "price_sen": 1200, "vendor": "kedai"},
	"UPG_BICYCLE_6": {"name": "Bakul & rak basikal", "desc": "Basikal: 4 → 6 ruang (3 depan, 3 belakang).", "price_sen": 1500, "vendor": "bengkel"},
	"UPG_KAPCAI_8": {"name": "Rak kapcai", "desc": "Kapcai: 6 → 8 ruang muatan.", "price_sen": 2000, "vendor": "bengkel"},
	"UPG_KAPCAI_HANDLING": {"name": "Tala kendalian kapcai", "desc": "Stereng kapcai lebih lincah di jalan basah.", "price_sen": 1500, "vendor": "bengkel"},
}
const UPGRADE_ORDER := ["UPG_BAG_6", "UPG_BICYCLE_6", "UPG_KAPCAI_8", "UPG_KAPCAI_HANDLING"]

# ---------------------------------------------------------------- people
const NPCS := {
	"NPC_MAT": {"name": "Mat", "title": "Mat Salim"},
	"NPC_TIMAH": {"name": "Mak Cik Timah", "title": "Keluarga Mat", "shirt": 0x2f7d74, "scarf": 0xf2c14e, "skin": 0xb9825a},
	"NPC_LAN": {"name": "Lan", "title": "Kawan baik Mat", "shirt": 0xb83a2e, "scarf": 0, "skin": 0xa97650},
	"NPC_DIN": {"name": "Pak Din", "title": "Pemilik kedai", "shirt": 0xe9e2cf, "scarf": 0xf6f3ea, "skin": 0xa8734d},
	"NPC_ZALEHA": {"name": "Mak Cik Zaleha", "title": "Jiran Pak Din", "shirt": 0x7b4b8f, "scarf": 0xd97fa6, "skin": 0xb9825a},
	"NPC_RAHIM": {"name": "Abang Rahim", "title": "Mekanik bengkel", "shirt": 0x2b4a6f, "scarf": 0x1f2a33, "skin": 0x9c6a45},
	"NPC_SURI": {"name": "Kak Suri", "title": "Pekerja bendang", "shirt": 0x8a9a3b, "scarf": 0xd8b56a, "skin": 0xb07a52},
}
const NPC_ORDER := ["NPC_TIMAH", "NPC_LAN", "NPC_DIN", "NPC_ZALEHA", "NPC_RAHIM", "NPC_SURI"]

static func npc_name(id: String) -> String:
	if NPCS.has(id):
		return NPCS[id]["name"]
	return id

const WEATHER_LABEL := {"sunny": "Cerah", "overcast": "Mendung", "rain": "Hujan", "heavy": "Hujan lebat"}

# ---------------------------------------------------------------- places
const LOCATIONS := {
	"LOC_HOME": {"name": "Rumah Mat", "pos": Vector3(-128, 0, -2), "map": Vector2(-128, 0)},
	"LOC_KEDAI": {"name": "Kedai Runcit Pak Din", "pos": Vector3(12, 0, -1), "map": Vector2(12, 0)},
	"LOC_WARUNG": {"name": "Warung", "pos": Vector3(27, 0, 3), "map": Vector2(27, 5)},
	"LOC_BENGKEL": {"name": "Bengkel Rahim", "pos": Vector3(112, 0, -2), "map": Vector2(112, 0)},
	"LOC_SURAU": {"name": "Surau", "pos": Vector3(-82, 0, 40), "map": Vector2(-82, 40)},
	"LOC_ZALEHA_HOME": {"name": "Rumah Mak Cik Zaleha", "pos": Vector3(-50, 0, 62), "map": Vector2(-50, 62)},
	"LOC_TITI": {"name": "Titi", "pos": Vector3(12, 0.2, 100), "map": Vector2(12, 100)},
	"LOC_PARIT": {"name": "Parit", "pos": Vector3(26, 0, 101), "map": Vector2(26, 100)},
	"LOC_TAKRAW": {"name": "Gelanggang Takraw", "pos": Vector3(78, 0, 106), "map": Vector2(78, 106)},
	"LOC_PADANG": {"name": "Padang", "pos": Vector3(58, 0, 92), "map": Vector2(58, 92)},
	"LOC_BENDANG": {"name": "Bendang", "pos": Vector3(-68, 0, 154), "map": Vector2(-68, 154)},
	"LOC_TALI_AIR": {"name": "Tali Air", "pos": Vector3(-20, 0, 138), "map": Vector2(-20, 138)},
	"LOC_ANAK_SUNGAI": {"name": "Anak Sungai", "pos": Vector3(84, 0, 152), "map": Vector2(84, 152)},
	"LOC_SUNGAI": {"name": "Sungai", "pos": Vector3(128, 0, 206), "map": Vector2(128, 206)},
	"LOC_PEKAN": {"name": "Pekan", "pos": Vector3(128, 0, 320), "map": Vector2(128, 320)},
	"LOC_RUBBER": {"name": "Ladang Getah", "pos": Vector3(-128, 0, -128), "map": Vector2(-128, -128)},
	"LOC_FRUIT": {"name": "Dusun Buah", "pos": Vector3(-28, 0, -128), "map": Vector2(-28, -128)},
	"LOC_SAWIT": {"name": "Kebun Sawit", "pos": Vector3(92, 0, -124), "map": Vector2(92, -128)},
	"LOC_HOME_BENDANG": {"name": "Rumah Kak Suri", "pos": Vector3(-139, 0, 180), "map": Vector2(-139, 180)},
	"LOC_KENDURI": {"name": "Kenduri Pekan", "pos": Vector3(128, 0, 330), "map": Vector2(128, 330)},
}

static func loc_pos(id: String) -> Vector3:
	if LOCATIONS.has(id):
		return LOCATIONS[id]["pos"]
	return Vector3.ZERO

static func loc_name(id: String) -> String:
	if LOCATIONS.has(id):
		return LOCATIONS[id]["name"]
	return id

# ---------------------------------------------------------------- schedule
## Returns the schedule slot key for an NPC, or "" when the NPC is away (22:00–07:00).
static func npc_slot(npc_id: String, day: int, minute: int) -> String:
	if minute < DAY_START or minute >= 1320:
		return ""
	if day == KENDURI_DAY and minute >= KENDURI_OPEN:
		return "kenduri"
	var rain := Rules.rainy(day)
	match npc_id:
		"NPC_TIMAH":
			if rain:
				return "home"
			if minute < 720:
				return "home"
			if minute < 1020:
				return "warung"
			return "home"
		"NPC_LAN":
			if day == 1:
				# Lan's day-1 titi presence and rainy shelter exception take priority.
				if minute < 720:
					return "titi_shelter" if rain else "titi"
				if minute < 1020:
					return "bengkel"
				return "takraw"
			if rain:
				if minute < 720:
					return "titi_shelter"
				return "bengkel"
			if minute < 720:
				return "titi"
			if minute < 1020:
				return "bengkel"
			return "takraw"
		"NPC_DIN":
			if rain:
				return "kedai" if minute < 1020 else "warung_shelter"
			return "kedai" if minute < 1020 else "warung"
		"NPC_ZALEHA":
			if rain:
				return "kedai" if minute < 660 else "surau_home"
			if minute < 660:
				return "kedai"
			if minute < 1020:
				return "surau_home"
			return "warung"
		"NPC_RAHIM":
			if rain:
				return "bengkel"
			return "bengkel" if minute < 1020 else "warung"
		"NPC_SURI":
			if rain:
				return "home_bendang"
			if minute < 720:
				return "bendang"
			if minute < 1020:
				return "fruit_grove"
			return "home_bendang"
	return ""

const SLOT_POS := {
	"home": Vector3(-129.2, 0, -2.6),
	"warung": Vector3(26.5, 0, 3.4),
	"warung_shelter": Vector3(26.5, 0, 3.2),
	"kedai": Vector3(9.5, 0, -1.93),
	"kedai_zaleha": Vector3(15.5, 0, -1.93),
	"titi": Vector3(12.6, 0.16, 101.5),
	"titi_shelter": Vector3(20.5, 0, 96.4),
	"bengkel": Vector3(112, 0, -2.8),
	"bengkel_lan": Vector3(107.5, 0, -3.0),
	"surau_home": Vector3(-50, 0, 61.2),
	"bendang": Vector3(-56, 0, 143.2),
	"fruit_grove": Vector3(-22, 0, -119.5),
	"home_bendang": Vector3(-135, 0, 180),
	"takraw": Vector3(75.5, 0, 103.2),
	"kenduri": Vector3(128, 0, 326),
}

const KENDURI_POS := {
	"NPC_TIMAH": Vector3(126.9, 0, 323.7),
	"NPC_ZALEHA": Vector3(129.6, 0, 323.9),
	"NPC_DIN": Vector3(124.5, 0, 323.5),
	"NPC_LAN": Vector3(126.3, 0, 328.6),
	"NPC_RAHIM": Vector3(129.4, 0, 332.2),
	"NPC_SURI": Vector3(129.5, 0, 334.6),
}

## World position for an NPC at a given slot. Zaleha stands beside Pak Din in the kedai slot.
static func npc_slot_pos(npc_id: String, slot: String) -> Vector3:
	if slot in ["warung","warung_shelter"]:
		var x: float = {"NPC_RAHIM":22.7,"NPC_DIN":25.35,"NPC_TIMAH":27.4,"NPC_ZALEHA":30.21}.get(npc_id,26.5)
		return Vector3(x,.12,3.65)
	if slot == "kedai" and npc_id == "NPC_ZALEHA":
		return SLOT_POS["kedai_zaleha"]
	if slot == "bengkel" and npc_id == "NPC_LAN":
		return SLOT_POS["bengkel_lan"]
	if slot == "kenduri":
		if KENDURI_POS.has(npc_id):
			return KENDURI_POS[npc_id]
		return SLOT_POS["kenduri"]
	if slot == "titi" and npc_id == "NPC_LAN":
		return Vector3(13.0, 0.16, 101.3)
	if SLOT_POS.has(slot):
		return SLOT_POS[slot]
	return Vector3.ZERO

static func npc_facing(npc_id: String, slot: String) -> float:
	# yaw in radians; 0 faces -Z (north), PI faces +Z (south)
	match slot:
		"home": return -1.98 if npc_id == "NPC_TIMAH" else PI
		"kedai", "bengkel": return PI
		"warung", "warung_shelter": return 0.0
		"titi", "titi_shelter": return 0.14
		"surau_home": return PI * 0.4
		"bendang": return -PI * 0.5
		"fruit_grove": return PI * 0.5
		"home_bendang": return 0.0
		"takraw": return PI
		"kenduri": return PI
	return 0.0

# ---------------------------------------------------------------- rumours (Bisik Warung)
const RUMOUR_FISH := "R_FISH_MEAL_D1"
const PROMISE_FISH := "P_FISH_MEAL_D1"
const RUMOURS := {
	"R_FISH_MEAL_D1": {
		"source": "NPC_ZALEHA",
		"speakers": ["NPC_DIN", "NPC_ZALEHA"],
		"title": "Ikan untuk makan esok",
		"note": "Mak Cik Zaleha belum ada ikan untuk makan tengah hari esok. Pak Din cadangkan tengok rezeki di parit.",
		"offer_day": 1,
	},
	"R_DIN_JERUK":{"source":"NPC_DIN","speakers":["NPC_DIN","NPC_ZALEHA"],"title":"Balang jeruk Pak Din","note":"Pak Din nak buat jeruk macam arwah mak dia. Tanya pasal buah dusun.","offer_day":3},
	"R_LAN_BEKAL":{"source":"NPC_LAN","speakers":["NPC_LAN","NPC_RAHIM"],"title":"Bekal adik Lan","note":"Adik Lan masuk acara lari. Lan tengah cari buah untuk bekal.","offer_day":5},
	# Test-only fixtures used by the automated two-note cap checks. Never offered in normal play.
	"R_TEST_A": {"source": "NPC_DIN", "speakers": ["NPC_DIN", "NPC_ZALEHA"], "title": "Ujian A", "note": "Catatan ujian A.", "offer_day": 0},
	"R_TEST_B": {"source": "NPC_DIN", "speakers": ["NPC_DIN", "NPC_ZALEHA"], "title": "Ujian B", "note": "Catatan ujian B.", "offer_day": 0},
	"R_TEST_C": {"source": "NPC_DIN", "speakers": ["NPC_DIN", "NPC_ZALEHA"], "title": "Ujian C", "note": "Catatan ujian C.", "offer_day": 0},
}
const MEMORY_LABELS := {
	"M_LAN_LEPAK": "Lepak dengan Lan di titi",
	"M_LAN_LEPAK_2": "Lepak lagi dengan Lan",
	"M_LAN_TAKRAW": "Main takraw dengan Lan",
	"M_ZALEHA_FISH_KEPT": "Janji ikan dengan Mak Cik Zaleha ditepati",
	"M_ZALEHA_FISH_MISSED": "Janji ikan dengan Mak Cik Zaleha terlepas",
	"M_ZALEHA_FISH_REPAIRED": "Minta maaf kepada Mak Cik Zaleha",
	"M_ZALEHA_MEAL": "Makan bersama Mak Cik Zaleha",
	"M_MAKAN_TIMAH": "Makan malam di rumah Mak Cik Timah",
	"M_SURI_HARVEST": "Tolong Kak Suri tuai padi",
	"M_KENDURI_FISH": "Sumbang ikan untuk kenduri",
	"M_KENDURI_SETUP": "Tolong susun tempat kenduri",
	"M_KENDURI_ATTENDED": "Hadir kenduri keluarga",
	"M_LEPAK_TIMAH": "Lepak dengan Mak Cik Timah",
	"M_LEPAK_DIN": "Lepak dengan Pak Din",
	"M_LEPAK_LAN": "Lepak dengan Lan",
	"M_LEPAK_RAHIM": "Lepak dengan Abang Rahim",
	"M_LEPAK_SURI": "Lepak dengan Kak Suri",
	"M_LEPAK_ZALEHA": "Lepak dengan Mak Cik Zaleha",
}

# ---------------------------------------------------------------- fishing spots
const FISH_SPOTS := {
	"SPOT_PARIT": {"water": "LOC_PARIT", "pos": Vector3(26, 0, 103.4), "water_pos": Vector3(26, -0.22, 100.0), "name": "Parit"},
	"SPOT_TALI_AIR": {"water": "LOC_TALI_AIR", "pos": Vector3(-20, 0, 139.7), "water_pos": Vector3(-20, -0.18, 137.6), "name": "Tali air"},
	"SPOT_ANAK_SUNGAI": {"water": "LOC_ANAK_SUNGAI", "pos": Vector3(80.2, 0, 141.8), "water_pos": Vector3(86.5, -0.18, 141.8), "name": "Anak sungai"},
	"SPOT_SUNGAI": {"water": "LOC_SUNGAI", "pos": Vector3(140, 0, 193.2), "water_pos": Vector3(140, -0.3, 204.0), "name": "Sungai"},
}

# ---------------------------------------------------------------- parking / recovery
const PARKING_SPOTS := [
	{"name": "Rumah", "pos": Vector3(-118, 0, 5.5), "yaw": -PI * 0.5},
	{"name": "Kedai", "pos": Vector3(20.5, 0, 4.2), "yaw": 0.4},
	{"name": "Titi", "pos": Vector3(18.5, 0, 93.6), "yaw": -0.5},
	{"name": "Bengkel", "pos": Vector3(103, 0, 4.0), "yaw": 0.3},
	{"name": "Surau", "pos": Vector3(-70, 0, 47.5), "yaw": 0.8},
	{"name": "Bendang", "pos": Vector3(-12, 0, 141.2), "yaw": -0.4},
	{"name": "Getah", "pos": Vector3(-118, 0, -108.5), "yaw": -1.2},
	{"name": "Dusun buah", "pos": Vector3(-28, 0, -108.5), "yaw": 0.0},
	{"name": "Sawit", "pos": Vector3(82, 0, -113), "yaw": 0.3},
	{"name": "Gelanggang", "pos": Vector3(69, 0, 95.5), "yaw": 0.6},
	{"name": "Jambatan sungai", "pos": Vector3(120.5, 0, 189), "yaw": 0.5},
	{"name": "Pekan", "pos": Vector3(124.4, 0, 286), "yaw": 0.2},
]
const HOME_PARKING := Vector3(-118, 0, 5.5)

# ---------------------------------------------------------------- rubber / fruit / sawit
const RUBBER_TREES := [
	{"id": "TREE_R1", "pos": Vector3(-114, 0, -112)},
	{"id": "TREE_R2", "pos": Vector3(-121, 0, -116)},
	{"id": "TREE_R3", "pos": Vector3(-107, 0, -120)},
]
const FRUIT_TREES := [
	{"id": "TREE_F1", "pos": Vector3(-36, 0, -123)},
	{"id": "TREE_F2", "pos": Vector3(-20, 0, -124)},
	{"id": "TREE_F3", "pos": Vector3(-42, 0, -136)},
	{"id": "TREE_F4", "pos": Vector3(-14, 0, -136)},
]
const FRUIT_STAND := Vector3(-28, 0, -121.5)
const SAWIT_PICKUP := Vector3(92, 0, -114.5)
const SAWIT_PALM := Vector3(92, 0, -118.0)

# Paddy fields: centres and half extents. Safe lane north of fields, machine lane inside.
const FIELDS := {
	"C": {"center": Vector3(-110, 0, 156), "half": Vector2(17, 13)},
	"A": {"center": Vector3(-70, 0, 156), "half": Vector2(17, 13)},
	"B": {"center": Vector3(-30, 0, 156), "half": Vector2(17, 13)},
}
const FIELD_ORDER := ["A", "B", "C"]
const FIELD_SAFE_Z := 141.0
const SURPLUS_LANE_Z := 148.4

static func field_collect_pos(field: String) -> Vector3:
	var c: Vector3 = FIELDS[field]["center"]
	return Vector3(c.x + 9.0, 0, FIELD_SAFE_Z)

static func field_stack_pos(field: String) -> Vector3:
	var c: Vector3 = FIELDS[field]["center"]
	return Vector3(c.x - 11.0, 0, FIELD_SAFE_Z)

## Returns the first ready field not yet harvested today (or "").
static func ready_field_for_work(day: int, paid: Dictionary) -> String:
	for f in FIELD_ORDER:
		if Rules.field_stage(f, day) == "ready" and int(paid.get(f, 0)) != day:
			return f
	return ""

static func harvest_field_ready_any(day: int) -> String:
	for f in FIELD_ORDER:
		if Rules.field_stage(f, day) == "ready":
			return f
	return ""

# ---------------------------------------------------------------- text helpers
static func deadline_text(day: int, minute: int) -> String:
	return "Hari %d, %02d:%02d" % [day, minute / 60, minute % 60]

static func time_text(minute: int) -> String:
	return "%02d:%02d" % [minute / 60, minute % 60]

static func clock_text(day: int, minute: int) -> String:
	return "Hari %d · %s" % [day, time_text(minute)]

static func title_case(s: String) -> String:
	if s.is_empty():
		return s
	return s.substr(0, 1).to_upper() + s.substr(1)
