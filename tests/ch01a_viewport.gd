extends RefCounted


func run(tree: SceneTree, expect: Callable) -> void:
	var shell: Variant = tree.current_scene
	var settings: Control = shell.get_node("%SettingsPanel")
	if not settings.has_signal("viewport_changing"):
		print("SKIP: CH-01A viewport runtime has not landed")
		return
	var original_size: Vector2 = shell.size
	var before: Dictionary = shell._session.snapshot()
	var opener: Button = shell.get_node("%Home").get_node("%SettingsButton")
	opener.pressed.emit()
	var fullscreen: Button = settings.get_node("%Fullscreen")
	var close: Button = settings.get_node("%CloseSettings")
	expect.call(fullscreen.disabled and fullscreen.text == "SHELL_FULLSCREEN_ENTER",
			"Headless Settings exposes the unsupported fullscreen state")
	for extent: Vector2 in [Vector2(320, 568), Vector2(390, 844), Vector2(844, 390),
			Vector2(740, 320), Vector2(768, 1024), Vector2(1366, 768)]:
		shell.size = extent
		await tree.process_frame
		await tree.process_frame
		var safe := Rect2(Vector2.ZERO, extent)
		expect.call(safe.encloses(fullscreen.get_global_rect()) and safe.encloses(close.get_global_rect())
				and close.has_focus(), "Fullscreen and Close stay accessible at %s" % extent)
		settings.viewport_changing.emit()
		expect.call(settings.visible and shell._session.snapshot() == before,
				"Viewport change preserves the active Settings screen and save at %s" % extent)
	shell.size = original_size
	close.pressed.emit()
	await tree.process_frame
	expect.call(opener.has_focus() and shell.get_node("%Home").visible,
			"Closing Settings after viewport transitions restores Home focus")
