extends Control

signal viewport_changing

const WEB_BRIDGE := "res://scripts/services/web_viewport.js"
const WEB_BINDING := "globalThis.cozyHomeViewportBridge"

@onready var _fullscreen: Button = %Fullscreen
@onready var _actions: BoxContainer = %Actions
@onready var _feedback: Label = %FullscreenFeedback
@onready var _music_volume: HSlider = %MusicVolume
@onready var _sfx_volume: HSlider = %EffectsVolume
@onready var _music_value: Label = %MusicValue
@onready var _sfx_value: Label = %EffectsValue
@onready var _music_mute: CheckButton = %MusicMute
@onready var _sfx_mute: CheckButton = %EffectsMute
@onready var _audio_feedback: Label = %AudioFeedback

var _audio: GameAudio
var _bridge: JavaScriptObject
var _bridge_callback: JavaScriptObject


func _ready() -> void:
	_fullscreen.pressed.connect(_toggle_fullscreen)
	_music_volume.accessibility_name = tr("SHELL_AUDIO_MUSIC")
	_sfx_volume.accessibility_name = tr("SHELL_AUDIO_EFFECTS")
	_music_mute.accessibility_name = tr("SHELL_AUDIO_MUTE_MUSIC")
	_sfx_mute.accessibility_name = tr("SHELL_AUDIO_MUTE_EFFECTS")
	resized.connect(_layout_actions)
	_layout_actions()
	_audio = GameAudio.active()
	if _audio != null:
		_music_volume.value_changed.connect(_audio.set_music_volume)
		_sfx_volume.value_changed.connect(_audio.set_sfx_volume)
		_music_mute.toggled.connect(_audio.set_music_muted)
		_sfx_mute.toggled.connect(_audio.set_sfx_muted)
		_audio.state_changed.connect(_sync_audio)
	_sync_audio()
	if OS.has_feature("web"):
		_sync_fullscreen(false, false, false)
		if FileAccess.file_exists(WEB_BRIDGE):
			JavaScriptBridge.eval(WEB_BINDING + " = " + FileAccess.get_file_as_string(WEB_BRIDGE), true)
			_bridge = JavaScriptBridge.get_interface("cozyHomeViewportBridge")
			JavaScriptBridge.eval("delete " + WEB_BINDING, true)
			_bridge_callback = JavaScriptBridge.create_callback(_on_browser_state)
			_bridge.attach(_bridge_callback)
	else:
		get_window().size_changed.connect(_sync_native)
		_sync_native()


func _exit_tree() -> void:
	if _bridge != null:
		_bridge.detach()


func _toggle_fullscreen() -> void:
	if _bridge != null:
		_bridge.toggle()
	elif not _fullscreen.disabled and not OS.has_feature("web"):
		viewport_changing.emit()
		get_window().mode = Window.MODE_WINDOWED if _native_fullscreen() else Window.MODE_FULLSCREEN
		_sync_native()


func _native_fullscreen() -> bool:
	return get_window().mode in [Window.MODE_FULLSCREEN, Window.MODE_EXCLUSIVE_FULLSCREEN]


func _sync_native() -> void:
	_sync_fullscreen(DisplayServer.get_name() != "headless", _native_fullscreen(), false)


func _on_browser_state(args: Array) -> void:
	_sync_fullscreen(args[0], args[1], args[2])
	if args[3]:
		viewport_changing.emit()


func _sync_fullscreen(supported: bool, fullscreen: bool, failed: bool) -> void:
	_fullscreen.text = "SHELL_FULLSCREEN_EXIT" if fullscreen else "SHELL_FULLSCREEN_ENTER"
	_fullscreen.disabled = not supported
	_fullscreen.mouse_default_cursor_shape = CURSOR_POINTING_HAND if supported else CURSOR_ARROW
	_feedback.text = "SHELL_FULLSCREEN_REJECTED" if failed else "SHELL_FULLSCREEN_UNAVAILABLE"
	_feedback.visible = failed or not supported


func _layout_actions() -> void:
	_actions.vertical = size.x <= size.y


func _sync_audio() -> void:
	if _audio == null:
		_set_audio_controls_available(false)
		_audio_feedback.text = "SHELL_AUDIO_UNAVAILABLE"
		_audio_feedback.show()
		return
	var state := _audio.snapshot()
	var configured: bool = state["configured"]
	_set_audio_controls_available(configured)
	_music_volume.set_value_no_signal(state["music_volume"])
	_sfx_volume.set_value_no_signal(state["sfx_volume"])
	_music_value.text = "%d%%" % roundi(_music_volume.value * 100.0)
	_sfx_value.text = "%d%%" % roundi(_sfx_volume.value * 100.0)
	_music_mute.set_pressed_no_signal(state["music_muted"])
	_sfx_mute.set_pressed_no_signal(state["sfx_muted"])
	_audio_feedback.text = "SHELL_AUDIO_PREFERENCES_UNAVAILABLE" if configured else "SHELL_AUDIO_UNAVAILABLE"
	_audio_feedback.visible = not configured or not state["persistence_available"]


func _set_audio_controls_available(available: bool) -> void:
	_music_volume.editable = available
	_sfx_volume.editable = available
	_music_mute.disabled = not available
	_sfx_mute.disabled = not available
	_music_value.visible = available
	_sfx_value.visible = available
	var cursor := CURSOR_POINTING_HAND if available else CURSOR_ARROW
	_music_mute.mouse_default_cursor_shape = cursor
	_sfx_mute.mouse_default_cursor_shape = cursor
