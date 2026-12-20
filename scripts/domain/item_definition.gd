class_name ItemDefinition
extends Resource

@export var item_id: StringName
@export var name_key: StringName
@export var memory_key: StringName
@export var texture: Texture2D
@export var paint_mask: Texture2D
## Optional internal row boundaries, expressed as (source pixel, displayed pixel).
## The texture keeps its full visual bounds; individual bands can use a different height.
@export var texture_row_boundaries: PackedVector2Array
@export var geometry: ItemGeometry
# Compatibility for older standalone catalogs/fixtures. Production authored
# geometry has one source of truth; these getters expose its visual footprint
# rather than requiring a second set of size and anchor values.
@export var size := Vector2i.ZERO:
	get:
		return Vector2i(geometry.visual_bounds.size) if geometry != null else size
@export var anchor := Vector2.ZERO:
	get:
		return geometry.pivot - geometry.visual_bounds.position if geometry != null else anchor
@export var allowed_surface_types: Array[StringName] = []


func has_valid_geometry() -> bool:
	return geometry.is_valid() if geometry != null else (
			size.x > 0 and size.y > 0 and anchor.is_finite())


func visual_rect_at(at: Vector2) -> Rect2:
	if geometry == null:
		return Rect2(at - anchor, Vector2(size))
	return Rect2(geometry.visual_bounds.position + at - geometry.pivot, geometry.visual_bounds.size)


func support_rect_at(at: Vector2) -> Rect2:
	if geometry == null:
		# The legacy resolver required the anchor point on the surface.
		return Rect2(at, Vector2.ZERO)
	return Rect2(geometry.support_region.position + at - geometry.pivot, geometry.support_region.size)


func selection_rect_at(at: Vector2) -> Rect2:
	if geometry == null:
		return visual_rect_at(at)
	return Rect2(geometry.selection_region.position + at - geometry.pivot, geometry.selection_region.size)


func expected_art_size(density: int) -> Vector2i:
	return Vector2i(visual_rect_at(Vector2.ZERO).size * density)
