class_name DecorationHome
extends Control

signal session_lost

const MOUSE := -1
const INACTIVE := -2
const TAP_SLOP := 8.0
const TOUCH_CLEARANCE := 10.0
const WHEEL_ZOOM_STEP := 1.15
const MIN_PINCH_DISTANCE := 2.0

@export_range(0.0, 96.0) var touch_drag_offset := 48.0
@export_range(0.0, 32.0) var snap_tolerance := 14.0
@export_range(0.0, 24.0) var selection_tolerance := 10.0

@onready var _paint: PaintPanel = %Paint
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
var _placed_source: ItemDefinition
var _moved := false
var _pan_source := false
var _last_pointer := Vector2.ZERO
# Only gestures accepted by the room own touches. HUD/tray touches stay independent.
var _room_touches: Dictionary[int, Vector2] = {}
var _hud_touch := INACTIVE
var _suppressed_hud_touches: Dictionary[int, bool] = {}
var _pinching := false
var _draining_pinch := false
var _saving := false
var _confirm_store := ""
var _next_hit: ItemDefinition
var _inventory_open := false
var _room_view := false
var _scrolling := false
var _web_canvas: JavaScriptObject
var _web_cancel: JavaScriptObject


func _ready() -> void:
	_paint.confirmed.connect(_apply_paint)
	_paint.preview_changed.connect(_preview_paint)
	_paint.dismissed.connect(_end_paint)
	_hud.personalize.pressed.connect(_start_paint)
	_room.resized.connect(_cancel_gestures)
	resized.connect(_layout_overlays)
	_inventory.item_selected.connect(_select_item)
	_inventory.scrolled.connect(_cancel_room_gesture_for_scroll)
	_hud.inventory.toggled.connect(_set_inventory_open)
	_hud.done.pressed.connect(_set_inventory_open.bind(false))
	_hud.furniture.pressed.connect(cancel_interaction)
	_hud.room_view.pressed.connect(_set_room_view.bind(true))
	_hud.edit.pressed.connect(_set_room_view.bind(false))
	_hud.return_item.pressed.connect(_return_selected)
	_hud.zoom_in.pressed.connect(_zoom_from_hud.bind(WHEEL_ZOOM_STEP))
	_hud.zoom_out.pressed.connect(_zoom_from_hud.bind(1.0 / WHEEL_ZOOM_STEP))
	_room.zoom_changed.connect(_hud.set_zoom)
	_layout_overlays()
	_hud.set_zoom(_room.camera.zoom)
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
	var first_room := _catalog != catalog or _session != session
	_catalog = catalog
	_session = session
	cancel_interaction()
	_inventory_open = false
	_set_room_view(false)
	_refresh()
	if first_room:
		_room.reset_camera()
	_hud.set_status("")


func reveal_reward(item_id: StringName) -> void:
	if _inventory.reveal_item(item_id):
		_hud.inventory.set_pressed_no_signal(true)
		_set_inventory_open(true)


func _refresh() -> void:
	var snapshot := _session.snapshot()
	_room.show_snapshot(_catalog, snapshot)
	var placed: Array[StringName] = []
	for entry in _room.placements:
		placed.append(entry["item_id"])
	var available: Array[ItemDefinition] = []
	var displayed: Array[ItemDefinition] = []
	# Room starters in storage become persisted inventory on their first move.
	var stock: Array = snapshot.get("owned_item_ids", []).duplicate()
	for fixture in _catalog.room.fixed_fixtures:
		if not fixture.mount_surface_id.is_empty() and not stock.has(fixture.item_id):
			stock.append(fixture.item_id)
	for id: StringName in stock:
		var visible_item: bool = _room.grid.poses.has(id) if _room.grid != null else (
				placed.has(id) or _room.catalog.room.movable_fixture(id) != null)
		if visible_item:
			displayed.append(_catalog.find_item(id))
		elif not _room.catalog.room.fixed_item_ids.has(id):
			available.append(_catalog.find_item(id))
	_inventory.finishes = _room.finishes.duplicate()
	_inventory.show_items(available, displayed)
	_update_return_action()
	_layout_inventory()


func _layout_overlays() -> void:
	_cancel_gestures()
	_layout_inventory()


func _layout_inventory() -> void:
	var landscape := size.x > size.y
	_inventory.layout_for(size, landscape, DecorationHud.MARGIN, _hud.header_end())
	_sync_drawer()
	_paint.layout_for(size)
	if _paint.visible:
		_fit_paint()


func _sync_drawer() -> void:
	var open := _inventory_open and not _room_view and not _paint.visible
	_inventory.visible = open and not _inventory.is_empty() and not _hud.has_context()
	_hud.inventory.set_pressed_no_signal(_inventory_open)
	_hud.set_drawer(open, _inventory.is_empty())


func _fit_paint() -> void:
	# Keep the selected region above the palette without cropping a high shelf.
	var bottom := _room.overview_rect().end.y
	if _room.wall_selected:
		bottom = _room.canvas_point(_room.wall_area().end).y - _room.global_position.y
	elif _item and _room.grid and _room.grid.poses.has(_item.item_id):
		var bounds := _room.grid.visual(_item.item_id, _room.grid.poses)
		bottom = _room.canvas_point(bounds.end).y - _room.global_position.y
	_room.position.y = minf(0.0, _paint.position.y - bottom - 14.0)


func _paint_target() -> StringName:
	if _room.wall_selected:
		return &"wall"
	if _item != null and _inventory.is_placed(_item) and _item.paint_mask != null \
			and PaintPalette.DEFAULTS.has(_item.item_id):
		return _item.item_id
	return &""


func _start_paint() -> void:
	var target := _paint_target()
	if _saving or _session == null or target.is_empty() or not _confirm_store.is_empty():
		return
	_cancel_gestures()
	_hud.hide()
	_inventory.hide()
	_room.set_overview(true)
	var snapshot := _session.snapshot()
	# Only offer a write for targets accepted by the existing save contract.
	var can_save := PaintPalette.can_save_target(_catalog, snapshot.owned_item_ids, target)
	_paint.present(snapshot, target, can_save)
	_layout_inventory()


func _preview_paint(target: StringName, color: Color) -> void:
	if target != _paint_target():
		return
	if target == &"wall":
		_room.wall_color = color
	else:
		_room.finishes[target] = color
	_room.queue_redraw()


func _end_paint() -> void:
	_paint.hide()
	_room.position.y = 0.0
	_room.set_overview(false)
	_room.show_snapshot(_catalog, _session.snapshot())
	_hud.show()
	_layout_inventory()
	if _hud.personalize.is_visible_in_tree():
		_hud.personalize.grab_focus()


func _apply_paint(target: StringName, color_id: StringName) -> void:
	if _saving or not _paint.is_visible_in_tree() or target != _paint_target():
		return
	_end_paint()
	await _save_decoration(_session.set_color.bind(target, color_id), "PAINT_SAVED")


func _zoom_from_hud(factor: float) -> void:
	if not _room_view and not _saving:
		_cancel_gestures()
		_room.zoom_at(factor, _room.get_global_rect().get_center())


func _dismiss_context() -> void:
	_cancel_gestures()
	if _room.wall_selected or (_item and _inventory.is_placed(_item)):
		_clear_selection()


func _set_inventory_open(open: bool) -> void:
	_dismiss_context()
	_inventory_open = open
	_layout_inventory()
	if is_visible_in_tree():
		(_hud.done if open else _hud.inventory).grab_focus()


func _set_room_view(enabled: bool) -> void:
	_dismiss_context()
	_room_view = enabled
	_update_return_action()
	_room.set_overview(enabled)
	_hud.show_room_view(enabled)
	_layout_inventory()
	if is_visible_in_tree():
		(_hud.edit if enabled else _hud.room_view).grab_focus()


func _select_item(item: ItemDefinition) -> void:
	if _saving:
		return
	cancel_interaction()
	_item = item
	var fixture := _catalog.room.movable_fixture(item.item_id)
	if _inventory.is_placed(item):
		_hud.set_status("")
	elif fixture != null:
		var mount := _catalog.room.find_surface(fixture.mount_surface_id)
		_hud.set_status("DECOR_FLOOR_MOUNT" if mount.surface_type == &"floor" else "DECOR_MOUNT")
	else:
		_hud.set_status("DECOR_LEGACY_SELECTED" if _has_saved_placement(item) else tr("DECOR_SELECTED") % tr(item.name_key))
	_room.set_preview(item)
	_inventory.set_selected(item)
	_update_return_action()
	GameAudio.play_cue("select")


func _input(event: InputEvent) -> void:
	if not is_visible_in_tree() or _session == null or _saving:
		return
	if _paint.visible:
		if event.is_action_pressed("ui_cancel"):
			_end_paint()
			get_viewport().set_input_as_handled()
		return
	if event is InputEventScreenTouch:
		_handle_room_touch(event)
	elif event is InputEventScreenDrag:
		if _suppressed_hud_touches.has(event.index):
			get_viewport().set_input_as_handled()
		elif _room_touches.has(event.index):
			_move_touch(event.index, event.position)
			get_viewport().set_input_as_handled()
		else:
			_move_pointer(event.index, event.position)
	elif event is InputEventMouse:
		if event.device == InputEvent.DEVICE_ID_EMULATION:
			if _pointer >= 0 or not _room_touches.is_empty() or _inventory.covers(event.position):
				get_viewport().set_input_as_handled()
		elif event is InputEventMouseButton:
			if _inventory.handle_wheel(event):
				get_viewport().set_input_as_handled()
			elif event.button_index == MOUSE_BUTTON_LEFT:
				_pointer_button(MOUSE, event.position, event.pressed, event.canceled)
			elif event.pressed and not _room_view and _stage_is_open_at(event.position) \
					and event.button_index in [MOUSE_BUTTON_WHEEL_UP, MOUSE_BUTTON_WHEEL_DOWN]:
				_cancel_gestures()
				var direction := 1.0 if event.button_index == MOUSE_BUTTON_WHEEL_UP else -1.0
				var steps: float = event.factor if event.factor > 0.0 else 1.0
				_room.zoom_at(pow(WHEEL_ZOOM_STEP, direction * steps), event.position)
				get_viewport().set_input_as_handled()
		elif event is InputEventMouseMotion:
			_move_pointer(MOUSE, event.position)


func _handle_room_touch(event: InputEventScreenTouch) -> void:
	var id := event.index
	if _suppressed_hud_touches.has(id):
		if not event.pressed:
			_suppressed_hud_touches.erase(id)
		get_viewport().set_input_as_handled()
		return
	if id == _hud_touch and not event.pressed:
		_hud_touch = INACTIVE
		# Let Godot release/cancel the original native HUD button normally.
		return
	if event.canceled:
		if _room_touches.has(id) or _pointer == id:
			cancel_interaction()
			get_viewport().set_input_as_handled()
		return
	if event.pressed:
		if _hud_touch != INACTIVE:
			_suppressed_hud_touches[id] = true
			get_viewport().set_input_as_handled()
			return
		if _draining_pinch or _pinching:
			# Never let a finger remaining from a pinch become a placement tap.
			_room_touches[id] = event.position
			if _room_touches.size() > 2:
				_pinching = false
				_draining_pinch = true
			get_viewport().set_input_as_handled()
			return
		if not _room_touches.is_empty():
			# A second finger invalidates the original drag before any release.
			# Pinch only starts when both touches are on unobstructed stage space.
			var first: Vector2 = _room_touches.values()[0]
			_room_touches[id] = event.position
			var can_pinch := not _room_view and _stage_is_open_at(first) \
					and _stage_is_open_at(event.position)
			_cancel_room_pointer()
			_pinching = can_pinch
			_draining_pinch = not _pinching
			_update_return_action()
			get_viewport().set_input_as_handled()
			return
		if _pointer == INACTIVE and _hud.covers(event.position):
			_hud_touch = id
			return
		_pointer_button(id, event.position, true, false)
		if _pointer == id:
			_room_touches[id] = event.position
	else:
		if _room_touches.has(id):
			var was_pinch := _pinching or _draining_pinch
			_room_touches.erase(id)
			if was_pinch:
				_pinching = false
				_draining_pinch = not _room_touches.is_empty()
				_update_return_action()
				get_viewport().set_input_as_handled()
				return
			_pointer_button(id, event.position, false, false)
		else:
			_pointer_button(id, event.position, false, false)


func _move_touch(id: int, point: Vector2) -> void:
	if _pinching and _room_touches.size() == 2:
		var previous: Array = _room_touches.values()
		_room_touches[id] = point
		var current: Array = _room_touches.values()
		var a: Vector2 = previous[0]
		var b: Vector2 = previous[1]
		var c: Vector2 = current[0]
		var d: Vector2 = current[1]
		if not _stage_is_open_at(c) or not _stage_is_open_at(d):
			_pinching = false
			_draining_pinch = true
			return
		var distance := a.distance_to(b)
		var next_distance := c.distance_to(d)
		if distance >= MIN_PINCH_DISTANCE and next_distance >= MIN_PINCH_DISTANCE:
			_room.pinch_between((a + b) * 0.5, (c + d) * 0.5, next_distance / distance)
	elif not _draining_pinch:
		_room_touches[id] = point
		_move_pointer(id, point)


func _pointer_button(id: int, point: Vector2, pressed: bool, cancelled: bool) -> void:
	if pressed and not cancelled and _pointer == INACTIVE:
		_start_pointer(id, point)
	elif not pressed and _pointer == id:
		get_viewport().set_input_as_handled()
		_moved = _moved or _start.distance_to(point) >= TAP_SLOP
		if cancelled or _scrolling:
			cancel_interaction()
		elif _drag_source and not _moved:
			if _inventory_origin_at(point) == _item or _room_is_open_at(point):
				_select_item(_next_hit if _next_hit else _item)
			else:
				cancel_interaction()
		elif _pan_source and _moved:
			_pan_to(point)
			_reset_pointer()
		elif _pan_source and _room_is_open_at(point) and _handle_stage_tap(point):
			return
		elif _item != null and (_drag_source or not _moved):
			var item := _item
			var target := _resolve_target(point)
			cancel_interaction()
			if target.is_valid() and not target.candidate.is_empty():
				var at: Dictionary = target.candidate.at
				_room.hold_drop(target.candidate.scene)
				await _save_decoration(_session.place_grid.bind(item.item_id, at.surface, at.cell), "DECOR_SAVED")
			elif target.is_valid():
				await _place(item, target.surface, target.anchor)
			else:
				var moving_group := _catalog.room.movable_fixture(item.item_id) != null
				_hud.set_status("DECOR_FURNITURE_BLOCKED" if moving_group else "DECOR_INVALID")
				GameAudio.play_cue("invalid")
		else:
			cancel_interaction()


func _handle_stage_tap(point: Vector2) -> bool:
	# Stored pieces own tap-to-place. Keep explicit transfers to a support
	# and wall mounting, but a free floor tap dismisses placed-item actions.
	if _item != null:
		if not _inventory.is_placed(_item) or _room.grid == null:
			return false
		var surface := _room.drop_surface(_item, _room.room_point(point))
		if surface and surface.surface_type != &"floor":
			return false
	var wall := not _room_view and _room.on_free_wall(_room.room_point(point))
	cancel_interaction()
	if wall:
		_room.wall_selected = true
		_room.queue_redraw()
		_hud.set_status("")
		_update_return_action()
		GameAudio.play_cue("select")
	return true


func _start_pointer(id: int, point: Vector2) -> void:
	if _hud.covers(point):
		return
	var grip_item := _inventory_origin_at(point)
	var room_point := _room.room_point(point)
	var placement: Dictionary
	if grip_item == null and _room_is_open_at(point):
		# An armed inventory item owns tap-to-place even over existing furniture.
		if _item == null or _inventory.is_placed(_item):
			var tolerance := _room.room_distance(selection_tolerance)
			_placed_source = _room.find_item(room_point, tolerance)
			if _item and _room.grid and _placed_source:
				var hits := _room.grid.hits_at(room_point)
				var index := hits.find(_item.item_id)
				if index >= 0 and hits.size() > 1:
					# A repeat tap cycles through overlapping pieces. Dragging
					# instead moves the piece that was already selected.
					_placed_source = _item
					_next_hit = _catalog.find_item(hits[(index + 1) % hits.size()])
			# Tapping the display of another piece transfers a selected decoration.
			if _item != null and _placed_source != null and _placed_source != _item:
				var owner := _catalog.room.movable_fixture(_placed_source.item_id)
				if owner != null and _room.grid != null:
					var drop := _room.grid.target(_item.item_id, room_point)
					if drop.reason != &"outside" and drop.at.surface == owner.display_surface_id:
						_placed_source = null
				elif owner != null:
					var top := PlacementResolver.direct_surface(_room.catalog.room, _item, room_point)
					if top != null and owner.display_surface_id == top.surface_id:
						_placed_source = null
			placement = _room.placement_of(_placed_source)
	if grip_item == null and _placed_source == null and not _stage_is_open_at(point):
		return
	if grip_item != null:
		_item = grip_item
		if _inventory.is_placed(grip_item):
			_placed_source = grip_item
	elif _placed_source != null:
		_item = _placed_source
		var fixture := _room.catalog.room.movable_fixture(_item.item_id)
		if _room.grid != null:
			_grab_offset = _room.grid.anchor(_item.item_id, _room.grid.poses) - room_point
		elif fixture != null:
			_grab_offset = fixture.pivot_position - room_point
		else:
			var surface := _room.catalog.room.find_surface(placement["surface_id"])
			_grab_offset = surface.anchor_at(Vector2(placement["x"], placement["y"])) - room_point
	if _placed_source or grip_item:
		_room.wall_selected = false
		_confirm_store = ""
	_drag_source = grip_item != null or _placed_source != null
	_pan_source = not _drag_source
	_pointer = id
	_start = point
	_last_pointer = point
	_room.set_preview(_item)
	_inventory.set_selected(_item)
	_update_return_action()
	get_viewport().set_input_as_handled()


func _inventory_origin_at(point: Vector2) -> ItemDefinition:
	return null if _hud.covers(point) else _inventory.grip_at(point)

func _stage_is_open_at(point: Vector2) -> bool:
	return _room.get_global_rect().has_point(point) and not _hud.covers(point) \
			and not _inventory.covers(point)


func _room_is_open_at(point: Vector2) -> bool:
	var frame := SurfaceGrid.FRAME if _room.grid != null else _catalog.room.bounds
	return _stage_is_open_at(point) and frame.has_point(_room.room_point(point))


func _anchor_is_open(anchor: Vector2) -> bool:
	return _stage_is_open_at(_room.canvas_point(anchor))


func _resolve_target(pointer: Vector2) -> PlacementResolver.Result:
	var desired := _room.room_point(pointer) + _grab_offset
	if _pointer >= 0 and _moved and _drag_source:
		var footprint := _item.visual_rect_at(desired)
		var start := _room.canvas_point(footprint.position)
		var end := _room.canvas_point(footprint.end)
		var lift := _adaptive_touch_lift(pointer.y, Rect2(start, end - start),
				_room.get_global_rect(), touch_drag_offset)
		desired = _room.room_point(pointer - Vector2(0.0, lift)) + _grab_offset
	if not _stage_is_open_at(pointer) or not _anchor_is_open(desired):
		return PlacementResolver.Result.new(desired)
	if _room.grid != null:
		var result := PlacementResolver.Result.new(desired)
		var drop: Dictionary = _room.grid.target(_item.item_id, desired)
		result.candidate = drop
		if drop.valid:
			var anchor: Vector2 = _room.grid.anchor(_item.item_id, drop.scene)
			if _anchor_is_open(anchor):
				result.anchor = anchor
				result.surface = _catalog.room.find_surface(drop.at.surface)
			else:
				drop.valid = false
				drop.reason = &"outside"
		return result
	var fixture := _catalog.room.movable_fixture(_item.item_id)
	if fixture != null:
		var result := PlacementResolver.Result.new(desired)
		var mount := _catalog.room.find_surface(fixture.mount_surface_id)
		var target := mount.anchor_at(mount.coordinates_at(desired))
		var snapshot := _session.snapshot()
		if FurnitureLayout.preview_move(_catalog, snapshot.placements, _item.item_id,
				mount.surface_id, target, snapshot.get("furniture", {})) != null:
			result.anchor = target
			result.surface = mount
		return result
	var candidate := PlacementResolver.resolve(_room.catalog.room, _item, desired,
			_room.room_distance(snap_tolerance), _anchor_is_open)
	if candidate.is_valid() and not _session.can_place_decoration(_item.item_id, candidate.surface.surface_id,
			candidate.surface.coordinates_at(candidate.anchor)):
		return PlacementResolver.Result.new(desired)
	return candidate


static func _adaptive_touch_lift(pointer_y: float, footprint: Rect2, stage: Rect2, preferred: float) -> float:
	if preferred <= 0.0:
		return 0.0
	var lift := maxf(preferred, footprint.end.y - pointer_y + TOUCH_CLEARANCE)
	var ramp := 2.0 * lift
	# Each ramp has slope magnitude at most 0.75 / lift; their product
	# gives a continuous anchor speed in [0.25, 1.75] viewport units per unit.
	return lift * smoothstep(0.0, ramp, footprint.position.y - stage.position.y) \
			* smoothstep(0.0, ramp, stage.end.y - pointer_y)

func _move_pointer(id: int, point: Vector2) -> void:
	if _pointer != id:
		return
	var began_drag := not _moved and _start.distance_to(point) >= TAP_SLOP
	_moved = _moved or began_drag
	if began_drag and _inventory.wants_scroll(_start, point):
		_scrolling = true
		_clear_selection()
	if _scrolling:
		get_viewport().set_input_as_handled()
		_inventory.scroll_by(point - _last_pointer)
		_last_pointer = point
		return
	if _drag_source:
		if began_drag:
			GameAudio.play_cue("pickup")
			# Keep Pronto focused for keyboard cancellation unless the toolbar
			# would cover an actual drop or the finger below the preview.
			var floor_edge := _room.image_rect().end.y
			_hud.clear_drop_area(floor_edge + (touch_drag_offset if id >= 0 else 0.0))
		get_viewport().set_input_as_handled()
		if _moved:
			_room.set_preview(_item, _resolve_target(point), _placed_source)
	elif _pan_source:
		get_viewport().set_input_as_handled()
		if _moved:
			_pan_to(point)


func _pan_to(point: Vector2) -> void:
	# A gesture begun in empty stage space still cannot pan through overlays.
	# Do not accumulate a skipped delta while crossing the HUD or tray.
	if _stage_is_open_at(point) and _stage_is_open_at(_last_pointer):
		_room.pan_by(point - _last_pointer)
	_last_pointer = point


func _has_saved_placement(item: ItemDefinition) -> bool:
	if item == null or _session == null:
		return false
	if _room.grid != null and _room.grid.poses.has(item.item_id):
		return true
	if _room.grid == null and _room.catalog != null and _room.catalog.room.movable_fixture(item.item_id) != null:
		return true
	# Unresolved legacy placements stay in the authoritative snapshot, even
	# though the room omits their invalid visual position. Return is explicit.
	for entry: Dictionary in _session.snapshot().get("placements", []):
		if entry["item_id"] == item.item_id:
			return true
	return false


func _update_return_action() -> void:
	var resting := _pointer == INACTIVE and not _pinching and not _draining_pinch and not _room_view
	var undo := _item == null and not _room.wall_selected and _session != null and _session.can_undo_furniture()
	var placed := _item != null and _inventory.is_placed(_item)
	var title := ""
	if resting:
		if _room.wall_selected:
			title = tr("PAINT_WALL")
		elif placed:
			title = tr(_item.name_key)
	_hud.action_label = "DECOR_UNDO" if undo else ("DECOR_STORE_ALL" if not _confirm_store.is_empty() else "")
	_hud.return_item.visible = resting and not _saving and (undo or _has_saved_placement(_item))
	_hud.set_context(title, not _paint_target().is_empty(), _confirm_store, _item != null and not placed)
	_sync_drawer()


func _return_selected() -> void:
	if _saving or _pointer != INACTIVE or _pinching or _draining_pinch:
		return
	if _item == null and _session.can_undo_furniture():
		await _save_decoration(_session.undo_furniture, "DECOR_SAVED")
		return
	if not _has_saved_placement(_item):
		return
	var id := _item.item_id
	var fixture := _catalog.room.movable_fixture(id)
	if fixture != null and _confirm_store.is_empty():
		var names := PackedStringArray()
		var snapshot := _session.snapshot()
		for child: StringName in snapshot.get("grid", {}):
			if snapshot.grid[child].surface_id == fixture.display_surface_id:
				names.append(tr(_catalog.find_item(child).name_key))
		for entry: Dictionary in snapshot.placements:
			if entry.surface_id == fixture.display_surface_id:
				names.append(tr(_catalog.find_item(entry.item_id).name_key))
		if not names.is_empty():
			_confirm_store = tr("DECOR_CONFIRM_STORE") % ", ".join(names)
			_hud.set_status("")
			_update_return_action()
			return
	var include_contents := not _confirm_store.is_empty()
	cancel_interaction()
	await _save_decoration(_session.return_item.bind(id, include_contents), "DECOR_RETURNED")
	if _inventory.reveal_item(id):
		_set_inventory_open(true)


func is_saving() -> bool:
	return _saving


func _place(item: ItemDefinition, surface: SurfaceDefinition, point: Vector2) -> void:
	await _save_decoration(_session.place_item.bind(item.item_id, surface.surface_id,
			surface.coordinates_at(point)), "DECOR_SAVED")


func _save_decoration(operation: Callable, success_message: String) -> void:
	_saving = true
	_hud.set_saving(true)
	var painting := success_message == "PAINT_SAVED"
	_hud.set_status("PAINT_SAVING" if painting else "DECOR_SAVING")
	var result: Error = await operation.call()
	_saving = false
	_hud.set_saving(false)
	if _session.snapshot().is_empty():
		session_lost.emit()
		return
	_refresh()
	if _item and not _inventory.is_placed(_item):
		_clear_selection()
	match result:
		OK:
			_hud.set_status(success_message)
			if success_message == "DECOR_SAVED":
				GameAudio.play_cue("place")
		ERR_BUSY:
			_hud.set_status("SHELL_SAVE_CHANGED")
		_:
			_hud.set_status("PAINT_SAVE_FAILED" if painting else "DECOR_SAVE_FAILED")

func _cancel_room_pointer() -> void:
	if _pointer == INACTIVE:
		return
	if _drag_source:
		_clear_selection()
	_reset_pointer()


func _cancel_room_gesture_for_scroll() -> void:
	if _scrolling:
		return
	_room_touches.clear()
	_pinching = false
	_draining_pinch = false
	_cancel_room_pointer()
	_update_return_action()


func _cancel_gestures() -> void:
	_hud_touch = INACTIVE
	_suppressed_hud_touches.clear()
	_scrolling = false
	_cancel_room_gesture_for_scroll()


func _reset_pointer() -> void:
	_pointer = INACTIVE
	_scrolling = false
	_hud.restore_controls()
	_grab_offset = Vector2.ZERO
	_drag_source = false
	_pan_source = false
	_placed_source = null
	_next_hit = null
	_moved = false
	_update_return_action()


func _clear_selection() -> void:
	_confirm_store = ""
	if _item == null and not _room.wall_selected:
		return
	_room.wall_selected = false
	_item = null
	_hud.return_item.hide()
	_room.set_preview(null)
	_inventory.set_selected(null)
	_hud.set_status("")
	_update_return_action()


func cancel_interaction() -> void:
	if not is_node_ready():
		return
	if _paint.visible:
		_end_paint()
	_cancel_gestures()
	_clear_selection()


func _notification(what: int) -> void:
	if what == NOTIFICATION_APPLICATION_FOCUS_OUT or what == NOTIFICATION_WM_WINDOW_FOCUS_OUT:
		cancel_interaction()
