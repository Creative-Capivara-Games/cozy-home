extends SceneTree

const IMPORT_PARAMS := {
	"compress/mode": 0,
	"detect_3d/compress_to": 0,
	"mipmaps/generate": false,
	"mipmaps/limit": -1,
	"process/fix_alpha_border": false,
	"process/premult_alpha": false,
	"process/size_limit": 0,
}

var _report: Dictionary = {
	"assets": [],
	"errors": [],
}


func _initialize() -> void:
	_run.call_deferred()


func _run() -> void:
	# The wrapper supplies only the canonical asset files in a temporary project.
	var args := OS.get_cmdline_user_args()
	if args.size() != 3:
		push_error("Expected args: <asset-list.json> <result.json> <import|render>")
		quit(2)
		return
	var inventory: Variant = JSON.parse_string(FileAccess.get_file_as_string(args[0]))
	if not inventory is Array:
		push_error("Invalid asset inventory")
		quit(2)
		return
	var render := args[2] == "render"
	if not render and args[2] != "import":
		quit(2)
		return

	_report["engine"] = Engine.get_version_info()["string"]
	_report["display_driver"] = DisplayServer.get_name()
	_report["rendering_method_config"] = ProjectSettings.get_setting("rendering/renderer/rendering_method")
	_report["canvas_default_nearest"] = ProjectSettings.get_setting(
		"rendering/textures/canvas_textures/default_texture_filter") == 0
	var filter_probe := Sprite2D.new()
	filter_probe.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	_report["explicit_nearest_filter"] = filter_probe.texture_filter == CanvasItem.TEXTURE_FILTER_NEAREST
	filter_probe.free()
	_check(_report["rendering_method_config"] == "gl_compatibility", "Compatibility renderer configured")
	_check(_report["canvas_default_nearest"], "Project default canvas sampling set to nearest")
	_check(_report["explicit_nearest_filter"], "Explicit nearest CanvasItem sampling")
	if render:
		_check(_report["display_driver"] != "headless", "A real display backend is required for readback")
		_report["rendering_method_actual"] = RenderingServer.get_current_rendering_method()
		_report["rendering_driver_actual"] = RenderingServer.get_current_rendering_driver_name()
		_report["video_adapter"] = RenderingServer.get_video_adapter_name()
		_report["video_adapter_vendor"] = RenderingServer.get_video_adapter_vendor()
		_report["video_adapter_api_version"] = RenderingServer.get_video_adapter_api_version()
		_check(_report["rendering_method_actual"] == "gl_compatibility",
			"Render readback uses Compatibility")
		_check(_report["rendering_driver_actual"] == "opengl3", "Render readback uses OpenGL 3")
	_report["mode"] = args[2]

	for path: Variant in inventory:
		var entry := await _check_asset(String(path), render)
		_report["assets"].append(entry)

	_report["asset_count"] = _report["assets"].size()
	_report["passed"] = _report["errors"].is_empty()
	var file := FileAccess.open(args[1], FileAccess.WRITE)
	if file == null:
		push_error("Cannot write validation report")
		quit(2)
		return
	file.store_string(JSON.stringify(_report, "  ") + "\n")
	file.close()
	quit(0 if _report["passed"] else 1)


func _check_asset(path: String, render: bool) -> Dictionary:
	var entry: Dictionary = {"path": path}
	var res_path := "res://" + path
	var config := ConfigFile.new()
	if config.load(res_path + ".import") != OK:
		_check(false, path + ": import metadata readable")
		return entry
	_check(config.get_value("remap", "importer", "") == "texture", path + ": texture importer")
	_check(config.get_value("remap", "type", "") == "CompressedTexture2D", path + ": texture resource")
	var settings: Dictionary = {}
	for key: String in IMPORT_PARAMS:
		settings[key] = config.get_value("params", key, null)
		_check(settings[key] == IMPORT_PARAMS[key], path + ": expected import parameter " + key)
	entry["import_parameters"] = settings
	entry["source_sha256"] = FileAccess.get_sha256(res_path)
	var source := Image.load_from_file(res_path)
	if source == null or source.is_empty():
		_check(false, path + ": source PNG decoded")
		return entry
	source.convert(Image.FORMAT_RGBA8)
	entry["source_dimensions"] = [source.get_width(), source.get_height()]
	entry["source_rgba_sha256"] = _hash(source.get_data())

	var texture := ResourceLoader.load(res_path) as Texture2D
	if texture == null:
		_check(false, path + ": imported Texture2D loaded")
		return entry
	entry["texture_type"] = texture.get_class()
	_check(texture is CompressedTexture2D, path + ": loaded compressed texture type")
	var sprite := Sprite2D.new()
	sprite.texture = texture
	sprite.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	entry["nearest_filter_configured"] = (
		sprite.texture == texture and sprite.texture_filter == CanvasItem.TEXTURE_FILTER_NEAREST)
	_check(entry["nearest_filter_configured"], path + ": imported texture bound to nearest-filtered Sprite2D")
	sprite.free()
	entry["imported_dimensions"] = [texture.get_width(), texture.get_height()]
	_check(texture.get_size() == Vector2(source.get_size()), path + ": imported dimensions unchanged")
	var image := texture.get_image()
	if image == null or image.is_empty():
		_check(false, path + ": imported pixel data readable")
		return entry
	_check(image.get_size() == source.get_size(), path + ": imported image dimensions unchanged")
	_check(not image.has_mipmaps(), path + ": imported mipmaps absent")
	entry["has_mipmaps"] = image.has_mipmaps()
	if image.is_compressed():
		_check(image.decompress() == OK, path + ": imported pixel data decompressed")
	image.convert(Image.FORMAT_RGBA8)
	entry["imported_rgba_sha256"] = _hash(image.get_data())
	entry["rgba_exact"] = image.get_data() == source.get_data()
	_check(entry["rgba_exact"], path + ": exact RGBA roundtrip (including transparent RGB)")
	if render:
		entry["rendered"] = await _render_asset(texture, source, path)
	return entry


func _render_asset(texture: Texture2D, source: Image, path: String) -> Dictionary:
	# An actual Compatibility backend is required; the dummy renderer does not
	# produce meaningful viewport pixels. At 2x, each source pixel covers 4 pixels.
	var viewport := SubViewport.new()
	viewport.size = source.get_size() * 2
	viewport.transparent_bg = true
	viewport.render_target_update_mode = SubViewport.UPDATE_ONCE
	viewport.canvas_item_default_texture_filter = Viewport.DEFAULT_CANVAS_ITEM_TEXTURE_FILTER_NEAREST
	var sprite := Sprite2D.new()
	sprite.texture = texture
	sprite.centered = false
	sprite.scale = Vector2(2.0, 2.0)
	sprite.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	viewport.add_child(sprite)
	root.add_child(viewport)
	await RenderingServer.frame_post_draw
	var rendered := viewport.get_texture().get_image()
	viewport.queue_free()
	var result := {"scale": 2, "nearest": sprite.texture_filter == CanvasItem.TEXTURE_FILTER_NEAREST}
	if rendered == null or rendered.is_empty():
		_check(false, path + ": actual viewport readback")
		return result
	result["dimensions"] = [rendered.get_width(), rendered.get_height()]
	_check(rendered.get_size() == source.get_size() * 2, path + ": rendered size matches 2x")
	if rendered.get_size() != source.get_size() * 2:
		return result
	rendered.convert(Image.FORMAT_RGBA8)
	var expected := source.duplicate() as Image
	expected.resize(rendered.get_width(), rendered.get_height(), Image.INTERPOLATE_NEAREST)
	var expected_bytes := expected.get_data()
	var actual_bytes := rendered.get_data()
	var opaque_pixels := 0
	var mismatch_pixels := 0
	# Check all alpha samples and exact RGB of all opaque pixels. RGB of
	# translucent/transparent fragments may be altered by blending and cannot be
	# used for a byte-for-byte render comparison; the import check already covers it.
	for offset in range(0, expected_bytes.size(), 4):
		var alpha := expected_bytes[offset + 3]
		var mismatch := actual_bytes[offset + 3] != alpha
		if alpha == 255:
			opaque_pixels += 1
			for channel in range(3):
				mismatch = mismatch or actual_bytes[offset + channel] != expected_bytes[offset + channel]
		if mismatch:
			mismatch_pixels += 1
	result["opaque_pixels_checked"] = opaque_pixels
	result["alpha_pixels_checked"] = rendered.get_width() * rendered.get_height()
	result["mismatch_pixels"] = mismatch_pixels
	_check(opaque_pixels > 0 and mismatch_pixels == 0, path + ": exact nearest-scaled readback")
	return result


func _hash(data: PackedByteArray) -> String:
	var context := HashingContext.new()
	context.start(HashingContext.HASH_SHA256)
	context.update(data)
	return context.finish().hex_encode()


func _check(condition: bool, description: String) -> void:
	if not condition:
		_report["errors"].append(description)
