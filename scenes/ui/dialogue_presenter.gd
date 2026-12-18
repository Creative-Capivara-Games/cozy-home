class_name DialoguePresenter
extends Control

signal finished
signal alternative_finished
signal cancelled

const Motion := preload("res://scenes/ui/ui_motion.gd")
const CONTINUE_ICON := preload("res://assets/ui/icons/arrow-right.svg")
const REVEAL_KEY := &"DIALOGUE_REVEAL"
const EDGE := 12.0

@onready var _speaker: Label = %Speaker
@onready var _text: Label = %DialogueText
@onready var _portrait: TextureRect = %Portrait
@onready var _scene_art: TextureRect = %SceneArt
@onready var _speech: PanelContainer = %Speech
@onready var _scroll: ScrollContainer = %DialogueScroll
@onready var _advance: Button = %Advance
@onready var _alternative: Button = %Alternative

var _sequence: DialogueSequence
var _index := 0
var _final_action_key: StringName
var _alternative_action_key: StringName
var _armed_action: Button
var _armed_during_reveal := false
var _web_canvas: JavaScriptObject
var _web_cancel: JavaScriptObject
var _reveal: Tween
var _speech_entrance: Tween
var _portrait_entrance: Tween
var _revealing := false


func _ready() -> void:
	_advance.button_down.connect(_arm_action.bind(_advance))
	_advance.pressed.connect(_advance_line)
	_advance.focus_exited.connect(_disarm_action)
	_alternative.button_down.connect(_arm_action.bind(_alternative))
	_alternative.pressed.connect(_finish_alternative)
	_alternative.focus_exited.connect(_disarm_action)
	resized.connect(_on_resized)
	visibility_changed.connect(_settle_if_hidden)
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
		final_action_key: StringName = &"DIALOGUE_FINISH",
		alternative_action_key: StringName = &"") -> bool:
	if not is_node_ready():
		return false
	reset()
	if (sequence == null or not sequence.is_valid()
			or String(final_action_key).strip_edges().is_empty()):
		return false
	_sequence = sequence
	_final_action_key = final_action_key
	_alternative_action_key = alternative_action_key
	show()
	_show_line()
	if not Motion.is_reduced():
		_speech.modulate.a = 0.0
		_speech_entrance = create_tween()
		_speech_entrance.tween_property(_speech, "modulate:a", 1.0, 0.16)
	focus_advance()
	return true


func set_scene_art(texture: Texture2D) -> void:
	_scene_art.texture = texture


func is_active() -> bool:
	return _sequence != null


func focus_advance() -> void:
	if is_active() and is_visible_in_tree():
		(_alternative if _alternative.visible else _advance).grab_focus()


func _show_line() -> void:
	var line: DialogueLine = _sequence.lines[_index]
	var portrait_changed := _portrait.texture != line.portrait
	_speaker.text = line.speaker_name_key
	_text.text = line.text_key
	_portrait.texture = line.portrait
	_portrait.visible = line.portrait != null
	_scroll.scroll_vertical = 0
	_text.visible_characters_behavior = TextServer.VC_CHARS_AFTER_SHAPING
	var reduce_motion := Motion.is_reduced()
	var character_count := tr(line.text_key).length()
	_revealing = not reduce_motion and character_count > 1
	_update_actions()
	_layout_speech()
	if _revealing:
		_text.visible_characters = 0
		_reveal = create_tween()
		_reveal.tween_property(_text, "visible_characters", character_count, minf(1.2, character_count / 40.0))
		_reveal.finished.connect(_finish_reveal)
	else:
		_text.visible_characters = -1
	if portrait_changed:
		if _portrait_entrance != null:
			_portrait_entrance.kill()
		_portrait.modulate.a = 1.0
		if _portrait.visible and not reduce_motion:
			_portrait.modulate.a = 0.0
			_portrait_entrance = create_tween()
			_portrait_entrance.tween_property(_portrait, "modulate:a", 1.0, 0.14)


func _update_actions() -> void:
	var final_line := _index == _sequence.lines.size() - 1
	var alternative_available := final_line and not _alternative_action_key.is_empty()
	_advance.text = _final_action_key if final_line else &"DIALOGUE_NEXT"
	if _revealing and not alternative_available:
		_advance.text = REVEAL_KEY
	_advance.theme_type_variation = &"" if alternative_available else &"PrimaryButton"
	_advance.icon = CONTINUE_ICON if not final_line else null
	_advance.disabled = alternative_available and _revealing
	_advance.self_modulate.a = 0.0 if _advance.disabled else 1.0
	_alternative.text = REVEAL_KEY if _revealing else _alternative_action_key
	_alternative.visible = alternative_available
	_alternative.disabled = not alternative_available
	if alternative_available:
		var font := _alternative.get_theme_font("font")
		var font_size := _alternative.get_theme_font_size("font_size")
		var final_width := font.get_string_size(tr(_alternative_action_key), HORIZONTAL_ALIGNMENT_LEFT, -1, font_size).x
		var reveal_width := font.get_string_size(tr(REVEAL_KEY), HORIZONTAL_ALIGNMENT_LEFT, -1, font_size).x
		var icon_width := _alternative.get_theme_constant("icon_max_width")
		var gap := _alternative.get_theme_constant("h_separation")
		var margins := _alternative.get_theme_stylebox("normal").get_minimum_size().x
		_alternative.custom_minimum_size.x = ceilf(maxf(final_width, reveal_width)) + icon_width + gap + margins


func _layout_speech() -> void:
	if not is_node_ready() or not is_active() or size.x <= 2.0 * EDGE:
		return
	var landscape := size.x > size.y * 1.14
	var side_by_side := landscape and _portrait.visible
	var available_width := size.x - 2.0 * EDGE
	var panel_width := minf(available_width, 465.0)
	if side_by_side:
		panel_width = minf(panel_width, maxf(294.0, available_width * 0.6))

	# Shape the localized line at the eventual label width before starting the
	# reveal. Long lines use a bounded scroll area without moving the actions.
	var paragraph := TextParagraph.new()
	paragraph.width = maxf(1.0, panel_width - 2.0 * EDGE - 10.0)
	paragraph.break_flags = TextServer.BREAK_MANDATORY | TextServer.BREAK_WORD_BOUND | TextServer.BREAK_GRAPHEME_BOUND
	paragraph.add_string(tr(_text.text), _text.get_theme_font("font"), _text.get_theme_font_size("font_size"))
	var body_height := clampf(ceilf(paragraph.get_size().y) + 7.0, 42.0, maxf(42.0, minf(116.0, size.y * 0.29)))
	_scroll.custom_minimum_size.y = body_height
	var margins := _speech.get_theme_stylebox("panel").get_minimum_size().y
	var heading_height := _speaker.get_combined_minimum_size().y
	var height := body_height + margins + heading_height + _advance.custom_minimum_size.y + 14.0
	var left := size.x - EDGE - panel_width if side_by_side else (size.x - panel_width) * 0.5
	_speech.offset_left = left
	_speech.offset_right = left + panel_width
	_speech.offset_top = -height - EDGE
	if side_by_side:
		_portrait.size = Vector2(maxf(0.0, left - 2.0 * EDGE), size.y - EDGE)
		_portrait.position = Vector2(EDGE, 0)
	else:
		var speech_top := maxf(0.0, size.y - height - EDGE)
		var portrait_size := minf(190.0, speech_top)
		_portrait.size = Vector2(portrait_size, portrait_size)
		_portrait.position = Vector2(left + 8.0, speech_top - portrait_size)


func _on_resized() -> void:
	if is_instance_valid(_armed_action):
		cancel_interaction()
	_layout_speech()


func _finish_reveal() -> void:
	if not _revealing:
		return
	_revealing = false
	if _reveal != null:
		_reveal.kill()
		_reveal = null
	_text.visible_characters = -1
	if is_active():
		_update_actions()


func _settle_if_hidden() -> void:
	if not is_visible_in_tree():
		cancel_interaction()


func _settle_motion() -> void:
	_finish_reveal()
	if _speech_entrance != null:
		_speech_entrance.kill()
		_speech_entrance = null
	if _portrait_entrance != null:
		_portrait_entrance.kill()
		_portrait_entrance = null
	if is_node_ready():
		_speech.modulate.a = 1.0
		_portrait.modulate.a = 1.0


func _arm_action(button: Button) -> void:
	if is_active() and button.is_visible_in_tree() and not button.disabled:
		_armed_action = button
		_armed_during_reveal = _revealing


func _take_action(button: Button) -> bool:
	var accepted := _armed_action == button and is_active() \
			and button.is_visible_in_tree() and not button.disabled
	_armed_action = null
	return accepted


func _advance_line() -> void:
	if not _take_action(_advance):
		return
	if _armed_during_reveal or _revealing:
		_finish_reveal()
		return
	if _index + 1 < _sequence.lines.size():
		_index += 1
		_show_line()
		focus_advance()
	else:
		_deactivate()
		finished.emit()


func _finish_alternative() -> void:
	if _take_action(_alternative):
		if _armed_during_reveal or _revealing:
			_finish_reveal()
			return
		_deactivate()
		alternative_finished.emit()


func cancel_interaction() -> void:
	_disarm_action()
	_settle_motion()


func _disarm_action() -> void:
	var button := _armed_action
	_armed_action = null
	if is_instance_valid(button) and not button.disabled:
		# Clear BaseButton's pending press as well as the dialogue guard.
		# Releasing the old press after resize/focus loss must not advance.
		button.disabled = true
		button.disabled = false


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
	_armed_action = null
	_settle_motion()
	if is_node_ready():
		_advance.disabled = true
		_alternative.disabled = true


func reset() -> void:
	_deactivate()
	_index = 0
	_final_action_key = &""
	_alternative_action_key = &""
	if is_node_ready():
		_speaker.text = ""
		_text.text = ""
		_portrait.texture = null
		_portrait.hide()
		_scroll.scroll_vertical = 0
		_alternative.hide()
	hide()
