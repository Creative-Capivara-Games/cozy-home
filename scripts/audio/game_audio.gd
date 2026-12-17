class_name GameAudio
extends "res://scripts/audio/audio_manager.gd"

const BUS_LAYOUT := preload("res://default_bus_layout.tres")
const WEB_LIFECYCLE := "res://scripts/audio/web_audio_lifecycle.js"

var _bridge: JavaScriptObject
var _lifecycle_callback: JavaScriptObject


static func active() -> GameAudio:
	var tree := Engine.get_main_loop() as SceneTree
	return tree.root.get_node_or_null("AudioManager") as GameAudio if tree != null else null


static func play_cue(cue: String) -> void:
	var manager := active()
	if manager != null:
		manager.play_sfx(cue)


func _ready() -> void:
	if AudioServer.get_bus_index(MUSIC_BUS) < 0 or AudioServer.get_bus_index(SFX_BUS) < 0:
		AudioServer.set_bus_layout(BUS_LAYOUT)
	var theme := preload("res://assets/audio/music/CozyHome_Tema_Principal.wav")
	var cues := {
		"select": preload("res://assets/audio/sfx/01_select.wav"),
		"pickup": preload("res://assets/audio/sfx/02_pickup.wav"),
		"place": preload("res://assets/audio/sfx/03_place.wav"),
		"invalid": preload("res://assets/audio/sfx/04_invalid.wav"),
		"puzzle_snap": preload("res://assets/audio/sfx/05_puzzle_snap.wav"),
		"activity_complete": preload("res://assets/audio/sfx/06_activity_complete.wav"),
		"keepsake_reward": preload("res://assets/audio/sfx/07_keepsake_reward.wav"),
	}
	if not configure(theme, cues):
		push_warning("Audio configuration unavailable")
		return
	if not OS.has_feature("web"):
		if DisplayServer.get_name() != "headless":
			unlock()
		return
	if not FileAccess.file_exists(WEB_LIFECYCLE):
		push_warning("Web audio lifecycle unavailable")
		return
	JavaScriptBridge.eval("globalThis.cozyHomeAudioLifecycle = " + FileAccess.get_file_as_string(WEB_LIFECYCLE), true)
	_bridge = JavaScriptBridge.get_interface("cozyHomeAudioLifecycle")
	JavaScriptBridge.eval("delete globalThis.cozyHomeAudioLifecycle", true)
	_lifecycle_callback = JavaScriptBridge.create_callback(_on_lifecycle)
	_bridge.attach(_lifecycle_callback)


func _on_lifecycle(args: Array) -> void:
	if args.size() != 2:
		return
	if args[0] == "visibility":
		var shown := bool(args[1])
		set_visible(shown)
		if not shown:
			require_unlock()
	elif args[0] == "gesture" and not _unlocked:
		unlock()


func _exit_tree() -> void:
	if _configured:
		_music.stop()
		_stop_sfx()
	if _bridge != null:
		_bridge.detach()
