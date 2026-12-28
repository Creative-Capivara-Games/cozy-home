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
		await _check_migration(data, check)
	_check_malformed(check)
	_check_furnished(model, check)
	await _check_home(Engine.get_main_loop(), check)


func _check_home(tree: SceneTree, check: Callable) -> void:
	var directory := "user://home-grid"
	DirAccess.make_dir_recursive_absolute(directory)
	var session := GameSession.new(CATALOG, SaveRepository.new(CATALOG, directory))
	check.call(await session.start_new_game() == OK, "Grid Home fixture created")
	var path := directory.path_join(SaveRepository.CURRENT)
	var host := Control.new()
	host.size = Vector2(360, 639)
	tree.root.add_child(host)
	var home: Variant = preload("res://scenes/home/home.tscn").instantiate()
	host.add_child(home)
	home.theme = preload("res://scenes/ui/cozy_shell.tres")
	var room: Variant = home.get_node("%Room")
	home.present(CATALOG, session)
	check.call(room.grid != null and room.grid.valid_snapshot, "Home uses the production grid by default")
	if room.grid == null:
		host.queue_free()
		return
	home.get_node("%InventoryButton").button_pressed = true
	for extent in [Vector2(360, 639), Vector2(360, 779), Vector2(360, 480)]:
		var before := FileAccess.get_file_as_string(path)
		host.size = extent
		await tree.process_frame
		await tree.process_frame
		await tree.process_frame
		var overview: Rect2 = room.overview_rect()
		var sample := Vector2(190, 236)
		var focal: Vector2 = room.canvas_point(sample)
		room.zoom_at(1.5, focal)
		var magnified: Rect2 = room.image_rect()
		check.call(room.camera.zoom == 1.5 and magnified.size.is_equal_approx(overview.size * 1.5)
				and room.room_point(room.canvas_point(sample)).distance_to(sample) < 0.001,
				"Zoomed camera inverts the projected foreground at %s" % extent)
		room.set_overview(true)
		check.call(room.image_rect() == overview and room.camera.zoom == 1.0
				and overview.size.is_equal_approx(Vector2(240, 254) * (overview.size.x / 240.0)),
				"Overview frames all 24 rows without altering the catalog at %s" % extent)
		room.set_overview(false)
		check.call(room.image_rect() == magnified, "Edit restores zoom at %s" % extent)
		room.reset_camera()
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
			var nearby := target + Vector2(0, -0.25)
			home._move_pointer(-1, room.canvas_point(nearby))
			check.call(room.ghost_valid and room.ghost.is_equal_approx(target)
					and room.preview.desired_anchor.distance_to(nearby) < 0.001,
					"Sub-cell motion keeps the snapped preview and updates the pointer")
			for outside in [Vector2(120, 54), Vector2(121, 54)]:
				home._move_pointer(-1, room.canvas_point(outside))
				check.call(not room.ghost_valid and room.ghost.distance_to(outside) < 0.001,
						"An out-of-bounds preview follows every motion over the wall")
			home._move_pointer(-1, point)
			check.call(room.ghost_valid and room.preview.candidate.at == at,
					"Returning from the wall restores the snapped floor preview")
			home._pointer_button(-1, point, false, true)
			check.call(room.preview == null and FileAccess.get_file_as_string(path) == before,
					"Cancel clears the preview without writing")
		var end: Vector2 = room.canvas_point(Vector2(120, 247.4))
		home._pointer_button(0, start, true, false)
		home._move_pointer(0, end + Vector2(0, home.touch_drag_offset))
		check.call(room.ghost_valid and room.preview.candidate.at.cell.y == 40,
				"Touch lift reaches the front edge above the drawer at %s" % extent)
		host.size = Vector2(extent.y, extent.x)
		await tree.process_frame
		await tree.process_frame
		check.call(room.preview == null and FileAccess.get_file_as_string(path) == before,
				"Rotation during a drag cancels without writing")
		host.size = extent
		await tree.process_frame
		await tree.process_frame
		var revision: int = session.snapshot().revision
		home._select_item(sofa)
		_tap(home, end)
		var saved := session.snapshot()
		check.call(saved.schema_version == 5 and saved.revision == revision + 1
				and saved.grid.sofa.row == 40 and saved.placements.is_empty()
				and room.grid.anchor(&"sofa", room.grid.poses).y > 247,
				"Touch commits the front row once at %s" % extent)
		var grab: Vector2 = room.grid.visual(&"sofa", room.grid.poses).get_center()
		var touch: Vector2 = room.canvas_point(grab)
		_touch(home, 0, touch, true)
		home._move_touch(0, touch + Vector2(-16, 0))
		check.call(room.preview != null and room.drag_source == sofa,
				"Foreground grab starts a live drag at %s" % extent)
		_touch(home, 1, touch + Vector2(50, 0), true)
		home._move_touch(1, touch + Vector2(90, 0))
		_touch(home, 1, touch + Vector2(90, 0), false)
		_touch(home, 0, touch + Vector2(-16, 0), false)
		check.call(room.camera.zoom > 1 and room.preview == null and session.snapshot() == saved,
				"Pinch replaces a grid move and drains both releases at %s" % extent)
		room.reset_camera()
		var pivot: Vector2 = room.grid.anchor(&"sofa", room.grid.poses)
		var next: Vector2 = room.grid.anchor(&"sofa", {&"sofa": room.grid.pose(&"floor", 0, 40)})
		var point: Vector2 = room.canvas_point(next + grab - pivot)
		home._pointer_button(-1, room.canvas_point(grab), true, false)
		home._move_pointer(-1, point)
		home._pointer_button(-1, point, false, false)
		check.call(session.snapshot().grid.sofa.column == 0 and session.snapshot().revision == revision + 2
				and room.find_item(room.grid.visual(&"sofa", room.grid.poses).get_center()) == sofa,
				"Offset mouse drag moves the sofa and its hit region at %s" % extent)
		await home._return_selected()
		check.call(session.snapshot().grid == saved.grid and session.snapshot().revision == revision + 3,
				"Undo restores the previous grid in a fresh revision")
		await session.return_item(&"sofa")
		home._refresh()
		await tree.process_frame
	await _check_supports(home, session, directory, check)
	if preload("res://tests/room_geometry_fixture.gd").has_local_paint():
		await _check_overlap(home, session, check)
		await _check_finish_previews(home, session, check)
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


func _check_migration(data: Dictionary, check: Callable) -> void:
	var version: int = data.schema_version
	var directory := "user://grid-v%d" % version
	DirAccess.make_dir_recursive_absolute(directory)
	# A sibling on the shelf retains its authored local offset. Include a
	# moved mount in v4 to distinguish it from the catalog default.
	if version == 4:
		data.furniture = {"fixed_shelf": {"surface_id": "wall", "x": 0.50, "y": 0.60}}
	data.placements.append({"room_id": "living_room", "item_id": "plant", "surface_id": "shelf",
			"x": 0.25, "y": 0.5, "order": 2})
	var raw := JSON.stringify(data, "  ")
	for name in [SaveRepository.CURRENT, SaveRepository.BACKUP]:
		var file := FileAccess.open(directory.path_join(name), FileAccess.WRITE)
		file.store_string(raw)
		file.close()
	var path := directory.path_join(SaveRepository.CURRENT)
	var backup := directory.path_join(SaveRepository.BACKUP)
	var session: Variant = GameSession.new(CATALOG, SaveRepository.new(CATALOG, directory))
	check.call(await session.continue_game() == OK
			and await session.place_grid(&"sofa", &"floor", Vector2i(38, 42)) == ERR_INVALID_PARAMETER
			and FileAccess.get_file_as_string(path) == raw and FileAccess.get_file_as_string(backup) == raw,
			"v%d invalid drop and load leave both slots untouched" % version)
	var previous: Dictionary = session.snapshot()
	check.call(await session.place_grid(&"sofa", &"floor", Vector2i(38, 40)) == OK
			and FileAccess.get_file_as_string(backup) == raw, "v%d first commit keeps exact backup" % version)
	var moved: Dictionary = session.snapshot()
	check.call(moved.schema_version == 5 and moved.revision == previous.revision + 1
			and moved.placements == previous.placements.slice(1)
			and moved.grid == {&"sofa": {"surface_id": &"floor", "column": 38, "row": 40}}
			and moved.furniture == previous.get("furniture", {}),
			"v%d first commit migrates only the moved item" % version)
	var stale: Variant = GameSession.new(CATALOG, SaveRepository.new(CATALOG, directory))
	check.call(await stale.continue_game() == OK
			and JSON.parse_string(JSON.stringify(stale.snapshot())) == JSON.parse_string(JSON.stringify(moved)),
			"v%d migrated save reopens with the same destinations" % version)
	check.call(await session.undo_furniture() == OK and session.snapshot().schema_version == 5
			and session.snapshot().grid.is_empty() and session.snapshot().placements == previous.placements
			and session.snapshot().revision == moved.revision + 1,
			"v%d undo restores exact legacy coordinates without downgrading" % version)
	var winner := FileAccess.get_file_as_string(path)
	check.call(await stale.place_grid(&"sofa", &"floor", Vector2i(0, 40)) == ERR_BUSY
			and stale.snapshot().revision == session.snapshot().revision and stale.snapshot().grid.is_empty()
			and not stale.can_undo_furniture() and FileAccess.get_file_as_string(path) == winner,
			"v%d stale move adopts the winning revision without publishing stale undo" % version)
	check.call(await session.place_grid(&"fixed_shelf", &"wall", Vector2i(22, 12)) == OK
			and await session.continue_game() == OK and session.snapshot().placements == previous.placements
			and session.snapshot().furniture.is_empty(),
			"v%d moving the shelf preserves both legacy records" % version)
	var board: Variant = load(GRID).new(CATALOG, session.snapshot())
	var offset: Vector2 = board.anchor(&"plant", board.poses) - board.anchor(&"fixed_shelf", board.poses)
	check.call(offset.is_equal_approx(Vector2(-11.5, 4)), "v%d child follows its migrated support" % version)


func _check_malformed(check: Callable) -> void:
	var data := SaveState.initial(CATALOG).encode()
	data.schema_version = 5
	data.furniture = {}
	var front := {"surface_id": "floor", "column": 38, "row": 40}
	for cells: Variant in [null, [], {"sofa": null}, {"unknown": front}, {"cabinet": front},
			{"sofa": {"surface_id": "floor", "row": 0}},
			{"sofa": {"surface_id": "floor", "column": 0, "row": 0, "extra": 1}},
			{"sofa": {"surface_id": "floor", "column": 0, "row": -2}},
			{"sofa": {"surface_id": "floor", "column": 0.1, "row": 0}},
			{"sofa": {"surface_id": "floor", "column": 1, "row": 0}},
			{"sofa": {"surface_id": "floor", "column": 4294967296, "row": 0}},
			{"sofa": {"surface_id": "floor", "column": 38, "row": 42}},
			{"sofa": {"surface_id": "wall", "column": 0, "row": 0}},
			{"plant": {"surface_id": "cabinet_top", "column": 0, "row": 0}},
			{"fixed_shelf": {"surface_id": "shelf", "column": 0, "row": 0}},
			{"sofa": front, "plant": front}]:
		data.grid = cells
		check.call(SaveState.decode(data, CATALOG) == null, "Malformed or conflicting grid rejected: %s" % [cells])
	var mixed := data.duplicate(true)
	mixed.owned_item_ids.append(&"vintage_figure")
	mixed.completed_activity_ids.append(&"nataliana_lake_creature")
	mixed.grid = {"sofa": front, "vintage_figure": front}
	check.call(SaveState.decode(mixed, CATALOG) == null, "Validate later surfaces before testing sibling shapes")
	data.grid = {"sofa": front}
	data.placements.append({"room_id": "living_room", "item_id": "sofa", "surface_id": "floor",
			"x": 0.50, "y": 0.50, "order": 1})
	check.call(SaveState.decode(data, CATALOG) == null, "Reject both legacy and grid coordinates for one item")
	data.placements.clear()
	data.schema_version = 4
	check.call(SaveState.decode(data, CATALOG) == null, "Reject grid data in a legacy schema")


func _touch(home: Variant, index: int, point: Vector2, pressed: bool) -> void:
	var event := InputEventScreenTouch.new()
	event.index = index
	event.position = point
	event.pressed = pressed
	home._input(event)


func _tap(home: Variant, point: Vector2) -> void:
	_touch(home, 0, point, true)
	_touch(home, 0, point, false)


func _check_supports(home: Variant, session: Variant, directory: String, check: Callable) -> void:
	var room: Variant = home.get_node("%Room")
	var path := directory.path_join(SaveRepository.CURRENT)
	var cabinet := CATALOG.find_item(&"cabinet")
	var plant := CATALOG.find_item(&"plant")
	home._select_item(cabinet)
	_tap(home, room.canvas_point(Vector2(120, 247.4)))
	home._select_item(plant)
	_tap(home, room.canvas_point(room.grid.project(&"shelf", Vector2(3, 1), room.grid.poses)))
	var original: Dictionary = session.snapshot()
	check.call(original.grid.has(&"cabinet") and original.grid.has(&"plant")
			and original.grid.plant.surface_id == &"shelf", "Mount cabinet and tap plant onto shelf")
	if not original.grid.has(&"cabinet") or not original.grid.has(&"plant"):
		return
	_tap(home, room.canvas_point(room.grid.visual(&"plant", room.grid.poses).get_center()))
	var rail: Vector2 = room.grid.project(&"cabinet_top", Vector2(3, 1), room.grid.poses)
	_tap(home, room.canvas_point(rail))
	var transferred: Dictionary = session.snapshot()
	check.call(transferred.grid.plant.surface_id == &"cabinet_top" and transferred.grid.plant.column == 0
			and transferred.revision == original.revision + 1
			and room.find_item(rail - Vector2(0, 10)) == plant, "Two taps transfer plant to cabinet")
	var raw := FileAccess.get_file_as_string(path)
	check.call(await session.return_item(&"cabinet") == ERR_INVALID_PARAMETER
			and await session.place_grid(&"sofa", &"floor", Vector2i(18, 40)) == ERR_INVALID_PARAMETER
			and FileAccess.get_file_as_string(path) == raw, "Occupancy and group confirmation protect the save")
	home._select_item(cabinet)
	await home._return_selected()
	check.call(home.get_node("HUD/ReturnItem").text == "DECOR_STORE_ALL"
			and FileAccess.get_file_as_string(path) == raw, "First tap confirms the grid group without writing")
	await home._return_selected()
	check.call(session.snapshot().grid.is_empty() and session.snapshot().furniture.cabinet.stored,
			"Confirmed group storage removes all child poses")
	await home._return_selected()
	check.call(session.snapshot().grid == transferred.grid and await session.continue_game() == OK
			and session.snapshot().grid.plant.surface_id == &"cabinet_top",
			"Undo restores the complete cabinet group across reload")
	check.call(await session.complete_activity(&"davi_show_poster") == OK
			and await session.complete_activity(&"nataliana_lake_creature") == OK
			and await session.place_grid(&"vintage_figure", &"cabinet_top", Vector2i(5, 0)) == ERR_INVALID_PARAMETER
			and await session.place_grid(&"vintage_figure", &"cabinet_top", Vector2i(6, 0)) == OK
			and await session.place_grid(&"cabinet", &"floor", Vector2i(0, 0)) == OK
			and await session.continue_game() == OK, "Cabinet carries two non-overlapping rail items across reload")
	home._refresh()
	check.call(room.find_item(room.grid.visual(&"plant", room.grid.poses).get_center()) == plant
			and room.find_item(rail - Vector2(0, 10)) == null, "Child hit area follows the cabinet")
	home._select_item(CATALOG.find_item(&"framed_show_poster"))
	var before: Dictionary = session.snapshot()
	_tap(home, room.canvas_point(Vector2(40, 80)))
	check.call(session.snapshot() == before, "Window blocks a wall drop without writing")
	home._select_item(CATALOG.find_item(&"framed_show_poster"))
	_tap(home, room.canvas_point(Vector2(120, 80)))
	check.call(session.snapshot().grid.has(&"framed_show_poster") and session.snapshot().revision == before.revision + 1,
			"Poster mounts on an unoccupied wall cell")


func _check_overlap(home: Variant, session: Variant, check: Callable) -> void:
	# Adjacent footprints can obscure one another in the projected room.
	check.call(await session.start_new_game(session.replacement_token()) == OK
			and await session.place_grid(&"floor_lamp", &"floor", Vector2i(24, 12)) == OK
			and await session.place_grid(&"sofa", &"floor", Vector2i(18, 16)) == OK,
			"Place a lamp directly behind the sofa")
	home.present(CATALOG, session)
	home.get_node("%InventoryButton").button_pressed = true
	var room: Variant = home.get_node("%Room")
	if not room.grid.poses.has(&"sofa") or not room.grid.poses.has(&"floor_lamp"):
		return
	var before: Dictionary = session.snapshot()
	var lamp: Rect2 = room.grid.visual(&"floor_lamp", room.grid.poses)
	var sofa: Rect2 = room.grid.visual(&"sofa", room.grid.poses)
	var point: Vector2 = room.canvas_point(sofa.intersection(lamp).get_center())
	_tap(home, point)
	check.call(room.selected == CATALOG.find_item(&"sofa"), "First tap selects the foreground piece")
	_tap(home, point)
	check.call(room.selected == CATALOG.find_item(&"floor_lamp") and session.snapshot() == before,
			"Repeated tap selects the obscured lamp without a move or tray duplicate")
	_tap(home, room.canvas_point(Vector2(175, 194)))
	check.call(room.selected == null and not home.get_node("%Personalize").is_visible_in_tree()
			and session.snapshot() == before, "Free floor tap dismisses the selection without moving the lamp")


func _check_finish_previews(home: Variant, session: Variant, check: Callable) -> void:
	check.call(await session.place_grid(&"cabinet", &"floor", Vector2i(40, 6)) == OK
			and await session.place_grid(&"plant", &"shelf", Vector2i(2, 0)) == OK,
			"Furnish the room with all four new paint regions")
	home.present(CATALOG, session)
	var room: Variant = home.get_node("%Room")
	var panel: Variant = home.get_node("%Paint")
	var before: Dictionary = session.snapshot()
	var original: Dictionary = room.finishes.duplicate()
	for id: StringName in [&"cabinet", &"plant", &"floor_lamp", &"fixed_shelf"]:
		home._select_item(CATALOG.find_item(id))
		home.get_node("%Personalize").pressed.emit()
		panel._swatches[5].pressed.emit()
		var expected := original.duplicate()
		expected[id] = Color("#55aaa2")
		check.call(panel.visible and panel._target == id and room.finishes == expected
				and session.snapshot() == before, "Preview changes only %s without writing" % id)
		panel._restore_button.pressed.emit()
		check.call(room.finishes == original, "Original restores the exact authored finish for %s" % id)
		panel._swatches[0].pressed.emit()
		panel.dismissed.emit()
		check.call(not panel.visible and room.finishes == original and session.snapshot() == before,
				"Cancel restores all colors and poses after previewing %s" % id)
	var overrides := {}
	var original_grid: Dictionary = JSON.parse_string(JSON.stringify(before.grid))
	for id: StringName in [&"cabinet", &"plant", &"floor_lamp", &"fixed_shelf"]:
		home._select_item(CATALOG.find_item(id))
		home.get_node("%Personalize").pressed.emit()
		panel._swatches[7].pressed.emit()
		check.call(not panel._apply_button.disabled, "Owned %s can be painted" % id)
		panel._apply_button.pressed.emit()
		overrides[String(id)] = "lilac"
		check.call(await session.continue_game() == OK
				and session.snapshot().personalization == {"living_room": overrides}
				and JSON.parse_string(JSON.stringify(session.snapshot().grid)) == original_grid,
				"Apply persists %s independently without moving any item" % id)
		home.present(CATALOG, session)
	check.call(await session.return_item(&"fixed_shelf", true) == OK
			and session.snapshot().personalization.living_room == overrides
			and await session.undo_furniture() == OK and await session.continue_game() == OK
			and JSON.parse_string(JSON.stringify(session.snapshot().grid)) == original_grid
			and session.snapshot().personalization.living_room == overrides,
			"Store and undo preserve every finish including shelf and pot")
	home.present(CATALOG, session)
	for id: StringName in [&"plant", &"fixed_shelf", &"floor_lamp", &"cabinet"]:
		home._select_item(CATALOG.find_item(id))
		home.get_node("%Personalize").pressed.emit()
		panel._restore_button.pressed.emit()
		panel._apply_button.pressed.emit()
		overrides.erase(String(id))
		var saved := {} if overrides.is_empty() else {"living_room": overrides}
		check.call(await session.continue_game() == OK and session.snapshot().personalization == saved,
				"Original removes only %s and never writes an empty ID" % id)
		home.present(CATALOG, session)
