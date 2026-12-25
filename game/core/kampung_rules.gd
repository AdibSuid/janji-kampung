extends RefCounted
## Pure gameplay decisions. Callers own the clock, inventory, NPC checks and persistence.
## Absolute timestamps use (day - 1) * 1440 + minute of day.

const WEATHER := [
    "overcast", "sunny", "sunny", "rain", "sunny", "sunny", "overcast",
    "rain", "sunny", "sunny", "heavy", "sunny", "sunny", "overcast",
    "rain", "sunny", "sunny", "overcast", "rain", "sunny", "sunny"
]
const FREE_PLAY := ["sunny", "sunny", "overcast", "rain", "sunny", "heavy", "overcast"]
const FISH_SEN := {"ITEM_PUYU": 300, "ITEM_SEPAT": 200, "ITEM_HARUAN": 500, "ITEM_LAMPAM": 400}

static func stamp(day: int, hour: int, minute: int = 0) -> int:
    return (day - 1) * 1440 + hour * 60 + minute

static func weather(day: int) -> String:
    assert(day >= 1)
    if day <= WEATHER.size():
        return WEATHER[day - 1]
    return FREE_PLAY[(day - 22) % FREE_PLAY.size()]

static func rainy(day: int) -> bool:
    return weather(day) in ["rain", "heavy"]

static func wet(day: int) -> bool:
    return day <= 2 or rainy(day) or rainy(day - 1)

static func high_water(day: int) -> bool:
    # Ordinary rain delays recovery from high water but cannot raise normal water.
    while day > 2:
        if weather(day) == "heavy":
            return true
        if not rainy(day) and not rainy(day - 1):
            return false
        day -= 1
    return true

static func fish_ids(spot: String, day: int) -> Array[String]:
    var ids: Array[String] = []
    var high := high_water(day)
    if spot in ["LOC_PARIT", "LOC_TALI_AIR"]:
        ids.append("ITEM_PUYU")
        if not high:
            ids.append("ITEM_SEPAT")
    if spot in ["LOC_PARIT", "LOC_ANAK_SUNGAI"] and (high or rainy(day)):
        ids.append("ITEM_HARUAN")
    if spot in ["LOC_ANAK_SUNGAI", "LOC_SUNGAI"] and not high:
        ids.append("ITEM_LAMPAM")
    return ids

static func field_stage(field: String, day: int) -> String:
    const OFFSET := {"A": 8, "B": 4, "C": 0}
    assert(OFFSET.has(field))
    var index := (day - 1 + int(OFFSET[field])) % 12
    if index < 4:
        return "young"
    return "growing" if index < 8 else "ready"

static func note_result(existing_note: bool, new_today: int) -> String:
    if existing_note:
        return "existing"
    return "full" if new_today >= 2 else "record"

static func can_fit_sack(rack_slots: int, occupied_slots: int) -> bool:
    # Call separately on each bicycle rack, or once for the whole kapcai.
    return rack_slots - occupied_slots >= 2

static func spill_eligible(front: int, rear: int, wet_dirt: bool, sharp_turn: bool, minutes_since_spill: int) -> bool:
    return absi(front - rear) >= 3 and wet_dirt and sharp_turn and minutes_since_spill >= 30

static func crosses_kenduri(now: int, target: int, attended: bool) -> bool:
    var event := stamp(21, 18)
    return not attended and now <= event and target >= event

static func can_reschedule(now: int, deadline: int, used: bool) -> bool:
    return not used and now < deadline

static func extended_deadline(deadline: int) -> int:
    # The next 11:00 after the original deadline day.
    return deadline - deadline % 1440 + 1440 + 660

static func fish_promise_change(state: String, action: String, now: int, deadline: int,
        trust: int, lost: int, has_fish: bool) -> Dictionary:
    # Caller must ensure the source is available for delivery/repair. Pass the
    # paused time of the transaction. Apply the result atomically once.
    var next := state
    var updated_trust := trust
    var consume := false
    var applied_loss := lost
    if state in ["accepted", "rescheduled"]:
        if now >= deadline:
            next = "missed"
            updated_trust = maxi(-2, trust - 1)
            applied_loss = trust - updated_trust
        elif action == "deliver" and has_fish:
            next = "kept"
            updated_trust = mini(3, trust + 1)
            consume = true
    elif state == "missed" and action == "apologise":
        next = "repaired"
        updated_trust = mini(3, trust + lost)
    return {"state": next, "trust": updated_trust, "loss": applied_loss, "consume": consume}
