class_name DecorationHud
extends Control

const HomeSkin := preload("res://scenes/home/home_skin.gd")
const MARGIN := 12.0
const CHECK := preload("res://assets/ui/icons/check.svg")
const BACK := preload("res://assets/ui/icons/arrow-left.svg")
const UNDO := preload("res://assets/ui/icons/rotate-ccw.svg")
const STORE := preload("res://assets/ui/icons/archive.svg")

@onready var personalize: Button = %Personalize
@onready var navigation: Button = %ToNeighborhood
@onready var settings: Button = %SettingsButton
@onready var inventory: Button = %InventoryButton
@onready var room_view: Button = %RoomViewButton
@onready var edit: Button = $EditRoom
@onready var done: Button = %Done
@onready var furniture: Button = %FurnitureTab
@onready var return_item: Button = $ReturnItem
@onready var zoom_in: Button = $Zoom/ZoomIn
@onready var zoom_out: Button = $Zoom/ZoomOut
@onready var status: Label = $Feedback/Status
@onready var _header: Control = $Header
@onready var _zoom: BoxContainer = $Zoom
@onready var _feedback: PanelContainer = $Feedback
@onready var _feedback_timer: Timer = $FeedbackTimer

var _saving := false
var _room_zoom := RoomCamera.MIN_ZOOM
var _drawer := false
var _retracted := false
var _dock_rect: Rect2
var _dock_style := HomeSkin.box(HomeSkin.PAPER, 28, HomeSkin.INK, 2, 3)
var _trim := HomeSkin.box(Color.TRANSPARENT, 24, HomeSkin.GOLD, 1)
var _tray_style := HomeSkin.tray_style()
var _zoom_style := HomeSkin.box(HomeSkin.PAPER, 26, HomeSkin.INK, 2, 2)
var paint_available := false
var action_label := "":
	set(value):
		if action_label != value:
			action_label = value
			_position_overlays()


func _ready() -> void:
	_feedback.minimum_size_changed.connect(_position_overlays)
	return_item.visibility_changed.connect(_position_overlays)
	resized.connect(_position_overlays)
	_feedback_timer.timeout.connect(set_status.bind(""))
	_zoom.vertical = false
	_zoom.move_child(zoom_out, 0)
	_zoom.add_theme_constant_override("separation", 2)
	for control in [zoom_in, zoom_out]:
		HomeSkin.button(control, StyleBoxEmpty.new(), HomeSkin.box(Color("#f5d195"), 22))
	settings.icon_alignment = HORIZONTAL_ALIGNMENT_CENTER
	HomeSkin.action(settings, false, 25)
	settings.add_theme_constant_override("icon_max_width", 24)
	HomeSkin.action(edit, false, 25)
	HomeSkin.action(return_item, false, 25)
	HomeSkin.action(done, true)
	HomeSkin.tab(furniture, true)
	HomeSkin.tab(personalize, false)
	edit.icon = BACK
	done.icon = CHECK
	var paper := HomeSkin.box(HomeSkin.PAPER, 16, HomeSkin.INK, 1, 2)
	paper.set_content_margin_all(5)
	_feedback.add_theme_stylebox_override("panel", paper)
	status.add_theme_font_size_override("font_size", 14)
	status.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_name_controls()
	_position_overlays()


func _notification(what: int) -> void:
	if what == NOTIFICATION_TRANSLATION_CHANGED and is_node_ready():
		_name_controls()


func _name_controls() -> void:
	settings.accessibility_name = tr("DECOR_SETTINGS")
	zoom_in.accessibility_name = tr(zoom_in.tooltip_text)
	zoom_out.accessibility_name = tr(zoom_out.tooltip_text)


func show_room_view(enabled: bool) -> void:
	edit.visible = enabled
	_position_overlays()
	_update_feedback()


func set_drawer(open: bool) -> void:
	_drawer = open
	_position_overlays()


func clear_drop_area(edge: float) -> void:
	if size.x > size.y or edit.visible:
		return
	var toolbar_top := HomeSkin.tray_rect(size).position.y if _drawer else inventory.position.y
	if edge >= toolbar_top:
		_retracted = true
		_position_overlays()


func restore_controls() -> void:
	if _retracted:
		_retracted = false
		_position_overlays()


func set_saving(saving: bool) -> void:
	_saving = saving
	for button in [navigation, inventory, personalize, settings, return_item, done, edit, room_view]:
		button.disabled = saving
	set_zoom(_room_zoom)


func set_zoom(zoom: float) -> void:
	_room_zoom = zoom
	zoom_in.disabled = _saving or is_equal_approx(zoom, RoomCamera.MAX_ZOOM)
	zoom_out.disabled = _saving or is_equal_approx(zoom, RoomCamera.MIN_ZOOM)


func set_status(message: String) -> void:
	status.size.x = maxf(1.0, _feedback.size.x - 14.0)
	status.text = message
	_update_feedback()


func _update_feedback() -> void:
	_feedback_timer.stop()
	var transient := status.text in ["DECOR_INVALID", "DECOR_FURNITURE_BLOCKED",
			"DECOR_SAVED", "DECOR_RETURNED", "DECOR_SAVE_FAILED", "SHELL_SAVE_CHANGED"]
	_feedback.visible = not status.text.is_empty() and (
			not edit.visible or transient or status.text == "DECOR_SAVING")
	if transient:
		_feedback_timer.start(5.0 if status.text in ["DECOR_SAVE_FAILED", "SHELL_SAVE_CHANGED"] else 3.5)


func header_end() -> float:
	return MARGIN + HomeSkin.TARGET


func covers(point: Vector2) -> bool:
	var local := point - global_position
	if _header.visible and (_dock_rect.has_point(local) or inventory.get_global_rect().has_point(point)
			or settings.get_global_rect().has_point(point)):
		return true
	if furniture.visible and size.x <= size.y and HomeSkin.tray_rect(size).has_point(local) and local.y < size.y - 90:
		return true
	for control: Control in [_zoom, _feedback, edit, return_item, furniture, personalize, done]:
		if control.visible and control.get_global_rect().has_point(point):
			return true
	return false


func _position_overlays() -> void:
	if not is_node_ready():
		return
	_header.visible = not edit.visible and not _drawer and not _retracted
	_header.size = size
	_zoom.visible = _drawer
	var wide := size.x > size.y
	furniture.visible = _drawer and not _retracted
	personalize.visible = furniture.visible and paint_available
	done.visible = furniture.visible
	var width := minf(360.0, size.x - MARGIN * 2.0)
	var left := floorf((size.x - width) / 2.0)
	var base := size.y - 90
	_dock_rect = Rect2(left, base, width, 76)
	var wing := roundf(width * 0.31)
	navigation.position = Vector2(left + 2, base)
	navigation.size = Vector2(wing - 2, 76)
	room_view.position = Vector2(left + width - wing, base)
	room_view.size = navigation.size
	inventory.position = Vector2(left + wing, base - 12)
	inventory.size = Vector2(width - wing * 2, 86)
	settings.size = Vector2(50, 50)
	settings.position = Vector2(size.x - MARGIN - 50, MARGIN)
	_zoom.size = _zoom.get_combined_minimum_size()
	_zoom.position = Vector2(size.x - _zoom.size.x - MARGIN, MARGIN)
	edit.position = Vector2(MARGIN, MARGIN)
	edit.size = Vector2(112, 50)
	return_item.text = action_label if not action_label.is_empty() else "DECOR_RETURN_SHORT"
	return_item.icon = UNDO if action_label == "DECOR_UNDO" else STORE
	return_item.tooltip_text = return_item.text
	return_item.size = Vector2(return_item.get_combined_minimum_size().x + 30, 50)
	return_item.position = Vector2(MARGIN, header_end() + 6 if edit.visible else MARGIN)
	var tray := HomeSkin.tray_rect(size)
	furniture.position = tray.position + Vector2(12, 10)
	furniture.size = Vector2(86, 50)
	personalize.position = furniture.position + Vector2(90, 0)
	personalize.size = Vector2(78, 50)
	done.position = tray.position + Vector2(tray.size.x - 116, 10)
	done.size = Vector2(104, 50)
	if wide:
		# Native wide layouts keep the historical room and side tray accessible.
		var right := size.x - 116
		_dock_rect = Rect2(right, size.y - 250, 104, 238)
		navigation.position = _dock_rect.position
		room_view.position = Vector2(right, size.y - 88)
		inventory.position = Vector2(right, size.y - 174)
		navigation.size = Vector2(104, 76)
		room_view.size = navigation.size
		inventory.size = Vector2(104, 86)
		furniture.position = Vector2(right, 76)
		personalize.position = Vector2(right, 132)
		done.position = Vector2(right, 188)
	_feedback.size = Vector2(minf(304.0, size.x - MARGIN * 2), 0)
	var y := return_item.position.y + 56 if return_item.visible else header_end() + 6
	_feedback.position = Vector2((size.x - _feedback.size.x) / 2, y)
	queue_redraw()


func _draw() -> void:
	if _header.visible:
		draw_style_box(_dock_style, _dock_rect)
		draw_style_box(_trim, _dock_rect.grow(-4))
		draw_style_box(_dock_style, inventory.get_rect().grow(2))
	if _drawer:
		var tray := HomeSkin.tray_rect(size)
		if size.x > size.y:
			tray = Rect2(6, header_end(), 82, size.y - header_end())
		elif _retracted:
			tray.position.y += 68
			tray.size.y -= 68
		draw_style_box(_tray_style, tray)
		draw_style_box(_zoom_style, _zoom.get_rect().grow(2))
		var center := _zoom.get_rect().get_center()
		draw_line(center - Vector2(0, 12), center + Vector2(0, 12), HomeSkin.GOLD, 1)
