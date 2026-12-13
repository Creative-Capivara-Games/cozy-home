extends SceneTree

var failures := 0

func _initialize() -> void:
	call_deferred("_verify")

func _check(ok: bool, message: String) -> void:
	if not ok:
		failures += 1
		push_error(message)

func _verify() -> void:
	var args := OS.get_cmdline_user_args()
	if args.size() != 2:
		push_error("Expected asset metadata and report paths")
		quit(1)
		return
	var metadata: Dictionary = JSON.parse_string(FileAccess.get_file_as_string(args[0]))
	var rows: Array[Dictionary] = []
	for path: String in metadata:
		var expected: Dictionary = metadata[path]
		var stream := load("res://" + path) as AudioStreamWAV
		_check(stream != null, "Not AudioStreamWAV: " + path)
		if stream == null:
			continue
		var digest := HashingContext.new()
		digest.start(HashingContext.HASH_SHA256)
		digest.update(stream.data)
		var pcm_hash := digest.finish().hex_encode()
		var is_music: bool = path.begins_with("music/")
		var frames := stream.data.size() / (4 if stream.stereo else 2)
		_check(stream.format == AudioStreamWAV.FORMAT_16_BITS, "Not lossless PCM16: " + path)
		_check(stream.mix_rate == 44100 and stream.stereo == is_music, "Format mismatch: " + path)
		_check(frames == int(expected.frames) and pcm_hash == expected.pcm_sha256, "PCM mismatch: " + path)
		_check(stream.loop_mode == (AudioStreamWAV.LOOP_FORWARD if is_music else AudioStreamWAV.LOOP_DISABLED), "Loop mode mismatch: " + path)
		if is_music:
			_check(stream.loop_begin == 0 and stream.loop_end == frames, "Loop endpoints mismatch")
		rows.append({"path": path, "format": stream.format, "mix_rate": stream.mix_rate,
			"stereo": stream.stereo, "frames": frames, "pcm_sha256": pcm_hash,
			"loop_mode": stream.loop_mode, "loop_begin": stream.loop_begin, "loop_end": stream.loop_end,
			"duration_seconds": stream.get_length()})
	_check(rows.size() == 8, "Expected eight imported audio files")
	var file := FileAccess.open(args[1], FileAccess.WRITE)
	file.store_string(JSON.stringify({"godot": Engine.get_version_info().string, "assets": rows, "failures": failures}, "  ") + "\n")
	file.close()
	print("CH07 imports: %d assets, %d failures" % [rows.size(), failures])
	quit(0 if failures == 0 else 1)
