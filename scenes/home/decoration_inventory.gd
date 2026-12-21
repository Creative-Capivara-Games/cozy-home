class_name DecorationInventory
extends PanelContainer

signal item_selected(item: ItemDefinition)
signal scrolled

const HomeSkin := preload("res://scenes/home/home_skin.gd")
const LANDSCAPE_WIDTH := 70.0
const GAP := 6.0
const VISIBLE_TILES := 5

@onready var _scroll: ScrollContainer = $InventoryScroll
@onready var _slots: BoxContainer = $InventoryScroll/Slots

var sofa_color := Color.WHITE
var _grips: Dictionary[Button, ItemDefinition] = {}
var _placed: Array[ItemDefinition] = []
var _selected: ItemDefinition
var _landscape := false
var _tile_width := 62.0


func _ready() -> void:
	add_theme_stylebox_override("panel", StyleBoxEmpty.new())
	_scroll.get_h_scroll_bar().value_changed.connect(_on_scroll)
	_scroll.get_h_scroll_bar().changed.connect(queue_redraw)
	_scroll.get_v_scroll_bar().value_changed.connect(_on_scroll)


func layout_for(viewport: Vector2, landscape: bool, margin: float, header_end: float) -> void:
	if landscape != _landscape:
		_scroll.scroll_horizontal = 0
		_scroll.scroll_vertical = 0
	_landscape = landscape
	_slots.vertical = landscape
	_scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED if landscape \
			else ScrollContainer.SCROLL_MODE_SHOW_NEVER
	_scroll.vertical_scroll_mode = ScrollContainer.SCROLL_MODE_SHOW_NEVER if landscape \
			else ScrollContainer.SCROLL_MODE_DISABLED
	var tray := HomeSkin.tray_rect(viewport)
	if landscape:
		position = Vector2(margin, header_end + margin)
		size = Vector2(LANDSCAPE_WIDTH, maxf(52, viewport.y - position.y - margin))
	else:
		position = tray.position + Vector2(margin, 68)
		size = Vector2(tray.size.x - margin * 2, 68)
	_tile_width = floorf((size.x + GAP) / VISIBLE_TILES) - GAP if not landscape else LANDSCAPE_WIDTH
	for grip in _grips:
		_layout_item(grip)


func show_items(stored: Array[ItemDefinition], placed: Array[ItemDefinition] = []) -> void:
	_selected = null
	_grips.clear()
	_placed = placed
	for node in _slots.get_children():
		_slots.remove_child(node)
		node.queue_free()
	for item: ItemDefinition in stored + placed:
		_add_item(item)


func is_placed(item: ItemDefinition) -> bool:
	return _placed.has(item)


func reveal_item(item_id: StringName) -> bool:
	for grip in _grips:
		if _grips[grip].item_id == item_id:
			_reveal_row(grip)
			return true
	return false


func _reveal_row(grip: Control) -> void:
	# Layout can be pending both after populating the tray and after opening it.
	await get_tree().process_frame
	if is_visible_in_tree() and is_instance_valid(grip) and _grips.has(grip):
		_scroll.ensure_control_visible(grip)


func set_selected(item: ItemDefinition) -> void:
	if _selected == item:
		return
	_selected = item
	for grip in _grips:
		grip.set_pressed_no_signal(_grips[grip] == item)
		grip.queue_redraw()


func covers(point: Vector2) -> bool:
	return is_visible_in_tree() and get_global_rect().has_point(point)


func grip_at(point: Vector2) -> ItemDefinition:
	if covers(point):
		for grip in _grips:
			if grip.get_global_rect().has_point(point):
				return _grips[grip]
	return null


func wants_scroll(start: Vector2, point: Vector2) -> bool:
	if not covers(start) or not covers(point):
		return false
	var delta := (point - start).abs()
	if _landscape:
		return delta.y > delta.x and _slots.size.y > _scroll.size.y
	return delta.x > delta.y and _slots.size.x > _scroll.size.x


func scroll_by(delta: Vector2) -> void:
	if _landscape:
		_scroll.scroll_vertical -= roundi(delta.y)
	else:
		_scroll.scroll_horizontal -= roundi(delta.x)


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
	var distance := direction * 56.0 * (event.factor if event.factor > 0 else 1.0)
	scroll_by(-Vector2.ONE * distance)
	return true


func _add_item(item: ItemDefinition) -> void:
	var row := BoxContainer.new()
	_slots.add_child(row)
	var grip := Button.new()
	grip.toggle_mode = true
	grip.tooltip_text = item.name_key
	var key := "HOME_IN_ROOM" if is_placed(item) else "HOME_IN_STORAGE"
	grip.accessibility_name = tr(key) % tr(item.name_key)
	grip.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR
	grip.mouse_default_cursor_shape = CURSOR_DRAG
	row.add_child(grip)
	var normal := HomeSkin.box(Color("#fffbeb"), 14, Color("#be8757"), 1)
	var chosen := HomeSkin.box(Color("#ffdf9e"), 14, HomeSkin.TEAL, 3)
	HomeSkin.button(grip, normal, chosen)
	grip.draw.connect(_draw_grip.bind(grip, item))
	grip.pressed.connect(item_selected.emit.bind(item))
	_grips[grip] = item
	_layout_item(grip)


func _layout_item(grip: Button) -> void:
	grip.custom_minimum_size = Vector2(_tile_width, 68)
	grip.size_flags_horizontal = SIZE_EXPAND_FILL
	grip.size_flags_vertical = SIZE_EXPAND_FILL


func _draw_grip(grip: Button, item: ItemDefinition) -> void:
	var extent := item.visual_rect_at(Vector2.ZERO).size
	var fitted := extent * minf((grip.size.x - 12) / extent.x, 48.0 / extent.y)
	var rect := Rect2((grip.size - fitted) * 0.5, fitted)
	DecorationRoom.paint_item(grip, item, rect, 1.0, sofa_color)
	if not is_placed(item):
		var center := Vector2(grip.size.x - 10, 10)
		grip.draw_circle(center, 9, HomeSkin.TEAL, true, -1, true)
		for axis in [Vector2.RIGHT, Vector2.UP]:
			grip.draw_line(center - axis * 4, center + axis * 4, HomeSkin.PAPER, 2)


func _draw() -> void:
	if _landscape or _grips.size() <= VISIBLE_TILES:
		return
	# A non-interactive scroll indicator keeps the horizontal swipe discoverable.
	var bar := _scroll.get_h_scroll_bar()
	if bar.max_value <= bar.page:
		return
	var start := Vector2(size.x / 2 - 40, size.y + 10)
	var length := 80.0 / bar.max_value
	draw_line(start, start + Vector2(80, 0), Color("#e1bf8e"), 4)
	var offset := start + Vector2(bar.value * length, 0)
	draw_line(offset, offset + Vector2(bar.page * length, 0), HomeSkin.TEAL, 4)


func _on_scroll(_value: float) -> void:
	queue_redraw()
	scrolled.emit()
