class_name DecorationHome
extends Control

signal session_lost

const MOUSE := -1
const INACTIVE := -2
const TAP_SLOP := 8.0

@onready var _room: DecorationRoom = %Room
@onready var _inventory: DecorationInventory = %Inventory
@onready var _hud: DecorationHud = %HUD

var _catalog: ContentCatalog
var _session: GameSession
var _item: ItemDefinition
var _pointer := INACTIVE
var _start := Vector2.ZERO
var _grab_offset := Vector2.ZERO
var _drag_source := false
var _moved := false
var _saving := false
var _inventory_open := true
var _room_view := false
var _web_canvas: JavaScriptObject
var _web_cancel: JavaScriptObject


func _ready() -> void:
	_room.resized.connect(_cancel_gestures)
	resized.connect(_layout_overlays)
	_inventory.item_selected.connect(_select_item)
	_inventory.scrolled.connect(_cancel_room_pointer)
	_hud.inventory.toggled.connect(_set_inventory_open)
	_hud.room_view.pressed.connect(_set_room_view.bind(true))
	_hud.edit.pressed.connect(_set_room_view.bind(false))
	_layout_overlays()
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
	_set_room_view(false)
	_refresh()
	_hud.set_status("")


func _refresh() -> void:
	var snapshot := _session.snapshot()
	_room.show_snapshot(_catalog, snapshot)
	var placed: Array[StringName] = []
	for entry in _room.placements:
		placed.append(entry["item_id"])
	var available: Array[ItemDefinition] = []
	for id: StringName in snapshot.get("owned_item_ids", []):
		if not placed.has(id) and not _catalog.room.fixed_item_ids.has(id):
			available.append(_catalog.find_item(id))
	_inventory.show_items(available)


func _layout_overlays() -> void:
	_cancel_gestures()
	_inventory.layout_for(size, size.x > size.y, DecorationHud.MARGIN, _hud.header_end())


func _set_inventory_open(open: bool) -> void:
	_cancel_gestures()
	_inventory_open = open
	_inventory.visible = open and not _room_view


func _set_room_view(enabled: bool) -> void:
	_cancel_gestures()
	_room_view = enabled
	_inventory.visible = _inventory_open and not enabled
	_hud.show_room_view(enabled)
	if is_visible_in_tree():
		(_hud.edit if enabled else _hud.room_view).grab_focus()


func _select_item(item: ItemDefinition) -> void:
	if _saving:
		return
	cancel_interaction()
	_item = item
	_hud.set_status(tr("DECOR_SELECTED") % tr(item.name_key))
	_room.set_preview(item)
	_inventory.set_selected(item)


func _input(event: InputEvent) -> void:
	if not is_visible_in_tree() or _session == null or _saving:
		return
	if event is InputEventScreenTouch:
		if _pointer == INACTIVE and _inventory.handle_touch(event):
			get_viewport().set_input_as_handled()
		else:
			_pointer_button(event.index, event.position, event.pressed, event.canceled)
	elif event is InputEventScreenDrag:
		if _inventory.handle_drag(event):
			get_viewport().set_input_as_handled()
		else:
			_move_pointer(event.index, event.position)
	elif event is InputEventMouse:
		if event.device == InputEvent.DEVICE_ID_EMULATION:
			if _pointer >= 0 or _inventory.owns_touch() or _inventory.covers(event.position):
				get_viewport().set_input_as_handled()
		elif event is InputEventMouseButton:
			if _inventory.handle_wheel(event):
				get_viewport().set_input_as_handled()
			elif event.button_index == MOUSE_BUTTON_LEFT:
				_pointer_button(MOUSE, event.position, event.pressed, event.canceled)
		elif event is InputEventMouseMotion:
			_move_pointer(MOUSE, event.position)


func _pointer_button(id: int, point: Vector2, pressed: bool, cancelled: bool) -> void:
	if pressed and not cancelled and _pointer == INACTIVE and not _inventory.owns_touch():
		_start_pointer(id, point)
	elif not pressed and _pointer == id:
		get_viewport().set_input_as_handled()
		if cancelled:
			cancel_interaction()
		elif _drag_source and not _moved:
			if not _hud.covers(point) and (_inventory.grip_at(point) == _item or _room_is_open_at(point)):
				_select_item(_item)
			else:
				cancel_interaction()
		elif _drag_source or not _moved:
			var item := _item
			var drop := _room.room_point(point) + _grab_offset
			var surface := _drop_surface_at(point, drop)
			cancel_interaction()
			if surface != null:
				await _place(item, surface, drop)
			else:
				_hud.set_status("DECOR_INVALID")
		else:
			cancel_interaction()


func _start_pointer(id: int, point: Vector2) -> void:
	if _hud.covers(point):
		return
	var grip_item := _inventory.grip_at(point)
	var in_room := _room_is_open_at(point)
	var room_point := _room.room_point(point)
	var placed := _room.find_item(room_point) if in_room and _item == null else null
	if grip_item == null and placed == null and (_item == null or not _stage_is_open_at(point)):
		return
	if grip_item != null:
		_item = grip_item
	elif placed != null:
		_item = placed
		_grab_offset = _placed_anchor(placed) - room_point
	_drag_source = grip_item != null or placed != null
	_pointer = id
	_start = point
	_room.set_preview(_item)
	_inventory.set_selected(_item)
	get_viewport().set_input_as_handled()


func _stage_is_open_at(point: Vector2) -> bool:
	return _room.get_global_rect().has_point(point) and not _hud.covers(point) \
			and not _inventory.covers(point)


func _room_is_open_at(point: Vector2) -> bool:
	return _stage_is_open_at(point) and _catalog.room.bounds.has_point(_room.room_point(point))


func _drop_surface_at(pointer: Vector2, anchor: Vector2) -> SurfaceDefinition:
	if not _room_is_open_at(pointer) or not _stage_is_open_at(_room.canvas_point(anchor)):
		return null
	return _room.drop_surface(_item, anchor)


func _move_pointer(id: int, point: Vector2) -> void:
	if _pointer != id:
		return
	_moved = _moved or _start.distance_to(point) >= TAP_SLOP
	if _drag_source:
		get_viewport().set_input_as_handled()
		if _moved:
			if _room_is_open_at(point):
				var drop := _room.room_point(point) + _grab_offset
				_room.set_preview(_item, drop, _drop_surface_at(point, drop) != null)
			else:
				_room.set_preview(_item)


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
	_hud.navigation.disabled = true
	_hud.set_status("DECOR_SAVING")
	var result := await _session.place_item(item.item_id, surface.surface_id,
			(point - surface.region.position) / surface.region.size)
	_saving = false
	_hud.navigation.disabled = false
	if _session.snapshot().is_empty():
		session_lost.emit()
		return
	_refresh()
	match result:
		OK:
			_hud.set_status("DECOR_SAVED")
		ERR_BUSY:
			_hud.set_status("SHELL_SAVE_CHANGED")
		_:
			_hud.set_status("DECOR_SAVE_FAILED")


func _cancel_room_pointer() -> void:
	if _pointer == INACTIVE:
		return
	if _drag_source:
		_clear_selection()
	_reset_pointer()


func _cancel_gestures() -> void:
	_inventory.cancel_touch()
	_cancel_room_pointer()


func _reset_pointer() -> void:
	_pointer = INACTIVE
	_grab_offset = Vector2.ZERO
	_drag_source = false
	_moved = false


func _clear_selection() -> void:
	if _item == null:
		return
	_item = null
	_room.set_preview(null)
	_inventory.set_selected(null)
	_hud.set_status("")


func cancel_interaction() -> void:
	if not is_node_ready():
		return
	_cancel_gestures()
	_clear_selection()


func _notification(what: int) -> void:
	if what == NOTIFICATION_APPLICATION_FOCUS_OUT:
		cancel_interaction()
