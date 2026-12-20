class_name FurnitureLayout
extends RefCounted

## Resolve a candidate against a decoded snapshot. The caller can discard the
## result on cancel. Never move the catalog's shared resources or rewrite a
## decoration's normalized coordinates to simulate a moving support.
static func preview_move(catalog: ContentCatalog, placements: Array, item_id: StringName,
		mount_id: StringName, anchor: Vector2, furniture: Dictionary = {}) -> RoomDefinition:
	if catalog == null or catalog.room == null or not anchor.is_finite():
		return null
	var mount := catalog.room.find_surface(mount_id)
	if mount == null or not mount.region.has_point(anchor):
		return null
	var poses := furniture.duplicate()
	var coords := mount.coordinates_at(anchor)
	poses[item_id] = {"surface_id": mount_id, "x": coords.x, "y": coords.y}
	var candidate := project(catalog, poses, placements)
	return candidate.room if candidate != null else null


static func _mount(room: RoomDefinition, fixture: RoomFixture, item: ItemDefinition,
		pose: Dictionary) -> RoomDefinition:
	var mount := room.find_surface(fixture.mount_surface_id)
	var top := room.find_surface(fixture.display_surface_id)
	if (mount == null or top == null or top == mount or pose.size() != 3
			or pose.get("surface_id") != mount.surface_id
			or not _fraction(pose.get("x")) or not _fraction(pose.get("y"))):
		return null
	var anchor := mount.anchor_at(Vector2(pose.x, pose.y))
	if (not room.item_fits(item, anchor) or not mount.region.has_point(anchor)
			or (mount.surface_type == &"wall" and not mount.region.encloses(item.visual_rect_at(anchor)))
			or not mount.contact_region().encloses(item.support_rect_at(anchor))):
		return null
	return _translated(room, fixture, top, anchor)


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


## Evaluate only a new drop. Legacy decorations already sharing a shelf stay
## recoverable without blocking unrelated changes or altering their positions.
static func display_has_space(catalog: ContentCatalog, placements: Array, item: ItemDefinition,
		surface: SurfaceDefinition, coordinates: Vector2) -> bool:
	for fixture in catalog.room.fixed_fixtures:
		if fixture == null or fixture.display_surface_id != surface.surface_id:
			continue
		var area := item.visual_rect_at(surface.anchor_at(coordinates))
		for entry: Dictionary in placements:
			if entry.surface_id != surface.surface_id or entry.item_id == item.item_id:
				continue
			var sibling := catalog.find_item(entry.item_id)
			var coords := Vector2(entry.x, entry.y)
			if (PlacementResolver.is_eligible_coordinates(catalog.room, sibling, surface, coords)
					and area.intersects(sibling.visual_rect_at(surface.anchor_at(coords)))):
				return false
	return true


static func _group_fits(catalog: ContentCatalog, room: RoomDefinition, fixture: RoomFixture,
		placements: Array, body: Rect2) -> bool:
	var moving: Array[Rect2] = [body]
	var obstacles: Array[Rect2] = []
	for other in room.fixed_fixtures:
		if other != null and other != fixture:
			obstacles.append(catalog.find_item(other.item_id).visual_rect_at(other.pivot_position))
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
			# A child may overlap its own support lip, never a sibling.
			for i in range(1, moving.size()):
				if area.intersects(moving[i]):
					return false
			moving.append(area)
		else:
			obstacles.append(area)
	for area in moving:
		for obstacle in obstacles:
			if area.intersects(obstacle):
				return false
	return true


## First resolve every mount. Checking collisions during translation would
## compare a moved support to another piece's old location in some save orders.
static func project(content: ContentCatalog, furniture: Dictionary, placements: Array) -> ContentCatalog:
	for key: Variant in furniture:
		if (not (key is String or key is StringName) or not furniture[key] is Dictionary
				or content.room.movable_fixture(key) == null):
			return null
	var result := content
	for fixture in content.room.fixed_fixtures:
		if fixture == null or fixture.mount_surface_id.is_empty():
			continue
		var id := fixture.item_id
		if not furniture.has(id) and not fixture.starts_stored:
			continue
		if result == content:
			result = content.duplicate(false) as ContentCatalog
		var pose: Dictionary = furniture.get(id, {"stored": true})
		if pose.has("stored"):
			if pose.size() != 1 or not pose.stored is bool or not pose.stored:
				return null
			for entry: Dictionary in placements:
				if entry.surface_id == fixture.display_surface_id:
					return null
			result.room = _without(result.room, fixture)
		else:
			result.room = _mount(result.room, fixture, content.find_item(id), pose)
			if result.room == null:
				return null
	for fixture in result.room.fixed_fixtures:
		if fixture != null and furniture.has(fixture.item_id):
			var body := content.find_item(fixture.item_id).visual_rect_at(fixture.pivot_position)
			if not _group_fits(content, result.room, fixture, placements, body):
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
