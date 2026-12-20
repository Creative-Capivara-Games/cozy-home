extends Control

## Run this scene independently. The sample session has no filesystem or
## IndexedDB access, including when the user paints or stores a whole group.
@export var content: ContentCatalog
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
	if closer or options.has("--closer"):
		room.zoom_at(1.35, room.get_global_rect().get_center())
	if options.has("--overview"):
		home._set_room_view(true)
	elif options.has("--paint"):
		home._start_paint()
	elif options.has("--closed"):
		home._set_inventory_open(false)
