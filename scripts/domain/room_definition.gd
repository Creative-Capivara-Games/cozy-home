class_name RoomDefinition
extends Resource

@export var room_id: StringName
@export var name_key: StringName
@export var background: Texture2D
@export var bounds: Rect2
@export var starter_item_ids: Array[StringName] = []
@export var fixed_item_ids: Array[StringName] = []
@export var surfaces: Array[SurfaceDefinition] = []


func find_surface(id: StringName) -> SurfaceDefinition:
	for surface in surfaces:
		if surface.surface_id == id:
			return surface
	return null



func item_fits(item: ItemDefinition, at: Vector2) -> bool:
	return bounds.encloses(Rect2(at - item.anchor, Vector2(item.size)))
