class_name SurfaceDefinition
extends Resource

@export var surface_id: StringName
@export var surface_type: StringName
## Stored normalized coordinates always resolve against this authored region.
@export var region: Rect2
## An independently authored (possibly inset) contact/mounting region.
## A zero rectangle is the backwards-compatible default for synthetic catalogs.
@export var support_region: Rect2
@export var layer: int


func anchor_at(coordinates: Vector2) -> Vector2:
	return region.position + coordinates * region.size


func coordinates_at(anchor: Vector2) -> Vector2:
	return (anchor - region.position) / region.size


func contact_region() -> Rect2:
	return region if support_region == Rect2() else support_region
