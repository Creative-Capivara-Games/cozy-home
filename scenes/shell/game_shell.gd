extends Control

signal new_game_requested
signal continue_requested

@onready var _layout: VBoxContainer = %Layout
@onready var _header: PanelContainer = %Header
@onready var _menu: Control = %MainMenu
@onready var _home: Control = %Home
@onready var _neighborhood: Control = %Neighborhood
@onready var _settings: Control = %SettingsPanel
@onready var _continue_button: Button = _menu.get_node("%ContinueButton")
@onready var _no_save: Label = _menu.get_node("%NoSave")

var _current_screen: Control
var _settings_opener: Button


func _ready() -> void:
	_menu.get_node("%NewGameButton").pressed.connect(_start_new_game)
	_continue_button.pressed.connect(continue_requested.emit)
	_home.get_node("%ToNeighborhood").pressed.connect(_show_screen.bind(_neighborhood, "%ToHome"))
	_neighborhood.get_node("%ToHome").pressed.connect(show_home)
	var menu_settings: Button = _menu.get_node("%SettingsButton")
	var header_settings: Button = _header.get_node("Bar/SettingsButton")
	menu_settings.pressed.connect(_open_settings.bind(menu_settings))
	header_settings.pressed.connect(_open_settings.bind(header_settings))
	_settings.get_node("%CloseSettings").pressed.connect(_close_settings)
	resized.connect(_resize_layout)
	_resize_layout()
	_show_screen(_menu, "%NewGameButton")


func set_continue_available(available: bool) -> void:
	_continue_button.disabled = not available
	_continue_button.mouse_default_cursor_shape = (
		Control.CURSOR_POINTING_HAND if available else Control.CURSOR_ARROW
	)
	_no_save.visible = not available


func show_home() -> void:
	_show_screen(_home, "%ToNeighborhood")


func _start_new_game() -> void:
	new_game_requested.emit()
	show_home()


func _show_screen(screen: Control, first_action: NodePath) -> void:
	if _current_screen != null:
		_current_screen.hide()
	_current_screen = screen
	_header.visible = screen == _home
	screen.show()
	screen.get_node(first_action).grab_focus()


func _open_settings(opener: Button) -> void:
	_settings_opener = opener
	_layout.focus_behavior_recursive = Control.FOCUS_BEHAVIOR_DISABLED
	_settings.show()
	_settings.get_node("%CloseSettings").grab_focus()


func _close_settings() -> void:
	_settings.hide()
	_layout.focus_behavior_recursive = Control.FOCUS_BEHAVIOR_INHERITED
	if is_instance_valid(_settings_opener) and _settings_opener.is_visible_in_tree():
		_settings_opener.grab_focus()
	_settings_opener = null


func _unhandled_input(event: InputEvent) -> void:
	if _settings.visible and event.is_action_pressed("ui_cancel"):
		get_viewport().set_input_as_handled()
		_close_settings()


func _resize_layout() -> void:
	_layout.custom_minimum_size = Vector2(minf(size.x - 24.0, 660.0), minf(size.y - 20.0, 736.0))
