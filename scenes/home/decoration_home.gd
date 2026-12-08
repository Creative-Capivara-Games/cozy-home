class_name DecorationHome
extends VBoxContainer

signal session_lost

const MOUSE := -1
const INACTIVE := -2
const TAP_SLOP := 8.0

@onready var _room: DecorationRoom = %Room
@onready var _scroll: ScrollContainer = %Content
@onready var _inventory_scroll: ScrollContainer = %InventoryScroll
@onready var _slots: VBoxContainer = %Slots
@onready var _navigate: Button = %ToNeighborhood
@onready var _status: Label = %Status

var _catalog: ContentCatalog
var _session: GameSession
var _item: ItemDefinition
var _grips: Dictionary[Control, ItemDefinition] = {}
var _pointer := INACTIVE
var _start := Vector2.ZERO
var _grab_offset := Vector2.ZERO
var _drag_source := false
var _moved := false
var _saving := false
var _inventory_touch := INACTIVE
var _inventory_start := Vector2.ZERO
var _inventory_offset := 0
var _inventory_moved := false
var _inventory_item: ItemDefinition
var _web_canvas: JavaScriptObject
var _web_cancel: JavaScriptObject


func _ready() -> void:
	_room.resized.connect(_cancel_active_gesture)
	_scroll.get_v_scroll_bar().value_changed.connect(_on_scroll)
	_inventory_scroll.get_v_scroll_bar().value_changed.connect(_on_scroll)
	get_viewport().size_changed.connect(_layout_room)
	_layout_room()
	visibility_changed.connect(cancel_interaction)
	if OS.has_feature("web"):
		# The Web template translates DOM touchcancel to a normal release.
		_web_canvas = JavaScriptBridge.get_interface("document").querySelector("canvas")
		_web_cancel = JavaScriptBridge.create_callback(func(_args: Array) -> void: cancel_interaction())
		_web_canvas.addEventListener("touchcancel", _web_cancel, true)


func _exit_tree() -> void:
	if _web_canvas != null:
		_web_canvas.removeEventListener("touchcancel", _web_cancel, true)


func present(catalog: ContentCatalog, session: GameSession) -> void:
	_catalog = catalog
	_session = session
	cancel_interaction()
	_refresh()
	_status.text = "DECOR_EMPTY" if _grips.is_empty() else ""


func _refresh() -> void:
	var snapshot := _session.snapshot()
	_room.show_snapshot(_catalog, snapshot)
	for node in _slots.get_children():
		_slots.remove_child(node)
		node.queue_free()
	_grips.clear()
	var placed: Array[StringName] = []
	for entry in _room.placements:
		placed.append(entry["item_id"])
	for id: StringName in snapshot.get("owned_item_ids", []):
		if not placed.has(id) and not _catalog.room.fixed_item_ids.has(id):
			_add_inventory_item(_catalog.find_item(id))


func _layout_room() -> void:
	cancel_interaction()
	var viewport := get_viewport_rect().size
	_room.custom_minimum_size.y = 182.0 if viewport.x < 580.0 and viewport.y > 415.0 else 106.0


func _add_inventory_item(item: ItemDefinition) -> void:
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 4)
	_slots.add_child(row)
	var grip := PanelContainer.new()
	grip.custom_minimum_size = Vector2(50, 50)
	grip.theme_type_variation = &"Inlay"
	grip.mouse_filter = Control.MOUSE_FILTER_STOP
	grip.mouse_default_cursor_shape = CURSOR_DRAG
	row.add_child(grip)
	grip.draw.connect(_draw_grip.bind(grip, item))
	_grips[grip] = item
	var button := Button.new()
	button.text = item.name_key
	button.size_flags_horizontal = SIZE_EXPAND_FILL
	button.custom_minimum_size.y = 50
	button.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	button.mouse_default_cursor_shape = CURSOR_POINTING_HAND
	button.pressed.connect(_select_item.bind(item))
	row.add_child(button)


func _draw_grip(grip: Control, item: ItemDefinition) -> void:
	var fitted := Vector2(item.size) * minf(30.0 / item.size.x, 33.0 / item.size.y)
	DecorationRoom.paint_item(grip, item, Rect2((grip.size - fitted) * 0.5, fitted))


func _select_item(item: ItemDefinition) -> void:
	if _saving:
		return
	cancel_interaction()
	_item = item
	_status.text = tr("DECOR_SELECTED") % tr(item.name_key)
	_room.set_preview(item)


func _input(event: InputEvent) -> void:
	if not is_visible_in_tree() or _session == null or _saving:
		return
	if event is InputEventScreenTouch:
		if _handle_inventory_touch(event):
			get_viewport().set_input_as_handled()
		else:
			_pointer_button(event.index, event.position, event.pressed, event.canceled)
	elif event is InputEventScreenDrag:
		if _inventory_touch == event.index:
			var distance: float = event.position.y - _inventory_start.y
			_inventory_moved = _inventory_moved or absf(distance) >= TAP_SLOP
			if _inventory_moved:
				_inventory_scroll.scroll_vertical = _inventory_offset - roundi(distance)
			get_viewport().set_input_as_handled()
		else:
			_move_pointer(event.index, event.position)
	elif event is InputEventMouse:
		if event.device == InputEvent.DEVICE_ID_EMULATION:
			if _pointer >= 0 or _inventory_touch >= 0 or _inventory_contains(event.position):
				get_viewport().set_input_as_handled()
		elif event is InputEventMouseButton and event.button_index == MOUSE_BUTTON_LEFT:
			_pointer_button(MOUSE, event.position, event.pressed, event.canceled)
		elif event is InputEventMouseMotion:
			_move_pointer(MOUSE, event.position)


func _handle_inventory_touch(event: InputEventScreenTouch) -> bool:
	if event.pressed and _pointer == INACTIVE and _inventory_touch == INACTIVE:
		if _inventory_contains(event.position) and _inventory_item_at(event.position) == null:
			_inventory_touch = event.index
			_inventory_start = event.position
			_inventory_offset = _inventory_scroll.scroll_vertical
			_inventory_item = _inventory_name_at(event.position)
			return true
	elif not event.pressed and event.index == _inventory_touch:
		var item := _inventory_item
		var tap := not event.canceled and not _inventory_moved \
				and _inventory_start.distance_to(event.position) < TAP_SLOP
		_reset_inventory_touch()
		if tap and item != null and item == _inventory_name_at(event.position):
			_select_item(item)
		return true
	return false


func _inventory_contains(point: Vector2) -> bool:
	return _inventory_scroll.get_global_rect().intersection(_scroll.get_global_rect()).has_point(point)


func _inventory_name_at(point: Vector2) -> ItemDefinition:
	if not _inventory_contains(point):
		return null
	for grip in _grips:
		var name_button := grip.get_parent().get_child(1) as Button
		if name_button.get_global_rect().has_point(point):
			return _grips[grip]
	return null


func _pointer_button(id: int, point: Vector2, pressed: bool, cancelled: bool) -> void:
	if pressed and not cancelled and _pointer == INACTIVE and _scroll.get_global_rect().has_point(point):
		var grip_item := _inventory_item_at(point)
		var room_point := _room.room_point(point)
		var in_room := _room.get_global_rect().has_point(point) and _catalog.room.bounds.has_point(room_point)
		var placed := _room.find_item(room_point) if in_room and _item == null else null
		if grip_item != null or placed != null or (_item != null and in_room):
			if grip_item != null:
				_item = grip_item
			elif placed != null:
				_item = placed
				_grab_offset = _placed_anchor(placed) - room_point
			_drag_source = grip_item != null or placed != null
			_pointer = id
			_start = point
			_room.set_preview(_item)
			if _drag_source:
				get_viewport().set_input_as_handled()
	elif not pressed and _pointer == id:
		if _drag_source or not _moved:
			get_viewport().set_input_as_handled()
		if cancelled:
			cancel_interaction()
		elif _drag_source and not _moved:
			_select_item(_item)
		elif _drag_source or not _moved:
			var item := _item
			var drop := _room.room_point(point) + _grab_offset
			var visible_room := _scroll.get_global_rect().intersection(_room.get_global_rect())
			var surface := _room.drop_surface(item, drop) if visible_room.has_point(point) else null
			cancel_interaction()
			if surface != null:
				await _place(item, surface, drop)
			else:
				_status.text = "DECOR_INVALID"
		else:
			cancel_interaction()


func _move_pointer(id: int, point: Vector2) -> void:
	if _pointer != id:
		return
	_moved = _moved or _start.distance_to(point) >= TAP_SLOP
	if _drag_source:
		get_viewport().set_input_as_handled()
		if _moved:
			var drop := _room.room_point(point) + _grab_offset
			_room.set_preview(_item, drop, _room.drop_surface(_item, drop) != null)


func _inventory_item_at(point: Vector2) -> ItemDefinition:
	if not _inventory_contains(point):
		return null
	for grip in _grips:
		if grip.get_global_rect().has_point(point):
			return _grips[grip]
	return null


func _placed_anchor(item: ItemDefinition) -> Vector2:
	for entry in _room.placements:
		if entry["item_id"] == item.item_id:
			var surface := _catalog.room.find_surface(entry["surface_id"])
			return surface.anchor_at(Vector2(entry["x"], entry["y"]))
	return Vector2.ZERO


func is_saving() -> bool:
	return _saving


func _place(item: ItemDefinition, surface: SurfaceDefinition, point: Vector2) -> void:
	_saving = true
	_navigate.disabled = true
	_status.text = "DECOR_SAVING"
	var result := await _session.place_item(item.item_id, surface.surface_id,
			(point - surface.region.position) / surface.region.size)
	_saving = false
	_navigate.disabled = false
	if _session.snapshot().is_empty():
		session_lost.emit()
		return
	_refresh()
	match result:
		OK:
			_status.text = "DECOR_SAVED"
		ERR_BUSY:
			_status.text = "SHELL_SAVE_CHANGED"
		_:
			_status.text = "DECOR_SAVE_FAILED"


func _on_scroll(_offset: float) -> void:
	_cancel_active_gesture()


func _cancel_active_gesture() -> void:
	if _pointer != INACTIVE:
		cancel_interaction()


func _reset_inventory_touch() -> void:
	_inventory_touch = INACTIVE
	_inventory_item = null
	_inventory_moved = false


func cancel_interaction() -> void:
	_reset_inventory_touch()
	_pointer = INACTIVE
	_item = null
	_grab_offset = Vector2.ZERO
	_drag_source = false
	_moved = false
	if is_instance_valid(_room):
		_room.set_preview(null)


func _notification(what: int) -> void:
	if what == NOTIFICATION_APPLICATION_FOCUS_OUT:
		cancel_interaction()
