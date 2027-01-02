extends RefCounted

const GEOMETRY_FIXTURE := preload("res://tests/room_geometry_fixture.gd")
var CATALOG: ContentCatalog
const DIALOGUE := preload("res://tests/dialogue_contract.gd")
const HOME_CONTROLLER := "res://scenes/home/decoration_home.gd"
const HOME_SCENE := "res://scenes/home/home.tscn"
const PUZZLE_ID := &"davi_show_poster"
const SEARCH_ID := &"nataliana_lake_creature"
const DECORATION_VIEWPORTS := [Vector2(320, 568), Vector2(390, 844), Vector2(844, 390),
		Vector2(740, 320), Vector2(768, 1024), Vector2(1366, 768)]


class PlacementRepository extends SaveRepository:
	signal released
	var fail := false
	var suspended := false

	func save(state: SaveState) -> Error:
		if suspended:
			await released
		if fail:
			return ERR_CANT_CREATE
		return await super.save(state)


func run(tree: SceneTree, expect: Callable) -> void:
	CATALOG = GEOMETRY_FIXTURE.historical_catalog()
	tree.current_scene.hide()
	if ResourceLoader.exists(HOME_CONTROLLER):
		await _check_decoration(tree, expect)
		await _check_placement_navigation(tree, expect)
		await _check_restored_geometry(tree, expect)
		if ResourceLoader.exists("res://scenes/home/decoration_inventory.gd"):
			await _check_overlays(tree, expect)
			await _check_furniture_access(tree, expect)
			await _check_room_view_feedback(tree, expect)
			await preload("res://tests/ch03b_placement.gd").new().run(tree, expect)
	else:
		print("SKIP: CH-03 decoration runtime not present")
	for id in [PUZZLE_ID, SEARCH_ID]:
		var definition := CATALOG.find_activity(id)
		if definition.minigame_scene == null:
			print("SKIP: gameplay template not registered for ", id)
		else:
			await _check_minigame(tree, definition, expect)
	tree.current_scene.show()


func _check_decoration(tree: SceneTree, expect: Callable) -> void:
	var directory := "user://gameplay-decoration"
	DirAccess.make_dir_recursive_absolute(directory)
	var repository := PlacementRepository.new(CATALOG, directory)
	var session: Variant = GameSession.new(CATALOG, repository)
	expect.call(await session.start_new_game() == OK, "Decoration starts with a saved starter inventory")
	var initial: Dictionary = session.snapshot()
	expect.call(await session.place_item(&"fixed_shelf", &"shelf", Vector2(0.5, 0.5)) == ERR_INVALID_PARAMETER
			and await session.place_item(&"sofa", &"wall", Vector2(0.5, 0.5)) == ERR_INVALID_PARAMETER
			and await session.place_item(&"vintage_figure", &"shelf", Vector2(0.5, 0.5)) == ERR_INVALID_PARAMETER
			and await session.place_item(&"sofa", &"floor", Vector2(-0.1, 0.5)) == ERR_INVALID_PARAMETER
			and session.snapshot() == initial, "Invalid placement preserves the authoritative inventory and revision")

	var host := _host(tree)
	var scene := load(HOME_SCENE) as PackedScene
	var home := scene.instantiate()
	host.add_child(home)
	home.present(CATALOG, session)
	GEOMETRY_FIXTURE.at_historical_scale(home)
	await _frames(tree)
	var room: Control = home.get_node("%Room")
	var inventory_button: Button = home.get_node("HUD/Header/InventoryButton")
	if not inventory_button.button_pressed:
		inventory_button.button_pressed = true
		await _frames(tree)
	var slots: Control = home.get_node("%Slots")
	expect.call(slots.get_child_count() == 3, "Only the three movable starter items appear in unplaced inventory")
	var grip: Control = slots.get_child(0).get_child(0)
	var source := grip.get_global_rect().get_center()
	var wall := _room_point(room, Vector2(65, 55))
	var floor := _room_point(room, Vector2(65, 150))
	_drag(source, wall, false)
	await _frames(tree)
	expect.call(session.snapshot() == initial, "An incompatible mouse drop leaves the room and save unchanged")

	_press(source, true, true)
	_move(floor, true)
	_press(floor, false, true, true)
	await _frames(tree)
	expect.call(session.snapshot() == initial, "Touch cancellation discards the pending placement")
	_drag(source, floor, true)
	await _frames(tree)
	var placed: Dictionary = session.snapshot()
	expect.call(placed.placements.size() == 1 and GEOMETRY_FIXTURE.stored_keys(home) == ["ITEM_PLANT", "ITEM_FLOOR_LAMP"]
			and placed.revision == initial.revision + 1, "A touch drag commits once and removes the item from inventory")
	if placed.placements.size() != 1:
		host.queue_free()
		await _frames(tree)
		return

	var item := _room_point(room, Vector2(65, 136))
	var next_item := _room_point(room, Vector2(105, 151))
	_press(item, true, false)
	_move(next_item, false)
	room.size.x -= 3.0
	_press(next_item, false, false)
	await _frames(tree)
	expect.call(session.snapshot() == placed, "Resize cancels a move and keeps the already placed item")

	repository.fail = true
	expect.call(await session.place_item(&"plant", &"shelf", Vector2(0.5, 0.5)) == ERR_CANT_CREATE
			and session.snapshot() == placed, "A failed placement save leaves the previous arrangement committed")
	repository.fail = false
	var home_plant := GEOMETRY_FIXTURE.item_button(slots.get_child(0))
	if GEOMETRY_FIXTURE.has_dock():
		_click(home_plant.get_global_rect().get_center(), true)
	else:
		home_plant.pressed.emit()
	_click(_room_point(room, Vector2(140, 84)), false)
	await _frames(tree)
	var with_plant: Dictionary = session.snapshot()
	expect.call(with_plant.placements.size() == 2 and room.placements.front().item_id == &"plant",
			"Tap-to-place chooses a compatible shelf and draws it behind floor items")

	_drag(_room_point(room, Vector2(65, 136)), _room_point(room, Vector2(110, 151)), false)
	await _frames(tree)
	var moved: Dictionary = session.snapshot()
	expect.call(moved.revision == with_plant.revision + 1 and moved.placements.back().item_id == &"sofa"
			and moved.placements.back().x > 0.55, "Mouse reposition preserves the anchor and places the item on top")
	var reopened := GameSession.new(CATALOG, SaveRepository.new(CATALOG, directory))
	var restored := await reopened.continue_game()
	var snapshot := reopened.snapshot()
	expect.call(restored == OK and snapshot.revision == moved.revision
			and snapshot.owned_item_ids == moved.owned_item_ids
			and snapshot.placements.size() == 2
			and snapshot.placements.back().item_id == moved.placements.back().item_id
			and snapshot.placements.back().order == moved.placements.back().order
			and is_equal_approx(snapshot.placements.back().x, moved.placements.back().x)
			and is_equal_approx(snapshot.placements.back().y, moved.placements.back().y),
			"Reopening storage restores placement, order and inventory")

	var poster_awarded := await reopened.complete_activity(PUZZLE_ID)
	var figure_awarded := await reopened.complete_activity(SEARCH_ID)
	var winner := reopened.snapshot()
	var conflict: Error = await session.place_item(&"plant", &"floor", Vector2(0.5, 0.5))
	expect.call(poster_awarded == OK and figure_awarded == OK and conflict == ERR_BUSY
			and session.snapshot() == winner,
			"A concurrent placement adopts new ownership and preserves the winning arrangement")
	home.present(CATALOG, session)
	GEOMETRY_FIXTURE.at_historical_scale(home)
	await _frames(tree)
	expect.call(GEOMETRY_FIXTURE.stored_keys(home) == [
			"ITEM_FLOOR_LAMP", "ITEM_FRAMED_SHOW_POSTER", "ITEM_VINTAGE_FIGURE"],
			"Earned keepsakes appear alongside the remaining unplaced starter item")
	var poster: Error = await session.place_item(&"framed_show_poster", &"wall", Vector2(0.4, 0.3))
	var figure: Error = await session.place_item(&"vintage_figure", &"shelf", Vector2(0.7, 0.5))
	home.present(CATALOG, session)
	GEOMETRY_FIXTURE.at_historical_scale(home)
	await _frames(tree)
	expect.call(poster == OK and figure == OK and GEOMETRY_FIXTURE.stored_keys(home) == ["ITEM_FLOOR_LAMP"]
			and room.placements.size() == 4, "Both earned keepsakes can be placed on their distinct surfaces")
	host.queue_free()
	await _frames(tree)


func _check_placement_navigation(tree: SceneTree, expect: Callable) -> void:
	var directory := "user://gameplay-placement-navigation"
	DirAccess.make_dir_recursive_absolute(directory)
	var repo := PlacementRepository.new(CATALOG, directory)
	var session := GameSession.new(CATALOG, repo)
	var mel := session.has_method("save_mel")
	if mel:
		repo.set("mel_profile", true)
	expect.call(await session.start_new_game() == OK, "Navigation fixture starts a decoration save")

	var host := _host(tree)
	var shell := preload("res://scenes/shell/game_shell.tscn").instantiate()
	shell.catalog = CATALOG
	host.add_child(shell)
	await _frames(tree)
	shell._repository = repo
	shell._session = session
	shell.show_home()
	await _frames(tree)
	var home: Control = shell.get_node("%Home")
	var neighborhood: Control = shell.get_node("%Neighborhood")
	var flow: Control = shell.get_node("%ActivityFlow")
	var menu: Control = shell.get_node("%MainMenu")
	var navigate: Button = home.get_node("%ToNeighborhood")
	var place := func() -> void:
		if mel:
			home.selected = "plant"
			var point: Vector2 = home._screen(Vector3(2.0, 2.0, 0))
			home._pointer(0, point, true, false, false)
			home._pointer(0, point, false, false, false)
		else:
			home._place(CATALOG.find_item(&"sofa"), CATALOG.room.find_surface(&"floor"), Vector2(70, 150))
	var initial := session.snapshot()

	repo.suspended = true
	place.call()
	await _frames(tree)
	_click(navigate.get_global_rect().get_center(), false)
	navigate.pressed.emit()
	expect.call(home.visible and navigate.disabled and not neighborhood.visible and not flow.visible
			and not menu.visible and session.snapshot() == initial,
			"A suspended placement blocks GUI and queued Neighborhood navigation")
	if not home.visible:
		shell.show_home()

	var other_repo := SaveRepository.new(CATALOG, directory)
	if mel:
		other_repo.set("mel_profile", true)
	var competitor := GameSession.new(CATALOG, other_repo)
	var competing_read := await competitor.continue_game()
	var competing_write := await competitor.complete_activity(PUZZLE_ID)
	repo.suspended = false
	repo.released.emit()
	await _frames(tree)
	expect.call(competing_read == OK and competing_write == OK and session.snapshot() == competitor.snapshot()
			and home.visible and not navigate.disabled and (home._notice if mel else home.get_node("%Status").text) == "SHELL_SAVE_CHANGED",
			"A recoverable placement conflict refreshes Home and unlocks navigation")
	navigate.pressed.emit()
	expect.call(neighborhood.visible and not home.visible and not flow.visible,
			"Neighborhood opens after conflict recovery")
	shell.show_home()

	repo.suspended = true
	place.call()
	var path := directory.path_join(SaveRepository.CURRENT)
	var newer := FileAccess.open(path, FileAccess.WRITE)
	if newer == null:
		expect.call(false, "Navigation fixture opens the newer save slot")
	else:
		newer.store_string(JSON.stringify({"schema_version": SaveState.SCHEMA_VERSION + 1}))
		newer.close()
	var settings_opener: Button = home.get_node_or_null("%SettingsButton")
	if settings_opener == null:
		settings_opener = shell.get_node("%Header").get_node("Bar/SettingsButton")
	shell._open_settings(settings_opener)
	repo.suspended = false
	repo.released.emit()
	await _frames(tree)
	navigate.pressed.emit()
	expect.call(session.snapshot().is_empty() and menu.visible and not home.visible
			and not neighborhood.visible and not flow.visible and not shell._settings.visible
			and menu.get_node("%NoSave").text == "SHELL_SAVE_NEWER",
			"An invalidated placement returns to the save menu and closes the old Home settings")
	host.queue_free()
	await _frames(tree)


func _check_restored_geometry(tree: SceneTree, expect: Callable) -> void:
	var directory := "user://gameplay-legacy-geometry"
	DirAccess.make_dir_recursive_absolute(directory)
	var repo := SaveRepository.new(CATALOG, directory)
	var session: Variant = GameSession.new(CATALOG, repo)
	expect.call(await session.start_new_game() == OK, "Geometry fixture creates a starter save")
	var legacy := SaveState.initial(CATALOG)
	legacy.revision += 1
	legacy.placements = [{"item_id": "sofa", "room_id": "living_room", "surface_id": "floor",
			"x": 0.0, "y": 0.8, "order": 0}]
	var seeded := await repo.save(legacy)
	var reopened: Error = await session.continue_game()
	var path := directory.path_join(SaveRepository.CURRENT)
	var bytes := FileAccess.get_file_as_string(path)

	var host := _host(tree)
	var home := (load(HOME_SCENE) as PackedScene).instantiate()
	host.add_child(home)
	home.present(CATALOG, session)
	GEOMETRY_FIXTURE.at_historical_scale(home)
	await _frames(tree)
	var room: Control = home.get_node("%Room")
	var slots: Control = home.get_node("%Slots")
	expect.call(seeded == OK and reopened == OK and session.snapshot().placements.size() == 1
			and room.placements.is_empty() and slots.get_child_count() == 3
			and FileAccess.get_file_as_string(path) == bytes,
			"A legacy footprint outside the room remains saved and its item returns to inventory")
	var rejected: Error = await session.place_item(&"sofa", &"floor", Vector2(0.0, 0.8))
	expect.call(rejected == ERR_INVALID_PARAMETER and FileAccess.get_file_as_string(path) == bytes,
			"A new placement using the same outside footprint is rejected")
	var flush_y := 1.0
	if GEOMETRY_FIXTURE.available():
		expect.call(await session.place_item(&"sofa", &"floor", Vector2(0.5, 1.0)) == ERR_INVALID_PARAMETER
				and FileAccess.get_file_as_string(path) == bytes,
				"CH-13 authoritative writes reject the exclusive normalized end edge")
		flush_y = 0.999
	var placed: Error = await session.place_item(&"sofa", &"floor", Vector2(0.5, flush_y))
	var restored: Error = await session.continue_game()
	home.present(CATALOG, session)
	GEOMETRY_FIXTURE.at_historical_scale(home)
	await _frames(tree)
	expect.call(placed == OK and restored == OK and room.placements.size() == 1
			and GEOMETRY_FIXTURE.stored_keys(home) == ["ITEM_PLANT", "ITEM_FLOOR_LAMP"]
			and is_equal_approx(room.placements[0].y, flush_y),
			"A valid placement flush with the room edge replaces the legacy position and restores")
	host.queue_free()
	await _frames(tree)


func _check_overlays(tree: SceneTree, expect: Callable) -> void:
	var directory := "user://gameplay-overlays"
	DirAccess.make_dir_recursive_absolute(directory)
	var session := GameSession.new(CATALOG, SaveRepository.new(CATALOG, directory))
	expect.call(await session.start_new_game() == OK
			and await session.complete_activity(PUZZLE_ID) == OK
			and await session.complete_activity(SEARCH_ID) == OK,
			"Room overlay fixture opens with five movable objects")
	var original := session.snapshot()
	var host := _host(tree)
	var home := (load(HOME_SCENE) as PackedScene).instantiate()
	home.theme = preload("res://scenes/ui/cozy_shell.tres")
	host.add_child(home)
	home.present(CATALOG, session)
	GEOMETRY_FIXTURE.at_historical_scale(home)
	await _frames(tree)

	var room: Control = home.get_node("%Room")
	var slots: Control = home.get_node("%Slots")
	var tray: Control = home.get_node("%Inventory")
	var scroll: ScrollContainer = home.get_node("%InventoryScroll")
	var navigation: Button = home.get_node("%ToNeighborhood")
	var settings: Button = home.get_node("%SettingsButton")
	var inventory: Button = home.get_node("%InventoryButton")
	var room_view: Button = home.get_node("%RoomViewButton")
	var edit: Button = home.get_node("%EditRoom")
	var dock := GEOMETRY_FIXTURE.has_dock()
	if dock:
		expect.call(not tray.visible and not inventory.button_pressed and not home.get_node("HUD/Zoom").visible,
				"Home opens without a drawer or zoom controls")
		_click(inventory.get_global_rect().get_center(), false)
		await _frames(tree)
		expect.call(tray.visible and home.get_node("HUD/Zoom").visible,
				"Decorate opens the drawer and zoom controls")

	for screen: Vector2 in DECORATION_VIEWPORTS:
		var css_scale := minf(screen.x, screen.y) / 360.0
		host.size = screen / css_scale
		await _frames(tree)
		var landscape := screen.x > screen.y
		var frame: Rect2 = room.image_rect()
		var stage: Rect2 = home.get_global_rect()
		var contained := stage.encloses(tray.get_global_rect())
		for control: Control in [navigation, settings, inventory, room_view]:
			contained = contained and stage.encloses(control.get_global_rect()) \
					and control.size.y * css_scale >= 44.0
		expect.call(contained and slots.vertical == landscape and room.size.is_equal_approx(host.size)
				and is_equal_approx(frame.size.x, frame.size.y)
				and is_equal_approx(frame.size.x, minf(host.size.x, host.size.y)),
				"Room and floating controls fit viewport %s" % screen)
		var in_edit := _reachable_anchors(home, room)
		if dock:
			var done: Button = home.get_node("%Done")
			expect.call(done.is_visible_in_tree() and stage.encloses(done.get_global_rect())
					and not navigation.is_visible_in_tree() and not settings.is_visible_in_tree(),
					"Editing replaces the resting controls at %s" % screen)
			if screen == Vector2(320, 568):
				_click(done.get_global_rect().get_center(), false)
			else:
				done.pressed.emit()
		else:
			inventory.button_pressed = false
		await _frames(tree)
		var collapsed := _reachable_anchors(home, room)
		expect.call(not tray.visible and room.image_rect() == frame,
				"Collapsing the inventory keeps the room transform at %s" % screen)
		room_view.pressed.emit()
		await _frames(tree)
		var in_room_view := _reachable_anchors(home, room)
		expect.call(edit.visible and stage.encloses(edit.get_global_rect()) and not tray.visible
				and not navigation.is_visible_in_tree() and not settings.is_visible_in_tree()
				and room.image_rect() == frame and (in_edit | collapsed | in_room_view) == 255,
				"Room view leaves an exit and every representative placement reachable at %s" % screen)
		edit.pressed.emit()
		inventory.button_pressed = true
		await _frames(tree)

	if dock:
		# The new drawer fits all five historical cards. Add the cabinet
		# thumbnail to exercise scrolling without changing the save.
		var overflow: Array[ItemDefinition] = []
		for id in original.owned_item_ids:
			if not CATALOG.room.fixed_item_ids.has(id):
				overflow.append(CATALOG.find_item(id))
		overflow.append(GEOMETRY_FIXTURE.LIVE_CATALOG.find_item(&"cabinet"))
		tray.show_items(overflow)
	for screen: Vector2 in [Vector2(360, 630), Vector2(830, 360)]:
		host.size = screen
		await _frames(tree)
		var portrait := screen.x < screen.y
		var source_row := slots.get_child(1 if dock else 0)
		var start := GEOMETRY_FIXTURE.item_button(source_row).get_global_rect().get_center()
		var distance := 55.0 if dock else 145.0
		var delta := Vector2(-distance, 0) if portrait else Vector2(0, -distance)
		_drag(start, start + delta, true)
		await _frames(tree)
		expect.call((scroll.scroll_horizontal > 0 if portrait else scroll.scroll_vertical > 0)
				and session.snapshot() == original,
				"Inventory swipe scrolls the %s tray without placing" % ("bottom" if portrait else "side"))
		var inside := scroll.get_global_rect().get_center()
		var wheel := InputEventMouseButton.new()
		wheel.button_index = MOUSE_BUTTON_WHEEL_UP
		wheel.position = inside
		wheel.pressed = true
		var before := scroll.scroll_horizontal if portrait else scroll.scroll_vertical
		tree.root.push_input(wheel, true)
		await _frames(tree)
		expect.call((scroll.scroll_horizontal if portrait else scroll.scroll_vertical) < before,
				"Mouse wheel scrolls the %s tray" % ("bottom" if portrait else "side"))
		scroll.scroll_horizontal = 0
		scroll.scroll_vertical = 0
		await _frames(tree)

	if dock:
		home._refresh()
	host.size = Vector2(360, 360)
	await _frames(tree)
	var floor := _room_point(room, Vector2(90, 136))
	var sofa_grip: Control = slots.get_child(0).get_child(0)
	var source := sofa_grip.get_global_rect().get_center()
	var poster_name := GEOMETRY_FIXTURE.item_button(slots.get_child(3))
	var cover: Control = home.get_node("HUD/Zoom/ZoomOut") if dock else navigation
	var wall := cover.get_global_rect().get_center()
	if dock:
		_click(poster_name.get_global_rect().get_center(), false)
	else:
		poster_name.pressed.emit()
	expect.call(room.selected != null and room.selected.item_id == &"framed_show_poster" and not home._room_is_open_at(wall),
			"HUD covers a wall target even while a compatible item is selected")
	home._pointer_button(-1, wall, true, false)
	home._pointer_button(-1, wall, false, false)
	expect.call(session.snapshot() == original and room.selected != null and room.selected.item_id == &"framed_show_poster",
			"A press and release on the HUD cannot place or select through it")
	home.cancel_interaction()
	var clipped_floor := _room_point(room, Vector2(100, 165))
	_drag(source, clipped_floor, true)
	await _frames(tree)
	expect.call(session.snapshot() == original and room.selected == null,
			"Inventory blocks a compatible floor drop from its own drag grip")

	_press(source, true, true)
	_move(floor, true)
	room_view.pressed.emit()
	_press(floor, false, true)
	await _frames(tree)
	expect.call(edit.visible and session.snapshot() == original and room.selected == null,
			"Changing the room view cancels a pending inventory drag")
	edit.pressed.emit()
	await _frames(tree)

	_press(source, true, false)
	_move(floor, false)
	inventory.button_pressed = false
	_press(floor, false, false)
	await _frames(tree)
	expect.call(not tray.visible and session.snapshot() == original and room.selected == null,
			"Collapsing inventory cancels a pending drag")
	inventory.button_pressed = true
	await _frames(tree)
	for cancel: String in ["rotate", "focus"]:
		_press(source, true, false)
		_move(floor, false)
		if cancel == "rotate":
			host.size = Vector2(640, 360)
			await _frames(tree)
			floor = _room_point(room, Vector2(90, 136))
		else:
			home.notification(Node.NOTIFICATION_APPLICATION_FOCUS_OUT)
		_press(floor, false, false)
		await _frames(tree)
		expect.call(session.snapshot() == original and room.selected == null,
				"Pending placement is discarded on %s" % cancel)
		source = sofa_grip.get_global_rect().get_center()

	host.size = Vector2(360, 360)
	await _frames(tree)
	scroll.scroll_horizontal = 1000
	await _frames(tree)
	var poster_grip: Control = slots.get_child(3).get_child(0)
	var poster_origin := poster_grip.get_global_rect().get_center()
	var poster: ItemDefinition = CATALOG.find_item(&"framed_show_poster")
	var wall_behind_hud: Vector2 = room.room_point(wall)
	expect.call(room.drop_surface(poster, wall_behind_hud) != null
			and tray.grip_at(poster_origin) == poster,
			"Inventory drag and HUD overlap fixture uses a valid wall target")
	_drag(poster_origin, wall, false)
	await _frames(tree)
	expect.call(session.snapshot() == original and room.selected == null,
			"Dragging from inventory onto a different overlay cannot place an item")

	if dock:
		_click(poster_name.get_global_rect().get_center(), true)
	else:
		poster_name.pressed.emit()
	room_view.pressed.emit()
	await _frames(tree)
	_click(wall, false)
	await _frames(tree)
	expect.call(session.snapshot().placements.size() == 1 and room.placements[0].surface_id == &"wall"
			and GEOMETRY_FIXTURE.stored_keys(home).size() == 4,
			"An armed item can be placed at the same target in room view")
	edit.pressed.emit()
	await _frames(tree)
	var placed := session.snapshot()
	home._pointer_button(-1, wall + Vector2(0, 5), true, false)
	home._pointer_button(-1, floor, false, false)
	expect.call(session.snapshot() == placed and room.selected == null,
			"The HUD also blocks grabbing an already placed item underneath")
	room_view.pressed.emit()
	_drag(wall + Vector2(0, 16), wall + Vector2(0, 96), false)
	await _frames(tree)
	edit.pressed.emit()
	await _frames(tree)
	home.get_node("%HUD").set_status("")
	var raised: Dictionary = session.snapshot()
	var grab := wall + Vector2(0, 96)
	var release := wall + Vector2(0, 16)
	expect.call(home._room_is_open_at(grab) and not home._room_is_open_at(wall)
			and not raised.is_empty() and raised.revision == placed.revision + 1,
			"Offset fixture moves the poster away from the HUD")
	# Grab lower on the poster. Releasing below the HUD puts its anchor under it.
	grab.y += 32.0
	release.y += 16.0
	_press(grab, true, false)
	_move(release, false)
	expect.call(home._room_is_open_at(release) and room.ghost.is_finite() and not room.ghost_valid
			and room.drop_surface(poster, room.ghost) != null,
			"An unobstructed pointer previews an invalid offset anchor beneath the HUD")
	_press(release, false, false)
	await _frames(tree)
	expect.call(session.snapshot() == raised, "Releasing an offset anchor beneath the HUD keeps the saved placement")
	host.queue_free()
	await _frames(tree)


func _reachable_anchors(home: Control, room: Control) -> int:
	var result := 0
	var anchors := [Vector2(32, 8), Vector2(145, 25), Vector2(30, 120), Vector2(150, 120),
			Vector2(30, 174), Vector2(150, 174), Vector2(122, 84), Vector2(159, 84)]
	for index in anchors.size():
		if home._room_is_open_at(_room_point(room, anchors[index])):
			result |= 1 << index
	return result


func _check_furniture_access(tree: SceneTree, expect: Callable) -> void:
	var host := _host(tree)
	var home := (load(HOME_SCENE) as PackedScene).instantiate()
	home.theme = preload("res://scenes/ui/cozy_shell.tres")
	host.add_child(home)
	var room: Control = home.get_node("%Room")
	var view: Button = home.get_node("%RoomViewButton")
	var edit: Button = home.get_node("%EditRoom")
	var inventory: Button = home.get_node("%InventoryButton")
	for screen: Vector2 in DECORATION_VIEWPORTS:
		host.size = screen * (360.0 / minf(screen.x, screen.y))
		await _frames(tree)
		for item: ItemDefinition in CATALOG.items:
			for surface: SurfaceDefinition in CATALOG.room.surfaces:
				if not item.allowed_surface_types.has(surface.surface_type):
					continue
				var directory := "user://access-%d-%d-%s-%s" % [screen.x, screen.y, item.item_id, surface.surface_id]
				DirAccess.make_dir_recursive_absolute(directory)
				var session := GameSession.new(CATALOG, SaveRepository.new(CATALOG, directory))
				await session.start_new_game()
				await session.complete_activity(PUZZLE_ID)
				await session.complete_activity(SEARCH_ID)
				home.present(CATALOG, session)
				GEOMETRY_FIXTURE.at_historical_scale(home)
				inventory.button_pressed = true
				await _frames(tree)
				var slots: Control = home.get_node("%Slots")
				for slot in slots.get_children():
					var button := GEOMETRY_FIXTURE.item_button(slot)
					if GEOMETRY_FIXTURE.item_key(slot) == item.name_key:
						var scroll: ScrollContainer = home.get_node("%InventoryScroll")
						scroll.ensure_control_visible(button)
						await _frames(tree)
						_click(button.get_global_rect().get_center(), true)
						break
				inventory.button_pressed = false
				await _frames(tree)
				var selected: bool = room.selected == item
				var first := _accessible_anchor(home, room, item, surface)
				if not first.is_finite():
					view.pressed.emit()
					await _frames(tree)
					first = _accessible_anchor(home, room, item, surface)
				var revision: int = session.snapshot().revision
				if first.is_finite():
					_click(room.canvas_point(first), false)
					await _frames(tree)
				var initial := session.snapshot()
				var context := "%s on %s at %s" % [item.item_id, surface.surface_id, screen]
				var placed := selected and _matches_anchor(initial, surface, first, revision + 1)
				expect.call(placed, "Inventory selection and placement work for " + context)
				if not placed:
					continue
				if not edit.visible:
					view.pressed.emit()
					await _frames(tree)
				var offset := Vector2(item.size) * 0.5 - item.anchor
				var second := _accessible_anchor(home, room, item, surface, offset, first)
				if second.is_finite():
					_drag(room.canvas_point(first + offset), room.canvas_point(second + offset), false)
					await _frames(tree)
				expect.call(_matches_anchor(session.snapshot(), surface, second, revision + 2),
						"Offset repositioning keeps the chosen anchor for " + context)
	host.queue_free()
	await _frames(tree)


func _accessible_anchor(home: Control, room: Control, item: ItemDefinition, surface: SurfaceDefinition,
		offset := Vector2.ZERO, exclude := Vector2.INF) -> Vector2:
	var bounds := CATALOG.room.bounds
	var footprint := Rect2(bounds.position + item.anchor, bounds.size - Vector2(item.size))
	var legal := surface.region.intersection(footprint)
	for y: float in [0.5, 0.25, 0.75]:
		for x: float in [0.25, 0.75, 0.5]:
			var candidate := legal.position + Vector2(x, y) * legal.size
			if candidate.distance_to(exclude) > 4.0 and room.drop_surface(item, candidate) == surface \
					and home._room_is_open_at(room.canvas_point(candidate)) \
					and home._room_is_open_at(room.canvas_point(candidate + offset)):
				return candidate
	return Vector2.INF


func _matches_anchor(snapshot: Dictionary, surface: SurfaceDefinition, anchor: Vector2, revision: int) -> bool:
	if snapshot.revision != revision or snapshot.placements.size() != 1 or not anchor.is_finite():
		return false
	var entry: Dictionary = snapshot.placements[0]
	return entry.surface_id == surface.surface_id \
			and surface.anchor_at(Vector2(entry.x, entry.y)).distance_to(anchor) < 0.1


func _check_room_view_feedback(tree: SceneTree, expect: Callable) -> void:
	var directory := "user://room-view-feedback"
	DirAccess.make_dir_recursive_absolute(directory)
	var repo := PlacementRepository.new(CATALOG, directory)
	var session := GameSession.new(CATALOG, repo)
	await session.start_new_game()
	var home := (load(HOME_SCENE) as PackedScene).instantiate()
	home.theme = preload("res://scenes/ui/cozy_shell.tres")
	var host := _host(tree)
	host.size = Vector2(830, 360)
	host.add_child(home)
	home.present(CATALOG, session)
	GEOMETRY_FIXTURE.at_historical_scale(home)
	await _frames(tree)
	var hud: Control = home.get_node("%HUD")
	var room: Control = home.get_node("%Room")
	var view: Button = home.get_node("%RoomViewButton")
	var status: Label = home.get_node("%Status")
	var panel: Control = status.get_parent()
	var timer: Timer = hud.get_node("FeedbackTimer")
	var sofa: ItemDefinition = CATALOG.find_item(&"sofa")
	var floor_point: Vector2 = room.canvas_point(Vector2(90, 145))
	home._select_item(sofa)
	view.pressed.emit()
	await _frames(tree)
	expect.call(not panel.visible, "Room view hides the permanent selection prompt")
	_click(Vector2(10, 180), false)
	await _frames(tree)
	expect.call(status.text == "DECOR_INVALID" and panel.visible and not timer.is_stopped(),
			"Room view reports a tap outside the logical decoration area")
	timer.timeout.emit()
	expect.call(not panel.visible and status.text.is_empty(), "Transient room-view feedback clears")
	home._select_item(sofa)
	repo.suspended = true
	repo.fail = true
	_click(floor_point, false)
	await _frames(tree)
	expect.call(status.text == "DECOR_SAVING" and panel.visible and timer.is_stopped(),
			"Room view shows pending saves until the write completes")
	repo.suspended = false
	repo.released.emit()
	await _frames(tree)
	expect.call(status.text == "DECOR_SAVE_FAILED" and panel.visible and not timer.is_stopped()
			and session.snapshot().placements.is_empty(),
			"Room view reports save failures and keeps the previous arrangement")
	repo.fail = false
	var competitor := GameSession.new(CATALOG, SaveRepository.new(CATALOG, directory))
	await competitor.continue_game()
	await competitor.complete_activity(PUZZLE_ID)
	home._select_item(sofa)
	_click(floor_point, false)
	await _frames(tree)
	expect.call(status.text == "SHELL_SAVE_CHANGED" and panel.visible and not timer.is_stopped()
			and session.snapshot() == competitor.snapshot(),
			"Room view reports CAS conflicts and adopts the winning snapshot")
	host.queue_free()
	await _frames(tree)


func _check_search_regions(definition: ActivityDefinition, expect: Callable) -> void:
	var activity := definition.duplicate() as ActivityDefinition
	var config: Variant = definition.config.duplicate()
	config.targets = config.targets.duplicate()
	config.targets[0] = config.targets[0].duplicate()
	config.targets[1] = config.targets[1].duplicate()
	activity.config = config
	config.targets[0].region = Rect2(0.125, 0.125, 0.25, 0.25)
	var overlapping := [Rect2(0.125, 0.125, 0.25, 0.25),
			Rect2(0.1875, 0.1875, 0.125, 0.125), Rect2(0.3125, 0.3125, 0.125, 0.125)]
	for region: Rect2 in overlapping:
		config.targets[1].region = region
		var game := definition.minigame_scene.instantiate() as Minigame
		expect.call(game.configure(activity) == ERR_INVALID_PARAMETER,
				"Search rejects overlapping exact target regions: %s" % region)
		game.free()
	config.targets[1].region = Rect2(0.375, 0.125, 0.25, 0.25)
	var touching := definition.minigame_scene.instantiate() as Minigame
	expect.call(touching.configure(activity) == OK, "Search accepts target regions that share an edge")
	touching.free()


func _check_minigame(tree: SceneTree, definition: ActivityDefinition, expect: Callable) -> void:
	var host := _host(tree)
	var flow := preload("res://scenes/activities/activity_flow.tscn").instantiate()
	flow.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	host.add_child(flow)
	var directory := "user://gameplay-" + String(definition.activity_id)
	DirAccess.make_dir_recursive_absolute(directory)
	var session := GameSession.new(CATALOG, SaveRepository.new(CATALOG, directory))
	expect.call(await session.start_new_game() == OK, "Gameplay fixture starts a save for " + String(definition.activity_id))
	var reward := CATALOG.find_item(definition.reward_item_id)
	var message: Label = flow.get_node("%Message")
	var game_host: Control = flow.get_node("%GameHost")
	var before := session.snapshot()
	var cancelled := await _enter(tree, flow, definition, reward, session, expect)
	expect.call(cancelled != null, "ActivityFlow can host the real game " + String(definition.activity_id))
	if cancelled == null:
		host.queue_free()
		await _frames(tree)
		return
	flow.request_back()
	await _frames(tree)
	expect.call(game_host.get_child_count() == 0 and session.snapshot() == before,
			"Back cancels the real template without changing the save")

	var game := await _enter(tree, flow, definition, reward, session, expect)
	var wrong := definition.duplicate() as ActivityDefinition
	wrong.config = ActivityConfig.new()
	var unused := definition.minigame_scene.instantiate() as Minigame
	expect.call(unused.configure(wrong) == ERR_INVALID_PARAMETER,
			"Real template rejects an incompatible activity config")
	unused.free()
	if definition.activity_id == PUZZLE_ID:
		await _check_puzzle_gestures(tree, game, expect)
	else:
		_check_search_regions(definition, expect)
		await _check_search_gestures(tree, game, expect)
	await _solve(tree, game, definition.activity_id)
	var acquired := session.snapshot()
	expect.call(acquired.owned_item_ids.count(reward.item_id) == 1
			and acquired.completed_activity_ids.count(definition.activity_id) == 1
			and message.text.contains(tr(reward.name_key)),
			"Real mechanics drive completion and persisted reward through ActivityFlow")

	flow.request_back()
	game = await _enter(tree, flow, definition, reward, session, expect)
	var no_progress: bool = game._placed.count(1) == 0 if definition.activity_id == PUZZLE_ID else game._found.is_empty()
	expect.call(no_progress, "Replaying the real template starts with a fresh board")
	await _solve(tree, game, definition.activity_id)
	expect.call(session.snapshot() == acquired and message.text == "SHELL_ACTIVITY_ALREADY_REWARDED",
			"Completing a replay keeps the reward and revision unchanged")
	host.queue_free()
	await _frames(tree)


func _enter(tree: SceneTree, flow: Node, definition: ActivityDefinition,
		reward: ItemDefinition, session: GameSession, expect: Callable) -> Minigame:
	flow.present(definition, reward, session)
	DIALOGUE.open_game(flow, definition, expect)
	await _frames(tree)
	var game_host: Control = flow.get_node("%GameHost")
	return game_host.get_child(0) as Minigame if game_host.get_child_count() > 0 else null


func _check_puzzle_gestures(tree: SceneTree, game: Minigame, expect: Callable) -> void:
	var board: Control = game.get_node("%Board")
	var start := _canvas(board, game._tray_slot(0).get_center())
	var wrong := _canvas(board, game._slot(game._solution, 2).get_center())
	var right := _canvas(board, game._slot(game._solution, 0).get_center())
	_drag(start, wrong, false)
	expect.call(game._placed.count(1) == 0, "Puzzle rejects a wrong mouse drop")
	_press(start, true, true)
	_move(right, true)
	_press(right, false, true, true)
	expect.call(game._placed.count(1) == 0, "Puzzle ignores a cancelled touch")
	_press(start, true, false)
	_move(right, false)
	var previous := board.size
	board.size.x -= 6.0
	_press(right, false, false)
	expect.call(game._placed.count(1) == 0, "Puzzle resize cancels the in-progress drag")
	board.size = previous
	await _frames(tree)
	_click(_canvas(board, game._tray_slot(0).get_center()), true)
	_click(_canvas(board, game._slot(game._solution, 0).get_center()), true)
	expect.call(game._placed[0] == 1 and game._placed.count(1) == 1, "Puzzle accepts two taps on a touch screen")
	var flow := game.get_parent().get_parent()
	if flow.has_method("cancel_interaction"):
		var second_start := _canvas(board, game._tray_slot(1).get_center())
		var second_slot := _canvas(board, game._slot(game._solution, 1).get_center())
		_press(second_start, true, true)
		_move(second_slot, true)
		flow.cancel_interaction()
		_press(second_slot, false, true)
		expect.call(game._placed[0] == 1 and game._placed.count(1) == 1,
				"Display transition cancels the puzzle drag and preserves solved pieces")


func _check_search_gestures(tree: SceneTree, game: Minigame, expect: Callable) -> void:
	var canvas: Control = game.get_node("%Image")
	var area: Rect2 = game._display_region(game._targets[0])
	var hit := _canvas(canvas, area.get_center())
	_click(_canvas(canvas, game._scene_rect.position + Vector2(3, 3)), false)
	_press(hit, true, true)
	_press(hit, false, true, true)
	expect.call(game._found.is_empty(), "Search ignores empty positions and cancelled touch")
	_press(hit, true, true)
	_move(hit + Vector2(35, 0), true)
	_move(hit, true)
	_press(hit, false, true)
	expect.call(game._found.is_empty(), "Search ignores a swipe that ends on the start target")
	_press(hit, true, false)
	var previous := canvas.size
	canvas.size.x -= 6.0
	_press(hit, false, false)
	expect.call(game._found.is_empty(), "Search resize cancels a pending press")
	canvas.size = previous
	await _frames(tree)
	area = game._display_region(game._targets[0])
	_click(_canvas(canvas, area.get_center() - Vector2(area.size.x * 0.5 + 5.0, 0)), true)
	_click(_canvas(canvas, area.get_center()), false)
	expect.call(game._found == [&"lantern"], "Search accepts a forgiving touch and marks the target only once")
	var flow := game.get_parent().get_parent()
	if flow.has_method("cancel_interaction"):
		var other: Rect2 = game._display_region(game._targets[1])
		var next := _canvas(canvas, other.get_center())
		_press(next, true, true)
		flow.cancel_interaction()
		_press(next, false, true)
		expect.call(game._found == [&"lantern"],
				"Display transition cancels a search press and preserves discovered items")


func _solve(tree: SceneTree, game: Minigame, id: StringName) -> void:
	if id == PUZZLE_ID:
		var board: Control = game.get_node("%Board")
		for i in game._placed.size():
			if not game._placed[i]:
				_drag(_canvas(board, game._tray_slot(i).get_center()),
						_canvas(board, game._slot(game._solution, i).get_center()), i % 2 == 0)
	else:
		var image: Control = game.get_node("%Image")
		for i in game._targets.size():
			var target: Resource = game._targets[i]
			if not game._found.has(target.target_id):
				_click(_canvas(image, game._display_region(target).get_center()), i % 2 == 0)
	await _frames(tree)


func _host(tree: SceneTree) -> Control:
	var host := Control.new()
	host.size = Vector2(640, 560)
	tree.root.add_child(host)
	return host


func _room_point(room: Control, logical: Vector2) -> Vector2:
	var frame: Rect2 = room.image_rect()
	return _canvas(room, frame.position + logical / CATALOG.room.bounds.size * frame.size)


func _canvas(control: Control, point: Vector2) -> Vector2:
	return control.get_global_transform_with_canvas() * point


func _frames(tree: SceneTree) -> void:
	await tree.process_frame
	await tree.process_frame
	await tree.process_frame


func _press(point: Vector2, pressed: bool, touch: bool, cancelled := false) -> void:
	var event: InputEvent
	if touch:
		var input := InputEventScreenTouch.new()
		input.index = 0
		input.position = point
		input.pressed = pressed
		input.canceled = cancelled
		event = input
	else:
		var input := InputEventMouseButton.new()
		input.button_index = MOUSE_BUTTON_LEFT
		input.position = point
		input.global_position = point
		input.pressed = pressed
		event = input
	(Engine.get_main_loop() as SceneTree).root.push_input(event, true)


func _move(point: Vector2, touch: bool) -> void:
	var event: InputEvent
	if touch:
		var input := InputEventScreenDrag.new()
		input.index = 0
		input.position = point
		event = input
	else:
		var input := InputEventMouseMotion.new()
		input.position = point
		input.global_position = point
		input.button_mask = MOUSE_BUTTON_MASK_LEFT
		event = input
	(Engine.get_main_loop() as SceneTree).root.push_input(event, true)


func _drag(from: Vector2, to: Vector2, touch: bool) -> void:
	_press(from, true, touch)
	_move(to, touch)
	_press(to, false, touch)


func _click(point: Vector2, touch: bool) -> void:
	_press(point, true, touch)
	_press(point, false, touch)
