extends Control

## Run this scene independently. The sample session has no filesystem or
## IndexedDB access, including when the user paints or stores a whole group.
@export var content: ContentCatalog
@export var ceiling: Texture2D
@export var foreground: Texture2D
@export var continuous := true
@export var closer := false
@onready var home: DecorationHome = $Home
@onready var room: DecorationRoom = $Home/Room


class StudyRepository extends SaveRepository:
	func _read_slots() -> Variant:
		return {"current": null, "backup": null} if _slots.is_empty() else _slots.duplicate()

	func _commit(next: Dictionary) -> Error:
		_slots = next.duplicate()
		return OK


func _ready() -> void:
	var options := OS.get_cmdline_user_args()
	var session := GameSession.new(content, StudyRepository.new(content))
	var floor_area := content.room.find_surface(&"floor")
	if (await session.start_new_game() != OK
			or await session.place_item(&"sofa", &"floor", Vector2(0.45, 0.62)) != OK
			or await session.place_item(&"floor_lamp", &"floor", Vector2(0.24, 0.70)) != OK
			or await session.place_item(&"cabinet", &"floor", floor_area.coordinates_at(Vector2(192, 152))) != OK
			or await session.place_item(&"plant", &"cabinet_top", Vector2(0.30, 0.50)) != OK):
		push_error("Cannot assemble the furnished room study")
		return
	home.present(content, session)
	if continuous and not options.has("--baseline"):
		room.draw.connect(_draw_scenery)
	if closer or options.has("--closer"):
		room.zoom_at(1.35, room.get_global_rect().get_center())
	if options.has("--overview"):
		home._set_room_view(true)
	elif options.has("--paint"):
		home._start_paint()
	elif options.has("--closed"):
		home._set_inventory_open(false)


func _draw_scenery() -> void:
	# Extend past the two trim boards without adding a hit target or changing
	# the saved floor. The camera scales artwork and furnishings uniformly.
	var frame := room.image_rect()
	var scale_factor := frame.size.x / content.room.bounds.size.x
	var extent := ceiling.get_size() * (scale_factor / content.room.art_density)
	var upper := frame.position - Vector2(0, extent.y)
	var lower := frame.position + Vector2(0, frame.size.y)
	room.draw_texture_rect(ceiling, Rect2(upper, extent), false)
	room.draw_texture_rect(foreground, Rect2(lower, extent), false)
	if upper.y > 0:
		room.draw_rect(Rect2(frame.position.x, 0, extent.x, upper.y), Color("#8fb5a1"))
	var end := lower.y + extent.y
	if end < room.size.y:
		room.draw_rect(Rect2(frame.position.x, end, extent.x, room.size.y - end), Color("#ce8e61"))
