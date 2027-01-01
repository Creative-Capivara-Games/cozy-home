class_name PlacementResolver
extends RefCounted

# Godot's Vector2 uses single-precision components. Retreat slightly from an open
# edge so the anchor survives conversion to saved surface coordinates and back.
const EDGE_EPSILON := 0.0001
const DISTANCE_TIE := 0.0001


class Result extends RefCounted:
	var desired_anchor: Vector2
	var candidate: Dictionary = {}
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
	# Erode each rectangular constraint by the appropriate item-local region.
	# Only the contact patch belongs on the surface: the upright visual may
	# extend across the horizon, but its complete artwork must fit the room.
	var visual := item.visual_rect_at(Vector2.ZERO)
	var support := item.support_rect_at(Vector2.ZERO)
	var contact := surface.contact_region()
	var minimum := surface.region.position.max(room.bounds.position - visual.position)
	minimum = minimum.max(contact.position - support.position)
	var maximum := (room.bounds.end - visual.end).min(surface.region.end - Vector2.ONE * EDGE_EPSILON)
	maximum = maximum.min(contact.end - support.end)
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
		if not is_eligible(room, item, surface, candidate):
			# At a closed footprint edge, the normalized round trip may round outward.
			var inset := (region.size * 0.5).min(Vector2.ONE * EDGE_EPSILON)
			candidate = candidate.clamp(region.position + inset, region.end - inset)
		var distance := candidate.distance_to(desired)
		if (distance > tolerance or not is_eligible(room, item, surface, candidate)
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
		if (is_eligible(room, item, surface, anchor)
				and _preferred(surface, best)):
			best = surface
	return best


## Authoritative new-placement predicate. Legacy save decoding intentionally
## accepts persisted compatible normalized records even if this now fails.
## Check the requested anchor and its persisted normalized round trip.
static func is_eligible(room: RoomDefinition, item: ItemDefinition,
		surface: SurfaceDefinition, anchor: Vector2) -> bool:
	if not _compatible(room, item, surface) or not _fits_regions(room, item, surface, anchor):
		return false
	return is_eligible_coordinates(room, item, surface, surface.coordinates_at(anchor))


## Explicit normalized entry point for session writes and restored placements.
## It does not alter, migrate or snap the supplied coordinates.
static func is_eligible_coordinates(room: RoomDefinition, item: ItemDefinition,
		surface: SurfaceDefinition, coordinates: Vector2) -> bool:
	return (_normalized(coordinates) and _compatible(room, item, surface)
			and _fits_regions(room, item, surface, surface.anchor_at(coordinates)))


static func _normalized(coordinates: Vector2) -> bool:
	return (coordinates.is_finite() and coordinates.x >= 0.0 and coordinates.x < 1.0
			and coordinates.y >= 0.0 and coordinates.y < 1.0)


static func _compatible(room: RoomDefinition, item: ItemDefinition, surface: SurfaceDefinition) -> bool:
	if (room == null or item == null or surface == null or not room.surfaces.has(surface)
			or not room.bounds.has_area() or not room.bounds.is_finite()
			or not item.has_valid_geometry() or room.fixed_item_ids.has(item.item_id)
			or not surface.region.has_area() or not surface.region.is_finite()
			or not item.allowed_surface_types.has(surface.surface_type)):
		return false
	var contact := surface.contact_region()
	return contact.is_finite() and contact.has_area() and surface.region.encloses(contact)


static func _fits_regions(room: RoomDefinition, item: ItemDefinition,
		surface: SurfaceDefinition, anchor: Vector2) -> bool:
	return (anchor.is_finite() and surface.region.has_point(anchor) and room.item_fits(item, anchor)
			and surface.contact_region().encloses(item.support_rect_at(anchor)))


static func _allowed(surface: SurfaceDefinition, anchor: Vector2, allows_anchor: Callable) -> bool:
	return (not allows_anchor.is_valid() or (allows_anchor.call(anchor)
			and allows_anchor.call(surface.anchor_at(surface.coordinates_at(anchor)))))


static func _preferred(candidate: SurfaceDefinition, current: SurfaceDefinition) -> bool:
	return (current == null or candidate.layer > current.layer
			or (candidate.layer == current.layer and String(candidate.surface_id) < String(current.surface_id)))
