class_name DecorationHud
extends Control

const MARGIN := 8.0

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


func _ready() -> void:
	_header.minimum_size_changed.connect(_position_overlays)
	_feedback.minimum_size_changed.connect(_position_overlays)
	return_item.minimum_size_changed.connect(_position_overlays)
	return_item.visibility_changed.connect(_position_overlays)
	_zoom.minimum_size_changed.connect(_position_overlays)
	resized.connect(_position_overlays)
	_feedback_timer.timeout.connect(set_status.bind(""))
	_position_overlays()


func show_room_view(enabled: bool) -> void:
	_header.visible = not enabled
	_zoom.visible = not enabled
	edit.visible = enabled
	_position_overlays()
	_update_feedback()


func set_saving(saving: bool) -> void:
	_saving = saving
	navigation.disabled = saving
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
		"DECOR_INVALID", "DECOR_SAVED", "DECOR_RETURNED":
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
	_header.size = _header.get_combined_minimum_size()
	_header.position = Vector2(size.x - _header.size.x - MARGIN if landscape else MARGIN, MARGIN)
	var zoom_y := 76.0 if landscape else header_end() + 6.0
	var zoom_stack_height := zoom_in.get_combined_minimum_size().y \
			+ zoom_out.get_combined_minimum_size().y + 6.0
	_zoom.vertical = landscape or not _fit.has_area() or zoom_y + zoom_stack_height <= _fit.position.y
	var zoom_height := 50.0 if _zoom.vertical else clampf(_fit.position.y - zoom_y, 44.0, 50.0)
	zoom_in.custom_minimum_size.y = zoom_height
	zoom_out.custom_minimum_size.y = zoom_height
	_zoom.size = _zoom.get_combined_minimum_size()
	_zoom.position = Vector2(size.x - _zoom.size.x - MARGIN, zoom_y)
	edit.size = edit.get_combined_minimum_size()
	edit.position = Vector2(MARGIN, size.y - edit.size.y - MARGIN)
	var return_text := "DECOR_RETURN_SHORT" if compact else "DECOR_RETURN_ITEM"
	if return_item.text != return_text:
		return_item.text = return_text
	return_item.size = return_item.get_combined_minimum_size()
	var bottom := size.y if landscape else minf(_inventory_top, size.y)
	return_item.position = Vector2(MARGIN, bottom - return_item.size.y - MARGIN)
	# In portrait the feedback and zoom share a row below the header.
	var feedback_right := _zoom.position.x if not landscape and _zoom.visible else size.x
	_feedback.size = Vector2(minf(202.0 if landscape else 304.0, feedback_right - MARGIN * 2.0), 0.0)
	var centered_x := (feedback_right - _feedback.size.x) * 0.5
	var feedback_y := minf(_floor_top, size.y) - MARGIN - _feedback.size.y if landscape else header_end() + 4.0
	_feedback.position = Vector2(centered_x, maxf(header_end() + 4.0, feedback_y))
