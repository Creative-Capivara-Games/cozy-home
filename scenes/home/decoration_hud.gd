class_name DecorationHud
extends Control

const HomeSkin := preload("res://scenes/home/home_skin.gd")
const MARGIN := 12.0
const CHECK := preload("res://assets/ui/icons/check.svg")
const BACK := preload("res://assets/ui/icons/arrow-left.svg")
const UNDO := preload("res://assets/ui/icons/rotate-ccw.svg")
const STORE := preload("res://assets/ui/icons/archive.svg")
const BRUSH := preload("res://assets/ui/home/decorate.svg")
const COMPACT_HEIGHT := 80.0
const ACTION_HEIGHT := 126.0
const CONFIRM_HEIGHT := 178.0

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
var _empty := false
var _placing := false
var _selection := ""
var _can_paint := false
var _confirm_text := ""
var _tray_rect: Rect2
var _title := Label.new()
var _hint := Label.new()
var _cancel_store := Button.new()
var action_label := "":
	set(value):
		if action_label != value:
			action_label = value
			_style_return_action()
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
	_style_return_action()
	HomeSkin.action(done, true)
	HomeSkin.action(personalize, true)
	personalize.icon = BRUSH
	personalize.expand_icon = true
	personalize.texture_filter = TEXTURE_FILTER_LINEAR
	personalize.text = "PAINT_OPEN"
	# Reuse the previous tab's cancellation connection for the contextual close.
	furniture.text = "HOME_CLOSE_MARK"
	furniture.tooltip_text = "SHELL_CLOSE"
	HomeSkin.button(furniture, StyleBoxEmpty.new(), HomeSkin.box(Color("#f5d195"), 24), false, 22)
	_cancel_store.name = "CancelStore"
	_cancel_store.text = "SHELL_CANCEL"
	_cancel_store.pressed.connect(furniture.pressed.emit)
	HomeSkin.action(_cancel_store)
	add_child(_cancel_store)
	_title.name = "SelectionTitle"
	_title.add_theme_font_size_override("font_size", 18)
	_title.add_theme_color_override("font_color", HomeSkin.INK)
	_title.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	add_child(_title)
	_hint.name = "SelectionHint"
	_hint.add_theme_font_size_override("font_size", 14)
	_hint.add_theme_color_override("font_color", Color("#754739"))
	_hint.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	add_child(_hint)
	edit.icon = BACK
	done.icon = CHECK
	var paper := HomeSkin.box(HomeSkin.PAPER, 16, HomeSkin.INK, 1, 2)
	paper.set_content_margin_all(5)
	_feedback.add_theme_stylebox_override("panel", paper)
	status.add_theme_font_size_override("font_size", 14)
	status.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_name_controls()
	_position_overlays()


func _style_return_action() -> void:
	if action_label == "DECOR_UNDO":
		HomeSkin.action(return_item, false, 25)
	elif action_label == "DECOR_STORE_ALL":
		HomeSkin.action(return_item, true)
	else:
		var normal := HomeSkin.box(Color("#ffdfaa"), 16, HomeSkin.INK, 2, 2)
		var pressed := HomeSkin.box(Color("#f5d195"), 16)
		for style in [normal, pressed]:
			style.set_content_margin(SIDE_LEFT, 10)
			style.set_content_margin(SIDE_RIGHT, 10)
		HomeSkin.button(return_item, normal, pressed)
		return_item.add_theme_constant_override("icon_max_width", 20)


func _notification(what: int) -> void:
	if what == NOTIFICATION_TRANSLATION_CHANGED and is_node_ready():
		_name_controls()


func _name_controls() -> void:
	settings.accessibility_name = tr("DECOR_SETTINGS")
	furniture.accessibility_name = tr("SHELL_CLOSE")
	zoom_in.accessibility_name = tr(zoom_in.tooltip_text)
	zoom_out.accessibility_name = tr(zoom_out.tooltip_text)


func show_room_view(enabled: bool) -> void:
	edit.visible = enabled
	_position_overlays()
	_update_feedback()


func set_drawer(open: bool, empty := false) -> void:
	_drawer = open
	_empty = empty
	_position_overlays()


func has_context() -> bool:
	return not _selection.is_empty()


func set_context(title: String, can_paint: bool, confirm_text := "", placing := false) -> void:
	_selection = title
	_can_paint = can_paint
	_confirm_text = confirm_text
	_placing = placing
	_position_overlays()


func clear_drop_area(edge: float) -> void:
	if size.x > size.y or edit.visible:
		return
	var toolbar_top := _tray_rect.position.y if _drawer or has_context() else inventory.position.y
	if edge >= toolbar_top:
		_retracted = true
		_position_overlays()


func restore_controls() -> void:
	if _retracted:
		_retracted = false
		_position_overlays()


func set_saving(saving: bool) -> void:
	_saving = saving
	for button in [navigation, inventory, personalize, settings, return_item, done, edit, room_view,
			furniture, _cancel_store]:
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
			"DECOR_SAVED", "DECOR_RETURNED", "DECOR_SAVE_FAILED", "SHELL_SAVE_CHANGED",
			"PAINT_SAVED", "PAINT_SAVE_FAILED"]
	_feedback.visible = not status.text.is_empty() and (
			not edit.visible or transient or status.text in ["DECOR_SAVING", "PAINT_SAVING"])
	if transient:
		var failed := status.text in ["DECOR_SAVE_FAILED", "PAINT_SAVE_FAILED", "SHELL_SAVE_CHANGED"]
		_feedback_timer.start(5.0 if failed else 3.5)


func header_end() -> float:
	return MARGIN + HomeSkin.TARGET


func covers(point: Vector2) -> bool:
	var local := point - global_position
	if _header.visible and (_dock_rect.has_point(local) or inventory.get_global_rect().has_point(point)
			or settings.get_global_rect().has_point(point)):
		return true
	if _tray_rect.has_point(local):
		# Leave stored tiles to DecorationInventory for taps, drags and scrolling.
		if has_context() or _empty or (size.x <= size.y and local.y < size.y - 90):
			return true
	for control: Control in [_zoom, _feedback, edit, return_item, furniture, personalize, done, _cancel_store]:
		if control.visible and control.get_global_rect().has_point(point):
			return true
	return false


func _position_overlays() -> void:
	if not is_node_ready():
		return
	_header.visible = not edit.visible and not _drawer and not _retracted and not has_context()
	_header.size = size
	_zoom.visible = _drawer and not has_context()
	var wide := size.x > size.y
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
	_layout_tray(wide)
	_feedback.size = Vector2(minf(304.0, size.x - MARGIN * 2), 0)
	var y := MARGIN if has_context() else header_end() + 6
	_feedback.position = Vector2((size.x - _feedback.size.x) / 2, y)
	queue_redraw()


func _layout_tray(wide: bool) -> void:
	var context := has_context()
	var confirming := context and not _confirm_text.is_empty()
	var stored := _drawer and not context and not _empty
	var open := (_drawer or context) and not _retracted
	furniture.visible = open and (context or _placing)
	personalize.visible = open and context and _can_paint and not confirming
	_cancel_store.visible = open and confirming
	done.visible = open and not context
	_title.visible = open and not (wide and stored)
	_hint.visible = open and (confirming or (_empty and not context))
	return_item.text = action_label if not action_label.is_empty() else "DECOR_RETURN_SHORT"
	return_item.tooltip_text = return_item.text
	return_item.icon = UNDO if action_label == "DECOR_UNDO" else STORE
	if not context:
		return_item.size = Vector2(return_item.get_combined_minimum_size().x + 30, 50)
		return_item.position = Vector2(MARGIN, header_end() + 6 if edit.visible else MARGIN)
	_tray_rect = Rect2()
	if not open and not stored:
		return
	var tray := HomeSkin.tray_rect(size)
	if context or _empty:
		var height := CONFIRM_HEIGHT if confirming else ACTION_HEIGHT
		if not context:
			height = COMPACT_HEIGHT
		tray.position.y = size.y - height
		tray.size.y = height
	elif wide:
		tray = Rect2(6, header_end(), 82, size.y - header_end())
	elif _retracted:
		tray.position.y += 68
		tray.size.y -= 68
	_tray_rect = tray
	if wide and stored:
		done.position = Vector2(size.x - 116, 76)
		done.size = Vector2(104, 50)
		furniture.position = Vector2(size.x - 89, 132)
		furniture.size = Vector2(50, 50)
		return
	if context:
		_layout_selection(tray, confirming)
		return
	done.position = Vector2(tray.end.x - 116, tray.position.y + (15 if _empty else 10))
	done.size = Vector2(104, 50)
	furniture.position = done.position - Vector2(56, 0)
	furniture.size = Vector2(50, 50)
	_title.text = "DECOR_EMPTY_LANDSCAPE" if _empty else "HOME_STORED"
	_title.position = tray.position + Vector2(16, 12 if _empty else 22)
	_title.size = Vector2((furniture.position.x if _placing else done.position.x) - _title.position.x, 26)
	if _empty:
		_hint.text = "HOME_TAP_ITEM"
		_hint.position = _title.position + Vector2(0, 28)
		_hint.size = Vector2(_title.size.x, 24)


func _layout_selection(tray: Rect2, confirming: bool) -> void:
	var left := tray.position.x + MARGIN
	var available := tray.size.x - 2 * MARGIN
	var half := floorf((available - 10) / 2)
	var row := tray.end.y - 65
	_title.text = _selection
	_title.position = tray.position + Vector2(16, 16)
	_title.size = Vector2(available - 60, 28)
	furniture.position = Vector2(tray.end.x - MARGIN - 50, tray.position.y + 5)
	furniture.size = Vector2(50, 50)
	if confirming:
		_hint.text = _confirm_text
		_hint.position = tray.position + Vector2(16, 53)
		_hint.size = Vector2(available - 8, 54)
		_cancel_store.position = Vector2(left, row)
		_cancel_store.size = Vector2(half, 50)
	var split := confirming or (return_item.visible and personalize.visible)
	var width := half if split else available
	return_item.size = Vector2(width, 50)
	return_item.position = Vector2(tray.end.x - MARGIN - width if confirming else left, row)
	personalize.size = Vector2(width, 50)
	personalize.position = Vector2(tray.end.x - MARGIN - width, row)


func _draw() -> void:
	if _header.visible:
		draw_style_box(_dock_style, _dock_rect)
		draw_style_box(_trim, _dock_rect.grow(-4))
		draw_style_box(_dock_style, inventory.get_rect().grow(2))
	if _tray_rect.has_area():
		draw_style_box(_tray_style, _tray_rect)
	if _zoom.visible:
		draw_style_box(_zoom_style, _zoom.get_rect().grow(2))
		var center := _zoom.get_rect().get_center()
		draw_line(center - Vector2(0, 12), center + Vector2(0, 12), HomeSkin.GOLD, 1)
