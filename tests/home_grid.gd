extends RefCounted

const GRID := "res://scripts/domain/surface_grid.gd"
const CATALOG := preload("res://content/first_slice.tres")


func run(check: Callable) -> void:
	# The protected change also runs on main before the runtime lands.
	if not ResourceLoader.exists(GRID):
		return
	var model := load(GRID) as Script
	var board: Variant = model.new(CATALOG, SaveState.initial(CATALOG).encode())
	var reachable := 0
	for column in range(0, 39, 2):
		for row in range(0, 41, 2):
			var at: Dictionary = model.pose(&"floor", column, row)
			var result: Dictionary = board.evaluate(&"sofa", at)
			if result.valid:
				var point: Vector2 = board.anchor(&"sofa", result.scene)
				var selected: Dictionary = board.target(&"sofa", point)
				if selected.valid and selected.at == at:
					reachable += 1
	check.call(reachable == 420, "All 420 empty-floor sofa origins round-trip through pointer projection")
	check.call(is_equal_approx(board.magnification(8), 0.9)
			and is_equal_approx(board.magnification(48), 1.08),
			"Perspective follows the front contact row independently of zoom")
	check.call(not board.evaluate(&"sofa", model.pose(&"floor", 1, 0)).valid
			and not board.evaluate(&"sofa", model.pose(&"floor", 38, 42)).valid
			and not board.evaluate(&"framed_show_poster", model.pose(&"wall", 4, 4)).valid,
			"Reject half cells, overflow and window conflicts")
	for version in range(1, 5):
		var data := SaveState.initial(CATALOG).encode()
		data.schema_version = version
		if version == 4:
			data.furniture = {}
		if version < 3:
			data.erase("personalization")
		if version == 1:
			data.erase("completed_dialogue_episode_ids")
		data.placements.append({"room_id": "living_room", "item_id": "sofa", "surface_id": "floor",
				"x": 0.513, "y": 0.673, "order": 1})
		var saved := SaveState.decode(data, CATALOG)
		var before := saved.encode()
		board = model.new(CATALOG, before)
		var anchor := CATALOG.room.find_surface(&"floor").anchor_at(Vector2(0.513, 0.673))
		var preview: Dictionary = board.target(&"sofa", Vector2(120, 247.4))
		check.call(preview.valid and board.anchor(&"sofa", board.poses).is_equal_approx(anchor)
				and before == saved.encode() and before.placements == data.placements,
				"v%d preview and cancellation leave off-grid coordinates intact" % version)
	_check_furnished(model, check)
	await _check_home(Engine.get_main_loop(), check)


func _check_home(tree: SceneTree, check: Callable) -> void:
	var directory := "user://home-grid"
	DirAccess.make_dir_recursive_absolute(directory)
	var session := GameSession.new(CATALOG, SaveRepository.new(CATALOG, directory))
	check.call(await session.start_new_game() == OK, "Grid Home fixture created")
	var path := directory.path_join(SaveRepository.CURRENT)
	var before := FileAccess.get_file_as_string(path)
	var host := Control.new()
	host.size = Vector2(360, 639)
	tree.root.add_child(host)
	var home: Variant = preload("res://scenes/home/home.tscn").instantiate()
	host.add_child(home)
	home.theme = preload("res://scenes/ui/cozy_shell.tres")
	var room: Variant = home.get_node("%Room")
	room.uses_surface_grid = true
	home.present(CATALOG, session)
	home.get_node("%InventoryButton").button_pressed = true
	for extent in [Vector2(360, 639), Vector2(360, 779), Vector2(360, 480)]:
		host.size = extent
		await tree.process_frame
		await tree.process_frame
		await tree.process_frame
		var sofa := CATALOG.find_item(&"sofa")
		var tray: Control = home.get_node("%Inventory")
		var grip: Button = home.get_node("%Slots").get_child(0).get_child(0)
		var start := grip.get_global_rect().get_center()
		check.call(tray.visible and tray.grip_at(start) == sofa, "Sofa accessible in the illustrated drawer")
		for col in [0, 38]:
			var at: Dictionary = room.grid.pose(&"floor", col, 40)
			var target: Vector2 = room.grid.anchor(&"sofa", {&"sofa": at})
			var point: Vector2 = room.canvas_point(target)
			home._pointer_button(-1, start, true, false)
			home._move_pointer(-1, point)
			check.call(home._room_is_open_at(point) and room.ghost_valid
					and room.preview.candidate.at == at and room.ghost.is_equal_approx(target),
					"Tray drag reaches front column %d at %s" % [col, extent])
			home._pointer_button(-1, point, false, true)
			check.call(room.preview == null and FileAccess.get_file_as_string(path) == before,
					"Cancel clears the preview without writing")
		var end: Vector2 = room.canvas_point(Vector2(120, 247.4))
		home._select_item(sofa)
		home._pointer_button(0, end, true, false)
		home._pointer_button(0, end, false, false)
		check.call(room.ghost_valid and room.preview.candidate.at.cell.y == 40
				and FileAccess.get_file_as_string(path) == before,
				"Tap previews the last row without normalizing against the old floor")
		home.cancel_interaction()
		check.call(room.selected == null and room.preview == null, "Cancel clears a tapped grid preview")
		home._pointer_button(0, start, true, false)
		home._move_pointer(0, end + Vector2(0, home.touch_drag_offset))
		check.call(room.ghost_valid and room.preview.candidate.at.cell.y == 40,
				"Touch lift reaches the front edge above the drawer at %s" % extent)
		host.size = Vector2(extent.y, extent.x)
		await tree.process_frame
		await tree.process_frame
		check.call(room.preview == null and FileAccess.get_file_as_string(path) == before,
				"Rotation during a drag cancels without writing")
	host.queue_free()
	await tree.process_frame


func _check_furnished(model: Script, check: Callable) -> void:
	var board: Variant = model.new(CATALOG)
	board.poses = {
		&"sofa": model.pose(&"floor", 18, 4),
		&"floor_lamp": model.pose(&"floor", 6, 8),
		&"cabinet": model.pose(&"floor", 40, 4),
		&"plant": model.pose(&"cabinet_top", 0, 0),
		&"fixed_shelf": model.pose(&"wall", 40, 10),
		&"framed_show_poster": model.pose(&"wall", 26, 4),
		&"vintage_figure": model.pose(&"shelf", 6, 0),
	}
	var expected := {&"sofa": 350, &"floor_lamp": 511, &"cabinet": 382, &"plant": 527}
	for id: StringName in expected:
		var limit: Vector2i = board.extent(&"floor") - board.shape(id, &"floor")
		var allowed := 0
		var reachable := 0
		for x in range(0, limit.x + 1, 2):
			for y in range(0, limit.y + 1, 2):
				var at: Dictionary = model.pose(&"floor", x, y)
				var candidate: Dictionary = board.evaluate(id, at)
				if candidate.valid:
					allowed += 1
					var pick: Dictionary = board.target(id, board.anchor(id, candidate.scene))
					if pick.valid and pick.at == at:
						reachable += 1
		check.call(allowed == expected[id] and reachable == allowed,
				"The furnished room retains all %d reachable %s origins" % [expected[id], id])
	var moved: Dictionary = board.evaluate(&"cabinet", model.pose(&"floor", 32, 42))
	check.call(moved.valid and is_equal_approx(board.scale_at(&"plant", moved.scene), 1.08)
			and board.anchor(&"plant", moved.scene).y > 180,
			"The cabinet and pot move together into the foreground")
	var free: Dictionary = board.evaluate(&"plant", model.pose(&"shelf", 0, 0))
	var occupied: Dictionary = board.evaluate(&"plant", model.pose(&"shelf", 1, 0))
	check.call(free.valid and not occupied.valid and occupied.reason == &"vintage_figure"
			and board.poses.plant.surface == &"cabinet_top",
			"Transfer preview fills six free shelf slots and leaves the source intact")
