extends SceneTree
## Run only in a fresh, disposable native profile against imported review WAVs.
## The native headless driver exercises resource/playback state, not audible output.

const Manager := preload("res://audio_manager.gd")
const PREF_PATH := "user://audio_preferences.cfg"
const SENTINEL := "user://save.json"
const THEME := "res://music/CozyHome_Tema_Principal.wav"
const CUES := {
	"select": "res://sfx/01_select.wav",
	"pickup": "res://sfx/02_pickup.wav",
	"place": "res://sfx/03_place.wav",
	"invalid": "res://sfx/04_invalid.wav",
	"puzzle_snap": "res://sfx/05_puzzle_snap.wav",
	"activity_complete": "res://sfx/06_activity_complete.wav",
	"keepsake_reward": "res://sfx/07_keepsake_reward.wav",
}
var _results: Array[Dictionary] = []
var _theme: AudioStreamWAV
var _cues := {}


func _initialize() -> void:
	# SceneTree root is ready on the deferred call.
	_run.call_deferred()


func _check(condition: bool, description: String) -> void:
	_results.append({"check": description, "passed": condition})
	print(("PASS: " if condition else "FAIL: ") + description)


func _until(predicate: Callable, timeout_ms := 2500) -> bool:
	var deadline := Time.get_ticks_msec() + timeout_ms
	while Time.get_ticks_msec() < deadline:
		if predicate.call():
			return true
		await process_frame
	return predicate.call()


func _mix_clock() -> float:
	return float(Time.get_ticks_usec()) / 1000000.0 - AudioServer.get_time_since_last_mix()


func _new_manager() -> Node:
	var manager := Manager.new()
	root.add_child(manager)
	return manager


func _run() -> void:
	var prefs_absolute := ProjectSettings.globalize_path(PREF_PATH)
	if FileAccess.file_exists(PREF_PATH) or DirAccess.dir_exists_absolute(prefs_absolute) or FileAccess.file_exists(SENTINEL):
		push_error("Run only in a fresh disposable GODOT user-data profile")
		quit(2)
		return
	var sentinel := FileAccess.open(SENTINEL, FileAccess.WRITE)
	sentinel.store_string("unrelated fixture: must remain unchanged")
	sentinel.close()
	var sentinel_hash := FileAccess.get_sha256(SENTINEL)

	_theme = load(THEME) as AudioStreamWAV
	for id: String in CUES:
		_cues[id] = load(CUES[id]) as AudioStreamWAV
	_check(_theme != null and _theme.format == AudioStreamWAV.FORMAT_16_BITS
		and _theme.stereo and _theme.mix_rate == 44100 and _theme.loop_mode == AudioStreamWAV.LOOP_FORWARD
		and _theme.loop_begin == 0 and _theme.loop_end == 3528000
		and is_equal_approx(_theme.get_length(), 80.0), "Theme imported as 80s lossless PCM with full forward loop")
	_check(_theme.data == FileAccess.get_file_as_bytes(THEME).slice(44), "Theme imported PCM matches source data byte-for-byte")
	for id: String in CUES:
		var cue: AudioStreamWAV = _cues[id]
		_check(cue != null and cue.format == AudioStreamWAV.FORMAT_16_BITS
			and not cue.stereo and cue.mix_rate == 44100 and cue.loop_mode == AudioStreamWAV.LOOP_DISABLED
			and cue.data == FileAccess.get_file_as_bytes(CUES[id]).slice(44), id + " imported as exact mono PCM with loop disabled")

	var manager: Node = _new_manager()
	_check(not manager.configure(null, _cues), "Reject missing theme")
	_check(not manager.configure(_theme, {}), "Reject missing cues")
	_check(manager.configure(_theme, _cues), "Configure one long-lived manager")
	var music: AudioStreamPlayer = manager.get_node("ContinuousMusic")
	var sfx: AudioStreamPlayer = manager.get_node("SingleSfx")
	var music_bus := AudioServer.get_bus_index("Music")
	var sfx_bus := AudioServer.get_bus_index("SFX")
	_check(music.bus == "Music" and sfx.bus == "SFX"
		and AudioServer.get_bus_send(music_bus) == "Master" and AudioServer.get_bus_send(sfx_bus) == "Master",
		"Music and SFX use separate buses routed to Master")
	_check(manager.snapshot().music_volume == 0.5 and manager.snapshot().sfx_volume == 0.7
		and is_equal_approx(db_to_linear(AudioServer.get_bus_volume_db(music_bus)), 0.5)
		and is_equal_approx(db_to_linear(AudioServer.get_bus_volume_db(sfx_bus)), 0.7),
		"Fresh defaults are 50% Music and 70% SFX")
	_check(not manager.snapshot().unlocked and not music.playing and not manager.play_sfx("select")
		and not FileAccess.file_exists(PREF_PATH), "No autoplay, queued cue or preference write before unlock")
	manager.set_visible(false)
	_check(manager.unlock() and not music.playing, "Unlock while hidden does not play music")
	manager.set_visible(true)
	_check(music.playing and manager.snapshot().music_start_count == 1, "First visible unlock starts music once")
	_check(await _until(func() -> bool: return music.get_playback_position() > 0.08), "Native playback position advances")
	var before := music.get_playback_position()
	# Replace a screen node while retaining the global manager.
	var screen := Node.new()
	root.add_child(screen)
	screen.free()
	var next_screen := Node.new()
	root.add_child(next_screen)
	_check(await _until(func() -> bool: return music.get_playback_position() > before + 0.06)
		and manager.snapshot().music_start_count == 1, "Music continues across screen destruction/replacement")
	_check(not manager.configure(_theme, _cues) and manager.unlock()
		and manager.snapshot().music_start_count == 1, "Duplicate configure/unlock cannot restart the theme")
	next_screen.free()

	_check(not manager.play_sfx("unknown"), "Reject unknown cue")
	_check(manager.play_sfx("keepsake_reward") and sfx.playing, "Known cue plays after unlock")
	_check(not manager.play_sfx("select") and manager.snapshot().sfx_play_count == 1, "One SFX voice; overlapping cue is dropped")
	manager.set_visible(false)
	_check(music.stream_paused and not sfx.playing and not manager.play_sfx("select"),
		"Hide pauses music, cancels cue and rejects new cues")
	var paused := music.get_playback_position()
	await process_frame
	_check(absf(music.get_playback_position() - paused) < 0.06, "Paused music retains native playhead")
	manager.set_visible(true)
	_check(not music.stream_paused and not sfx.playing
		and manager.snapshot().music_start_count == 1 and manager.snapshot().sfx_play_count == 1,
		"Foreground resumes music without restart or queued cues")
	_check(await _until(func() -> bool: return music.get_playback_position() > paused + 0.06),
		"Native playhead continues after foreground")
	manager.require_unlock()
	_check(not manager.snapshot().unlocked and music.stream_paused and not manager.play_sfx("select"),
		"Audio context suspension revokes availability")
	manager.set_visible(false)
	manager.set_visible(true)
	_check(music.stream_paused, "Foreground without a fresh unlock stays paused")
	_check(manager.unlock() and not music.stream_paused and manager.snapshot().music_start_count == 1,
		"Fresh unlock resumes the retained music instance")

	_check(manager.set_music_volume(0.25) and manager.set_sfx_volume(0.4)
		and is_equal_approx(db_to_linear(AudioServer.get_bus_volume_db(music_bus)), 0.25)
		and is_equal_approx(db_to_linear(AudioServer.get_bus_volume_db(sfx_bus)), 0.4), "Volume controls affect independent buses")
	_check(manager.set_music_muted(true) and AudioServer.is_bus_mute(music_bus)
		and not AudioServer.is_bus_mute(sfx_bus) and music.playing and not music.stream_paused,
		"Music mute leaves SFX and continuous playhead unchanged")
	_check(manager.play_sfx("activity_complete"), "SFX can play while music muted")
	_check(manager.set_sfx_muted(true) and not sfx.playing and AudioServer.is_bus_mute(sfx_bus)
		and manager.snapshot().sfx_volume == 0.4 and not manager.play_sfx("select"),
		"SFX mute stops current cue and does not overwrite level")
	_check(manager.set_sfx_volume(0.0) and manager.set_sfx_muted(false) and AudioServer.is_bus_mute(sfx_bus)
		and not manager.snapshot().sfx_muted and not manager.play_sfx("select"),
		"Zero slider effectively mutes without overwriting independent mute flag")
	_check(manager.set_sfx_volume(0.4) and not AudioServer.is_bus_mute(sfx_bus)
		and not sfx.playing, "Raising SFX volume does not replay suppressed cues")
	var saved_hash := FileAccess.get_sha256(PREF_PATH)
	_check(not manager.set_music_volume(-0.1) and not manager.set_sfx_volume(1.1)
		and not manager.set_music_volume(NAN) and FileAccess.get_sha256(PREF_PATH) == saved_hash,
		"Invalid levels rejected without storage changes")
	_check(manager.set_music_muted(false), "Unmute restores independent Music level")
	# Focused native loop check near the exact end. This direct seek is test-only.
	music.seek(79.8)
	_check(await _until(func() -> bool: return music.get_playback_position() > 79.75),
		"Engine seeks to the final part of the 80s theme")
	_check(await _until(func() -> bool: return music.get_playback_position() < 1.0 and music.playing),
		"Engine wraps the loop and stays playing")
	_check(manager.snapshot().music_start_count == 1, "Theme loop does not issue another play/start")
	music.stop()
	# AudioServer removes stopped playback instances asynchronously. Observe
	# two new mixer cycles instead of quitting while the playback is retained.
	var stopped_at := _mix_clock()
	_check(await _until(func() -> bool: return _mix_clock() > stopped_at + 0.05),
		"Native mixer drains stopped playback before manager teardown")
	manager.free()
	await process_frame

	saved_hash = FileAccess.get_sha256(PREF_PATH)
	manager = _new_manager()
	_check(manager.configure(_theme, _cues) and manager.snapshot().music_volume == 0.25
		and manager.snapshot().sfx_volume == 0.4 and not manager.snapshot().music_muted
		and not manager.snapshot().sfx_muted and not manager.snapshot().music_playing,
		"New native instance restores preferences but does not autoplay")
	_check(FileAccess.get_sha256(PREF_PATH) == saved_hash, "Read-only preference load does not rewrite file")
	manager.free()
	await process_frame

	# An invalid typed value is a rejected preference record, not a save migration.
	var invalid := ConfigFile.new()
	invalid.set_value("audio", "version", 1)
	invalid.set_value("audio", "music_volume", "not-a-number")
	invalid.save(PREF_PATH)
	var invalid_hash := FileAccess.get_sha256(PREF_PATH)
	manager = _new_manager()
	_check(manager.configure(_theme, _cues) and manager.snapshot().music_volume == 0.5
		and not manager.snapshot().persistence_available and manager.snapshot().persistence_error == "invalid_preferences",
		"Malformed preference record falls back to defaults and exposes error")
	_check(FileAccess.get_sha256(PREF_PATH) == invalid_hash, "Malformed record remains untouched on load")
	_check(manager.set_sfx_volume(0.6) and manager.snapshot().persistence_available
		and FileAccess.get_sha256(PREF_PATH) != invalid_hash, "Explicit preference change can repair malformed record")

	# A directory at the preference filename deterministically denies file writes.
	DirAccess.remove_absolute(prefs_absolute)
	DirAccess.make_dir_absolute(prefs_absolute)
	_check(not manager.set_music_volume(0.3) and manager.snapshot().music_volume == 0.3
		and not manager.snapshot().persistence_available and manager.snapshot().persistence_error == "write_failed",
		"Storage denial preserves in-memory control, reports nonpersistent preference")
	DirAccess.remove_absolute(prefs_absolute)
	_check(manager.set_music_volume(0.3) and manager.snapshot().persistence_available,
		"Explicit retry of the same preference persists after storage recovers")
	_check(FileAccess.get_sha256(SENTINEL) == sentinel_hash, "Unrelated fixture is untouched")
	manager.free()
	var failures := _results.filter(func(result: Dictionary) -> bool: return not result.passed)
	var report := {"engine": Engine.get_version_info().string,
		"audio_driver": AudioServer.get_driver_name(), "passed": _results.size() - failures.size(),
		"failed": failures.size(), "checks": _results}
	print("CH07D1_NATIVE_REPORT " + JSON.stringify(report))
	var args := OS.get_cmdline_user_args()
	if not args.is_empty():
		if args.size() != 1 or not args[0].is_absolute_path() or not args[0].ends_with(".json"):
			push_error("Expected an absolute JSON report path")
			quit(2)
			return
		var output := FileAccess.open(args[0], FileAccess.WRITE)
		if output == null:
			push_error("Cannot write native validation result")
			quit(2)
			return
		output.store_string(JSON.stringify(report, "  ") + "\n")
		output.close()
	quit(0 if failures.is_empty() else 1)
