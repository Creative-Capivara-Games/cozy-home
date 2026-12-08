class_name PlacementResolver
extends RefCounted

# Godot's Vector2 uses single-precision components. Retreat slightly from an open
# edge so the anchor survives conversion to saved surface coordinates and back.
const EDGE_EPSILON := 0.0001
const DISTANCE_TIE := 0.0001


class Result extends RefCounted:
	var desired_anchor: Vector2
	var anchor := Vector2.INF
	var surface: SurfaceDefinition
	var snapped := false

	func _init(desired: Vector2) -> void:
		desired_anchor = desired

	func is_valid() -> bool:
		return surface != null


static func legal_anchors(room: RoomDefinition, item: ItemDefinition, surface: SurfaceDefinition) -> Rect2:
	if not _compatible(room, item, surface):
		return Rect2(Vector2.ZERO, -Vector2.ONE)
	var minimum := surface.region.position.max(room.bounds.position + item.anchor)
	var footprint_limit := room.bounds.end + (item.anchor - Vector2(item.size))
	var maximum := footprint_limit.min(surface.region.end - Vector2.ONE * EDGE_EPSILON)
	return Rect2(minimum, maximum - minimum)


static func resolve(room: RoomDefinition, item: ItemDefinition, desired: Vector2,
		tolerance: float, allows_anchor := Callable()) -> Result:
	var result := Result.new(desired)
	if (room == null or item == null or not desired.is_finite() or not is_finite(tolerance)
			or tolerance < 0.0 or (allows_anchor.is_valid() and not allows_anchor.call(desired))):
		return result

	result.surface = direct_surface(room, item, desired)
	if result.is_valid():
		if _allowed(result.surface, desired, allows_anchor):
			result.anchor = desired
		else:
			result.surface = null
		return result

	var candidates: Dictionary[SurfaceDefinition, Vector2] = {}
	var shortest := INF
	for surface in room.surfaces:
		var region := legal_anchors(room, item, surface)
		if region.size.x < 0.0 or region.size.y < 0.0:
			continue
		var candidate := desired.clamp(region.position, region.end)
		if not _valid_anchor(room, item, surface, candidate):
			# At a closed footprint edge, the normalized round trip may round outward.
			var inset := (region.size * 0.5).min(Vector2.ONE * EDGE_EPSILON)
			candidate = candidate.clamp(region.position + inset, region.end - inset)
		var distance := candidate.distance_to(desired)
		if (distance > tolerance or not _valid_anchor(room, item, surface, candidate)
				or not _allowed(surface, candidate, allows_anchor)):
			continue
		candidates[surface] = candidate
		shortest = minf(shortest, distance)
	for surface in candidates:
		var candidate := candidates[surface]
		if candidate.distance_to(desired) <= shortest + DISTANCE_TIE and _preferred(surface, result.surface):
			result.surface = surface
			result.anchor = candidate
			result.snapped = true
	return result


static func direct_surface(room: RoomDefinition, item: ItemDefinition, anchor: Vector2) -> SurfaceDefinition:
	var best: SurfaceDefinition
	for surface in room.surfaces:
		if (_compatible(room, item, surface) and _valid_anchor(room, item, surface, anchor)
				and _preferred(surface, best)):
			best = surface
	return best


static func _compatible(room: RoomDefinition, item: ItemDefinition, surface: SurfaceDefinition) -> bool:
	return (room.bounds.has_area() and room.bounds.is_finite()
			and item.size.x > 0 and item.size.y > 0 and item.anchor.is_finite()
			and not room.fixed_item_ids.has(item.item_id) and surface != null
			and surface.region.has_area() and surface.region.is_finite()
			and item.allowed_surface_types.has(surface.surface_type))


static func _valid_anchor(room: RoomDefinition, item: ItemDefinition,
		surface: SurfaceDefinition, anchor: Vector2) -> bool:
	if not surface.region.has_point(anchor) or not room.item_fits(item, anchor):
		return false
	var normalized := surface.coordinates_at(anchor)
	var restored := surface.anchor_at(normalized)
	return (normalized.x >= 0.0 and normalized.x <= 1.0 and normalized.y >= 0.0 and normalized.y <= 1.0
			and surface.region.has_point(restored) and room.item_fits(item, restored))


static func _allowed(surface: SurfaceDefinition, anchor: Vector2, allows_anchor: Callable) -> bool:
	return (not allows_anchor.is_valid() or (allows_anchor.call(anchor)
			and allows_anchor.call(surface.anchor_at(surface.coordinates_at(anchor)))))


static func _preferred(candidate: SurfaceDefinition, current: SurfaceDefinition) -> bool:
	return (current == null or candidate.layer > current.layer
			or (candidate.layer == current.layer and String(candidate.surface_id) < String(current.surface_id)))
