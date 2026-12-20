class_name RoomDefinition
extends Resource

@export var room_id: StringName
@export var name_key: StringName
@export var background: Texture2D
@export var wall_mask: Texture2D
@export var ceiling_art: Texture2D
@export var floor_art: Texture2D
## Full-plane fills behind the transparent detail textures. No save overrides.
@export_color_no_alpha var ceiling_color := Color("#c6d5ba")
@export_color_no_alpha var floor_color := Color("#eaaa70")
@export var bounds: Rect2
@export var horizon_y := 115.0
@export_range(1, 4) var art_density := 2
@export var starter_item_ids: Array[StringName] = []
@export var fixed_item_ids: Array[StringName] = []
@export var fixed_fixtures: Array[RoomFixture] = []
@export var landmarks: Array[RoomLandmark] = []
@export var surfaces: Array[SurfaceDefinition] = []


func find_surface(id: StringName) -> SurfaceDefinition:
	for surface in surfaces:
		if surface != null and surface.surface_id == id:
			return surface
	return null


func item_fits(item: ItemDefinition, at: Vector2) -> bool:
	return (item != null and item.has_valid_geometry() and at.is_finite()
			and bounds.is_finite() and bounds.has_area() and bounds.encloses(item.visual_rect_at(at)))


func expected_art_size() -> Vector2i:
	return Vector2i(bounds.size * art_density)


func fixed_anchor(item_id: StringName) -> Vector2:
	for fixture in fixed_fixtures:
		if fixture != null and fixture.item_id == item_id:
			return fixture.pivot_position
	return Vector2.INF


func landmark_rect(id: StringName) -> Rect2:
	for landmark in landmarks:
		if landmark != null and landmark.landmark_id == id:
			return landmark.region
	return Rect2()


func movable_fixture(id: StringName) -> RoomFixture:
	for fixture in fixed_fixtures:
		if fixture != null and fixture.item_id == id and not fixture.mount_surface_id.is_empty():
			return fixture
	return null
