extends RefCounted

const CATALOG := preload("res://content/first_slice.tres")


func run(expect: Callable) -> void:
	var state := SaveState.initial(CATALOG)
	var saved := state.encode()
	var sofa := {
		"item_id": "sofa", "room_id": "living_room", "surface_id": "floor",
		"x": 0.4, "y": 0.5, "order": 2,
	}
	var plant := sofa.duplicate()
	plant["item_id"] = "plant"
	plant["order"] = 3
	saved["placements"] = [sofa, plant]
	var wire: Dictionary = JSON.parse_string(JSON.stringify(saved))
	var loaded := SaveState.decode(wire, CATALOG)
	expect.call(loaded != null and loaded.placements == wire["placements"],
			"Schema v1 restores two overlapping items and their saved order")

	var cases := {
		"unknown room": {"room_id": "missing_room"},
		"unknown surface": {"surface_id": "missing_surface"},
		"invalid coordinates": {"x": 1.1},
		"invalid order": {"order": -1},
		"fixed item": {"item_id": "fixed_shelf"},
		"unowned item": {"item_id": "framed_show_poster", "surface_id": "wall"},
		"incompatible surface": {"surface_id": "shelf"},
	}
	for scenario: String in cases:
		var invalid := sofa.duplicate()
		invalid.merge(cases[scenario], true)
		saved["placements"] = [invalid]
		expect.call(SaveState.decode(saved, CATALOG) == null, "Placement rejects " + scenario)
	saved["placements"] = [sofa, sofa.duplicate()]
	expect.call(SaveState.decode(saved, CATALOG) == null, "Placement rejects a repeated item ID")
