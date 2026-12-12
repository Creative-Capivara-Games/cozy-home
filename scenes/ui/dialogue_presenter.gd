class_name DialoguePresenter
extends PanelContainer

signal finished
signal cancelled

@onready var _speaker: Label = %Speaker
@onready var _text: Label = %DialogueText
@onready var _portrait: TextureRect = %Portrait
@onready var _scroll: ScrollContainer = %DialogueScroll
@onready var _advance: Button = %Advance

var _sequence: DialogueSequence
var _index := 0
var _final_action_key: StringName
var _advance_armed := false
var _web_canvas: JavaScriptObject
var _web_cancel: JavaScriptObject


func _ready() -> void:
	_advance.button_down.connect(_arm_advance)
	_advance.pressed.connect(_advance_line)
	_advance.focus_exited.connect(cancel_interaction)
	resized.connect(cancel_interaction)
	visibility_changed.connect(cancel_interaction)
	get_viewport().size_changed.connect(cancel_interaction)
	reset()
	if OS.has_feature("web"):
		# The pinned Web template translates DOM touchcancel to a normal release.
		# Disarm before the engine handles that event.
		_web_canvas = JavaScriptBridge.get_interface("document").querySelector("canvas")
		_web_cancel = JavaScriptBridge.create_callback(func(_args: Array) -> void: cancel_interaction())
		_web_canvas.addEventListener("touchcancel", _web_cancel, true)


func _exit_tree() -> void:
	if _web_canvas != null:
		_web_canvas.removeEventListener("touchcancel", _web_cancel, true)
		_web_canvas = null
		_web_cancel = null


func present(sequence: DialogueSequence,
		final_action_key: StringName = &"DIALOGUE_FINISH") -> bool:
	if not is_node_ready():
		return false
	reset()
	if (sequence == null or not sequence.is_valid()
			or String(final_action_key).strip_edges().is_empty()):
		return false
	_sequence = sequence
	_final_action_key = final_action_key
	_show_line()
	_advance.disabled = false
	show()
	focus_advance()
	return true


func is_active() -> bool:
	return _sequence != null


func focus_advance() -> void:
	if is_active() and is_visible_in_tree():
		_advance.grab_focus()


func _show_line() -> void:
	var line: DialogueLine = _sequence.lines[_index]
	_speaker.text = line.speaker_name_key
	_text.text = line.text_key
	_portrait.texture = line.portrait
	_portrait.visible = line.portrait != null
	_scroll.scroll_vertical = 0
	_advance.text = _final_action_key if _index == _sequence.lines.size() - 1 else &"DIALOGUE_NEXT"


func _arm_advance() -> void:
	_advance_armed = is_active() and is_visible_in_tree()


func _advance_line() -> void:
	if not _advance_armed or not is_active() or not is_visible_in_tree():
		return
	_advance_armed = false
	if _index + 1 < _sequence.lines.size():
		_index += 1
		_show_line()
	else:
		_deactivate()
		finished.emit()


func cancel_interaction() -> void:
	var was_armed := _advance_armed
	_advance_armed = false
	if was_armed and is_node_ready() and not _advance.disabled:
		# Clear BaseButton's pending press as well as the dialogue guard.
		# Releasing the old press after resize/focus loss must not advance.
		_advance.disabled = true
		_advance.disabled = false


func _input(event: InputEvent) -> void:
	if is_active() and (event is InputEventScreenTouch or event is InputEventMouseButton):
		if event.canceled:
			cancel_interaction()


func _notification(what: int) -> void:
	if what == NOTIFICATION_APPLICATION_FOCUS_OUT or what == NOTIFICATION_WM_WINDOW_FOCUS_OUT:
		cancel_interaction()


func cancel() -> void:
	if not is_active():
		return
	_deactivate()
	cancelled.emit()


func _deactivate() -> void:
	_sequence = null
	_advance_armed = false
	if is_node_ready():
		_advance.disabled = true


func reset() -> void:
	_deactivate()
	_index = 0
	_final_action_key = &""
	if is_node_ready():
		_speaker.text = ""
		_text.text = ""
		_portrait.texture = null
		_portrait.hide()
		_scroll.scroll_vertical = 0
	hide()
