class_name DecorationHud
extends Control

const MARGIN := 8.0
const ZOOM_TARGET := 50.0
const PORTRAIT_TRAY_CLEARANCE := 92.0
const BUTTON_STATES := [&"normal", &"hover", &"pressed", &"hover_pressed", &"disabled"]

@onready var personalize: Button = %Personalize
@onready var navigation: Button = $Header/ToNeighborhood
@onready var settings: Button = $Header/SettingsButton
@onready var inventory: Button = $Header/InventoryButton
@onready var room_view: Button = $Header/RoomViewButton
@onready var edit: Button = $EditRoom
@onready var return_item: Button = $ReturnItem
@onready var zoom_in: Button = $Zoom/ZoomIn
@onready var zoom_out: Button = $Zoom/ZoomOut
@onready var status: Label = $Feedback/Status
@onready var _header: HBoxContainer = $Header
@onready var _zoom: BoxContainer = $Zoom
@onready var _feedback: PanelContainer = $Feedback
@onready var _feedback_timer: Timer = $FeedbackTimer

var _inventory_top := INF
var _fit := Rect2()
var _floor_top := INF
var _saving := false
var _room_zoom := RoomCamera.MIN_ZOOM
var _compact_header := false
var paint_available := false
var action_label := "":
	set(value):
		if action_label != value:
			action_label = value
			_position_overlays()


func _ready() -> void:
	_header.minimum_size_changed.connect(_position_overlays)
	_feedback.minimum_size_changed.connect(_position_overlays)
	return_item.minimum_size_changed.connect(_position_overlays)
	return_item.visibility_changed.connect(_position_overlays)
	_zoom.minimum_size_changed.connect(_position_overlays)
	resized.connect(_position_overlays)
	_feedback_timer.timeout.connect(set_status.bind(""))
	_name_zoom_controls()
	_position_overlays()


func _notification(what: int) -> void:
	if what == NOTIFICATION_TRANSLATION_CHANGED and is_node_ready():
		_name_zoom_controls()


func _name_zoom_controls() -> void:
	zoom_in.accessibility_name = tr(zoom_in.tooltip_text)
	zoom_out.accessibility_name = tr(zoom_out.tooltip_text)


func show_room_view(enabled: bool) -> void:
	_header.visible = not enabled
	personalize.visible = not enabled and paint_available
	_zoom.visible = not enabled
	edit.visible = enabled
	_position_overlays()
	_update_feedback()


func set_saving(saving: bool) -> void:
	_saving = saving
	navigation.disabled = saving
	personalize.disabled = saving
	settings.disabled = saving
	return_item.disabled = saving
	set_zoom(_room_zoom)


func set_zoom(zoom: float) -> void:
	_room_zoom = zoom
	zoom_in.disabled = _saving or is_equal_approx(zoom, RoomCamera.MAX_ZOOM)
	zoom_out.disabled = _saving or is_equal_approx(zoom, RoomCamera.MIN_ZOOM)


func fit_layout(fit: Rect2, inventory_top: float, floor_top: float) -> void:
	_fit = fit
	_inventory_top = inventory_top
	_floor_top = floor_top
	_position_overlays()


func set_status(message: String) -> void:
	# A hidden PanelContainer defers sizing its child until the next frame.
	# Give wrapping text its real width before it can cover the room on a fast tap.
	var padding := _feedback.get_theme_stylebox("panel").get_minimum_size()
	status.size.x = maxf(1.0, _feedback.size.x - padding.x)
	status.text = message
	_update_feedback()


func _update_feedback() -> void:
	_feedback_timer.stop()
	if not edit.visible:
		_feedback.visible = not status.text.is_empty()
		return
	match status.text:
		"DECOR_SAVING":
			_feedback.show()
		"DECOR_INVALID", "DECOR_FURNITURE_BLOCKED", "DECOR_SAVED", "DECOR_RETURNED":
			_feedback.show()
			_feedback_timer.start(3.5)
		"DECOR_SAVE_FAILED", "SHELL_SAVE_CHANGED":
			_feedback.show()
			_feedback_timer.start(5.0)
		_:
			_feedback.hide()


func header_end() -> float:
	return MARGIN + _header.get_combined_minimum_size().y


func covers(point: Vector2) -> bool:
	if personalize.visible and personalize.get_global_rect().has_point(point):
		return true
	if _header.visible:
		for button: Button in _header.get_children():
			if button.get_global_rect().has_point(point):
				return true
	if _zoom.visible:
		for button: Button in _zoom.get_children():
			if button.get_global_rect().has_point(point):
				return true
	if _feedback.visible and _feedback.get_global_rect().has_point(point):
		return true
	return ((edit.visible and edit.get_global_rect().has_point(point))
			or (return_item.visible and return_item.get_global_rect().has_point(point)))


func _position_overlays() -> void:
	var landscape := size.x > size.y
	var compact := landscape and size.x < 700.0
	_update_header_density(not landscape and size.x < 412.0)
	_header.size = _header.get_combined_minimum_size()
	_header.position = Vector2(size.x - _header.size.x - MARGIN if landscape else MARGIN, MARGIN)
	var portrait_zoom_below := not landscape and _fit.has_area() \
			and _fit.end.y + MARGIN + ZOOM_TARGET <= size.y - PORTRAIT_TRAY_CLEARANCE
	var zoom_y := 76.0 if landscape else header_end() + 6.0
	if portrait_zoom_below:
		zoom_y = _fit.end.y + MARGIN
	var zoom_stack_height := ZOOM_TARGET * 2.0 + 6.0
	_zoom.vertical = landscape or (not portrait_zoom_below and _fit.has_area()
			and zoom_y + zoom_stack_height <= _fit.position.y)
	var zoom_height := ZOOM_TARGET if _zoom.vertical or portrait_zoom_below else \
			clampf(_fit.position.y - zoom_y, 44.0, ZOOM_TARGET)
	zoom_in.custom_minimum_size.y = zoom_height
	zoom_out.custom_minimum_size.y = zoom_height
	_zoom.size = _zoom.get_combined_minimum_size()
	_zoom.position = Vector2(size.x - _zoom.size.x - MARGIN, zoom_y)
	edit.size = edit.get_combined_minimum_size()
	edit.position = Vector2(MARGIN, size.y - edit.size.y - MARGIN)
	var return_text := "DECOR_RETURN_SHORT" if compact else "DECOR_RETURN_ITEM"
	if not action_label.is_empty():
		return_text = action_label
	return_item.tooltip_text = return_text
	if return_item.text != return_text:
		return_item.text = return_text
	return_item.size = return_item.get_combined_minimum_size()
	var bottom := size.y if landscape else minf(_inventory_top, size.y)
	return_item.position = Vector2(MARGIN, bottom - return_item.size.y - MARGIN)
	# A short portrait viewport keeps the zoom and feedback in the upper gutter.
	personalize.size = personalize.get_combined_minimum_size()
	# Keep the palette entry outside the editable surface, even with a short gutter.
	var below := not landscape and not return_item.visible and _fit.end.y + MARGIN + personalize.size.y <= bottom
	personalize.position = Vector2(MARGIN, _fit.end.y + MARGIN if below else header_end() + 6)
	if landscape:
		personalize.position = Vector2(size.x - personalize.size.x - MARGIN, _zoom.position.y + _zoom.size.y + MARGIN)
	elif not below:
		personalize.position = Vector2((size.x if portrait_zoom_below else _zoom.position.x) - personalize.size.x - MARGIN, header_end() + 6)
	var feedback_right := _zoom.position.x if not landscape and not portrait_zoom_below \
			and _zoom.visible else size.x
	if not below and personalize.visible and not landscape:
		feedback_right = minf(feedback_right, personalize.position.x)
	_feedback.size = Vector2(minf(202.0 if landscape else 304.0, feedback_right - MARGIN * 2.0), 0.0)
	var centered_x := (feedback_right - _feedback.size.x) * 0.5
	var feedback_y := minf(_floor_top, size.y) - MARGIN - _feedback.size.y if landscape else header_end() + 4.0
	_feedback.position = Vector2(centered_x, maxf(header_end() + 4.0, feedback_y))


func _update_header_density(compact: bool) -> void:
	if _compact_header == compact:
		return
	_compact_header = compact
	for button: Button in _header.get_children():
		button.add_theme_constant_override("icon_max_width", 13 if compact else 14)
		button.add_theme_constant_override("h_separation", 2 if compact else 4)
		for state: StringName in BUTTON_STATES:
			if compact:
				var style := button.get_theme_stylebox(state).duplicate() as StyleBox
				style.set_content_margin(SIDE_LEFT, 3)
				style.set_content_margin(SIDE_RIGHT, 3)
				button.add_theme_stylebox_override(state, style)
			else:
				button.remove_theme_stylebox_override(state)
