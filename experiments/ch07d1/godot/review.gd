extends Node
## Test-only host, never part of the production project. The lifecycle bridge
## is independent of screen scenes, just as the AudioManager autoload is.

var _lifecycle: JavaScriptObject
var _lifecycle_callback: JavaScriptObject
var _command_callback: JavaScriptObject
var _window: JavaScriptObject

func _ready() -> void:
	var theme := load("res://music/CozyHome_Tema_Principal.wav") as AudioStreamWAV
	var cues := {
		"select": load("res://sfx/01_select.wav"),
		"pickup": load("res://sfx/02_pickup.wav"),
		"place": load("res://sfx/03_place.wav"),
		"invalid": load("res://sfx/04_invalid.wav"),
		"puzzle_snap": load("res://sfx/05_puzzle_snap.wav"),
		"activity_complete": load("res://sfx/06_activity_complete.wav"),
		"keepsake_reward": load("res://sfx/07_keepsake_reward.wav"),
	}
	if not AudioManager.configure(theme, cues):
		push_error("Isolated audio configuration rejected")
		return
	if OS.has_feature("web"):
		_window = JavaScriptBridge.get_interface("window")
		JavaScriptBridge.eval("globalThis.ch07AudioLifecycle = " + FileAccess.get_file_as_string("res://web_audio_lifecycle.js"), true)
		_lifecycle = JavaScriptBridge.get_interface("ch07AudioLifecycle")
		JavaScriptBridge.eval("delete globalThis.ch07AudioLifecycle", true)
		_lifecycle_callback = JavaScriptBridge.create_callback(_on_lifecycle)
		_command_callback = JavaScriptBridge.create_callback(_on_command)
		_window.ch07ReviewCommand = _command_callback
		_lifecycle.attach(_lifecycle_callback)
		_publish("ready", true)

func _on_lifecycle(args: Array) -> void:
	if args.size() != 2:
		return
	if args[0] == "visibility":
		var is_visible := bool(args[1])
		AudioManager.set_visible(is_visible)
		# The browser can suspend its audio context while hidden; Godot has no
		# public Web AudioContext-state hook here. Conservatively require a new
		# trusted foreground gesture; retain the same paused song and never
		# enqueue effects while audio availability is uncertain.
		if not is_visible:
			AudioManager.require_unlock()
	elif args[0] == "gesture":
		AudioManager.unlock()

func _on_command(args: Array) -> void:
	if args.is_empty():
		return
	var command := str(args[0])
	var accepted := true
	match command:
		"snapshot":
			pass
		"music_volume":
			accepted = AudioManager.set_music_volume(float(args[1]))
		"sfx_volume":
			accepted = AudioManager.set_sfx_volume(float(args[1]))
		"music_mute":
			accepted = AudioManager.set_music_muted(bool(args[1]))
		"sfx_mute":
			accepted = AudioManager.set_sfx_muted(bool(args[1]))
		"cue":
			accepted = AudioManager.play_sfx(str(args[1]))
		"transition":
			accepted = get_tree().change_scene_to_file("res://other.tscn") == OK
		"seek_near_seam":
			# Test-only seek avoids waiting 80 seconds to inspect actual loop wrap.
			# No normal manager action ever seeks/restarts the theme.
			var music := AudioManager.get_node("ContinuousMusic") as AudioStreamPlayer
			music.seek(79.25)
		_:
			accepted = false
	_publish(command, accepted)

func _publish(command: String, accepted: bool) -> void:
	var state: Dictionary = AudioManager.snapshot()
	var scene := get_tree().current_scene
	state["scene"] = scene.name if scene != null else ""
	state["command"] = command
	state["accepted"] = accepted
	_window.ch07ReviewState = JSON.stringify(state)

func _exit_tree() -> void:
	if _lifecycle != null:
		_lifecycle.detach()
