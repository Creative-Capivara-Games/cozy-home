class_name RoomFixture
extends Resource

## Default pivot in room coordinates, also used to load legacy layouts.
@export var item_id: StringName
@export var pivot_position: Vector2
## Empty for permanent fixtures. A display piece mounts on one surface and
## carries another surface whose coordinates are relative to its default pose.
@export var mount_surface_id: StringName
@export var display_surface_id: StringName
## A room-supplied inventory piece, absent from the scene until placed.
@export var starts_stored := false
@export var blocked_landmark_ids: Array[StringName] = []
