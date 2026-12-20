class_name PaintPalette
extends RefCounted

## Persist semantic IDs so changing a swatch or its position never changes ownership.
const ROOM_ID := &"living_room"
const IDS: Array[StringName] = [
	&"cream", &"peach", &"coral", &"honey", &"sage", &"lagoon", &"sky", &"lilac",
]
const COLORS: Array[Color] = [
	Color("#ffedcb"), Color("#ffbc97"), Color("#ed806d"), Color("#efbe58"),
	Color("#97be8c"), Color("#55aaa2"), Color("#87bde0"), Color("#baa6d8"),
]
const DEFAULTS := {&"wall": &"cream", &"sofa": &"coral"}


static func id_for(snapshot: Dictionary, target: StringName) -> StringName:
	var room: Dictionary = snapshot.get("personalization", {}).get(ROOM_ID, {})
	return room.get(target, DEFAULTS.get(target, &""))


static func color_for(snapshot: Dictionary, target: StringName) -> Color:
	var index := IDS.find(id_for(snapshot, target))
	return COLORS[index] if index >= 0 else Color.WHITE


static func accepts(catalog: ContentCatalog, owned: Array[StringName], target: StringName,
		color_id: StringName) -> bool:
	if catalog.room.room_id != ROOM_ID or not IDS.has(color_id):
		return false
	match target:
		&"wall":
			return catalog.room.find_surface(target) != null
		&"sofa":
			return owned.has(target) and catalog.find_item(target) != null
	return false
