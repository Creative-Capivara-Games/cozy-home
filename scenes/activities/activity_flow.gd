class_name ActivityFlow
extends VBoxContainer

signal exit_requested(visit_id: StringName)
signal decorate_requested(item_id: StringName)

const Motion := preload("res://scenes/ui/ui_motion.gd")
const MelArt = preload("res://scenes/mel/mel_art.gd")
const NATALINA_ROOM := preload("res://assets/art/v02/nataliana_room.svg")
const CONTINUE_ICON := preload("res://assets/ui/icons/arrow-right.svg")
const HOME_ICON := preload("res://assets/ui/icons/house.svg")

@onready var _back: Button = %Back
@onready var _title: Label = %Title
@onready var _card: PanelContainer = %Card
@onready var _message: Label = %Message
@onready var _memory: Label = %Memory
@onready var _result_stage: Control = %ResultStage
@onready var _result_center: CenterContainer = %Center
@onready var _result_art: TextureRect = %ResultArt
@onready var _reward_heading: Label = %RewardHeading
@onready var _keepsake_frame: PanelContainer = %KeepsakeFrame
@onready var _keepsake: TextureRect = %Keepsake
@onready var _primary: Button = %Primary
@onready var _host: Control = %GameHost
@onready var _dialogue: DialoguePresenter = %DialoguePresenter

var _episode: EpisodeDefinition
var _exit_id: StringName
var _replay := false
var _setup: DialogueSequence
var _resolution: DialogueSequence
var _activity: ActivityDefinition
var _reward: ItemDefinition
var _earned_item_id: StringName
var _session: GameSession
var _game: Minigame
var _primary_action: Callable
var _dialogue_action: Callable
var _saving := false
var _armed_button: Button
var _web_canvas: JavaScriptObject
var _web_cancel: JavaScriptObject
var _reward_entrance: Tween


func _ready() -> void:
	_back.button_down.connect(_arm_button.bind(_back))
	_primary.button_down.connect(_arm_button.bind(_primary))
	_back.focus_exited.connect(_cancel_button_interaction)
	_primary.focus_exited.connect(_cancel_button_interaction)
	_back.pressed.connect(_run_back_action)
	_primary.pressed.connect(_run_primary_action)
	_dialogue.finished.connect(_finish_dialogue)
	_dialogue.alternative_finished.connect(_exit.bind(true))
	_dialogue.cancelled.connect(_exit)
	resized.connect(cancel_interaction)
	visibility_changed.connect(_cancel_if_hidden)
	_result_stage.resized.connect(_layout_result)
	get_viewport().size_changed.connect(cancel_interaction)
	if OS.has_feature("web"):
		_web_canvas = JavaScriptBridge.get_interface("document").querySelector("canvas")
		_web_cancel = JavaScriptBridge.create_callback(func(_args: Array) -> void: cancel_interaction())
		_web_canvas.addEventListener("touchcancel", _web_cancel, true)


func _exit_tree() -> void:
	if _web_canvas != null:
		_web_canvas.removeEventListener("touchcancel", _web_cancel, true)
		_web_canvas = null
		_web_cancel = null


func _arm_button(button: Button) -> void:
	if not _saving and button.is_visible_in_tree() and not button.disabled:
		_armed_button = button


func _take_button(button: Button) -> bool:
	var accepted := _armed_button == button and not _saving and button.is_visible_in_tree() and not button.disabled
	_armed_button = null
	return accepted


func _run_back_action() -> void:
	if _take_button(_back):
		request_back()


func _run_primary_action() -> void:
	if _take_button(_primary) and _primary_action.is_valid():
		_primary_action.call()


func present(activity: ActivityDefinition, reward: ItemDefinition, session: GameSession) -> void:
	# Standalone activity fixture/compatible host. Capture launch mode once;
	# a stale replay is never reinterpreted as a new completion.
	_episode = null
	_exit_id = activity.activity_id
	_replay = session.snapshot().get("completed_activity_ids", []).has(activity.activity_id)
	_activity = activity
	_reward = reward
	_session = session
	_setup = activity.setup_dialogue
	_resolution = activity.resolution_dialogue
	_title.text = activity.title_key
	_present_visit()


func present_episode(episode: EpisodeDefinition, catalog: ContentCatalog,
		session: GameSession, replay: bool) -> void:
	_episode = episode
	_exit_id = episode.episode_id
	_replay = replay
	_activity = catalog.find_activity(episode.activity_id)
	_reward = catalog.find_item(_activity.reward_item_id) if _activity != null else null
	_session = session
	_setup = catalog.effective_setup_dialogue(episode.episode_id)
	_resolution = catalog.effective_resolution_dialogue(episode.episode_id)
	_title.text = episode.title_key
	_present_visit()


func _present_visit() -> void:
	_earned_item_id = &""
	var scene: Texture2D = MelArt.PARTS.room.texture
	if _activity != null and _activity.activity_id == &"nataliana_lake_creature":
		# Show the upper backdrop without exposing the minigame's hidden targets.
		var crop := AtlasTexture.new()
		crop.atlas = NATALINA_ROOM
		crop.region = Rect2(0, 0, NATALINA_ROOM.get_width(), 95)
		crop.filter_clip = true
		scene = crop
	_dialogue.set_scene_art(scene)
	_result_art.texture = scene
	if (_setup != null and not _setup.is_valid()) or (_resolution != null and not _resolution.is_valid()):
		_show_message(&"SHELL_ACTIVITY_UNAVAILABLE")
	elif _activity != null:
		if _setup != null:
			_show_dialogue(_setup, &"SHELL_ACTIVITY_PLAY", _start)
		else:
			_show_message(_activity.intro_key, &"SHELL_ACTIVITY_PLAY", _start)
	elif _episode != null and _episode.is_dialogue_only() and _setup != null:
		_show_dialogue(_setup, &"DIALOGUE_FINISH", _save_result)
	else:
		_show_message(&"SHELL_ACTIVITY_UNAVAILABLE")


func focus_action() -> void:
	if _dialogue.visible:
		_dialogue.focus_advance()
	else:
		(_primary if _primary.visible else _back).grab_focus()


func _cancel_button_interaction() -> void:
	if is_instance_valid(_armed_button):
		var button := _armed_button
		_armed_button = null
		if not button.disabled:
			button.disabled = true
			button.disabled = false


func cancel_interaction() -> void:
	_cancel_button_interaction()
	if _game != null:
		_game.cancel_interaction()
	_dialogue.cancel_interaction()
	_settle_reward_entrance()


func _cancel_if_hidden() -> void:
	if not is_visible_in_tree():
		cancel_interaction()


func _input(event: InputEvent) -> void:
	if (event is InputEventScreenTouch or event is InputEventMouseButton) and event.canceled:
		cancel_interaction()


func _notification(what: int) -> void:
	if is_node_ready() and (what == NOTIFICATION_APPLICATION_FOCUS_OUT or what == NOTIFICATION_WM_WINDOW_FOCUS_OUT):
		cancel_interaction()


func request_back() -> void:
	if _saving or _session == null:
		return
	if _game != null:
		_game.cancel()
	elif _dialogue.visible:
		_dialogue.cancel()
	else:
		_exit()


func _show_dialogue(sequence: DialogueSequence, action_key: StringName, action: Callable,
		alternative_key: StringName = &"") -> void:
	_host.hide()
	_result_stage.hide()
	_primary_action = Callable()
	_dialogue_action = action
	_dialogue.show()
	if not _dialogue.present(sequence, action_key, alternative_key):
		_show_message(&"SHELL_ACTIVITY_UNAVAILABLE")
	focus_action()


func _finish_dialogue() -> void:
	var action := _dialogue_action
	_clear_dialogue()
	if action.is_valid() and _session != null and not _saving:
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
	if _episode != null:
		# Play is a second explicit action after setup. Revalidate the slots
		# before launching; stale visits must select again.
		_saving = true
		_back.disabled = true
		_show_message(&"SHELL_SAVE_LOADING")
		var allowed := await _session.check_episode_launch(_episode.episode_id, _replay)
		_saving = false
		_back.disabled = false
		if allowed != OK:
			_show_message(&"SHELL_ACTIVITY_NO_SESSION" if _session.snapshot().is_empty() else &"SHELL_SAVE_CHANGED")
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
	_result_stage.hide()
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
	if _saving or _session == null:
		return
	_saving = true
	_back.disabled = true
	_show_message(&"SHELL_ACTIVITY_SAVING")
	var had_reward: bool = _reward != null and _session.snapshot().get("owned_item_ids", []).has(_reward.item_id)
	var result: Error
	if _episode != null:
		result = await _session.complete_episode(_episode.episode_id, _replay)
	else:
		result = await _session.complete_activity(_activity.activity_id, _replay)
	_saving = false
	_back.disabled = false
	match result:
		OK:
			var new_reward: bool = _reward != null and not had_reward \
				and _session.snapshot().get("owned_item_ids", []).has(_reward.item_id)
			if new_reward:
				_earned_item_id = _reward.item_id
			GameAudio.play_cue("keepsake_reward" if new_reward else "activity_complete")
			if _activity != null:
				_show_result(&"SHELL_ACTIVITY_REWARD")
				_message.text = tr("SHELL_ACTIVITY_REWARD") % tr(_reward.name_key)
				_memory.text = _reward.memory_key
				_memory.visible = not _reward.memory_key.is_empty()
				if new_reward:
					_show_keepsake()
			else:
				_show_result(&"SHELL_EPISODE_COMPLETED_MESSAGE")
		ERR_ALREADY_EXISTS:
			_show_result(&"SHELL_ACTIVITY_ALREADY_REWARDED" if _activity != null else &"SHELL_EPISODE_ALREADY_COMPLETED")
		_:
			if _session.snapshot().is_empty():
				_show_message(&"SHELL_ACTIVITY_NO_SESSION")
			elif _replay or result == ERR_INVALID_PARAMETER:
				# A replay invalidated by replacement, or a now-locked new
				# visit, may only exit. No retry can turn replay into completion.
				_show_message(&"SHELL_SAVE_CHANGED")
			else:
				var message := &"SHELL_SAVE_CHANGED" if result == ERR_BUSY else &"SHELL_ACTIVITY_SAVE_FAILED"
				_show_message(message, &"SHELL_ACTIVITY_RETRY", _save_result)
	focus_action()


func _show_result(message: StringName) -> void:
	if _resolution != null:
		_show_message(message, &"SHELL_DIALOGUE_CONTINUE", _show_resolution)
	elif not _earned_item_id.is_empty():
		_show_message(message, &"SHELL_ACTIVITY_DECORATE", _exit.bind(true))
	elif _episode != null and _episode.is_dialogue_only():
		_show_message(message, &"SHELL_EPISODE_RETURN", _exit)
	else:
		_show_message(message)


func _show_resolution() -> void:
	var alternative := &"SHELL_ACTIVITY_DECORATE" if not _earned_item_id.is_empty() else &""
	_show_dialogue(_resolution, &"DIALOGUE_FINISH", _exit, alternative)


func _show_message(message: StringName, action_label: StringName = &"", action: Callable = Callable()) -> void:
	_clear_dialogue()
	_host.hide()
	_settle_reward_entrance()
	_result_stage.show()
	_message.text = message
	_memory.hide()
	_reward_heading.hide()
	_keepsake_frame.hide()
	_keepsake.texture = null
	_primary_action = action
	_primary.text = action_label
	_primary.visible = action.is_valid()
	match action_label:
		&"SHELL_ACTIVITY_DECORATE":
			_primary.icon = HOME_ICON
		&"SHELL_DIALOGUE_CONTINUE", &"SHELL_ACTIVITY_PLAY":
			_primary.icon = CONTINUE_ICON
		_:
			_primary.icon = null
	_layout_result()


func _show_keepsake() -> void:
	_reward_heading.show()
	_keepsake.texture = MelArt.PARTS[_reward.item_id].texture if MelArt.PARTS.has(_reward.item_id) else _reward.texture
	_keepsake_frame.visible = _keepsake.texture != null
	_layout_result()
	if not Motion.is_reduced() and _keepsake_frame.visible:
		_keepsake_frame.modulate.a = 0.0
		_reward_entrance = create_tween()
		_reward_entrance.tween_property(_keepsake_frame, "modulate:a", 1.0, 0.24)


func _layout_result() -> void:
	var extent := _result_stage.size
	_card.custom_minimum_size.x = clampf(extent.x - 24.0, 212.0, 364.0)
	_keepsake_frame.custom_minimum_size.y = 66.0 if extent.y < 295.0 else 128.0
	_result_center.anchor_bottom = 1.0 if _keepsake_frame.visible else 0.0
	_result_center.offset_top = 0.0 if _keepsake_frame.visible else 8.0
	_result_center.offset_bottom = 0.0


func _settle_reward_entrance() -> void:
	if _reward_entrance != null:
		_reward_entrance.kill()
		_reward_entrance = null
	_keepsake_frame.modulate.a = 1.0


func _clear_game() -> void:
	_game.hide()
	_game.queue_free()
	_game = null


func _exit(decorate := false) -> void:
	if _session == null or _saving:
		return
	var visit_id := _exit_id
	var item_id := _earned_item_id if decorate else &""
	_clear_dialogue()
	_episode = null
	_activity = null
	_reward = null
	_earned_item_id = &""
	_session = null
	_setup = null
	_resolution = null
	_exit_id = &""
	_replay = false
	_primary_action = Callable()
	if item_id.is_empty():
		exit_requested.emit(visit_id)
	else:
		decorate_requested.emit(item_id)
