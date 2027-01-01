extends Control

signal new_game_requested
signal continue_requested

const UiMotion = preload("res://scenes/ui/ui_motion.gd")

@export var catalog: ContentCatalog

@onready var _layout: VBoxContainer = %Layout
@onready var _stage: CenterContainer = $Stage
@onready var _menu: Control = %MainMenu
@onready var _home: DecorationHome = %Home
@onready var _neighborhood: NeighborhoodView = %Neighborhood
@onready var _activity_flow: ActivityFlow = %ActivityFlow
@onready var _settings: Control = %SettingsPanel
@onready var _continue_button: Button = _menu.get_node("%ContinueButton")
@onready var _new_game_button: Button = _menu.get_node("%NewGameButton")
@onready var _menu_settings: Button = _menu.get_node("%SettingsButton")
@onready var _no_save: Label = _menu.get_node("%NoSave")

var _mel: Control
var _current_screen: Control
var _settings_opener: Button
var _repository: SaveRepository
var _session: GameSession
var _reset_dialog: ConfirmationDialog
var _reset_token := ""
var _launching := false
var _entering_screen: Control
var _screen_entrance: Tween


func _enter_tree() -> void:
	TranslationServer.set_locale("pt_BR")


func _ready() -> void:
	_repository = SaveRepository.new(catalog)
	_session = GameSession.new(catalog, _repository)
	_new_game_button.pressed.connect(_request_new_game)
	_menu.get_node("%MelButton").pressed.connect(_open_mel)
	_continue_button.pressed.connect(_continue_game)
	_home.get_node("%ToNeighborhood").pressed.connect(_visit_neighborhood)
	_neighborhood.get_node("%ToHome").pressed.connect(show_home)
	_home.session_lost.connect(_recover_decoration_session)
	_neighborhood.episode_requested.connect(_open_episode)
	_activity_flow.exit_requested.connect(_close_activity)
	_activity_flow.decorate_requested.connect(_decorate_reward)
	var home_settings: Button = _home.get_node("%SettingsButton")
	_menu_settings.pressed.connect(_open_settings.bind(_menu_settings))
	home_settings.pressed.connect(_open_settings.bind(home_settings))
	_settings.get_node("%CloseSettings").pressed.connect(_close_settings)
	_settings.viewport_changing.connect(_cancel_viewport_gestures)
	resized.connect(_resize_layout)
	_resize_layout()
	var errors := catalog.validate_narrative()
	if not errors.is_empty() or catalog.episodes.is_empty():
		push_error("Invalid narrative catalog: " + "; ".join(errors))
		_show_screen(_menu, "%SettingsButton")
		set_continue_available(false)
		_new_game_button.disabled = true
		_no_save.text = &"SHELL_ACTIVITY_UNAVAILABLE"
		return
	_neighborhood.populate(catalog)
	await _show_save_menu()
	if OS.has_feature("web") and JavaScriptBridge.get_interface("window").location.search == "?sala=mel":
		_open_mel()


func _open_mel() -> void:
	if _current_screen != _menu or _menu_settings.disabled or _settings.visible:
		return
	if not _mel:
		_mel = preload("res://scenes/mel/mel_room.tscn").instantiate()
		add_child(_mel)
		_mel.exit_requested.connect(_close_mel)
	_stage.hide()
	_current_screen = _mel
	_mel.show()


func _close_mel() -> void:
	_show_screen(_menu, "%MelButton")


func set_continue_available(available: bool) -> void:
	_continue_button.disabled = not available
	_continue_button.mouse_default_cursor_shape = (
		Control.CURSOR_POINTING_HAND if available else Control.CURSOR_ARROW
	)
	_no_save.visible = not available


func show_home() -> void:
	if _launching:
		return
	_home.present(catalog, _session)
	_show_screen(_home, "%ToNeighborhood")


func _visit_neighborhood() -> void:
	if _current_screen != _home or _home.is_saving() or _launching:
		return
	if _session.snapshot().is_empty():
		await _show_save_menu()
		return
	_launching = true
	_neighborhood.set_busy(true)
	_neighborhood.refresh(_session.snapshot())
	_show_screen(_neighborhood, "%ToHome")
	GameAudio.play_cue("select")
	var result := await _session.refresh_active_snapshot()
	_launching = false
	_neighborhood.set_busy(false)
	if result != OK or _session.snapshot().is_empty():
		await _show_save_menu()
		return
	_neighborhood.refresh(_session.snapshot())
	_neighborhood.get_node("%ToHome").grab_focus()


func _recover_decoration_session() -> void:
	if _current_screen == _home:
		await _show_save_menu()


func _open_episode(episode_id: StringName) -> void:
	if _current_screen != _neighborhood or _launching:
		return
	var episode := catalog.find_episode(episode_id)
	var status := catalog.episode_status(episode_id, _session.snapshot())
	if episode == null or status == ContentCatalog.EpisodeStatus.LOCKED:
		return
	var replay := status == ContentCatalog.EpisodeStatus.COMPLETED
	_launching = true
	_neighborhood.set_busy(true)
	var result := await _session.check_episode_launch(episode_id, replay)
	_launching = false
	_neighborhood.set_busy(false)
	if _session.snapshot().is_empty():
		await _show_save_menu()
		return
	if result != OK:
		_neighborhood.refresh(_session.snapshot(), true)
		_neighborhood.focus_episode(episode_id)
		return
	_activity_flow.present_episode(episode, catalog, _session, replay)
	_show_screen(_activity_flow, "%Back")
	_activity_flow.focus_action()


func _open_activity(activity_id: StringName) -> void:
	var episode := catalog.find_episode_for_activity(activity_id)
	if episode != null:
		await _open_episode(episode.episode_id)


func _close_activity(episode_id: StringName) -> void:
	if not _session.snapshot().is_empty():
		_launching = true
		_neighborhood.set_busy(true)
		_neighborhood.refresh(_session.snapshot())
		_show_screen(_neighborhood, "%ToHome")
		var refreshed := await _session.refresh_active_snapshot()
		_launching = false
		_neighborhood.set_busy(false)
		if refreshed == OK:
			_neighborhood.refresh(_session.snapshot())
			_neighborhood.focus_episode(episode_id)
			return
	await _show_save_menu()


func _decorate_reward(item_id: StringName) -> void:
	if _current_screen != _activity_flow or _launching:
		return
	_launching = true
	var refreshed := await _session.refresh_active_snapshot()
	_launching = false
	if refreshed != OK:
		await _show_save_menu()
		return
	show_home()
	_home.reveal_reward(item_id)


func _show_save_menu() -> void:
	if _settings.visible:
		_close_settings()
	_show_screen(_menu, "%NewGameButton")
	_set_menu_busy()
	await _session.refresh_save()
	_update_save_status()
	if not _continue_button.disabled:
		_continue_button.grab_focus()
	else:
		(_menu_settings if _new_game_button.disabled else _new_game_button).grab_focus()


func _request_new_game() -> void:
	if _reset_dialog != null and _reset_dialog.visible:
		return
	_reset_token = _session.replacement_token()
	if _reset_token.is_empty():
		await _start_new_game()
		return
	if _reset_dialog == null:
		_reset_dialog = ConfirmationDialog.new()
		_reset_dialog.hide()
		_reset_dialog.theme = theme
		_reset_dialog.title = tr("SHELL_NEW_GAME")
		_reset_dialog.dialog_text = tr("SHELL_RESET_PROMPT")
		_reset_dialog.dialog_autowrap = true
		_reset_dialog.ok_button_text = tr("SHELL_RESET_CONFIRM")
		_reset_dialog.cancel_button_text = tr("SHELL_CANCEL")
		_reset_dialog.confirmed.connect(_confirm_new_game)
		_reset_dialog.canceled.connect(_cancel_new_game)
		add_child(_reset_dialog)
	_reset_dialog.popup_centered(_reset_dialog_extent())
	_reset_dialog.get_cancel_button().grab_focus()


func _confirm_new_game() -> void:
	var confirmed_token := _reset_token
	_reset_token = ""
	if not confirmed_token.is_empty():
		await _start_new_game(confirmed_token)


func _cancel_new_game() -> void:
	_reset_token = ""
	_new_game_button.grab_focus()


func _start_new_game(confirmed_token: String = "") -> void:
	new_game_requested.emit()
	_set_menu_busy()
	var result := await _session.start_new_game(confirmed_token)
	_finish_game_request(result)


func _continue_game() -> void:
	continue_requested.emit()
	_set_menu_busy()
	var result := await _session.continue_game()
	_finish_game_request(result)


func _finish_game_request(result: Error) -> void:
	_update_save_status(result)
	if result == OK:
		show_home()


func _set_menu_busy() -> void:
	set_continue_available(false)
	_new_game_button.disabled = true
	_menu_settings.disabled = true
	_no_save.text = "SHELL_SAVE_LOADING"


func _update_save_status(result: Error = OK) -> void:
	var status := _repository.status
	var available := status in [SaveRepository.Status.READY, SaveRepository.Status.RECOVERED]
	set_continue_available(available)
	var first := _continue_button if available else _new_game_button
	var second := _new_game_button if available else _continue_button
	first.theme_type_variation = &"PrimaryButton"
	second.theme_type_variation = &"QuietButton"
	if first.get_index() > second.get_index():
		first.get_parent().move_child(first, second.get_index())
	_menu_settings.disabled = false
	_new_game_button.disabled = status == SaveRepository.Status.NEWER
	_new_game_button.mouse_default_cursor_shape = (
		Control.CURSOR_ARROW if _new_game_button.disabled else Control.CURSOR_POINTING_HAND
	)
	match status:
		SaveRepository.Status.MISSING:
			_no_save.text = "SHELL_NO_SAVE"
		SaveRepository.Status.READY:
			_no_save.text = "SHELL_SAVE_AVAILABLE"
			_no_save.show()
		SaveRepository.Status.RECOVERED:
			_no_save.text = "SHELL_SAVE_RECOVERED"
			_no_save.show()
		SaveRepository.Status.CORRUPT:
			_no_save.text = "SHELL_SAVE_CORRUPT"
		SaveRepository.Status.NEWER:
			_no_save.text = "SHELL_SAVE_NEWER"
		SaveRepository.Status.UNAVAILABLE:
			_no_save.text = "SHELL_SAVE_UNAVAILABLE"
	if result in [ERR_UNAVAILABLE, ERR_CANT_OPEN, ERR_CANT_CREATE, ERR_FILE_CANT_WRITE]:
		_no_save.text = "SHELL_SAVE_UNAVAILABLE"
		_no_save.show()
	elif result in [ERR_BUSY, ERR_ALREADY_EXISTS] \
			and status not in [SaveRepository.Status.NEWER, SaveRepository.Status.UNAVAILABLE]:
		_no_save.text = "SHELL_SAVE_CHANGED"
		_no_save.show()


func _show_screen(screen: Control, first_action: NodePath) -> void:
	_finish_screen_entrance()
	if _current_screen != null:
		_current_screen.hide()
	_current_screen = screen
	_stage.visible = screen != _home
	screen.show()
	screen.get_node(first_action).grab_focus()
	if screen == _neighborhood:
		_start_screen_entrance(screen)


func _open_settings(opener: Button) -> void:
	_home.cancel_interaction()
	_home.set_process_input(false)
	_settings_opener = opener
	_layout.focus_behavior_recursive = Control.FOCUS_BEHAVIOR_DISABLED
	_home.focus_behavior_recursive = Control.FOCUS_BEHAVIOR_DISABLED
	_settings.show()
	_settings.get_node("%CloseSettings").grab_focus()
	_start_screen_entrance(_settings)
	GameAudio.play_cue("select")


func _close_settings() -> void:
	_finish_screen_entrance()
	_home.set_process_input(true)
	_settings.hide()
	_layout.focus_behavior_recursive = Control.FOCUS_BEHAVIOR_INHERITED
	_home.focus_behavior_recursive = Control.FOCUS_BEHAVIOR_INHERITED
	if is_instance_valid(_settings_opener) and _settings_opener.is_visible_in_tree():
		_settings_opener.grab_focus()
	_settings_opener = null


func _unhandled_input(event: InputEvent) -> void:
	if _settings.visible and event.is_action_pressed("ui_cancel"):
		get_viewport().set_input_as_handled()
		_close_settings()
	elif _current_screen == _activity_flow and event.is_action_pressed("ui_cancel"):
		get_viewport().set_input_as_handled()
		_activity_flow.request_back()
	elif _current_screen == _home and event.is_action_pressed("ui_cancel"):
		_home.cancel_interaction()


func _cancel_viewport_gestures() -> void:
	if _mel:
		_mel.cancel()
	_finish_screen_entrance()
	_home.cancel_interaction()
	_activity_flow.cancel_interaction()
	_neighborhood.cancel_interaction()


func _resize_layout() -> void:
	_finish_screen_entrance()
	_layout.custom_minimum_size = Vector2(minf(size.x - 24.0, 660.0), minf(size.y - 20.0, 736.0))
	if _reset_dialog != null and _reset_dialog.visible:
		_reset_dialog.size = _reset_dialog_extent()
		_reset_dialog.position = Vector2i((size - Vector2(_reset_dialog.size)) * 0.5)


func _reset_dialog_extent() -> Vector2i:
	return Vector2i(int(minf(400.0, size.x - 24.0)), 150)


func _notification(what: int) -> void:
	if what == NOTIFICATION_APPLICATION_FOCUS_OUT:
		_finish_screen_entrance()


func _start_screen_entrance(screen: Control) -> void:
	_finish_screen_entrance()
	if UiMotion.is_reduced():
		return
	_entering_screen = screen
	screen.modulate.a = 0.8
	_screen_entrance = create_tween()
	_screen_entrance.tween_property(screen, "modulate:a", 1.0, 0.14)
	_screen_entrance.finished.connect(_finish_screen_entrance)


func _finish_screen_entrance() -> void:
	if _screen_entrance != null:
		_screen_entrance.kill()
		_screen_entrance = null
	if is_instance_valid(_entering_screen):
		_entering_screen.modulate.a = 1.0
	_entering_screen = null
