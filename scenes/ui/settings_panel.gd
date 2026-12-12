extends Control

signal viewport_changing

const WEB_BRIDGE := "res://scripts/services/web_viewport.js"
const WEB_BINDING := "globalThis.cozyHomeViewportBridge"

@onready var _fullscreen: Button = %Fullscreen
@onready var _feedback: Label = %FullscreenFeedback

var _bridge: JavaScriptObject
var _bridge_callback: JavaScriptObject


func _ready() -> void:
	_fullscreen.pressed.connect(_toggle_fullscreen)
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
