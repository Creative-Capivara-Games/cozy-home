extends SceneTree

const BOOTSTRAP_SCENE := "res://scenes/shell/bootstrap.tscn"
const SHELL_SCENE := "res://scenes/shell/game_shell.tscn"
const ENGLISH_CATALOG := "res://content/ui/shell.en.po"
const PORTUGUESE_CATALOG := "res://content/ui/shell.pt_BR.po"
const FIRST_SLICE := "res://content/first_slice.tres"

var failures: int = 0


func _initialize() -> void:
	_run.call_deferred()


func _run() -> void:
	var entry: String = ProjectSettings.get_setting("application/run/main_scene", "")
	var presets := ConfigFile.new()
	if entry not in [BOOTSTRAP_SCENE, SHELL_SCENE] or presets.load("res://export_presets.cfg") != OK:
		push_error("Unsupported entry scene or missing export preset.")
		quit(1)
		return
	if presets.get_value("preset.0", "name", "") != "Web" or \
			presets.get_value("preset.0", "export_filter", "") != "scenes" or \
			presets.get_value("preset.0", "export_files", PackedStringArray()) != PackedStringArray([entry]):
		push_error("The Web preset must select only the configured entry scene.")
		quit(1)
		return

	if not await _open_scene(BOOTSTRAP_SCENE):
		quit(1)
		return
	_check_bootstrap()
	if entry == SHELL_SCENE:
		var translations: PackedStringArray = ProjectSettings.get_setting(
				"internationalization/locale/translations", PackedStringArray())
		var has_saves := translations == PackedStringArray([PORTUGUESE_CATALOG])
		var expected := PORTUGUESE_CATALOG if has_saves else ENGLISH_CATALOG
		if translations != PackedStringArray([expected]) or not FileAccess.file_exists(expected) \
				or ResourceLoader.exists(FIRST_SLICE) != has_saves:
			push_error("The shell must select either the CH-01 catalog or the CH-02 catalog with first-slice content.")
			quit(1)
			return
		if has_saves and not _has_isolated_profile():
			push_error("Run tools/build.sh test to give save tests a temporary user directory.")
			quit(1)
			return
		if not await _open_scene(SHELL_SCENE):
			quit(1)
			return
		await _check_shell()
		if has_saves:
			await _check_continue()
			if current_scene._session.has_method("save_mel"):
				load("res://tests/mel_home.gd").new().run(current_scene._session, _expect)
			await preload("res://tests/ch01a_viewport.gd").new().run(self, _expect)
			var domain := preload("res://tests/ch02_domain.gd").new()
			await domain.run(_expect)
			preload("res://tests/placement_contract.gd").new().run(_expect)
			await preload("res://tests/home_grid.gd").new().run(_expect)
			var activity := preload("res://tests/activity_integration.gd").new()
			await activity.run(self, _expect)
			await preload("res://tests/dialogue_contract.gd").new().run(self, _expect)
			await preload("res://tests/gameplay_mechanics.gd").new().run(self, _expect)
			await preload("res://tests/ch11_narrative.gd").new().run(self, _expect)
			await preload("res://tests/ch13_room_geometry.gd").new().run(self, _expect)
	quit(1 if failures else 0)


func _open_scene(path: String) -> bool:
	var scene := load(path) as PackedScene
	if scene == null or change_scene_to_packed(scene) != OK:
		push_error("Could not load scene under test: " + path)
		return false
	await scene_changed
	await process_frame
	return true


func _check_bootstrap() -> void:
	var counter := current_scene.get_node_or_null("%Counter") as Label
	var increment := current_scene.get_node_or_null("%Increment") as Button
	if counter == null or increment == null:
		_expect(false, "The bootstrap scene has a counter label and increment button")
		return

	_expect(counter.text == "Count: 0", "Starts at zero")
	var center := increment.get_global_rect().get_center()
	_send_mouse_button(center, true)
	_expect(counter.text == "Count: 0", "Waits for button release")
	_send_mouse_button(center, false)
	_expect(counter.text == "Count: 1", "One click increments once")
	_send_mouse_button(center, true)
	_send_mouse_button(center, false)
	_expect(counter.text == "Count: 2", "Two clicks increment twice")

	var outside := increment.get_global_rect().end + Vector2(8, 8)
	_send_mouse_button(outside, true)
	_send_mouse_button(outside, false)
	_expect(counter.text == "Count: 2", "A click outside the button leaves the count unchanged")
	_send_mouse_button(center, true)
	_send_mouse_button(outside, false)
	_expect(counter.text == "Count: 2", "Releasing outside the button cancels the press")


# Contract for the shell cutover. The bootstrap remains a separate fixture.
func _check_shell() -> void:
	_expect(_visible("MainMenu"), "The shell starts on the main menu")
	var continue_button := _button("ContinueButton", true)
	if continue_button != null:
		var activations := []
		continue_button.pressed.connect(func() -> void: activations.append(true))
		await _click(continue_button)
		_expect(activations.is_empty() and _visible("MainMenu") and not _visible("Home")
				and not _visible("Neighborhood") and not _visible("SettingsPanel"),
				"Clicking disabled Continue emits no activation and leaves the menu open")

	await _check_settings("MainMenu")
	await _click(_button("NewGameButton"))
	_expect(_visible("Home") and not _visible("MainMenu"), "New Game opens Home")
	await _check_settings("Home")

	var destination := _button("ToNeighborhood")
	var other_button := _button("SettingsButton")
	if destination != null and other_button != null:
		var start := destination.get_global_rect().get_center()
		var release := other_button.get_global_rect().get_center()
		_expect(not destination.get_global_rect().has_point(release), "The release is outside the navigation button")
		_send_mouse_button(start, true)
		await process_frame
		_expect(_visible("Home") and not _visible("Neighborhood"), "Pressing navigation waits for release")
		_send_mouse_button(release, false)
		await process_frame
		_expect(_visible("Home") and not _visible("Neighborhood") and not _visible("SettingsPanel"),
				"Releasing outside the navigation button cancels the click")

	await _click(_button("ToNeighborhood"))
	_expect(_visible("Neighborhood") and not _visible("Home"), "Home leads to Neighborhood")
	await _click(_button("ToHome"))
	_expect(_visible("Home") and not _visible("Neighborhood"), "Neighborhood leads back to Home")


func _has_isolated_profile() -> bool:
	var test_profile := OS.get_environment("COZY_HOME_TEST_PROFILE")
	return not test_profile.is_empty() and OS.get_user_data_dir().begins_with(test_profile + "/") \
			and not FileAccess.file_exists("user://player_save.json") \
			and not FileAccess.file_exists("user://player_save.backup.json") \
			and not FileAccess.file_exists("user://mel/player_save.json") \
			and not FileAccess.file_exists("user://mel/player_save.backup.json")


func _check_continue() -> void:
	var directory := "user://mel" if current_scene._session.has_method("save_mel") else "user://"
	_expect(FileAccess.file_exists(directory.path_join(SaveRepository.CURRENT)), "New Game writes the default save")
	if not await _open_scene(SHELL_SCENE):
		_expect(false, "The shell reopens with the save on disk")
		return
	_expect(_visible("MainMenu"), "The shell still opens on the menu with a save")
	await _click(_button("ContinueButton"))
	_expect(_visible("Home") and not _visible("MainMenu"), "Continue restores the saved game")


func _check_settings(origin: String) -> void:
	var opener := _button("SettingsButton")
	if opener == null:
		return
	opener.grab_focus()
	await _click(opener)
	_expect(_visible("SettingsPanel"), "Settings opens from " + origin)
	var close := _button("CloseSettings")
	if close == null:
		return
	close.grab_focus()
	_expect(close.has_focus(), "The Settings close control accepts focus from " + origin)
	await _click(close)
	_expect(_visible(origin) and not _visible("SettingsPanel"), "Settings returns to " + origin)
	var returned := _button("SettingsButton")
	_expect(returned != null and returned.has_focus(), "Settings restores focus to its opener in " + origin)


func _visible(node_name: String) -> bool:
	var control := current_scene.find_child(node_name, true, false) as Control
	return control != null and control.is_visible_in_tree()


func _button(node_name: String, disabled: bool = false) -> BaseButton:
	var visible: Array[BaseButton] = []
	for candidate in current_scene.find_children(node_name, "BaseButton", true, false):
		var button := candidate as BaseButton
		if button.is_visible_in_tree():
			visible.append(button)
	if visible.size() == 1 and visible[0].disabled == disabled:
		return visible[0]
	_expect(false, "Expected one visible %s button with disabled = %s" % [node_name, disabled])
	return null


func _click(button: BaseButton) -> void:
	if button == null:
		return
	var center := button.get_global_rect().get_center()
	_send_mouse_button(center, true)
	_send_mouse_button(center, false)
	await process_frame


func _send_mouse_button(position: Vector2, pressed: bool) -> void:
	var motion := InputEventMouseMotion.new()
	motion.position = position
	motion.global_position = position
	motion.button_mask = 0 if pressed else MOUSE_BUTTON_MASK_LEFT
	root.push_input(motion, true)

	var event := InputEventMouseButton.new()
	event.position = position
	event.global_position = position
	event.button_index = MOUSE_BUTTON_LEFT
	event.button_mask = MOUSE_BUTTON_MASK_LEFT if pressed else 0
	event.pressed = pressed
	root.push_input(event, true)


func _expect(condition: bool, description: String) -> void:
	if condition:
		print("PASS: ", description)
	else:
		failures += 1
		push_error("FAIL: " + description)
