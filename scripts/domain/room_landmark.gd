class_name RoomLandmark
extends Resource

## Scene landmarks are observable for HUD occlusion measurements, not collision
## surfaces. The room layout and placement predicate are independent of overlays.
@export var landmark_id: StringName
@export var region: Rect2
