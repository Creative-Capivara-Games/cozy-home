class_name FurnitureLayout
extends RefCounted

## Resolve a candidate against a decoded snapshot. The caller can discard the
## result on cancel. Never move the catalog's shared resources or rewrite a
## decoration's normalized coordinates to simulate a moving support.
static func preview_move(catalog: ContentCatalog, placements: Array, item_id: StringName,
		mount_id: StringName, anchor: Vector2) -> RoomDefinition:
	if catalog == null or catalog.room == null or not anchor.is_finite():
		return null
	var room := catalog.room
	var item := catalog.find_item(item_id)
	var mount := room.find_surface(mount_id)
	if item == null or mount == null or not room.item_fits(item, anchor):
		return null
	for fixture in room.fixed_fixtures:
		if fixture == null or fixture.item_id != item_id:
			continue
		var top := room.find_surface(fixture.display_surface_id)
		if (fixture.mount_surface_id != mount_id or top == null or top == mount
				or not mount.region.has_point(anchor)
				or (mount.surface_type == &"wall" and not mount.region.encloses(item.visual_rect_at(anchor)))
				or not mount.contact_region().encloses(item.support_rect_at(anchor))):
			return null
		var candidate := _translated(room, fixture, top, anchor)
		if _group_fits(catalog, candidate, fixture, placements, item.visual_rect_at(anchor)):
			return candidate
		return null
	return null


static func _translated(room: RoomDefinition, fixture: RoomFixture, top: SurfaceDefinition,
		anchor: Vector2) -> RoomDefinition:
	var offset := anchor - fixture.pivot_position
	var result := room.duplicate(false) as RoomDefinition
	# Only the moving resources are copied. Keep the floor, wall and artwork
	# shared, and preserve surface order for selection and rendering.
	result.fixed_fixtures = room.fixed_fixtures.duplicate()
	result.surfaces = room.surfaces.duplicate()
	result.landmarks = room.landmarks.duplicate()
	var moved := fixture.duplicate() as RoomFixture
	moved.pivot_position = anchor
	result.fixed_fixtures[room.fixed_fixtures.find(fixture)] = moved
	var display := top.duplicate() as SurfaceDefinition
	display.region.position += offset
	if display.support_region.has_area():
		display.support_region.position += offset
	result.surfaces[room.surfaces.find(top)] = display
	for i in room.landmarks.size():
		var landmark := room.landmarks[i]
		if landmark != null and landmark.landmark_id == fixture.item_id:
			var copy := landmark.duplicate() as RoomLandmark
			copy.region.position += offset
			result.landmarks[i] = copy
	return result


static func _group_fits(catalog: ContentCatalog, room: RoomDefinition, fixture: RoomFixture,
		placements: Array, body: Rect2) -> bool:
	var moving: Array[Rect2] = [body]
	var obstacles: Array[Rect2] = []
	for id in fixture.blocked_landmark_ids:
		var protected_area := room.landmark_rect(id)
		if not protected_area.has_area():
			return false
		obstacles.append(protected_area)
	for entry: Dictionary in placements:
		if entry.item_id == fixture.item_id:
			continue
		var surface := room.find_surface(entry.surface_id)
		var item := catalog.find_item(entry.item_id)
		if surface == null or item == null:
			return false
		var coords := Vector2(entry.x, entry.y)
		var carried := surface.surface_id == fixture.display_surface_id
		if not PlacementResolver.is_eligible_coordinates(room, item, surface, coords):
			# Only a carried legacy object can block this move. Unresolved
			# unrelated items remain in the save for explicit recovery.
			if carried:
				return false
			continue
		var area := item.visual_rect_at(surface.anchor_at(coords))
		if carried:
			moving.append(area)
		else:
			obstacles.append(area)
	for area in moving:
		for obstacle in obstacles:
			if area.intersects(obstacle):
				return false
	return true


## Missing override = authored position. Stored = no collision, landmark or
## usable surface. A mounted piece keeps the original top's coordinate system.
static func project(content: ContentCatalog, furniture: Dictionary, placements: Array) -> ContentCatalog:
	if furniture.is_empty():
		return content
	var result := content.duplicate(false) as ContentCatalog
	for key: Variant in furniture:
		if not (key is String or key is StringName) or not furniture[key] is Dictionary:
			return null
		var fixture := result.room.movable_fixture(key)
		if fixture == null:
			return null
		var pose: Dictionary = furniture[key]
		if pose.has("stored"):
			if pose.size() != 1 or not pose.stored is bool or not pose.stored:
				return null
			for entry: Dictionary in placements:
				if entry.surface_id == fixture.display_surface_id:
					return null
			result.room = _without(result.room, fixture)
		else:
			var mount := result.room.find_surface(fixture.mount_surface_id)
			if (mount == null or pose.size() != 3 or pose.get("surface_id") != mount.surface_id
					or not _fraction(pose.get("x")) or not _fraction(pose.get("y"))):
				return null
			result.room = preview_move(result, placements, key, mount.surface_id,
					mount.anchor_at(Vector2(pose.x, pose.y)))
			if result.room == null:
				return null
	return result


static func _fraction(value: Variant) -> bool:
	return (value is int or value is float) and is_finite(value) and value >= 0 and value < 1


static func _without(room: RoomDefinition, fixture: RoomFixture) -> RoomDefinition:
	var result := room.duplicate(false) as RoomDefinition
	result.fixed_item_ids = room.fixed_item_ids.duplicate()
	result.fixed_item_ids.erase(fixture.item_id)
	result.fixed_fixtures = room.fixed_fixtures.duplicate()
	result.fixed_fixtures.erase(fixture)
	result.surfaces = room.surfaces.duplicate()
	result.surfaces.erase(room.find_surface(fixture.display_surface_id))
	result.landmarks = room.landmarks.filter(func(mark: RoomLandmark) -> bool:
		return mark.landmark_id != fixture.item_id)
	return result
