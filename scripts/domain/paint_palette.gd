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
# Some original finishes are outside the shared swatches. Empty means
# restore the authored finish, never a ninth ID in a saved override.
const DEFAULTS := {
	&"wall": &"cream", &"sofa": &"coral",
	&"plant": &"", &"fixed_shelf": &"", &"floor_lamp": &"", &"cabinet": &"",
}
const ORIGINALS := {
	&"plant": Color("#ed806d"), &"fixed_shelf": Color("#fcc481"),
	&"floor_lamp": Color("#e6b866"), &"cabinet": Color("#629e90"),
}


static func original_color(target: StringName) -> Color:
	var index := IDS.find(DEFAULTS.get(target, &""))
	return COLORS[index] if index >= 0 else ORIGINALS.get(target, Color.WHITE)


static func id_for(snapshot: Dictionary, target: StringName) -> StringName:
	var room: Dictionary = snapshot.get("personalization", {}).get(ROOM_ID, {})
	return room.get(target, DEFAULTS.get(target, &""))


static func color_for(snapshot: Dictionary, target: StringName) -> Color:
	var index := IDS.find(id_for(snapshot, target))
	return COLORS[index] if index >= 0 else original_color(target)


static func accepts(catalog: ContentCatalog, owned: Array[StringName], target: StringName,
		color_id: StringName) -> bool:
	return IDS.has(color_id) and can_save_target(catalog, owned, target)


static func can_save_target(catalog: ContentCatalog, owned: Array[StringName], target: StringName) -> bool:
	if catalog.room.room_id != ROOM_ID:
		return false
	match target:
		&"wall":
			return catalog.room.find_surface(target) != null
		&"sofa":
			return owned.has(target) and catalog.find_item(target) != null
	return false
