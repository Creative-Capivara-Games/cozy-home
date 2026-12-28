extends RefCounted

const FIXTURE := preload("res://tests/room_geometry_fixture.gd")
const CATALOG := preload("res://content/first_slice.tres")
const HOME := preload("res://scenes/home/home.tscn")
const PAIRS := [[&"sofa", &"floor"], [&"plant", &"floor"], [&"plant", &"shelf"],
		[&"floor_lamp", &"floor"], [&"framed_show_poster", &"wall"], [&"vintage_figure", &"shelf"]]
const VIEWPORTS := [Vector2(320, 568), Vector2(390, 844), Vector2(844, 390),
		Vector2(740, 320), Vector2(768, 1024), Vector2(1366, 768)]

var _expect: Callable
var _resolver: Variant


func run(tree: SceneTree, expect: Callable) -> void:
	if not FIXTURE.available():
		print("SKIP: CH-13B room geometry and camera runtime is not present in this checkout")
		return
	_expect = expect
	_resolver = load("res://scripts/domain/placement_resolver.gd")
	_check_geometry()
	if ResourceLoader.exists("res://assets/art/v02/wall.svg"):
		_check_physical_scale()
		await _check_paint_panel(tree)
		await _check_furniture_supports(tree)
		if CATALOG.find_item(&"cabinet") != null:
			await _check_cabinet(tree)
	await _check_authoritative_writes()
	await _check_legacy(tree)
	await _check_camera_and_access(tree)


func _check(condition: bool, label: String) -> void:
	_expect.call(condition, "CH-13B: " + label)


func _check_geometry() -> void:
	var room := CATALOG.room
	_check(room.bounds == Rect2(0, 0, 240, 180) and room.get("art_density") == (4 if ResourceLoader.exists("res://assets/art/v02/wall.svg") else 2)
			and room.get("horizon_y") == 127 and room.background.get_size() == room.bounds.size * room.art_density,
			"approved logical extent, affine art density and aligned horizon")
	_check(room.find_surface(&"floor").region == Rect2(0, 127, 240, 53)
			and room.find_surface(&"wall").region == Rect2(0, 0, 240, 127)
			and room.find_surface(&"shelf").region == Rect2(161, 62, 46, 8),
			"stable normalized surface IDs use explicit revised geometry")
	_check(room.call("landmark_rect", &"window") == Rect2(19, 45 if ResourceLoader.exists("res://assets/art/v02/wall.svg") else 18, 46, 43)
			and room.call("fixed_anchor", &"fixed_shelf") == Vector2(184, 62),
			"fixed room landmarks and fixture anchoring are authored")
	for data: Array in [
			[&"sofa", Rect2(0, 0, 68, 34), Vector2(34, 34),
				Rect2(5, 28, 58, 6), Rect2(1, 1, 66, 33), [&"floor"]],
			[&"plant", Rect2(0, 0, 22, 32), Vector2(11, 32),
				Rect2(5, 30, 12, 2), Rect2(0, 0, 22, 32), [&"floor", &"shelf"]],
			[&"floor_lamp", Rect2(0, 0, 22, 54), Vector2(11, 54),
				Rect2(2, 49, 18, 5), Rect2(0, 0, 22, 54), [&"floor"]],
			[&"fixed_shelf", Rect2(0, 0, 46, 12), Vector2(23, 0),
				Rect2(0, 0, 46, 2), Rect2(0, 0, 46, 12), []],
			[&"framed_show_poster", Rect2(0, 0, 29, 37), Vector2(14.5, 0),
				Rect2(5, 0, 19, 37), Rect2(0, 0, 29, 37), [&"wall"]],
			[&"vintage_figure", Rect2(0, 0, 16, 18), Vector2(8, 18),
				Rect2(2, 16, 12, 2), Rect2(0, 0, 16, 18), [&"shelf"]]]:
		var item := CATALOG.find_item(data[0])
		var geometry: Resource = item.get("geometry")
		var pivot: Vector2 = data[2]
		var visual: Rect2 = item.call("visual_rect_at", pivot)
		var support: Rect2 = item.call("support_rect_at", pivot)
		var selection: Rect2 = item.call("selection_rect_at", pivot)
		_check(geometry != null and geometry.get("pivot") == pivot
				and visual == data[1] and support == data[3] and selection == data[4]
				and visual.encloses(support) and visual.encloses(selection)
				and item.allowed_surface_types == data[5],
				"%s matches approved visual, pivot, support, selection and surface types" % data[0])
	var floor := room.find_surface(&"floor")
	var sofa := CATALOG.find_item(&"sofa")
	var contact := Vector2(120, 137)
	_check(_resolver.is_eligible(room, sofa, floor, contact)
			and not _resolver.is_eligible(room, sofa, floor, contact - Vector2(0, 1))
			and (sofa.call("visual_rect_at", contact) as Rect2).position.y < floor.region.position.y,
			"upright sofa may overlap the wall while its base must clear the horizon inset")
	var poster := CATALOG.find_item(&"framed_show_poster")
	var wall := room.find_surface(&"wall")
	_check(_resolver.is_eligible(room, poster, wall, Vector2(100, 90))
			and not _resolver.is_eligible(room, poster, wall, Vector2(100, 91)),
			"mounted artwork stays within the wall")
	for pair: Array in PAIRS:
		var item := CATALOG.find_item(pair[0])
		var surface := room.find_surface(pair[1])
		var legal: Rect2 = _resolver.legal_anchors(room, item, surface)
		var all_open := legal.has_area()
		for x: float in [0.05, 0.5, 0.95]:
			for y: float in [0.05, 0.5, 0.95]:
				var anchor := legal.position + Vector2(x, y) * legal.size
				var normalized := surface.coordinates_at(anchor)
				var direct: Variant = _resolver.resolve(room, item, anchor, 0.0)
				all_open = all_open and _resolver.is_eligible_coordinates(room, item, surface, normalized) \
						and direct.is_valid() and not direct.snapped and direct.surface == surface \
						and direct.anchor.distance_to(surface.anchor_at(normalized)) < 0.001
		_check(all_open, "%s/%s interior anchors agree with direct and normalized eligibility" % pair)
		var request := legal.position + Vector2(-2.0, legal.size.y * 0.5)
		var snap: Variant = _resolver.resolve(room, item, request, 3.0)
		_check(snap.is_valid() and snap.snapped and snap.surface == surface
				and _resolver.is_eligible_coordinates(room, item, surface, surface.coordinates_at(snap.anchor))
				and not _resolver.resolve(room, item, request, 1.0).is_valid(),
				"%s/%s nearest legal snap and rejected distant request" % pair)


func _wire(snapshot: Dictionary) -> Dictionary:
	return JSON.parse_string(JSON.stringify(snapshot)) as Dictionary


func _slots(directory: String) -> Array[String]:
	return [FileAccess.get_file_as_string(directory.path_join(SaveRepository.CURRENT)),
			FileAccess.get_file_as_string(directory.path_join(SaveRepository.BACKUP))]


func _write_slot(directory: String, filename: String, raw: String) -> void:
	var file := FileAccess.open(directory.path_join(filename), FileAccess.WRITE)
	file.store_string(raw)
	file.close()


func _check_furniture_supports(tree: SceneTree) -> void:
	var layout_path := "res://scripts/domain/furniture_layout.gd"
	var layout: Variant = load(layout_path) if ResourceLoader.exists(layout_path) else null
	var original := CATALOG.room
	var top := original.find_surface(&"shelf")
	var wall := original.find_surface(&"wall")
	var coordinates := Vector2(0.25, 0.5)
	var pivot := Vector2(184, 62)
	var target := Vector2(110, 74)
	var delta := target - pivot
	for version: int in [1, 2, 3]:
		var directory := "user://shelf-v%d" % version
		DirAccess.make_dir_recursive_absolute(directory)
		var seed := SaveState.initial(CATALOG).encode()
		seed.schema_version = version
		if version < 3:
			seed.erase("personalization")
		if version == 1:
			seed.erase("completed_dialogue_episode_ids")
		seed.placements = [{"item_id":"plant", "room_id":"living_room", "surface_id":"shelf",
				"x":0.25, "y":0.5, "order":3}]
		var raw := JSON.stringify(seed, "  ")
		_write_slot(directory, SaveRepository.CURRENT, raw)
		_write_slot(directory, SaveRepository.BACKUP, raw)
		var session := GameSession.new(CATALOG, SaveRepository.new(CATALOG, directory))
		var loaded := await session.continue_game()
		var before := session.snapshot()
		_check(loaded == OK and _wire(before).placements == _wire(seed).placements
				and top.anchor_at(coordinates) == Vector2(172.5, 66) and _slots(directory) == [raw, raw],
				"v%d shelf plant loads at the original anchor without writing" % version)
		if layout == null:
			_check(original.fixed_item_ids.has(&"fixed_shelf")
					and await session.place_item(&"fixed_shelf", &"wall", wall.coordinates_at(target)) == ERR_INVALID_PARAMETER
					and _slots(directory) == [raw, raw], "v%d legacy shelf remains fixed" % version)
			continue
		var moved: RoomDefinition = layout.preview_move(CATALOG, before.placements, &"fixed_shelf", &"wall", target)
		_check(moved != null and moved.find_surface(&"shelf").anchor_at(coordinates) == Vector2(98.5, 78)
				and moved.find_surface(&"shelf").contact_region() == Rect2(89, 74, 42, 8)
				and moved.landmark_rect(&"fixed_shelf").position == Vector2(161, 62) + delta
				and moved.fixed_anchor(&"fixed_shelf") == target,
				"v%d moving a support translates its contact, landmark and plant together" % version)
		for invalid: Vector2 in [Vector2(120, 12), Vector2(35, 70), Vector2(18, 60), Vector2(170, 126), Vector2.INF]:
			_check(layout.preview_move(CATALOG, before.placements, &"fixed_shelf", &"wall", invalid) == null,
					"reject unsafe group anchor %s" % invalid)
		_check(layout.preview_move(CATALOG, before.placements, &"fixed_shelf", &"floor", target) == null
				and layout.preview_move(CATALOG, before.placements, &"fixed_shelf", &"shelf", target) == null,
				"a shelf cannot rest on the floor or on itself")
		_check(top.region == Rect2(161, 62, 46, 8) and top.contact_region() == Rect2(163, 62, 42, 8)
				and original.fixed_anchor(&"fixed_shelf") == pivot
				and original.landmark_rect(&"fixed_shelf") == Rect2(161, 62, 46, 12)
				and _wire(before).placements == _wire(seed).placements and session.snapshot() == before
				and _slots(directory) == [raw, raw], "preview leaves catalog, session and both slots intact")
		if SaveState.SCHEMA_VERSION >= 4:
			await _check_support_save(tree, session, directory, raw)

	if layout != null:
		await _check_support_input(tree)


func _check_support_save(tree: SceneTree, session: Variant, directory: String, raw: String) -> void:
	var wall := CATALOG.room.find_surface(&"wall")
	var original: Dictionary = session.snapshot()
	_check(await session.place_item(&"fixed_shelf", &"wall", wall.coordinates_at(Vector2(184, 62))) == OK
			and await session.place_item(&"fixed_shelf", &"wall", wall.coordinates_at(Vector2(35, 65))) == ERR_INVALID_PARAMETER
			and _slots(directory) == [raw, raw], "no-op and invalid shelf moves cannot upgrade saves")
	var home: Variant = _normalized_home()
	var host := _attach(tree, home, Vector2(390, 844))
	home.present(CATALOG, session)
	await _frames(tree)
	var room: Variant = home.get_node("%Room")
	_click(home, room.canvas_point(Vector2(184, 66)))
	await _frames(tree)
	_click(home, room.canvas_point(Vector2(110, 74)))
	var moved: Dictionary = session.snapshot()
	_check(moved.schema_version == 4 and moved.revision == original.revision + 1
			and moved.placements == original.placements and moved.owned_item_ids == original.owned_item_ids
			and room.find_item(Vector2(98.5, 65)) == CATALOG.find_item(&"plant")
			and _slots(directory)[1] == raw, "Home commits the first shelf move with exact legacy backup")
	var reopened := GameSession.new(CATALOG, SaveRepository.new(CATALOG, directory))
	_check(await reopened.continue_game() == OK and _wire(reopened.snapshot()) == _wire(moved),
			"moved shelf survives a save round trip")
	var slots := _slots(directory)
	_check(await session.return_item(&"fixed_shelf") == ERR_INVALID_PARAMETER
			and _slots(directory) == slots, "occupied shelf requires explicit group confirmation")
	_click(home, room.canvas_point(Vector2(110, 78)))
	await home._return_selected()
	_check(home.get_node("HUD/ReturnItem").text == "DECOR_STORE_ALL"
			and _slots(directory) == slots, "first storage tap only requests confirmation")
	if FIXTURE.has_local_paint():
		_check_actions(home, ["HUD/CancelStore", "HUD/ReturnItem", "%FurnitureTab"], 1.0, "when storing a group")
		_check(not home.get_node("%Personalize").is_visible_in_tree()
				and home.get_node("HUD/SelectionHint").text.contains(tr("ITEM_PLANT")),
				"the confirmation identifies the affected child and suspends painting")
		home.get_node("HUD/CancelStore").pressed.emit()
		await _frames(tree)
		_check(_slots(directory) == slots and session.snapshot() == moved
				and not FIXTURE.stored_keys(home).has("ITEM_PLANT")
				and not FIXTURE.stored_keys(home).has("ITEM_FIXED_SHELF"),
				"cancelling group storage preserves both poses and leaves no tray tiles")
		_click(home, room.canvas_point(Vector2(110, 78)))
		await home._return_selected()
	await home._return_selected()
	var stored: Dictionary = session.snapshot()
	_check(stored.schema_version == 4 and stored.furniture.fixed_shelf == {"stored": true}
			and stored.placements.is_empty() and stored.owned_item_ids == original.owned_item_ids
			and stored.revision == moved.revision + 1 and _slots(directory)[1] == slots[0]
			and room.catalog.room.find_surface(&"shelf") == null
			and FIXTURE.stored_keys(home).size() == 4 + int(CATALOG.find_item(&"cabinet") != null), "confirmed group returns to inventory once")
	var bad := stored.duplicate(true)
	bad.placements = moved.placements
	_check(SaveState.decode(bad, CATALOG) == null, "stored shelf cannot have floating decorations")
	for invalid: Variant in [null, [], {"unknown": {"stored": true}}, {"fixed_shelf": {"stored": 1}},
			{"fixed_shelf": {"surface_id":"wall", "x":-1, "y":0.5}}]:
		bad = stored.duplicate(true)
		bad.furniture = invalid
		_check(SaveState.decode(bad, CATALOG) == null, "invalid v4 furniture rejected")
	_check(await reopened.place_item(&"fixed_shelf", &"wall", Vector2(0.5, 0.5)) == ERR_BUSY
			and _wire(reopened.snapshot()) == _wire(stored), "stale shelf write adopts winning stored state")
	_check(await session.place_item(&"plant", &"shelf", Vector2(0.5, 0.5)) == ERR_INVALID_PARAMETER,
			"stored support unavailable to new writes")
	await home._return_selected()
	_check(session.snapshot().placements == moved.placements
			and session.snapshot().revision == stored.revision + 1 and not session.can_undo_furniture()
			and room.find_item(Vector2(98.5, 65)) == CATALOG.find_item(&"plant"),
			"undo restores the group in a new revision")
	_check(await session.return_item(&"fixed_shelf", true) == OK and await session.continue_game() == OK
			and session.snapshot().furniture.fixed_shelf.stored, "stored shelf remains stored after reload")
	home.present(CATALOG, session)
	home._select_item(CATALOG.find_item(&"fixed_shelf"))
	await _frames(tree)
	_click(home, room.canvas_point(Vector2(155, 68)))
	_check(room.catalog.room.fixed_anchor(&"fixed_shelf").is_equal_approx(Vector2(155, 68))
			and await session.place_item(&"plant", &"shelf", Vector2(0.5, 0.5)) == OK
			and not session.can_undo_furniture(), "remount accepts decorations and invalidates stale undo")
	_check(await session.start_new_game(session.replacement_token()) == OK
			and await session.continue_game() == OK and session.snapshot().furniture == {},
			"confirmed reset does not strand a v4 backup behind a lower schema")
	host.queue_free()
	await _frames(tree)


func _check_support_input(tree: SceneTree) -> void:
	var scene := load("res://experiments/home/shelf_preview.tscn") as PackedScene
	_check(scene != null, "support study loads with the new layout model")
	if scene == null:
		return
	var room: Variant = scene.instantiate()
	var host := _attach(tree, room, Vector2(390, 844))
	await _frames(tree)
	var mouse := InputEventMouseButton.new()
	mouse.button_index = MOUSE_BUTTON_LEFT
	mouse.position = room.camera.view_point(Vector2(110, 74))
	mouse.pressed = true
	room._gui_input(mouse)
	mouse.pressed = false
	room._gui_input(mouse)
	var plant := CATALOG.find_item(&"plant")
	var figure := CATALOG.find_item(&"vintage_figure")
	_check(room.find_item(Vector2(98.5, 65)) == plant and room.find_item(Vector2(121.5, 68)) == figure
			and room.find_item(Vector2(172.5, 55)) == null, "mouse move updates both decorations and hit targets")
	var touch := InputEventScreenTouch.new()
	touch.index = 2
	touch.position = room.camera.view_point(Vector2(110, 79))
	touch.pressed = true
	room._gui_input(touch)
	var drag := InputEventScreenDrag.new()
	drag.index = touch.index
	drag.position = room.camera.view_point(Vector2(145, 85))
	room._gui_input(drag)
	_check(room.catalog.room.fixed_anchor(&"fixed_shelf").is_equal_approx(Vector2(145, 80)),
			"touch preview preserves grab offset")
	touch.position = drag.position
	touch.pressed = false
	touch.canceled = true
	room._gui_input(touch)
	_check(room.catalog.room.fixed_anchor(&"fixed_shelf").is_equal_approx(Vector2(110, 74))
			and room.find_item(Vector2(98.5, 65)) == plant, "canceled group drag restores the last confirmed layout")
	host.queue_free()
	await _frames(tree)


func _check_cabinet(tree: SceneTree) -> void:
	var directory := "user://ch13-cabinet"
	DirAccess.make_dir_recursive_absolute(directory)
	var seed := SaveState.initial(CATALOG).encode()
	var raw := JSON.stringify(seed)
	_write_slot(directory, SaveRepository.CURRENT, raw)
	_write_slot(directory, SaveRepository.BACKUP, raw)
	var session: Variant = GameSession.new(CATALOG, SaveRepository.new(CATALOG, directory))
	_check(await session.continue_game() == OK, "load v3 before introducing a cabinet")
	var home: Variant = _normalized_home()
	var host := _attach(tree, home, Vector2(390, 844))
	home.present(CATALOG, session)
	await _frames(tree)
	var room: Variant = home.get_node("%Room")
	var slots: Control = home.get_node("%Slots")
	if FIXTURE.has_local_paint():
		_check(slots.get_child_count() == 4 and not FIXTURE.stored_keys(home).has("ITEM_FIXED_SHELF")
				and home.get_node("%Inventory").is_placed(CATALOG.find_item(&"fixed_shelf")),
				"mounted shelf is selectable in the room only")
	elif FIXTURE.has_dock():
		_check(slots.get_child_count() == 5 and FIXTURE.item_key(slots.get_child(4)) == "ITEM_FIXED_SHELF",
				"mounted shelf follows all four available objects")
	var floor_area := CATALOG.room.find_surface(&"floor")
	var wall := CATALOG.room.find_surface(&"wall")
	var pivot := Vector2(172, 152)
	var cabinet := CATALOG.find_item(&"cabinet")
	home._select_item(cabinet)
	# Resolve in the selection frame. A wrapped status panel must not swallow
	# the next pointer event while its hidden container is being laid out.
	var preview: Variant = home._resolve_target(room.canvas_point(pivot))
	home.cancel_interaction()
	_check(FIXTURE.stored_keys(home).size() == 4 and preview.is_valid()
			and room.catalog.room.find_surface(&"cabinet_top") == null
			and await session.place_item(&"plant", &"cabinet_top", Vector2(0.5, 0.5)) == ERR_INVALID_PARAMETER
			and await session.place_item(&"cabinet", &"wall", Vector2(0.5, 0.5)) == ERR_INVALID_PARAMETER
			and _slots(directory) == [raw, raw], "cancel and invalid mounts leave v3 and both slots intact")
	var bad := seed.duplicate(true)
	bad.placements = [{"item_id":"plant","surface_id":"cabinet_top","room_id":"living_room","x":0.5,"y":0.5,"order":0}]
	_check(SaveState.decode(bad, CATALOG) == null, "legacy saves cannot refer to a stored cabinet top")
	home._select_item(cabinet)
	_click(home, room.canvas_point(pivot))
	await _frames(tree)
	var mounted: Dictionary = session.snapshot()
	_check(mounted.schema_version == 4 and mounted.owned_item_ids.count(&"cabinet") == 1
			and mounted.revision == seed.revision + 1 and _slots(directory)[1] == raw
			and FIXTURE.stored_keys(home) == ["ITEM_SOFA", "ITEM_PLANT", "ITEM_FLOOR_LAMP"]
			and room.find_item(Vector2(172, 136)) == cabinet,
			"first cabinet placement grants exactly one piece and keeps the v3 backup")
	_check(await session.place_item(&"plant", &"shelf", Vector2(0.25, 0.5)) == OK, "place on the mounted shelf")
	home.present(CATALOG, session)
	await _frames(tree)
	_click(home, room.canvas_point(Vector2(172, 50)))
	_click(home, room.canvas_point(Vector2(162, 118)))
	await _frames(tree)
	var transferred: Dictionary = session.snapshot()
	_check(transferred.placements.size() == 1 and transferred.placements[0].surface_id == &"cabinet_top"
			and room.find_item(Vector2(162, 106)) == CATALOG.find_item(&"plant"),
			"two taps transfer a plant from the shelf to the cabinet")
	var before := _slots(directory)
	_check(await session.place_item(&"sofa", &"floor", floor_area.coordinates_at(pivot)) == ERR_INVALID_PARAMETER
			and await session.place_item(&"fixed_shelf", &"wall", wall.coordinates_at(Vector2(162, 99))) == ERR_INVALID_PARAMETER
			and await session.return_item(&"cabinet") == ERR_INVALID_PARAMETER
			and _slots(directory) == before, "body and carried plant block conflicts without partial writes")
	var destination := Vector2(102, 162)
	_check(await session.place_item(&"cabinet", &"floor", floor_area.coordinates_at(destination)) == OK
			and await session.continue_game() == OK
			and _wire(session.snapshot()).placements == _wire(transferred).placements,
			"cabinet motion and reload preserve local decoration coordinates")
	home.present(CATALOG, session)
	await _frames(tree)
	_check(room.find_item(Vector2(92, 114)) == CATALOG.find_item(&"plant")
			and room.find_item(Vector2(162, 106)) == null, "child hit area follows the cabinet after reload")
	_check(await session.return_item(&"cabinet", true) == OK and session.snapshot().placements.is_empty()
			and session.snapshot().owned_item_ids.count(&"cabinet") == 1, "confirmed storage returns the group once")
	bad = session.snapshot()
	bad.placements = transferred.placements
	_check(SaveState.decode(bad, CATALOG) == null, "no floating decoration on an explicitly stored cabinet")
	_check(await session.undo_furniture() == OK and await session.continue_game() == OK
			and _wire(session.snapshot()).placements == _wire(transferred).placements, "undo restores the complete group")
	home.present(CATALOG, session)
	await _frames(tree)
	_click(home, room.canvas_point(Vector2(92, 114)))
	_click(home, room.canvas_point(Vector2(184, 66)))
	_check(session.snapshot().placements[0].surface_id == &"shelf"
			and await session.return_item(&"cabinet") == OK, "transfer back frees the empty cabinet")
	_check(await session.complete_activity(&"davi_show_poster") == OK
			and await session.complete_activity(&"nataliana_lake_creature") == OK
			and await session.place_item(&"cabinet", &"floor", floor_area.coordinates_at(destination)) == OK
			and await session.place_item(&"plant", &"cabinet_top", Vector2(0.28, 0.5)) == OK,
			"remount accepts decorations while preserving earned rewards")
	before = _slots(directory)
	_check(not session.can_place_decoration(&"vintage_figure", &"cabinet_top", Vector2(0.28, 0.5))
			and await session.place_item(&"vintage_figure", &"cabinet_top", Vector2(0.28, 0.5)) == ERR_INVALID_PARAMETER
			and _slots(directory) == before, "preview and commit reject overlapping decorations")
	_check(await session.place_item(&"vintage_figure", &"cabinet_top", Vector2(0.72, 0.5)) == OK
			and await session.place_item(&"cabinet", &"floor", floor_area.coordinates_at(pivot)) == OK
			and await session.continue_game() == OK and session.snapshot().placements.size() == 2
			and session.snapshot().owned_item_ids.count(&"vintage_figure") == 1,
			"cabinet carries both the plant and earned miniature exactly once")
	_check(await session.start_new_game(session.replacement_token()) == OK, "start fresh with cabinet available")
	home.present(CATALOG, session)
	await _frames(tree)
	_check(FIXTURE.stored_keys(home).size() == 4 and room.catalog.room.find_surface(&"cabinet_top") == null
			and session.snapshot().schema_version == 4, "reset retains backup version and restores the stored cabinet")
	host.queue_free()
	await _frames(tree)


func _check_authoritative_writes() -> void:
	var directory := "user://ch13-writes"
	DirAccess.make_dir_recursive_absolute(directory)
	var session := GameSession.new(CATALOG, SaveRepository.new(CATALOG, directory))
	_check(await session.start_new_game() == OK and await session.complete_activity(&"davi_show_poster") == OK
			and await session.complete_activity(&"nataliana_lake_creature") == OK
			and await session.complete_episode(&"episode_davi_rehearsal") == OK,
			"authoritative placement fixture owns both original rewards and a completed dialogue")
	var before := session.snapshot()
	var original_bytes := _slots(directory)
	for coordinates: Vector2 in [Vector2(0.5, 0), Vector2(0.5, 1), Vector2(0.1, 0.5), Vector2(INF, 0.5)]:
		_check(await session.place_item(&"sofa", &"floor", coordinates) == ERR_INVALID_PARAMETER
				and session.snapshot() == before and _slots(directory) == original_bytes,
				"new write cannot bypass the same support/round-trip predicate: %s" % coordinates)
	_check(await session.place_item(&"sofa", &"wall", Vector2(0.5, 0.5)) == ERR_INVALID_PARAMETER
			and await session.place_item(&"fixed_shelf", &"shelf", Vector2(0.5, 0.5)) == ERR_INVALID_PARAMETER
			and _slots(directory) == original_bytes, "incompatible and fixed items cannot bypass the new rule")
	for pair: Array in PAIRS:
		var item := CATALOG.find_item(pair[0])
		var surface := CATALOG.room.find_surface(pair[1])
		var legal: Rect2 = _resolver.legal_anchors(CATALOG.room, item, surface)
		var requested := legal.get_center() + Vector2(0, legal.size.y * 0.12)
		if CATALOG.find_item(&"cabinet") != null and surface.surface_id == &"shelf":
			requested.x = 172.5 if item.item_id == &"plant" else 195.5
		var preview: Variant = _resolver.resolve(CATALOG.room, item, requested, 0.0)
		var prior := session.snapshot()
		var old_raw := _slots(directory)[0]
		var result := await session.place_item(item.item_id, surface.surface_id, surface.coordinates_at(preview.anchor))
		var after := session.snapshot()
		var record: Dictionary = after.placements.back()
		_check(result == OK and preview.is_valid() and record.item_id == item.item_id
				and surface.anchor_at(Vector2(record.x, record.y)).distance_to(preview.anchor) < 0.001
				and after.revision == prior.revision + 1 and after.owned_item_ids == prior.owned_item_ids
				and after.completed_activity_ids == prior.completed_activity_ids
				and after.completed_dialogue_episode_ids == prior.completed_dialogue_episode_ids
				and _slots(directory)[1] == old_raw,
				"%s/%s writes exactly the preview, one revision and exact backup" % pair)
	var competitor := GameSession.new(CATALOG, SaveRepository.new(CATALOG, directory))
	_check(await competitor.continue_game() == OK, "reopens revised geometry save")
	_check(await competitor.place_item(&"sofa", &"floor", Vector2(0.5, 0.5)) == OK
			and await session.place_item(&"floor_lamp", &"floor", Vector2(0.5, 0.5)) == ERR_BUSY
			and _wire(session.snapshot()) == _wire(competitor.snapshot()), "CAS adopts the winning placement without overwriting it")


func _check_legacy(tree: SceneTree) -> void:
	for version: int in [1, 2]:
		var directory := "user://ch13-legacy-%d" % version
		DirAccess.make_dir_recursive_absolute(directory)
		var seed := SaveState.initial(CATALOG).encode()
		seed.schema_version = version
		seed.erase("personalization")
		seed.revision = 8
		seed.placements = [
			{"item_id":"sofa", "room_id":"living_room", "surface_id":"floor", "x":0.5, "y":0.0, "order":3},
			{"item_id":"plant", "room_id":"living_room", "surface_id":"floor", "x":0.5, "y":1.0, "order":4},
			{"item_id":"floor_lamp", "room_id":"living_room", "surface_id":"floor", "x":0.75, "y":0.8, "order":7},
		]
		if version == 1:
			seed.erase("completed_dialogue_episode_ids")
		var raw := JSON.stringify(seed, "  ")
		_write_slot(directory, SaveRepository.CURRENT, raw)
		_write_slot(directory, SaveRepository.BACKUP, raw)
		var session := GameSession.new(CATALOG, SaveRepository.new(CATALOG, directory))
		_check(await session.continue_game() == OK and _slots(directory) == [raw, raw],
				"valid schema-%d legacy geometry loads with byte-exact untouched slots" % version)
		var home := HOME.instantiate()
		var host := _attach(tree, home, Vector2(390, 844))
		home.present(CATALOG, session)
		await _frames(tree)
		var room: Variant = home.get_node("%Room")
		var saved := session.snapshot()
		var available := FIXTURE.stored_keys(home)
		var expected := ["ITEM_SOFA", "ITEM_PLANT"]
		if CATALOG.find_item(&"cabinet") != null:
			expected.append("ITEM_CABINET")
		_check(saved.placements.size() == 3 and room.placements.size() == 1
				and room.placements[0].item_id == &"floor_lamp"
				and available == expected and _slots(directory) == [raw, raw],
				"invalid support and exclusive legacy anchors remain saved and owned but are available for repair")
		_check(await session.place_item(&"sofa", &"floor", Vector2(0.5, 0.0)) == ERR_INVALID_PARAMETER
				and _slots(directory) == [raw, raw], "same invalid legacy position cannot be newly written")
		# An unrelated successful mutation preserves both invalid legacy records.
		_check(await session.place_item(&"floor_lamp", &"floor", Vector2(0.7, 0.6)) == OK
				and session.snapshot().placements.slice(0, 2) == saved.placements.slice(0, 2),
				"unrelated mutation preserves uncorrected legacy placements")
		# Explicit inventory selection exposes the invalid record's return action.
		home.present(CATALOG, session)
		await _frames(tree)
		home._select_item(CATALOG.find_item(&"plant"))
		await _frames(tree)
		var return_button: Button = home.get_node("%HUD/ReturnItem")
		var before_return := session.snapshot()
		_check(return_button.visible, "legacy invalid record can be explicitly returned from inventory")
		return_button.pressed.emit()
		await _frames(tree)
		var returned := session.snapshot()
		_check(returned.placements.size() == 2 and returned.owned_item_ids == before_return.owned_item_ids
				and returned.revision == before_return.revision + 1
				and returned.placements[0] == before_return.placements[0],
				"explicit return removes only the selected invalid legacy record")
		home._select_item(CATALOG.find_item(&"sofa"))
		home.get_node("%RoomViewButton").pressed.emit()
		await _frames(tree)
		var floor := CATALOG.room.find_surface(&"floor")
		var target: Vector2 = floor.anchor_at(Vector2(0.5, 0.5))
		_click(home, room.canvas_point(target))
		await _frames(tree)
		var repaired := session.snapshot()
		if ResourceLoader.exists("res://scripts/domain/surface_grid.gd"):
			var destination: Dictionary = room.grid.target(&"sofa", target)
			_check(repaired.schema_version == 5 and repaired.revision == returned.revision + 1
					and repaired.placements == returned.placements.slice(1)
					and repaired.grid.sofa.surface_id == &"floor"
					and Vector2i(repaired.grid.sofa.column, repaired.grid.sofa.row) == destination.at.cell,
					"explicit reposition replaces only the invalid record with a legal grid destination")
		else:
			_check(repaired.schema_version == preload("res://tests/narrative_fixture.gd").schema_version()
					and repaired.revision == returned.revision + 1
					and repaired.placements.size() == 2 and repaired.placements.back().item_id == &"sofa"
					and floor.anchor_at(Vector2(repaired.placements.back().x, repaired.placements.back().y)).distance_to(target) < 0.01,
					"explicit reposition replaces one invalid record with legal normalized geometry")
		var latest := _slots(directory)
		var loaded := GameSession.new(CATALOG, SaveRepository.new(CATALOG, directory))
		_check(await loaded.continue_game() == OK and _wire(loaded.snapshot()) == _wire(repaired) and _slots(directory) == latest,
				"reopen repaired placement without migration-only writes")
		# Use a corrupt primary and the original valid legacy backup to verify
		# recovery restores the source bytes, not a relocated or upgraded save.
		_write_slot(directory, SaveRepository.CURRENT, "{broken")
		_write_slot(directory, SaveRepository.BACKUP, raw)
		var repo := SaveRepository.new(CATALOG, directory)
		_check(await repo.load_state(false) == OK and repo.status == SaveRepository.Status.RECOVERED
				and _slots(directory) == ["{broken", raw], "read-only recovery leaves the incompatible geometry bytes untouched")
		_check(await repo.load_state() == OK and _slots(directory) == [raw, raw]
				and repo.loaded_state.placements.size() == 3, "explicit repair restores the precise legacy backup")
		host.queue_free()
		await _frames(tree)


func _check_actions(home: Control, paths: Array, scale_factor: float, context: String) -> void:
	var targets: Array[Rect2] = []
	for path: String in paths:
		var action := home.get_node(path) as Button
		var rect := action.get_global_rect()
		var clear := action.is_visible_in_tree() and home.get_global_rect().encloses(rect)
		for previous in targets:
			clear = clear and not rect.intersects(previous)
		_check(clear and minf(rect.size.x, rect.size.y) * scale_factor >= 44.0,
				"%s has a visible, separate 44 px touch target %s" % [path, context])
		targets.append(rect)


func _check_camera_and_access(tree: SceneTree) -> void:
	var directory := "user://ch13-camera"
	DirAccess.make_dir_recursive_absolute(directory)
	var session := GameSession.new(CATALOG, SaveRepository.new(CATALOG, directory))
	await session.start_new_game()
	await session.complete_activity(&"davi_show_poster")
	await session.complete_activity(&"nataliana_lake_creature")
	var home := _normalized_home()
	var host := _attach(tree, home, Vector2(390, 844))
	home.present(CATALOG, session)
	await _frames(tree)
	var room: Variant = home.get_node("%Room")
	var view: Button = home.get_node("%RoomViewButton")
	var edit: Button = home.get_node("%EditRoom")
	var inventory: Button = home.get_node("%InventoryButton")
	var nav: Button = home.get_node("%ToNeighborhood")
	var tray: Control = home.get_node("%Inventory")
	var dock := FIXTURE.has_dock()
	if dock:
		_check(not inventory.button_pressed and not tray.visible and not home.get_node("HUD/Zoom").visible
				and not home.get_node("%Personalize").visible and not home.get_node("HUD/Feedback").visible,
				"Home starts with contextual controls and passive feedback hidden")
	for screen: Vector2 in VIEWPORTS:
		host.size = screen * (360.0 / minf(screen.x, screen.y))
		await _frames(tree)
		room.reset_camera()
		var full: Rect2 = room.overview_rect()
		var expected_scale := minf(room.size.x / 240.0, room.size.y / 180.0)
		var expected_zoom := 1.0
		var initial: Rect2 = room.image_rect()
		_check(full.size.is_equal_approx(Vector2(240, 180) * expected_scale)
				and room.camera.zoom == expected_zoom and initial == full,
				"full-room fit and exact initial decoration zoom at %s" % screen)
		var sample := Vector2(107.5, 84.0)
		_check(room.room_point(room.canvas_point(sample)).distance_to(sample) < 0.0001,
				"camera mapping round-trip at %s" % screen)
		var hud_rect := nav.get_global_rect()
		var original := session.snapshot()
		var edit_access := _coverage(home, room)
		room.pan_by(Vector2(85, 30))
		_check(room.image_rect() == initial and session.snapshot() == original,
				"initial fit cannot pan or write at %s" % screen)
		if screen.x < screen.y:
			_check(edit_access[0] == edit_access[1] and edit_access[2][&"window"] == "9/9"
					and edit_access[2][&"fixed_shelf"] == "9/9",
					"initial portrait fit exposes all sampled anchors and both landmarks at %s" % screen)
		if dock:
			var scale_factor := minf(screen.x, screen.y) / 360.0
			_check_actions(home, ["%ToNeighborhood", "%InventoryButton", "%RoomViewButton", "%SettingsButton"],
					scale_factor, "at rest on %s" % screen)
			if screen.x < screen.y:
				_check(hud_rect.end.x <= inventory.position.x and inventory.get_rect().end.x <= view.position.x
						and inventory.position.y > home.size.y / 2,
						"Vila, Decorar and Ver sala are ordered at the bottom on %s" % screen)
			inventory.button_pressed = true
			await _frames(tree)
			var actions := ["%Done", "HUD/Zoom/ZoomIn", "HUD/Zoom/ZoomOut"]
			if FIXTURE.has_local_paint():
				_check(not home.get_node("%Personalize").is_visible_in_tree()
						and not home.get_node("%FurnitureTab").is_visible_in_tree(),
						"no global paint or close button before selection at %s" % screen)
			else:
				actions.append_array(["%Personalize", "%FurnitureTab"])
			_check_actions(home, actions, scale_factor, "while decorating on %s" % screen)
			_check(tray.is_visible_in_tree() and not nav.is_visible_in_tree() and room.image_rect() == initial
					and session.snapshot() == original, "opening the drawer preserves framing and save at %s" % screen)
			if screen in [Vector2(320, 568), Vector2(390, 844)]:
				var exposed := _coverage(home, room)
				_check(exposed[0] == exposed[1] and exposed[2][&"window"] == "9/9"
						and exposed[2][&"fixed_shelf"] == "9/9",
						"drawer leaves all sampled anchors and landmarks visible at %s" % screen)
			if FIXTURE.has_local_paint():
				_click(home, room.canvas_point(Vector2(184, 66)))
				await _frames(tree)
				_check_actions(home, ["HUD/ReturnItem", "%Personalize", "%FurnitureTab"],
						scale_factor, "on the selected shelf at %s" % screen)
				home.get_node("%FurnitureTab").pressed.emit()
				await _frames(tree)
				_check(room.selected == null and session.snapshot() == original,
						"closing shelf actions preserves the room at %s" % screen)
		inventory.button_pressed = false
		await _frames(tree)
		_check(room.image_rect() == initial and nav.get_global_rect() == hud_rect and not tray.visible,
				"tray collapse is not a camera event at %s" % screen)
		home._select_item(CATALOG.find_item(&"sofa"))
		_check(room.image_rect() == initial and nav.get_global_rect() == hud_rect, "selection does not pan or zoom at %s" % screen)
		home.cancel_interaction()
		room.zoom_at(20.0, room.get_global_rect().get_center())
		var maxed: Rect2 = room.image_rect()
		room.zoom_at(20.0, room.get_global_rect().get_center())
		_check(room.image_rect() == maxed and room.camera.zoom > 1.0,
				"zoom saturates at a finite limit at %s" % screen)
		for displacement: Vector2 in [Vector2(10000, 10000), Vector2(-20000, -20000)]:
			room.pan_by(displacement)
			var frame: Rect2 = room.image_rect()
			_check(_bounded(frame.position.x, frame.size.x, room.size.x)
					and _bounded(frame.position.y, frame.size.y, room.size.y),
					"pan clamps both logical axes at %s: %s" % [screen, displacement])
		var remembered: Rect2 = room.image_rect()
		view.pressed.emit()
		await _frames(tree)
		var overview_access := _coverage(home, room)
		_check(overview_access[0] == overview_access[1],
				"all 150 representative legal anchors are accessible in overview at %s" % screen)
		_check(room.image_rect() == full and edit.visible and not nav.is_visible_in_tree() and not tray.visible,
				"overview presents the whole room and fixed exit at %s" % screen)
		room.pan_by(Vector2(90, 70))
		room.zoom_at(2.0, room.get_global_rect().get_center())
		_check(room.image_rect() == full and session.snapshot() == original,
				"overview ignores camera controls without writing at %s" % screen)
		print("CH13 viewport ", screen, ": sampled visible legal anchors (edit, overview, total) ",
				edit_access[0], ", ", overview_access[0], ", ", overview_access[1], "; landmarks (edit, overview) ",
				edit_access[2], ", ", overview_access[2])
		# Use the actual overview UI and valid support geometry for every item and
		# surface pair, including tap placement and a nonzero grab to reposition.
		for pair: Array in PAIRS:
			var item := CATALOG.find_item(pair[0])
			var surface := CATALOG.room.find_surface(pair[1])
			var legal: Rect2 = _resolver.legal_anchors(CATALOG.room, item, surface)
			var first := legal.position + legal.size * Vector2(0.20, 0.55)
			var second := legal.position + legal.size * Vector2(0.80, 0.65)
			home._select_item(item)
			var before := session.snapshot()
			_touch(home, 0, room.canvas_point(first), true)
			_touch(home, 0, room.canvas_point(first), false)
			await _frames(tree)
			var placed: Dictionary = room.placement_of(item)
			_check(not placed.is_empty() and placed.surface_id == surface.surface_id
					and surface.anchor_at(Vector2(placed.x, placed.y)).distance_to(first) < 0.01
					and session.snapshot().revision == before.revision + 1,
					"%s/%s real touch placement reachable through overview at %s" % [pair[0], pair[1], screen])
			if placed.is_empty():
				continue
			var hit: Rect2 = item.call("selection_rect_at", first)
			_check(room.find_item(hit.get_center()) == item and room.find_item(hit.position - Vector2(0.2, 0.2)) == null
					and room.find_item(hit.position - Vector2(0.2, 0.2), 0.5) == item,
					"%s selection region and tolerant near miss remain independent from visual/support at %s" % [pair[0], screen])
			var grab := hit.get_center() - first
			home.cancel_interaction()
			_press(home, room.canvas_point(first + grab), true)
			_move(home, room.canvas_point(second + grab))
			_press(home, room.canvas_point(second + grab), false)
			await _frames(tree)
			var moved: Dictionary = room.placement_of(item)
			_check(not moved.is_empty() and surface.anchor_at(Vector2(moved.x, moved.y)).distance_to(second) < 0.01
					and session.snapshot().revision == before.revision + 2,
					"%s/%s offset mouse drag commits new anchor at %s" % [pair[0], pair[1], screen])
			await session.return_item(item.item_id)
			home._refresh()
			await _frames(tree)
		edit.pressed.emit()
		await _frames(tree)
		_check(room.image_rect() == remembered and nav.get_global_rect() == hud_rect,
				"edit restores the remembered camera and unchanged HUD at %s" % screen)
		if not dock:
			inventory.button_pressed = true
			await _frames(tree)
	# Native input path for two contacts, cancel during orientation, and stale
	# releases. An actual browser CDP test also covers pinch input and wheel.
	host.size = Vector2(390, 844)
	await _frames(tree)
	room.reset_camera()
	home.cancel_interaction()
	var before_pinch := session.snapshot()
	var stage: Rect2 = room.get_global_rect()
	var center := stage.get_center()
	var first_contact := center - Vector2(55, 0)
	var other_contact := center + Vector2(55, 0)
	_touch(home, 0, first_contact, true)
	_touch(home, 1, other_contact, true)
	var zoom_before: float = room.camera.zoom
	_touch_move(home, 1, other_contact + Vector2(45, 0))
	_check(room.camera.zoom > zoom_before and session.snapshot() == before_pinch,
			"two-finger gesture changes magnification but not progress")
	_touch(home, 1, other_contact + Vector2(45, 0), false)
	_touch_move(home, 0, center + Vector2(20, 90))
	_touch(home, 0, center + Vector2(20, 90), false)
	_check(session.snapshot() == before_pinch and room.preview == null, "remaining pinch finger cannot become a placement")
	room.reset_camera()
	_touch(home, 0, first_contact, true)
	_touch(home, 1, other_contact, true)
	_touch_move(home, 1, other_contact + Vector2(30, 0))
	host.size = Vector2(844, 390)
	await _frames(tree)
	var after_rotate: Rect2 = room.image_rect()
	_touch_move(home, 1, Vector2(400, 190))
	_touch(home, 1, Vector2(400, 190), false)
	_touch(home, 0, Vector2(280, 250), false)
	_check(room.image_rect() == after_rotate and session.snapshot() == before_pinch and room.preview == null,
			"orientation cancels active pinch, including stale movement and releases")
	# A real furniture drag transitions to a camera-only gesture on a second
	# contact; subsequent releases must not commit the prospective placement.
	await session.place_item(&"sofa", &"floor", Vector2(0.5, 0.7))
	home._refresh()
	await _frames(tree)
	room.reset_camera()
	var sofa := CATALOG.find_item(&"sofa")
	var sofa_anchor := CATALOG.room.find_surface(&"floor").anchor_at(Vector2(0.5, 0.7))
	var grab: Vector2 = room.canvas_point((sofa.call("selection_rect_at", sofa_anchor) as Rect2).get_center())
	var prior := session.snapshot()
	_touch(home, 0, grab, true)
	_touch_move(home, 0, grab + Vector2(-20, 10))
	_check(room.preview != null and room.drag_source == sofa, "furniture drag is active before the second contact")
	_touch(home, 1, grab - Vector2(95, 30), true)
	_touch_move(home, 1, grab - Vector2(145, 30))
	_check(room.preview == null and room.drag_source == null and room.camera.zoom > 1.0,
			"second contact replaces active furniture drag with camera zoom")
	_touch(home, 1, grab - Vector2(145, 30), false)
	_touch(home, 0, grab + Vector2(-20, 10), false)
	_check(session.snapshot() == prior and room.preview == null, "pinch cannot manufacture a furniture commit")
	# Pan from open wall through a fixed HUD control. The crossing is drained,
	# so a later release under an overlay cannot navigate or place.
	room.zoom_at(1.8, room.get_global_rect().get_center())
	var covered := nav.get_global_rect().get_center()
	var open := covered + Vector2(0, -100 if dock else 100)
	var pan_before: Rect2 = room.image_rect()
	if dock:
		_check(home._stage_is_open_at(open) and not home._stage_is_open_at(covered),
				"pan starts on stage and ends over the dock")
	_press(home, open, true)
	_move(home, covered)
	_press(home, covered, false)
	_check(room.image_rect() == pan_before and session.snapshot() == prior,
			"a room pan crossing the fixed HUD does not change the camera or save")
	host.queue_free()
	await _frames(tree)


func _bounded(origin: float, extent: float, viewport: float) -> bool:
	if extent <= viewport:
		return absf(origin - (viewport - extent) * 0.5) < 0.001
	return origin <= 0.001 and origin + extent >= viewport - 0.001


func _coverage(home: Control, room: Variant) -> Array:
	var visible := 0
	var total := 0
	for pair: Array in PAIRS:
		var item := CATALOG.find_item(pair[0])
		var surface := CATALOG.room.find_surface(pair[1])
		var legal: Rect2 = _resolver.legal_anchors(CATALOG.room, item, surface)
		for y: float in [0.1, 0.3, 0.5, 0.7, 0.9]:
			for x: float in [0.1, 0.3, 0.5, 0.7, 0.9]:
				total += 1
				if home._room_is_open_at(room.canvas_point(legal.position + legal.size * Vector2(x, y))):
					visible += 1
	var landmarks: Dictionary = {}
	for id: StringName in [&"window", &"fixed_shelf"]:
		var bounds: Rect2 = CATALOG.room.call("landmark_rect", id)
		var count := 0
		for y: float in [0.1, 0.5, 0.9]:
			for x: float in [0.1, 0.5, 0.9]:
				if home._room_is_open_at(room.canvas_point(bounds.position + bounds.size * Vector2(x, y))):
					count += 1
		landmarks[id] = "%d/9" % count
	return [visible, total, landmarks]


# Keep the normalized v1-v4 input and camera contract executable. The live
# scene's default grid, gestures and grouped saves are exercised in home_grid.gd.
func _normalized_home() -> Control:
	var home := HOME.instantiate() as Control
	if ResourceLoader.exists("res://scripts/domain/surface_grid.gd"):
		home.get_node("%Room").set("uses_surface_grid", false)
	return home


func _attach(tree: SceneTree, home: Control, extent: Vector2) -> Control:
	var host := Control.new()
	host.size = extent
	tree.root.add_child(host)
	host.add_child(home)
	home.theme = preload("res://scenes/ui/cozy_shell.tres")
	return host


func _frames(tree: SceneTree) -> void:
	await tree.process_frame
	await tree.process_frame
	await tree.process_frame


func _press(home: Control, point: Vector2, pressed: bool) -> void:
	var input := InputEventMouseButton.new()
	input.position = point
	input.global_position = point
	input.button_index = MOUSE_BUTTON_LEFT
	input.pressed = pressed
	home._input(input)


func _move(home: Control, point: Vector2) -> void:
	var input := InputEventMouseMotion.new()
	input.position = point
	input.global_position = point
	input.button_mask = MOUSE_BUTTON_MASK_LEFT
	home._input(input)


func _click(home: Control, point: Vector2) -> void:
	_press(home, point, true)
	_press(home, point, false)


func _touch(home: Control, index: int, point: Vector2, pressed: bool) -> void:
	var input := InputEventScreenTouch.new()
	input.index = index
	input.position = point
	input.pressed = pressed
	home._input(input)


func _touch_move(home: Control, index: int, point: Vector2) -> void:
	var input := InputEventScreenDrag.new()
	input.index = index
	input.position = point
	home._input(input)


# Front elevations use one scale, regardless of the depth of a floor placement.
# Reference adult: 1.70 m standing, 1.30 m seated, eye level ~1.15 m seated.
func _check_physical_scale() -> void:
	var room := CATALOG.room
	var units_per_m := 38.0
	var window := room.landmark_rect(&"window")
	var sill := (room.horizon_y - window.end.y) / units_per_m
	var head := (room.horizon_y - window.position.y) / units_per_m
	_check(sill >= 0.85 and sill < 1.15 and head > 1.90 and head <= 2.30,
			"both seated and standing eyes fall within the window opening")
	_check(window.size.x / units_per_m >= 1.0 and window.size.x / units_per_m <= 1.5,
			"window fits a residential bay")
	var shelf := (room.horizon_y - room.fixed_anchor(&"fixed_shelf").y) / units_per_m
	_check(shelf >= 1.40 and shelf <= 1.85, "shelf is within standing reach")
	var ranges := {
		&"sofa": [Vector2(1.60, 0.75), Vector2(2.10, 1.05)],
		&"floor_lamp": [Vector2(0.32, 1.35), Vector2(0.65, 1.85)],
		&"plant": [Vector2(0.30, 0.45), Vector2(0.70, 1.00)],
		&"cabinet": [Vector2(1.10, 0.75), Vector2(1.50, 1.10)],
		&"fixed_shelf": [Vector2(0.80, 0.12), Vector2(1.50, 0.36)],
		&"framed_show_poster": [Vector2(0.40, 0.60), Vector2(0.85, 1.10)],
		&"vintage_figure": [Vector2(0.12, 0.16), Vector2(0.45, 0.50)],
	}
	for item in CATALOG.items:
		_check(ranges.has(item.item_id), "every decoration has a measured size range")
		if not ranges.has(item.item_id):
			continue
		var limits: Array = ranges[item.item_id]
		var extent := item.visual_rect_at(Vector2.ZERO).size
		var metres := extent / units_per_m
		_check(metres.clamp(limits[0], limits[1]) == metres
				and item.texture.get_size() == extent * room.art_density,
				"%s has plausible real dimensions and a matching illustration" % item.item_id)
		if FIXTURE.has_local_paint():
			var paintable := item.item_id in [&"sofa", &"plant", &"fixed_shelf", &"cabinet", &"floor_lamp"]
			_check((item.get("paint_mask") != null) == paintable, "expected paintability of %s" % item.item_id)
		if item.get("paint_mask"):
			_check(item.get("paint_mask").get_size() == item.texture.get_size(), "aligned mask for %s" % item.item_id)
	_check(room.get("wall_mask").get_size() == room.background.get_size(), "aligned wall mask")
	if ResourceLoader.exists("res://assets/art/v02/ceiling.svg"):
		_check(room.get("ceiling_art") != null and room.get("ceiling_art").get_size() == Vector2(960, 880),
				"portrait ceiling reaches 220 units above the playable wall at 4x")
		_check(room.get("floor_art").get_size() == Vector2(960, 1092)
				and room.horizon_y + 1092 / room.art_density == 400,
				"continuous floor starts at the plinth and extends beyond playable y=180")
	else:
		_check(room.get("floor_art").get_size() == room.background.get_size(), "aligned floor layer")


func _check_paint_panel(tree: SceneTree) -> void:
	var directory := "user://ch13-paint"
	DirAccess.make_dir_recursive_absolute(directory)
	var session := GameSession.new(CATALOG, SaveRepository.new(CATALOG, directory))
	await session.start_new_game()
	var before := session.snapshot()
	var home := HOME.instantiate()
	var host := _attach(tree, home, Vector2(360, 639))
	home.present(CATALOG, session)
	await _frames(tree)
	var panel: Variant = home.get_node("%Paint")
	var open: Button = home.get_node("%Personalize")
	var room: Variant = home.get_node("%Room")
	if FIXTURE.has_dock():
		home.get_node("%InventoryButton").button_pressed = true
		await _frames(tree)
		if FIXTURE.has_local_paint():
			_check(not open.is_visible_in_tree(), "no room-wide palette")
			_click(home, room.canvas_point(Vector2(120, 80)))
			await _frames(tree)
			_check(open.is_visible_in_tree() and not home.get_node("HUD/ReturnItem").is_visible_in_tree(),
					"the wall offers personalization only")
		else:
			_check(open.is_visible_in_tree(), "color tab is reachable from the drawer")
	open.pressed.emit()
	await _frames(tree)
	_check(panel.visible and host.get_global_rect().encloses(panel.get_global_rect()),
			"editor fits on a short phone")
	if FIXTURE.has_local_paint():
		_check(panel._swatches.size() == 8 and panel._target == &"wall"
				and room.canvas_point(Vector2(120, 80)).y < panel.position.y,
				"eight shared swatches for the visible selected wall")
		for swatch: Button in panel._swatches:
			_check(swatch.size.x >= 50.0 and swatch.size.y >= 50.0
					and panel.get_global_rect().encloses(swatch.get_global_rect()),
					"a swatch fits the panel and remains tappable at 320 CSS px")
	else:
		_check(room.position.y + room.overview_rect().end.y <= panel.position.y,
				"editor leaves the entire room visible")
	var buttons := {}
	for button: Button in panel.find_children("*", "Button", true, false):
		buttons[button.text] = button
	panel._swatches[4].pressed.emit()
	_check(room.wall_color == Color("#97be8c") and session.snapshot() == before, "wall preview is transient")
	if FIXTURE.has_local_paint():
		_check(not buttons.has("ITEM_SOFA") and panel._swatches[4].button_pressed,
				"a swatch is checked without a second target selector")
	else:
		buttons["ITEM_SOFA"].pressed.emit()
		panel._swatches[7].pressed.emit()
		_check(room.sample_sofa and room.sofa_color == Color("#baa6d8") and room.wall_color == Color("#ffedcb"),
				"switching targets discards wall preview and displays a sample sofa")
	buttons["PAINT_CANCEL"].pressed.emit()
	_check(not panel.visible and room.position.y == 0 and session.snapshot() == before
			and room.wall_color == Color("#ffedcb") and (FIXTURE.has_local_paint() or not room.sample_sofa),
			"cancel restores camera, color and save")
	open.pressed.emit()
	panel._swatches[4].pressed.emit()
	buttons["PAINT_APPLY"].pressed.emit()
	await _frames(tree)
	var saved := session.snapshot()
	_check(saved.revision == before.revision + 1 and JSON.stringify(saved.personalization) == '{"living_room":{"wall":"sage"}}'
			and saved.placements == before.placements and room.wall_color == Color("#97be8c"),
			"applying one swatch commits once without placing furniture")
	open.pressed.emit()
	buttons["PAINT_RESTORE"].pressed.emit()
	_check(room.wall_color == Color("#ffedcb") and session.snapshot() == saved, "reset requires confirmation")
	buttons["PAINT_APPLY"].pressed.emit()
	await _frames(tree)
	_check(session.snapshot().personalization.is_empty(), "original color removes the room override")
	if FIXTURE.has_local_paint():
		home.cancel_interaction()
		home._select_item(CATALOG.find_item(&"sofa"))
		_click(home, room.canvas_point(Vector2(120, 210)))
		await _frames(tree)
		var sofa_start := session.snapshot()
		var sofa: Rect2 = room.grid.visual(&"sofa", room.grid.poses)
		_click(home, room.canvas_point(sofa.get_center()))
		await _frames(tree)
		_check(open.is_visible_in_tree() and home.get_node("HUD/ReturnItem").is_visible_in_tree()
				and not FIXTURE.stored_keys(home).has("ITEM_SOFA"), "placed sofa has two actions and no tray tile")
		open.pressed.emit()
		await _frames(tree)
		panel._swatches[7].pressed.emit()
		_check(panel._target == &"sofa" and room.finishes[&"sofa"] == Color("#baa6d8")
				and room.wall_color == Color("#ffedcb") and session.snapshot() == sofa_start
				and room.canvas_point(sofa.end).y <= panel.position.y,
				"only the placed sofa previews lilac above the editor without writing")
		buttons["PAINT_CANCEL"].pressed.emit()
		_check(room.finishes[&"sofa"] == Color("#ed806d") and session.snapshot() == sofa_start,
				"cancelling sofa color restores the original finish")
		open.pressed.emit()
		panel._swatches[5].pressed.emit()
		buttons["PAINT_APPLY"].pressed.emit()
		await _frames(tree)
		_check(_wire(session.snapshot()).personalization == {"living_room": {"sofa": "lagoon"}}
				and session.snapshot().revision == sofa_start.revision + 1
				and session.snapshot().grid == sofa_start.grid, "Apply commits exactly one local finish")
	host.queue_free()
	await _frames(tree)
