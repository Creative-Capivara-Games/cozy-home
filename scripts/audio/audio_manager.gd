extends Node
## One long-lived manager for the continuous theme and one transient voice.
## No autoplay and no deferred/replayed SFX. The host owns Web gesture trust.

signal state_changed

const Preferences := preload("res://scripts/audio/audio_preferences.gd")
const MUSIC_BUS := "Music"
const SFX_BUS := "SFX"
const CUE_IDS := [
	"select", "pickup", "place", "invalid", "puzzle_snap", "activity_complete", "keepsake_reward",
]
const MUSIC_FRAMES := 3528000
const MIX_RATE := 44100

var _preferences := Preferences.new()
var _values := Preferences.DEFAULTS.duplicate()
var _music: AudioStreamPlayer
var _sfx: AudioStreamPlayer
var _cues: Dictionary = {}
var _configured := false
var _unlocked := false
var _visible := true
var _music_start_count := 0
var _sfx_play_count := 0
var _last_cue := ""
var _music_bus := -1
var _sfx_bus := -1


func configure(theme: AudioStreamWAV, cues: Dictionary) -> bool:
	# Never reinitialize, restart music or replace a playback session on screen
	# transitions. Retain the imported assets and manager instance instead.
	if _configured or not is_inside_tree() or not _valid_theme(theme):
		return false
	if cues.size() != CUE_IDS.size():
		return false
	for id: String in CUE_IDS:
		if not cues.has(id) or not _valid_cue(cues[id]):
			return false
	_music_bus = AudioServer.get_bus_index(MUSIC_BUS)
	_sfx_bus = AudioServer.get_bus_index(SFX_BUS)
	if _music_bus < 0 or _sfx_bus < 0 or _music_bus == _sfx_bus:
		return false
	# Use the stream mixer for the long theme: the pinned Web sample backend
	# restarts AudioBufferSourceNode on its asynchronous ended event rather
	# than using its native loop property. Stream preserves the exact loop.
	# SFX retain the platform-default low-latency Web sample playback.
	# One transient voice bounds concurrent amplitude and avoids pileups.
	_music = AudioStreamPlayer.new()
	_sfx = AudioStreamPlayer.new()
	_music.name = "ContinuousMusic"
	_music.bus = MUSIC_BUS
	_music.stream = theme
	_music.max_polyphony = 1
	_music.playback_type = AudioServer.PLAYBACK_TYPE_STREAM
	_sfx.name = "SingleSfx"
	_sfx.bus = SFX_BUS
	_sfx.max_polyphony = 1
	add_child(_music)
	add_child(_sfx)
	_cues = cues.duplicate()
	_values = _preferences.load_values()
	_apply_preferences()
	_configured = true
	_sync_music()
	state_changed.emit()
	return true


func unlock() -> bool:
	# On Web this entry point must only be invoked by the verified trusted
	# gesture bridge, not by an initialization timer or a synthetic event.
	if not _configured:
		return false
	_unlocked = true
	_sync_music()
	state_changed.emit()
	return true


func require_unlock() -> void:
	# A host that observes browser re-suspension revokes current availability
	# until a real new gesture. It never clears the retained playback position.
	_unlocked = false
	_sync_music()
	_stop_sfx()
	state_changed.emit()


func set_visible(visible: bool) -> void:
	if _visible == visible:
		return
	_visible = visible
	_sync_music()
	if not visible:
		_stop_sfx()
	state_changed.emit()


func set_music_volume(value: float) -> bool:
	return _set_volume("music_volume", value)


func set_sfx_volume(value: float) -> bool:
	return _set_volume("sfx_volume", value)


func set_music_muted(value: bool) -> bool:
	return _set_preference("music_muted", value)


func set_sfx_muted(value: bool) -> bool:
	return _set_preference("sfx_muted", value)


func play_sfx(cue: String) -> bool:
	if not _configured or not _unlocked or not _visible or not _cues.has(cue):
		return false
	if bool(_values["sfx_muted"]) or float(_values["sfx_volume"]) == 0.0:
		return false
	# A second cue while another is active is dropped, not queued and not
	# layered. D2 must choose one appropriate cue for each committed event.
	if _sfx.playing:
		return false
	_sfx.stream = _cues[cue]
	_sfx.play()
	if not _sfx.playing:
		return false
	_sfx_play_count += 1
	_last_cue = cue
	state_changed.emit()
	return true


func snapshot() -> Dictionary:
	return {
		"configured": _configured,
		"unlocked": _unlocked,
		"visible": _visible,
		"music_playing": _configured and _music.playing,
		"music_paused": _configured and _music.stream_paused,
		"music_position": _music.get_playback_position() if _configured and _music.playing else 0.0,
		"music_start_count": _music_start_count,
		"sfx_play_count": _sfx_play_count,
		"last_cue": _last_cue,
		"sfx_playing": _configured and _sfx.playing,
		"music_volume": _values["music_volume"],
		"sfx_volume": _values["sfx_volume"],
		"music_muted": _values["music_muted"],
		"sfx_muted": _values["sfx_muted"],
		"persistence_available": _preferences.persistence_available,
		"persistence_error": _preferences.persistence_error,
	}


func _valid_theme(theme: AudioStreamWAV) -> bool:
	return theme != null and theme.format == AudioStreamWAV.FORMAT_16_BITS \
		and theme.stereo and theme.mix_rate == MIX_RATE and theme.data.size() == MUSIC_FRAMES * 4 \
		and theme.loop_mode == AudioStreamWAV.LOOP_FORWARD and theme.loop_begin == 0 \
		and theme.loop_end == MUSIC_FRAMES


func _valid_cue(cue: Variant) -> bool:
	return cue is AudioStreamWAV and cue.format == AudioStreamWAV.FORMAT_16_BITS \
		and not cue.stereo and cue.mix_rate == MIX_RATE and cue.data.size() > 0 \
		and cue.loop_mode == AudioStreamWAV.LOOP_DISABLED


func _sync_music() -> void:
	if not _configured:
		return
	if not _unlocked or not _visible:
		if _music.playing:
			_music.stream_paused = true
		return
	if _music_start_count == 0:
		_music.play()
		if _music.playing:
			_music_start_count += 1
	else:
		_music.stream_paused = false


func _stop_sfx() -> void:
	if _configured and _sfx.playing:
		_sfx.stop()


func _set_volume(key: String, value: float) -> bool:
	if not is_finite(value) or value < 0.0 or value > 1.0:
		return false
	return _set_preference(key, value)


func _set_preference(key: String, value: Variant) -> bool:
	if not _configured:
		return false
	if _values[key] == value and _preferences.persistence_available:
		return true
	_values[key] = value
	# Apply immediately even if storage is unavailable. The caller can expose
	# the failure; no silent claim that a session-only value is persistent.
	_apply_preferences()
	var persisted := _preferences.save_values(_values)
	state_changed.emit()
	return persisted


func _apply_preferences() -> void:
	_apply_bus(_music_bus, float(_values["music_volume"]), bool(_values["music_muted"]))
	_apply_bus(_sfx_bus, float(_values["sfx_volume"]), bool(_values["sfx_muted"]))
	if bool(_values["sfx_muted"]) or float(_values["sfx_volume"]) == 0.0:
		_stop_sfx()


func _apply_bus(index: int, volume: float, muted: bool) -> void:
	# Avoid -INF in the bus gain. A zero slider is effectively muted without
	# overwriting the independently persisted mute preference.
	AudioServer.set_bus_volume_db(index, linear_to_db(maxf(volume, 0.0001)))
	AudioServer.set_bus_mute(index, muted or volume == 0.0)


func _exit_tree() -> void:
	# Explicitly stop before teardown; the audio server may finish the mix on
	# its next cycle. No change to persisted preferences during shutdown.
	if _configured:
		_music.stop()
		_sfx.stop()
