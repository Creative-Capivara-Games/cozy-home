extends SceneTree

var failures: int = 0


func _initialize() -> void:
	_run.call_deferred()


func _run() -> void:
	var main_scene: PackedScene = load(ProjectSettings.get_setting("application/run/main_scene"))
	if main_scene == null or change_scene_to_packed(main_scene) != OK:
		push_error("Could not load the configured main scene.")
		quit(1)
		return

	await scene_changed
	await process_frame

	var counter := current_scene.get_node("%Counter") as Label
	var increment := current_scene.get_node("%Increment") as Button
	if counter == null or increment == null:
		push_error("The bootstrap scene must contain a counter label and increment button.")
		quit(1)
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
	quit(1 if failures else 0)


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
