class_name DecorationHud
extends Control

const MARGIN := 8.0

@onready var navigation: Button = $Header/ToNeighborhood
@onready var settings: Button = $Header/SettingsButton
@onready var inventory: Button = $Header/InventoryButton
@onready var room_view: Button = $Header/RoomViewButton
@onready var edit: Button = $EditRoom
@onready var return_item: Button = $ReturnItem
@onready var status: Label = $Feedback/Status
@onready var _header: HBoxContainer = $Header
@onready var _feedback: PanelContainer = $Feedback
@onready var _feedback_timer: Timer = $FeedbackTimer


func _ready() -> void:
	_header.minimum_size_changed.connect(_position_overlays)
	_feedback.minimum_size_changed.connect(_position_overlays)
	return_item.minimum_size_changed.connect(_position_overlays)
	return_item.visibility_changed.connect(_position_overlays)
	resized.connect(_position_overlays)
	_feedback_timer.timeout.connect(set_status.bind(""))
	_position_overlays()


func show_room_view(enabled: bool) -> void:
	_header.visible = not enabled
	edit.visible = enabled
	_update_feedback()


func set_saving(saving: bool) -> void:
	navigation.disabled = saving
	settings.disabled = saving
	return_item.disabled = saving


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
	if _feedback.visible and _feedback.get_global_rect().has_point(point):
		return true
	return ((edit.visible and edit.get_global_rect().has_point(point))
			or (return_item.visible and return_item.get_global_rect().has_point(point)))


func _position_overlays() -> void:
	_header.size = _header.get_combined_minimum_size()
	_header.position = Vector2(MARGIN, MARGIN)
	_feedback.size = Vector2(minf(304.0, size.x - MARGIN * 2.0), 0.0)
	edit.size = edit.get_combined_minimum_size()
	edit.position = Vector2(MARGIN, size.y - edit.size.y - MARGIN)
	return_item.size = return_item.get_combined_minimum_size()
	return_item.position = Vector2(MARGIN, header_end() + 4.0)
	_feedback.position = return_item.position + (Vector2(0.0, return_item.size.y + 4.0) if return_item.visible else Vector2.ZERO)
