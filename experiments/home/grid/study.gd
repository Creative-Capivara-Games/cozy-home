extends Control

const Layout := preload("res://experiments/home/grid/layout.gd")
const Board := preload("res://experiments/home/grid/board.gd")
const STRINGS := preload("res://experiments/home/grid/grid.pt_BR.po")
const PAPER := Color("#fff5d9")
const INK := Color("#593c38")
const TEAL := Color("#23656e")
const ZONES := {&"floor": "GRID_FLOOR", &"wall": "GRID_WALL",
		&"shelf": "GRID_SHELF", &"cabinet_top": "GRID_CABINET"}
const IDLE := -2
const MOUSE := -1
const MAX_ZOOM := 1.4

# Explicit scene dependency for Godot scene-only exports.
@export var content: ContentCatalog
var board := Board.new()
var depth: Button
var pitch: Button
var undo: Button
var finish: Button
var zoom_out: Button
var zoom_in: Button
var message := Label.new()
var summary := Label.new()
var tray := Panel.new()
var icons: Dictionary
var history: Array[Dictionary] = []
var _comparison := {"model": Layout.new(), "history": [] as Array[Dictionary]}
var pointer := IDLE
var start := Vector2.ZERO
var offset := Vector2.ZERO
var dragging := false
var panning := false
var tapped := false
var fingers: Dictionary
var pinching := false
var web_view: JavaScriptObject
var canvas: JavaScriptObject
var on_cancel: JavaScriptObject


func _ready() -> void:
	_comparison.model.fine = true
	TranslationServer.add_translation(STRINGS)
	TranslationServer.set_locale("pt_BR")
	add_child(board)
	depth = _button(self, "", _toggle_depth)
	pitch = _button(self, "", _toggle_pitch)
	zoom_out = _button(self, "−", _zoom.bind(0.8))
	zoom_in = _button(self, "+", _zoom.bind(1.25))
	zoom_out.accessibility_name = tr("DECOR_ZOOM_OUT")
	zoom_in.accessibility_name = tr("DECOR_ZOOM_IN")
	tray.add_theme_stylebox_override("panel", _box(PAPER, 22))
	add_child(tray)
	tray.add_child(summary)
	summary.add_theme_font_size_override("font_size", 13)
	summary.add_theme_color_override("font_color", INK)
	summary.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	summary.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	undo = _button(tray, "DECOR_UNDO", _undo)
	finish = _button(tray, "GRID_DONE", _clear)
	message.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	message.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	message.add_theme_font_size_override("font_size", 13)
	message.add_theme_color_override("font_color", INK)
	message.add_theme_stylebox_override("normal", _box(PAPER, 14))
	message.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(message)
	for id in Layout.ITEMS:
		var slot := _button(tray, "", _select.bind(id))
		var item := content.find_item(id)
		slot.accessibility_name = tr(item.name_key)
		slot.draw.connect(_thumbnail.bind(slot, item))
		icons[id] = slot
	resized.connect(_resize)
	_resize()
	if OS.has_feature("web"):
		on_cancel = JavaScriptBridge.create_callback(func(_args: Array) -> void: _clear())
		JavaScriptBridge.eval("globalThis.cozyStudy = " + FileAccess.get_file_as_string(
				"res://scripts/services/web_viewport.js"), true)
		web_view = JavaScriptBridge.get_interface("cozyStudy")
		JavaScriptBridge.eval("delete globalThis.cozyStudy", true)
		web_view.attach(on_cancel, tr("SHELL_ROTATE"))
		canvas = JavaScriptBridge.get_interface("document").querySelector("canvas")
		canvas.addEventListener("touchcancel", on_cancel, true)


func _exit_tree() -> void:
	if web_view:
		web_view.detach()
		canvas.removeEventListener("touchcancel", on_cancel, true)
	TranslationServer.remove_translation(STRINGS)


func _notification(what: int) -> void:
	if what == NOTIFICATION_APPLICATION_FOCUS_OUT and is_node_ready():
		_clear()


func _box(color: Color, radius: int) -> StyleBoxFlat:
	var style := StyleBoxFlat.new()
	style.bg_color = color
	style.set_corner_radius_all(radius)
	style.set_border_width_all(2)
	style.border_color = INK
	style.set_content_margin_all(0)
	return style


func _button(parent: Control, key: String, action: Callable) -> Button:
	var control := Button.new()
	parent.add_child(control)
	control.text = key
	control.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	control.focus_mode = Control.FOCUS_NONE
	control.add_theme_font_size_override("font_size", 14)
	control.add_theme_stylebox_override("pressed", _box(Color("#f6cf8f"), 16))
	control.add_theme_color_override("font_pressed_color", INK)
	control.add_theme_stylebox_override("disabled", _box(PAPER, 16))
	control.add_theme_color_override("font_disabled_color", Color("#946c53"))
	_tint(control, false)
	control.pressed.connect(action)
	return control


func _tint(button: Button, accent: bool) -> void:
	var style := _box(TEAL if accent else PAPER, 16)
	for state in ["normal", "hover"]:
		button.add_theme_stylebox_override(state, style)
	button.add_theme_color_override("font_color", PAPER if accent else INK)
	button.add_theme_color_override("font_hover_color", PAPER if accent else INK)


func _thumbnail(slot: Button, item: ItemDefinition) -> void:
	var extent := Vector2(item.size)
	extent *= minf(40.0 / extent.x, 43.0 / extent.y)
	DecorationRoom.paint_item(slot, item, Rect2((slot.size - extent) / 2, extent), 1.0, Board.TINT)


func _resize() -> void:
	# Keep every playable point between the controls even at maximum zoom.
	var width := maxf(360, minf(size.x, size.y * 0.5625))
	var left := (size.x - width) * 0.5
	board.position = Vector2(left, 0)
	board.size = Vector2(width, size.y - 38)
	var margin := (size.x - 350) * 0.5
	for control: Button in [depth, pitch, zoom_out, zoom_in]:
		control.position = Vector2(margin, 10)
		control.size = Vector2(122 if control == depth else (92 if control == pitch else 58), 50)
		margin += control.size.x + 6
	tray.position = Vector2(left, size.y - 133)
	tray.size = Vector2(width, 159)
	summary.position = Vector2(104, 4)
	summary.size = Vector2(width - 208, 60)
	undo.position = Vector2(9, 9)
	undo.size = Vector2(95, 50)
	finish.position = Vector2(width - 104, 9)
	finish.size = undo.size
	_tint(finish, true)
	var x := (width - 350) * 0.5
	for id in Layout.ITEMS:
		icons[id].position = Vector2(x, 65)
		icons[id].size = Vector2(50, 56)
		x += 50
	_clear()


func _sync() -> void:
	var model := board.layout
	depth.text = "GRID_DEPTH" if model.perspective else "GRID_FLAT"
	pitch.text = tr("GRID_UNIT") % (10 if model.fine else 20)
	zoom_out.disabled = board.camera.zoom <= 1.001
	zoom_in.disabled = board.camera.zoom >= MAX_ZOOM - 0.001
	undo.disabled = history.is_empty()
	finish.disabled = board.active == &""
	for id in icons:
		_tint(icons[id], id == board.active)
	board.queue_redraw()
	queue_redraw()
	_feedback()


func _feedback() -> void:
	var label := tr("GRID_HELP")
	if board.active:
		label = tr("GRID_HINT")
		if not board.candidate.is_empty():
			var reason: StringName = board.candidate.reason
			match reason:
				&"": label = tr("GRID_FREE")
				&"window": label = tr("GRID_WINDOW")
				&"trim": label = tr("GRID_TRIM")
				&"outside": label = tr("GRID_OUTSIDE")
				_: label = tr("GRID_CONFLICT") % tr(content.find_item(reason).name_key)
	summary.text = tr("GRID_STUDY")
	if board.active:
		var at: Dictionary = board.layout.poses[board.active]
		if not board.candidate.is_empty() and board.candidate.reason != &"outside":
			at = board.candidate.at
		var dims := board.layout.shape(board.active, at.surface) / board.layout.step(at.surface)
		summary.text = "%s\n%s · %d × %d" % [tr(content.find_item(board.active).name_key),
				tr(ZONES[at.surface]), dims.x, dims.y]
	message.text = label
	message.size = Vector2(320, 34)
	message.position = Vector2((size.x - message.size.x) * 0.5, 68)
	board.queue_redraw()
	tray.queue_redraw()


func _draw() -> void:
	draw_rect(Rect2(Vector2.ZERO, size), TEAL)


func _clear() -> void:
	fingers.clear()
	pinching = false
	pointer = IDLE
	dragging = false
	panning = false
	board.active = &""
	board.candidate = {}
	board.outside = Vector2.INF
	_sync()


func _select(id: StringName) -> void:
	var current := board.active
	_clear()
	if current != id:
		board.active = id
	_sync()


func _toggle_depth() -> void:
	board.layout.perspective = not board.layout.perspective
	_clear()


func _toggle_pitch() -> void:
	# A coarser origin must not silently move a fine placement. Swap two
	# independent sample boards, each with its own undo history.
	var old := board.layout
	var compare: Dictionary = _comparison
	_comparison = {"model": old, "history": history}
	board.layout = compare.model
	history = compare.history
	board.layout.perspective = old.perspective
	_clear()
	message.text = tr("GRID_BOARD") % pitch.text


func _undo() -> void:
	if not history.is_empty():
		board.layout.poses = history.pop_back()
	_clear()


func _zoom(factor: float) -> void:
	var focal := board.size / 2.0
	board.camera.zoom_at(clampf(board.camera.zoom * factor, 1, MAX_ZOOM) / board.camera.zoom, focal)
	_clear()


func _input(event: InputEvent) -> void:
	if event.is_action_pressed("ui_cancel"):
		_clear()
	elif event is InputEventScreenTouch:
		if event.canceled:
			_clear()
		elif event.pressed:
			if not _on_stage(event.position):
				return
			fingers[event.index] = event.position
			if fingers.size() == 1 and not pinching:
				_begin(event.index, event.position)
			elif fingers.size() >= 2:
				pinching = true
				pointer = IDLE
				board.candidate = {}
				board.active = &""
				_sync()
		else:
			fingers.erase(event.index)
			if not pinching:
				_end(event.index, event.position)
			if fingers.is_empty():
				pinching = false
	elif event is InputEventScreenDrag and fingers.has(event.index):
		if pinching and fingers.size() == 2:
			var before := fingers.values()
			fingers[event.index] = event.position
			var after := fingers.values()
			var midpoint: Vector2 = (before[0] + before[1]) * 0.5 - board.position
			var target: Vector2 = (after[0] + after[1]) * 0.5 - board.position
			var ratio: float = after[0].distance_to(after[1]) / maxf(1, before[0].distance_to(before[1]))
			var zoom := board.camera.zoom
			board.camera.pinch_between(midpoint, target, clampf(zoom * ratio, 1, MAX_ZOOM) / zoom)
			_sync()
		else:
			fingers[event.index] = event.position
			if not pinching:
				_move(event.index, event.position)
	elif event is InputEventMouse and event.device != InputEvent.DEVICE_ID_EMULATION and fingers.is_empty():
		if event is InputEventMouseButton:
			if event.button_index == MOUSE_BUTTON_LEFT:
				if event.pressed:
					_begin(MOUSE, event.position)
				else:
					_end(MOUSE, event.position)
			elif event.pressed and _on_stage(event.position):
				if event.button_index == MOUSE_BUTTON_WHEEL_UP:
					_zoom(1.2)
				elif event.button_index == MOUSE_BUTTON_WHEEL_DOWN:
					_zoom(1.0 / 1.2)
		elif event is InputEventMouseMotion:
			_move(MOUSE, event.position)


func _on_stage(point: Vector2) -> bool:
	return board.get_global_rect().has_point(point) and point.y > 103 and point.y < tray.position.y


func _begin(index: int, point: Vector2) -> void:
	if pointer != IDLE or not _on_stage(point):
		return
	var local := board.room_point(point)
	var id := board.layout.pick(local)
	start = point
	offset = Vector2.ZERO
	pointer = index
	dragging = false
	tapped = false
	panning = false
	if id and (not board.active or id == board.active):
		board.active = id
		offset = board.layout.anchor(id, board.layout.poses) - local
		board.candidate = {}
		_sync()
	elif board.active:
		tapped = true
		_preview(local)
	else:
		panning = true


func _move(index: int, point: Vector2) -> void:
	if pointer != index:
		return
	if panning:
		board.camera.pan_by(point - start)
		start = point
		board.queue_redraw()
	elif dragging or point.distance_to(start) >= 5:
		dragging = true
		_preview(board.room_point(point) + offset)


func _preview(desired: Vector2) -> void:
	board.outside = desired
	board.candidate = board.layout.target(board.active, desired)
	_feedback()


func _end(index: int, point: Vector2) -> void:
	if pointer != index:
		return
	_move(index, point)
	pointer = IDLE
	if panning or not (dragging or tapped):
		return
	if not _on_stage(point):
		_clear()
		return
	_preview(board.room_point(point) + offset)
	if board.candidate.valid:
		if board.candidate.at != board.layout.poses[board.active]:
			history.append(board.layout.poses)
			board.layout.poses = board.candidate.scene
		_clear()
	else:
		# Leave the conflict visible for inspection. The board is unchanged.
		_sync()
