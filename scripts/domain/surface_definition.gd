class_name SurfaceDefinition
extends Resource

@export var surface_id: StringName
@export var surface_type: StringName
@export var region: Rect2
@export var layer: int


func anchor_at(coordinates: Vector2) -> Vector2:
	return region.position + coordinates * region.size


func coordinates_at(anchor: Vector2) -> Vector2:
	return (anchor - region.position) / region.size
