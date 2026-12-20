extends DecorationRoom

## Standalone interaction study. Uses the real room renderer but never opens
## a player profile. The main scene and the Web export do not load this study.
const CONTENT := preload("res://content/first_slice.tres")
const SHELF := &"fixed_shelf"
const SAMPLE := {"placements": [
	{"item_id": &"plant", "surface_id": &"shelf", "x": 0.25, "y": 0.5, "order": 1},
	{"item_id": &"vintage_figure", "surface_id": &"shelf", "x": 0.75, "y": 0.5, "order": 2},
]}
const IDLE := -2
const MOUSE := -1
var _active := IDLE
var _offset := Vector2.ZERO
var _confirmed: ContentCatalog = CONTENT
var _blocked := false


func _ready() -> void:
	super()
	show_snapshot(CONTENT, SAMPLE)
	resized.connect(_cancel)


func _notification(what: int) -> void:
	if what == NOTIFICATION_APPLICATION_FOCUS_OUT:
		_cancel()


func _cancel() -> void:
	if _active != IDLE:
		_active = IDLE
		_blocked = false
		show_snapshot(_confirmed, SAMPLE)


func _gui_input(event: InputEvent) -> void:
	if event.device == InputEvent.DEVICE_ID_EMULATION:
		return
	if event is InputEventScreenTouch:
		_button(event.index, event.position, event.pressed, event.canceled)
	elif event is InputEventMouseButton and event.button_index == MOUSE_BUTTON_LEFT:
		_button(MOUSE, event.position, event.pressed, event.canceled)
	elif event is InputEventScreenDrag and _active == event.index:
		_preview(event.position)
	elif event is InputEventMouseMotion and _active == MOUSE:
		_preview(event.position)


func _button(id: int, point: Vector2, pressed: bool, canceled: bool) -> void:
	if canceled or (pressed and _active != IDLE):
		_cancel()
	elif pressed:
		var local := camera.room_point(point)
		if not CONTENT.room.bounds.has_point(local):
			return
		_active = id
		var shelf := _confirmed.room.landmark_rect(SHELF)
		_offset = _confirmed.room.fixed_anchor(SHELF) - local if shelf.has_point(local) else Vector2.ZERO
		_preview(point)
	elif id == _active:
		_preview(point)
		if not _blocked:
			_confirmed = catalog
		_cancel()


func _preview(point: Vector2) -> void:
	var target := camera.room_point(point) + _offset
	var room := FurnitureLayout.preview_move(CONTENT, SAMPLE.placements, SHELF, &"wall", target)
	_blocked = room == null
	if _blocked:
		show_snapshot(_confirmed, SAMPLE)
		return
	var candidate := CONTENT.duplicate(false) as ContentCatalog
	candidate.room = room
	show_snapshot(candidate, SAMPLE)


func _draw() -> void:
	super()
	var outline := catalog.room.landmark_rect(SHELF)
	var start := camera.view_point(outline.position)
	var end := camera.view_point(outline.end)
	draw_rect(Rect2(start, end - start).grow(3), INVALID_CUE if _blocked else VALID_CUE, false, 2)
	if _blocked:
		draw_line(start, end, INVALID_CUE, 3)
		draw_line(Vector2(start.x, end.y), Vector2(end.x, start.y), INVALID_CUE, 3)
