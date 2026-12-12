class_name ActivityFlow
extends VBoxContainer

signal exit_requested(activity_id: StringName)

@onready var _back: Button = %Back
@onready var _title: Label = %Title
@onready var _card: PanelContainer = %Card
@onready var _message: Label = %Message
@onready var _memory: Label = %Memory
@onready var _primary: Button = %Primary
@onready var _host: Control = %GameHost

var _activity: ActivityDefinition
var _reward: ItemDefinition
var _session: GameSession
var _game: Minigame
var _primary_action: Callable
var _saving := false


func _ready() -> void:
	_back.pressed.connect(request_back)
	_primary.pressed.connect(_run_primary_action)


func _run_primary_action() -> void:
	if _primary_action.is_valid():
		_primary_action.call()


func present(activity: ActivityDefinition, reward: ItemDefinition, session: GameSession) -> void:
	_activity = activity
	_reward = reward
	_session = session
	_title.text = activity.title_key
	_show_message(activity.intro_key, &"SHELL_ACTIVITY_PLAY", _start)


func cancel_interaction() -> void:
	if _game != null:
		_game.cancel_interaction()


func request_back() -> void:
	if _saving or _activity == null:
		return
	if _game != null:
		_game.cancel()
	else:
		_exit()


func _start() -> void:
	var instance := _activity.minigame_scene.instantiate()
	var minigame := instance as Minigame
	if minigame == null or minigame.configure(_activity) != OK:
		if instance != null:
			instance.free()
		_show_message(&"SHELL_ACTIVITY_UNAVAILABLE")
		return

	_game = minigame
	_game.completed.connect(_finish)
	_game.cancelled.connect(_cancel)
	_card.hide()
	_host.show()
	_game.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_back.grab_focus()
	_host.add_child(_game)


func _finish(activity_id: StringName) -> void:
	if _game == null or activity_id != _activity.activity_id:
		return
	_clear_game()
	await _save_result()


func _cancel(activity_id: StringName) -> void:
	if _game == null or activity_id != _activity.activity_id:
		return
	_clear_game()
	_exit()


func _save_result() -> void:
	if _saving:
		return
	_saving = true
	_back.disabled = true
	_show_message(&"SHELL_ACTIVITY_SAVING")
	var result := await _session.complete_activity(_activity.activity_id)
	_saving = false
	_back.disabled = false
	match result:
		OK:
			_show_message(&"SHELL_ACTIVITY_REWARD")
			_message.text = tr("SHELL_ACTIVITY_REWARD") % tr(_reward.name_key)
			_memory.text = _reward.memory_key
			_memory.visible = not _reward.memory_key.is_empty()
		ERR_ALREADY_EXISTS:
			_show_message(&"SHELL_ACTIVITY_ALREADY_REWARDED")
		_:
			if _session.snapshot().is_empty():
				_show_message(&"SHELL_ACTIVITY_NO_SESSION")
			else:
				var message := &"SHELL_SAVE_CHANGED" if result == ERR_BUSY else &"SHELL_ACTIVITY_SAVE_FAILED"
				_show_message(message, &"SHELL_ACTIVITY_RETRY", _save_result)
	(_primary if _primary.visible else _back).grab_focus()


func _show_message(message: StringName, action_label: StringName = &"", action: Callable = Callable()) -> void:
	_host.hide()
	_card.show()
	_message.text = message
	_memory.hide()
	_primary_action = action
	_primary.text = action_label
	_primary.visible = action.is_valid()


func _clear_game() -> void:
	_game.hide()
	_game.queue_free()
	_game = null


func _exit() -> void:
	var activity_id := _activity.activity_id
	_activity = null
	_reward = null
	_session = null
	_primary_action = Callable()
	exit_requested.emit(activity_id)
