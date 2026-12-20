extends Minigame

const GAP := 12.0
const MOUSE := -1
const INACTIVE := -2
const DRAG_THRESHOLD := 8.0
const BOARD_MAT := Color("#ddebf5")
const TRAY_MAT := Color("#ffdfc8")
const SNAP_HIGHLIGHT := Color("#fff9f0")
const UiMotion := preload("res://scenes/ui/ui_motion.gd")

@onready var _board: Control = %Board
@onready var _progress: Label = %Progress

var _config: PuzzleConfig
var _placed := PackedByteArray()
var _piece_size := Vector2.ZERO
var _solution := Rect2()
var _tray := Rect2()
var _selected := -1
var _pointer := INACTIVE
var _start := Vector2.ZERO
var _position := Vector2.ZERO
var _offset := Vector2.ZERO
var _dragging := false
var _pressed_piece := false
var _snapped_piece := -1
var _snap_strength := 0.0
var _snap_tween: Tween
var _web_canvas: JavaScriptObject
var _web_cancel: JavaScriptObject


func configure(definition: ActivityDefinition) -> Error:
	var config := definition.config as PuzzleConfig if definition != null else null
	if (config == null or config.image == null or config.pieces.x < 2 or config.pieces.y < 2
			or config.pieces.x > 4 or config.pieces.y > 4
			or config.pieces.x * config.pieces.y not in range(6, 10)
			or config.image.get_width() < config.pieces.x or config.image.get_height() < config.pieces.y):
		return ERR_INVALID_PARAMETER
	var result := super.configure(definition)
	if result == OK:
		_config = config
		_placed.resize(config.pieces.x * config.pieces.y)
	return result


func _ready() -> void:
	if _config == null:
		return
	_board.draw.connect(_draw_board)
	_board.resized.connect(_layout_board)
	get_viewport().size_changed.connect(cancel_interaction)
	_update_progress()
	_layout_board()
	if OS.has_feature("web"):
		# The Web template translates DOM touchcancel to a normal release.
		_web_canvas = JavaScriptBridge.get_interface("document").querySelector("canvas")
		_web_cancel = JavaScriptBridge.create_callback(func(_args: Array) -> void: cancel_interaction())
		_web_canvas.addEventListener("touchcancel", _web_cancel, true)


func _exit_tree() -> void:
	if _web_canvas != null:
		_web_canvas.removeEventListener("touchcancel", _web_cancel, true)


func _layout_board() -> void:
	cancel_interaction()
	var extent := _config.image.get_size()
	var side_by_side := _board.size.x > _board.size.y * 1.3
	var available := _board.size - Vector2(4, 4)
	if side_by_side:
		available.x = (available.x - GAP) / 2.0
	else:
		available.y = (available.y - GAP) / 2.0
	var scale_factor := maxf(0.0, minf(available.x / extent.x, available.y / extent.y))
	var group := extent * scale_factor
	_piece_size = group / Vector2(_config.pieces)
	var separation := Vector2(group.x + GAP, 0) if side_by_side else Vector2(0, group.y + GAP)
	var start := (_board.size - group - separation) * 0.5
	_solution = Rect2(start, group)
	_tray = Rect2(start + separation, group)
	_board.queue_redraw()


func _slot(group: Rect2, index: int) -> Rect2:
	var column := index % _config.pieces.x
	var row := floori(float(index) / _config.pieces.x)
	return Rect2(group.position + Vector2(column, row) * _piece_size, _piece_size)


func _tray_slot(index: int) -> Rect2:
	return _slot(_tray, (index + ceili(_placed.size() / 2.0)) % _placed.size())


func _draw_board() -> void:
	if _piece_size.x <= 0.0 or _piece_size.y <= 0.0:
		return
	# Distinguish the assembly surface from the holder while keeping all piece bounds fixed.
	_board.draw_rect(_solution.grow(5), BOARD_MAT)
	_board.draw_rect(_solution.grow(2), Color("#70515e"))
	_board.draw_rect(_solution, BOARD_MAT)
	_board.draw_texture_rect(_config.image, _solution, false, Color(1, 1, 1, 0.25))
	_board.draw_rect(_tray.grow(5), TRAY_MAT)
	_board.draw_rect(_tray.grow(2), Color("#765246"))
	_board.draw_rect(_tray, TRAY_MAT)
	for index in _placed.size():
		var slot := _slot(_solution, index)
		_board.draw_rect(slot, Color("#b48c66"), false, 1.0)
		if _placed[index]:
			_draw_piece(index, slot)
		elif index != _selected or not _dragging:
			_draw_piece(index, _tray_slot(index).grow(-1.0))
	if _selected >= 0:
		var area := _tray_slot(_selected)
		if _dragging:
			area = Rect2(_position - _offset, _piece_size)
			_draw_piece(_selected, area)
		_board.draw_rect(area, Color("#75432e"), false, 2.0)
	if _snapped_piece >= 0 and _snap_strength > 0.0:
		_board.draw_rect(_slot(_solution, _snapped_piece).grow(-2),
				Color(SNAP_HIGHLIGHT, _snap_strength), false, 3.0)


func _draw_piece(index: int, destination: Rect2) -> void:
	var source_size := _config.image.get_size() / Vector2(_config.pieces)
	var source := Vector2(index % _config.pieces.x, floori(float(index) / _config.pieces.x))
	_board.draw_texture_rect_region(_config.image, destination, Rect2(source * source_size, source_size))


func _input(event: InputEvent) -> void:
	if not is_visible_in_tree() or _config == null or _finished:
		return
	if event is InputEventScreenTouch:
		_pointer_button(event.index, event.position, event.pressed, event.canceled)
	elif event is InputEventScreenDrag:
		_move_pointer(event.index, event.position)
	elif event.device != InputEvent.DEVICE_ID_EMULATION:
		if event is InputEventMouseButton and event.button_index == MOUSE_BUTTON_LEFT:
			_pointer_button(MOUSE, event.position, event.pressed, event.canceled)
		elif event is InputEventMouseMotion:
			_move_pointer(MOUSE, event.position)


func _pointer_button(id: int, point: Vector2, pressed: bool, cancelled: bool) -> void:
	var local := _board.get_global_transform_with_canvas().affine_inverse() * point
	if pressed and not cancelled and _pointer == INACTIVE:
		for index in _placed.size():
			if not _placed[index] and _tray_slot(index).has_point(local):
				_selected = index
				_pressed_piece = true
				_offset = local - _tray_slot(index).position
				break
		if _selected >= 0 and (_pressed_piece or _solution.has_point(local)):
			_pointer = id
			_start = local
			_position = local
			_board.queue_redraw()
			get_viewport().set_input_as_handled()
	elif not pressed and _pointer == id:
		get_viewport().set_input_as_handled()
		if cancelled or (not _pressed_piece and local.distance_to(_start) >= DRAG_THRESHOLD):
			cancel_interaction()
			return
		if _dragging or not _pressed_piece:
			var center := local - _offset + _piece_size * 0.5 if _dragging else local
			var target := _slot(_solution, _selected)
			if target.grow(minf(_piece_size.x, _piece_size.y) * 0.18).has_point(center):
				var placed_piece := _selected
				_placed[placed_piece] = 1
				cancel_interaction()
				_update_progress()
				if _placed.count(1) == _placed.size():
					finish()
				else:
					GameAudio.play_cue("puzzle_snap")
					_show_snap(placed_piece)
		else:
			_pointer = INACTIVE
			_pressed_piece = false
			_board.queue_redraw()


func _move_pointer(id: int, point: Vector2) -> void:
	if _pointer != id:
		return
	get_viewport().set_input_as_handled()
	_position = _board.get_global_transform_with_canvas().affine_inverse() * point
	if _pressed_piece and _position.distance_to(_start) >= DRAG_THRESHOLD:
		_dragging = true
	_board.queue_redraw()


func cancel_interaction() -> void:
	_pointer = INACTIVE
	_selected = -1
	_pressed_piece = false
	_dragging = false
	if _snap_tween != null:
		_snap_tween.kill()
		_snap_tween = null
	_snapped_piece = -1
	_snap_strength = 0.0
	if is_instance_valid(_board):
		_board.queue_redraw()


func _show_snap(index: int) -> void:
	if UiMotion.is_reduced():
		return
	_snapped_piece = index
	_snap_strength = 1.0
	_snap_tween = create_tween()
	_snap_tween.tween_method(_set_snap_strength, 1.0, 0.0, 0.12)


func _set_snap_strength(strength: float) -> void:
	_snap_strength = strength
	_board.queue_redraw()


func _update_progress() -> void:
	_progress.text = tr("PUZZLE_PROGRESS") % [_placed.count(1), _placed.size()]


func _notification(what: int) -> void:
	if what == NOTIFICATION_APPLICATION_FOCUS_OUT or what == NOTIFICATION_VISIBILITY_CHANGED:
		cancel_interaction()
