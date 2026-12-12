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
@onready var _dialogue: DialoguePresenter = %DialoguePresenter

var _activity: ActivityDefinition
var _reward: ItemDefinition
var _session: GameSession
var _game: Minigame
var _primary_action: Callable
var _dialogue_action: Callable
var _saving := false


func _ready() -> void:
	_back.pressed.connect(request_back)
	_primary.pressed.connect(_run_primary_action)
	_dialogue.finished.connect(_finish_dialogue)
	_dialogue.cancelled.connect(_exit)


func _run_primary_action() -> void:
	if _primary.is_visible_in_tree() and _primary_action.is_valid():
		_primary_action.call()


func present(activity: ActivityDefinition, reward: ItemDefinition, session: GameSession) -> void:
	_activity = activity
	_reward = reward
	_session = session
	_title.text = activity.title_key
	if (activity.setup_dialogue != null and not activity.setup_dialogue.is_valid()) \
			or (activity.resolution_dialogue != null and not activity.resolution_dialogue.is_valid()):
		_show_message(&"SHELL_ACTIVITY_UNAVAILABLE")
	elif activity.setup_dialogue != null:
		_show_dialogue(activity.setup_dialogue, &"SHELL_ACTIVITY_PLAY", _start)
	else:
		_show_message(activity.intro_key, &"SHELL_ACTIVITY_PLAY", _start)


func focus_action() -> void:
	if _dialogue.visible:
		_dialogue.focus_advance()
	else:
		(_primary if _primary.visible else _back).grab_focus()


func cancel_interaction() -> void:
	if _game != null:
		_game.cancel_interaction()
	_dialogue.cancel_interaction()


func request_back() -> void:
	if _saving or _activity == null:
		return
	if _game != null:
		_game.cancel()
	elif _dialogue.visible:
		_dialogue.cancel()
	else:
		_exit()


func _show_dialogue(sequence: DialogueSequence, action_key: StringName, action: Callable) -> void:
	_host.hide()
	_card.hide()
	_primary_action = Callable()
	_dialogue_action = action
	_dialogue.show()
	if not _dialogue.present(sequence, action_key):
		_show_message(&"SHELL_ACTIVITY_UNAVAILABLE")
	focus_action()


func _finish_dialogue() -> void:
	var action := _dialogue_action
	_clear_dialogue()
	if action.is_valid() and _activity != null and not _saving:
		action.call()


func _clear_dialogue() -> void:
	_dialogue_action = Callable()
	_dialogue.reset()
	_dialogue.hide()


func _start() -> void:
	if _activity == null or _activity.minigame_scene == null:
		_show_message(&"SHELL_ACTIVITY_UNAVAILABLE")
		focus_action()
		return
	var instance := _activity.minigame_scene.instantiate()
	var minigame := instance as Minigame
	if minigame == null or minigame.configure(_activity) != OK:
		if instance != null:
			instance.free()
		_show_message(&"SHELL_ACTIVITY_UNAVAILABLE")
		focus_action()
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
			_show_result(&"SHELL_ACTIVITY_REWARD")
			_message.text = tr("SHELL_ACTIVITY_REWARD") % tr(_reward.name_key)
			_memory.text = _reward.memory_key
			_memory.visible = not _reward.memory_key.is_empty()
		ERR_ALREADY_EXISTS:
			_show_result(&"SHELL_ACTIVITY_ALREADY_REWARDED")
		_:
			if _session.snapshot().is_empty():
				_show_message(&"SHELL_ACTIVITY_NO_SESSION")
			else:
				var message := &"SHELL_SAVE_CHANGED" if result == ERR_BUSY else &"SHELL_ACTIVITY_SAVE_FAILED"
				_show_message(message, &"SHELL_ACTIVITY_RETRY", _save_result)
	focus_action()


func _show_result(message: StringName) -> void:
	# Only OK or a confirmed existing reward reaches this path. Closing
	# dialogue never changes the save and can be skipped using Back.
	if _activity.resolution_dialogue != null:
		_show_message(message, &"SHELL_DIALOGUE_CONTINUE", _show_resolution)
	else:
		_show_message(message)


func _show_resolution() -> void:
	_show_dialogue(_activity.resolution_dialogue, &"DIALOGUE_FINISH", _exit)


func _show_message(message: StringName, action_label: StringName = &"", action: Callable = Callable()) -> void:
	_clear_dialogue()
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
	if _activity == null:
		return
	var activity_id := _activity.activity_id
	_clear_dialogue()
	_activity = null
	_reward = null
	_session = null
	_primary_action = Callable()
	exit_requested.emit(activity_id)
