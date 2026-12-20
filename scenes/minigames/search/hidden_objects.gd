extends Minigame

const MOUSE := -1
const INACTIVE := -2
const TAP_SLOP := 12.0
const IMAGE_BOUNDS := Rect2(0, 0, 1, 1)
const FOUND_COLOR := Color("#23656e")
const FOUND_HALO := Color("#fff9f0")
const CHECK_ICON := preload("res://assets/ui/icons/check.svg")
const UiMotion := preload("res://scenes/ui/ui_motion.gd")

@onready var _image: Control = %Image
@onready var _checklist: HFlowContainer = %Checklist
@onready var _progress: Label = %Progress

var _config: SearchConfig
var _targets: Array[SearchTarget] = []
var _found: Array[StringName] = []
var _labels: Dictionary[StringName, Label] = {}
var _checks: Dictionary[StringName, TextureRect] = {}
var _scene_rect := Rect2()
var _pointer := INACTIVE
var _start := Vector2.ZERO
var _moved := false
var _recent_target: SearchTarget
var _halo_strength := 0.0
var _halo_tween: Tween
var _web_canvas: JavaScriptObject
var _web_cancel: JavaScriptObject


func configure(definition: ActivityDefinition) -> Error:
	var config := definition.config as SearchConfig if definition != null else null
	if config == null or config.background == null \
			or config.background.get_width() <= 0 or config.background.get_height() <= 0 \
			or config.required_target_ids.is_empty() or config.targets.size() != config.required_target_ids.size():
		return ERR_INVALID_PARAMETER

	var by_id: Dictionary[StringName, SearchTarget] = {}
	for target in config.targets:
		if (target == null or target.target_id.is_empty() or target.name_key.is_empty()
				or not target.region.is_finite() or not target.region.has_area()
				or not IMAGE_BOUNDS.encloses(target.region) or by_id.has(target.target_id)):
			return ERR_INVALID_PARAMETER
		for existing: SearchTarget in by_id.values():
			if target.region.intersects(existing.region):
				return ERR_INVALID_PARAMETER
		by_id[target.target_id] = target

	var targets: Array[SearchTarget] = []
	for id in config.required_target_ids:
		if not by_id.has(id):
			return ERR_INVALID_PARAMETER
		targets.append(by_id[id])
		by_id.erase(id)

	var result := super.configure(definition)
	if result == OK:
		_config = config
		_targets = targets
	return result


func _ready() -> void:
	if _config == null:
		return
	for target in _targets:
		var row := HBoxContainer.new()
		var check := TextureRect.new()
		check.custom_minimum_size = Vector2(15, 15)
		check.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		check.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
		check.texture = CHECK_ICON
		check.mouse_filter = Control.MOUSE_FILTER_IGNORE
		var label := Label.new()
		label.theme_type_variation = &"Body"
		_checklist.add_child(row)
		row.add_child(check)
		row.add_child(label)
		_labels[target.target_id] = label
		_checks[target.target_id] = check
	_image.draw.connect(_draw_scene)
	_image.resized.connect(_layout_scene)
	get_viewport().size_changed.connect(cancel_interaction)
	_layout_scene()
	_update_checklist()
	if OS.has_feature("web"):
		# The Web template translates DOM touchcancel to a normal release.
		_web_canvas = JavaScriptBridge.get_interface("document").querySelector("canvas")
		_web_cancel = JavaScriptBridge.create_callback(func(_args: Array) -> void: cancel_interaction())
		_web_canvas.addEventListener("touchcancel", _web_cancel, true)


func _exit_tree() -> void:
	if _web_canvas != null:
		_web_canvas.removeEventListener("touchcancel", _web_cancel, true)


func _layout_scene() -> void:
	cancel_interaction()
	var source := _config.background.get_size()
	var scale_factor := maxf(0.0, minf((_image.size.x - 4.0) / source.x, (_image.size.y - 4.0) / source.y))
	var extent := source * scale_factor
	_scene_rect = Rect2((_image.size - extent) * 0.5, extent)
	_image.queue_redraw()


func _display_region(target: SearchTarget) -> Rect2:
	return Rect2(_scene_rect.position + target.region.position * _scene_rect.size,
			target.region.size * _scene_rect.size)


func _draw_scene() -> void:
	if not _scene_rect.has_area():
		return
	_image.draw_rect(_scene_rect.grow(2.0), Color("#69483c"))
	_image.draw_texture_rect(_config.background, _scene_rect, false)
	for target in _targets:
		if target.texture != null:
			_image.draw_texture_rect(target.texture, _display_region(target), false)
		if _found.has(target.target_id):
			var area := _display_region(target)
			_image.draw_rect(area.grow(1.0), Color("#69483c"), false, 4.0)
			_image.draw_rect(area.grow(1.0), Color("#eaf1a9"), false, 2.0)
	if _recent_target != null and _halo_strength > 0.0:
		_image.draw_rect(_display_region(_recent_target).grow(4.0),
				Color(FOUND_HALO, _halo_strength), false, 2.0)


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
	var local := _image.get_global_transform_with_canvas().affine_inverse() * point
	if pressed and not cancelled and _pointer == INACTIVE and _scene_rect.has_point(local):
		_pointer = id
		_start = point
		get_viewport().set_input_as_handled()
	elif not pressed and _pointer == id:
		get_viewport().set_input_as_handled()
		var tap := not cancelled and not _moved and _start.distance_to(point) <= TAP_SLOP
		cancel_interaction()
		if tap and _scene_rect.has_point(local):
			var target := _target_at(local)
			if target != null and not _found.has(target.target_id):
				_found.append(target.target_id)
				_update_checklist()
				_image.queue_redraw()
				if _found.size() == _targets.size():
					finish()
				else:
					GameAudio.play_cue("puzzle_snap")
					_show_found_halo(target)


func _target_at(point: Vector2) -> SearchTarget:
	var best: SearchTarget
	var best_distance := INF
	for target in _targets:
		var area := _display_region(target)
		if area.has_point(point):
			return target
		if not _found.has(target.target_id) and area.grow(10.0).has_point(point):
			var distance := area.get_center().distance_squared_to(point)
			if distance < best_distance:
				best = target
				best_distance = distance
	return best


func _move_pointer(id: int, point: Vector2) -> void:
	if _pointer == id:
		_moved = _moved or _start.distance_to(point) > TAP_SLOP
		get_viewport().set_input_as_handled()


func cancel_interaction() -> void:
	_pointer = INACTIVE
	_moved = false
	if _halo_tween != null:
		_halo_tween.kill()
		_halo_tween = null
		_recent_target = null
		_halo_strength = 0.0
		_image.queue_redraw()


func _show_found_halo(target: SearchTarget) -> void:
	if UiMotion.is_reduced():
		return
	_recent_target = target
	_halo_strength = 1.0
	_halo_tween = create_tween()
	_halo_tween.tween_method(_set_halo_strength, 1.0, 0.0, 0.14)


func _set_halo_strength(strength: float) -> void:
	_halo_strength = strength
	_image.queue_redraw()


func _update_checklist() -> void:
	for target in _targets:
		var found := _found.has(target.target_id)
		var label := _labels[target.target_id]
		var name_text := tr(target.name_key)
		var key := "SEARCH_TARGET_FOUND" if found else "SEARCH_TARGET_PENDING"
		label.text = name_text
		label.accessibility_name = tr(key) % name_text
		# Keep the marker's space reserved so a match never moves the image or another target.
		_checks[target.target_id].self_modulate = FOUND_COLOR if found else Color.TRANSPARENT
	_progress.text = tr("SEARCH_PROGRESS") % [_found.size(), _targets.size()]


func _notification(what: int) -> void:
	if what == NOTIFICATION_APPLICATION_FOCUS_OUT or what == NOTIFICATION_VISIBILITY_CHANGED:
		cancel_interaction()
