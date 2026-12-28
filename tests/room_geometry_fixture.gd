extends RefCounted

const CAMERA_SCRIPT := "res://scripts/domain/room_camera.gd"
const LIVE_CATALOG := preload("res://content/first_slice.tres")


static func available() -> bool:
	return ResourceLoader.exists(CAMERA_SCRIPT)


# Keep the exact historical numerical CH-03/03A/03B scenarios as a synthetic
# compatibility fixture. The separate CH-13 suite exercises the live catalog
# and camera. This fixture neither edits production Resources nor relaxes any
# of the original coordinate, save or gesture assertions.
static func historical_catalog() -> ContentCatalog:
	if not available():
		return LIVE_CATALOG
	var catalog := LIVE_CATALOG.duplicate(false) as ContentCatalog
	var room := RoomDefinition.new()
	room.room_id = LIVE_CATALOG.room.room_id
	room.name_key = LIVE_CATALOG.room.name_key
	room.bounds = Rect2(0, 0, 180, 180)
	room.starter_item_ids.assign(LIVE_CATALOG.room.starter_item_ids)
	room.fixed_item_ids.assign(LIVE_CATALOG.room.fixed_item_ids)
	room.set("horizon_y", 115.0)
	for entry: Array in [[&"floor", Rect2(0, 115, 180, 65), 2],
			[&"wall", Rect2(0, 0, 180, 115), 0], [&"shelf", Rect2(120, 80, 42, 8), 1]]:
		var surface := SurfaceDefinition.new()
		surface.surface_id = entry[0]
		surface.surface_type = entry[0]
		surface.region = entry[1]
		surface.layer = entry[2]
		room.surfaces.append(surface)
	catalog.room = room
	var items: Array[ItemDefinition] = []
	for entry: Array in [[&"sofa", Vector2i(52, 27), Vector2(26, 27)],
			[&"fixed_shelf", Vector2i(42, 15), Vector2(21, 15)],
			[&"plant", Vector2i(16, 25), Vector2(8, 25)],
			[&"floor_lamp", Vector2i(16, 41), Vector2(8, 41)],
			[&"framed_show_poster", Vector2i(25, 33), Vector2(12, 0)],
			[&"vintage_figure", Vector2i(12, 14), Vector2(6, 14)]]:
		var item := ItemDefinition.new()
		var current := LIVE_CATALOG.find_item(entry[0])
		item.item_id = current.item_id
		item.name_key = current.name_key
		item.memory_key = current.memory_key
		item.allowed_surface_types.assign(current.allowed_surface_types)
		item.size = entry[1]
		item.anchor = entry[2]
		items.append(item)
	catalog.items = items
	return catalog


# Historical tests assumed the exact overview-scale transform even in edit
# mode. Use the public bounded zoom operation on the synthetic catalog; actual
# CH-13 initial portrait zoom is tested on the live catalog separately.
static func at_historical_scale(home: Control) -> void:
	if not available():
		return
	var room: Variant = home.get_node("%Room")
	room.zoom_at(1.0 / room.camera.zoom, room.get_global_rect().get_center())


# Both contracts run during the protected-test rollout. On the new HUD a
# single illustrated card replaces the separate drag grip and name button.
static func has_dock() -> bool:
	return ResourceLoader.exists("res://assets/ui/home/decorate.svg")


static func has_local_paint() -> bool:
	return ResourceLoader.exists("res://assets/art/v02/cabinet_mask.svg")


static func item_button(row: Node) -> Button:
	return row.get_child(0 if has_dock() else 1) as Button


static func item_key(row: Node) -> String:
	var button := item_button(row)
	return button.tooltip_text if has_dock() else button.text


# Only the original illustrated dock repeats mounted items. With local paint,
# assert the actual list so filtering in the fixture cannot hide duplicates.
static func stored_keys(home: Control) -> Array[String]:
	var keys: Array[String] = []
	var inventory: Control = home.get_node("%Inventory")
	var catalog: ContentCatalog = home.get_node("%Room").catalog
	var placed := {}
	if has_dock() and not has_local_paint():
		for item: ItemDefinition in catalog.items:
			if inventory.call("is_placed", item):
				placed[String(item.name_key)] = true
	for row in home.get_node("%Slots").get_children():
		var key := item_key(row)
		if not placed.has(key):
			keys.append(key)
	return keys
