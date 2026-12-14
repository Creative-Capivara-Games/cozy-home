class_name DecorationInventory
extends PanelContainer

signal item_selected(item: ItemDefinition)
signal scrolled

const TAP_SLOP := 8.0
const NO_TOUCH := -1

@onready var _scroll: ScrollContainer = $InventoryScroll
@onready var _slots: BoxContainer = $InventoryScroll/Slots
@onready var _empty: Control = $Empty

var _grips: Dictionary[Control, ItemDefinition] = {}
var _selected: ItemDefinition
var _landscape := false
var _viewport := Vector2.ZERO
var _margin := 0.0
var _touch := NO_TOUCH
var _start := Vector2.ZERO
var _start_offset := 0
var _moved := false
var _tapped_item: ItemDefinition


func _ready() -> void:
	resized.connect(_position_in_stage)
	_scroll.get_h_scroll_bar().value_changed.connect(_on_scroll)
	_scroll.get_v_scroll_bar().value_changed.connect(_on_scroll)


func layout_for(viewport: Vector2, landscape: bool, margin: float, header_end: float) -> void:
	_viewport = viewport
	_margin = margin
	if _landscape != landscape:
		_landscape = landscape
		_scroll.scroll_horizontal = 0
		_scroll.scroll_vertical = 0
	_slots.vertical = _landscape
	_scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED if _landscape \
			else ScrollContainer.SCROLL_MODE_AUTO
	_scroll.vertical_scroll_mode = ScrollContainer.SCROLL_MODE_AUTO if _landscape \
			else ScrollContainer.SCROLL_MODE_DISABLED
	if _landscape:
		size = Vector2(184, minf(164.0, viewport.y - header_end - margin * 2.0))
	else:
		size = Vector2(minf(382.0, viewport.x - margin * 2.0), 76.0)
	_position_in_stage()


func _position_in_stage() -> void:
	var x := _viewport.x - size.x - _margin if _landscape else (_viewport.x - size.x) * 0.5
	position = Vector2(x, _viewport.y - size.y - _margin)


func show_items(items: Array[ItemDefinition]) -> void:
	cancel_touch()
	_selected = null
	_grips.clear()
	for node in _slots.get_children():
		_slots.remove_child(node)
		node.queue_free()
	for item in items:
		_add_item(item)
	_empty.visible = items.is_empty()
	_scroll.visible = not items.is_empty()


func set_selected(item: ItemDefinition) -> void:
	if _selected == item:
		return
	_selected = item
	for grip in _grips:
		var button := grip.get_parent().get_child(1) as Button
		button.set_pressed_no_signal(_grips[grip] == item)


func covers(point: Vector2) -> bool:
	return is_visible_in_tree() and get_global_rect().has_point(point)


func grip_at(point: Vector2) -> ItemDefinition:
	if not covers(point) or not _scroll.get_global_rect().has_point(point):
		return null
	for grip in _grips:
		if grip.get_global_rect().has_point(point):
			return _grips[grip]
	return null


func owns_touch() -> bool:
	return _touch != NO_TOUCH


func handle_touch(event: InputEventScreenTouch) -> bool:
	if event.pressed:
		if owns_touch():
			return true
		if not event.canceled and covers(event.position) and grip_at(event.position) == null:
			_touch = event.index
			_start = event.position
			_start_offset = _scroll.scroll_vertical if _landscape else _scroll.scroll_horizontal
			_tapped_item = _name_at(event.position)
			return true
	elif event.index == _touch:
		var item := _tapped_item
		var tapped := not event.canceled and not _moved and _start.distance_to(event.position) < TAP_SLOP
		cancel_touch()
		if tapped and item != null and item == _name_at(event.position):
			item_selected.emit(item)
		return true
	return false


func handle_drag(event: InputEventScreenDrag) -> bool:
	if event.index != _touch:
		return false
	var delta := event.position - _start
	var distance := delta.y if _landscape else delta.x
	_moved = _moved or delta.length() >= TAP_SLOP
	if _moved:
		if _landscape:
			_scroll.scroll_vertical = _start_offset - roundi(distance)
		else:
			_scroll.scroll_horizontal = _start_offset - roundi(distance)
	return true


func handle_wheel(event: InputEventMouseButton) -> bool:
	if not event.pressed or not covers(event.position):
		return false
	var direction: int
	match event.button_index:
		MOUSE_BUTTON_WHEEL_UP, MOUSE_BUTTON_WHEEL_LEFT:
			direction = -1
		MOUSE_BUTTON_WHEEL_DOWN, MOUSE_BUTTON_WHEEL_RIGHT:
			direction = 1
		_:
			return false
	var distance := direction * roundi(56.0 * (event.factor if event.factor > 0.0 else 1.0))
	if _landscape:
		_scroll.scroll_vertical += distance
	else:
		_scroll.scroll_horizontal += distance
	return true


func cancel_touch() -> void:
	_touch = NO_TOUCH
	_tapped_item = null
	_moved = false


func _add_item(item: ItemDefinition) -> void:
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 3)
	_slots.add_child(row)
	var grip := PanelContainer.new()
	grip.custom_minimum_size = Vector2(50, 50)
	grip.theme_type_variation = &"Inlay"
	grip.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	grip.mouse_default_cursor_shape = CURSOR_DRAG
	row.add_child(grip)
	grip.draw.connect(_draw_grip.bind(grip, item))
	_grips[grip] = item
	var button := Button.new()
	button.text = item.name_key
	button.custom_minimum_size = Vector2(106, 50)
	button.autowrap_mode = TextServer.AUTOWRAP_WORD
	button.add_theme_font_size_override("font_size", 14)
	button.size_flags_horizontal = SIZE_EXPAND_FILL
	button.mouse_default_cursor_shape = CURSOR_POINTING_HAND
	button.toggle_mode = true
	button.pressed.connect(_select.bind(item))
	row.add_child(button)


func _select(item: ItemDefinition) -> void:
	# Restore the pressed appearance if the already selected name is clicked again.
	_selected = null
	item_selected.emit(item)


func _draw_grip(grip: Control, item: ItemDefinition) -> void:
	var extent := item.visual_rect_at(Vector2.ZERO).size
	var fitted := extent * minf(32.0 / extent.x, 34.0 / extent.y)
	DecorationRoom.paint_item(grip, item, Rect2((grip.size - fitted) * 0.5, fitted))


func _name_at(point: Vector2) -> ItemDefinition:
	if not covers(point) or not _scroll.get_global_rect().has_point(point):
		return null
	for grip in _grips:
		var button := grip.get_parent().get_child(1) as Button
		if button.get_global_rect().has_point(point):
			return _grips[grip]
	return null


func _on_scroll(_value: float) -> void:
	scrolled.emit()
