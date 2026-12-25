extends SceneTree
const Rules = preload("res://game/core/kampung_rules.gd")
var total := 0
var errors := 0

func check(label: String, actual: Variant, expected: Variant) -> void:
    total += 1
    if actual != expected:
        errors += 1
        printerr("FAIL ", label, " expected ", expected, " got ", actual)

func _init() -> void:
    check("day 1", Rules.weather(1), "overcast")
    check("after rain", Rules.wet(2), true)
    check("dry by day 3", Rules.wet(3), false)
    check("day 3 water", Rules.high_water(3), false)
    check("rain on day 4", Rules.wet(4), true)
    check("day 4 open batas", Rules.high_water(4), false)
    check("heavy rain", Rules.high_water(11), true)
    check("day after heavy rain", Rules.high_water(12), true)
    check("two dry mornings", Rules.high_water(13), false)
    check("free play", Rules.weather(22), "sunny")
    check("free play rain", Rules.weather(27), "heavy")
    check("weekly repeat", Rules.weather(34), "heavy")
    check("parit high", Rules.fish_ids("LOC_PARIT", 1), ["ITEM_PUYU", "ITEM_HARUAN"])
    check("parit normal", Rules.fish_ids("LOC_PARIT", 3), ["ITEM_PUYU", "ITEM_SEPAT"])
    check("ordinary rain", Rules.fish_ids("LOC_PARIT", 4), ["ITEM_PUYU", "ITEM_SEPAT", "ITEM_HARUAN"])
    check("empty water", Rules.fish_ids("LOC_SUNGAI", 1), [])
    check("river normal", Rules.fish_ids("LOC_SUNGAI", 3), ["ITEM_LAMPAM"])
    check("no haruan in tali air", Rules.fish_ids("LOC_TALI_AIR", 1), ["ITEM_PUYU"])
    check("opening harvest", Rules.field_stage("A", 1), "ready")
    check("second field", Rules.field_stage("B", 5), "ready")
    check("third field", Rules.field_stage("C", 9), "ready")
    check("cycle", Rules.field_stage("A", 13), "ready")
    check("new lead", Rules.note_result(false, 1), "record")
    check("note cap", Rules.note_result(false, 2), "full")
    check("rehearing", Rules.note_result(true, 2), "existing")
    check("rack full", Rules.can_fit_sack(2, 1), false)
    check("rack fits", Rules.can_fit_sack(3, 1), true)
    check("base bicycle", Rules.spill_eligible(2, 0, true, true, 30), false)
    check("upgraded bicycle", Rules.spill_eligible(0, 3, true, true, 30), true)
    check("cooldown", Rules.spill_eligible(3, 0, true, true, 29), false)
    check("early sleep", Rules.crosses_kenduri(Rules.stamp(21, 7), Rules.stamp(22, 7), false), true)
    check("one welcome", Rules.crosses_kenduri(Rules.stamp(21, 7), Rules.stamp(22, 7), true), false)
    var due := Rules.stamp(2, 11)
    check("extension possible", Rules.can_reschedule(due - 1, due, false), true)
    check("extension used", Rules.can_reschedule(due - 1, due, true), false)
    check("new deadline", Rules.extended_deadline(due), Rules.stamp(3, 11))
    var kept := Rules.fish_promise_change("accepted", "deliver", due - 1, due, 0, 0, true)
    check("delivery before deadline", kept, {"state":"kept","trust":1,"loss":0,"consume":true})
    check("no second delivery", Rules.fish_promise_change("kept", "deliver", due, due, 1, 0, true),
        {"state":"kept","trust":1,"loss":0,"consume":false})
    check("no catch still active", Rules.fish_promise_change("accepted", "tick", Rules.stamp(2, 7), due, 0, 0, false).state, "accepted")
    check("no obligation", Rules.fish_promise_change("confirmed","tick",due, due, 0, 0, false).trust, 0)
    check("deadline expired", Rules.fish_promise_change("accepted", "deliver", due, due, 0, 0, true),
        {"state":"missed","trust":-1,"loss":1,"consume":false})
    check("repair once", Rules.fish_promise_change("missed","apologise",due+1,due,-1,1,false).trust, 0)
    check("repair twice", Rules.fish_promise_change("repaired","apologise",due+2,due,0,1,false).trust, 0)
    var floor_case := Rules.fish_promise_change("rescheduled","tick",due,due,-2,0,false)
    check("trust floor", Rules.fish_promise_change("missed","apologise",due+1,due,-2,floor_case.loss,false).trust,-2)
    print("Kampung rules: ", total - errors, "/", total, " checks passed")
    quit(0 if errors == 0 else 1)
