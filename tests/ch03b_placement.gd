extends RefCounted

const CATALOG := preload("res://content/first_slice.tres")
const HOME := preload("res://scenes/home/home.tscn")
const RESOLVER := "res://scripts/domain/placement_resolver.gd"
const PUZZLE := &"davi_show_poster"
const SEARCH := &"nataliana_lake_creature"


class PausedRepository extends SaveRepository:
	signal released
	var paused := false
	var fail := false

	func save(state: SaveState) -> Error:
		if paused:
			await released
		return ERR_CANT_CREATE if fail else await super.save(state)


func run(tree: SceneTree, expect: Callable) -> void:
	await _empty_inventory(tree, expect)
	if not ResourceLoader.exists(RESOLVER):
		print("SKIP: CH-03B placement assistance and inventory return require the runtime")
		return
	_resolver(load(RESOLVER), expect)
	await _return_contract(expect)
	await _gestures(tree, expect)


func _resolver(resolver: Variant, expect: Callable) -> void:
	var room := CATALOG.room
	var plant := CATALOG.find_item(&"plant")
	var figure := CATALOG.find_item(&"vintage_figure")
	var sofa := CATALOG.find_item(&"sofa")
	var poster := CATALOG.find_item(&"framed_show_poster")
	var floor_surface := room.find_surface(&"floor")
	var shelf := room.find_surface(&"shelf")

	var direct: Variant = resolver.resolve(room, plant, Vector2(140, 116), 40.0)
	expect.call(direct.is_valid() and not direct.snapped and direct.anchor == Vector2(140, 116)
			and direct.surface == floor_surface, "A valid floor placement stays exact even within shelf tolerance")
	var snap: Variant = resolver.resolve(room, plant, Vector2(135, 96), 30.0)
	expect.call(snap.snapped and snap.surface == shelf and snap.anchor.is_equal_approx(Vector2(135, 88)),
			"Competing compatible surfaces choose the nearer narrow shelf")
	var nearer_floor: Variant = resolver.resolve(room, plant, Vector2(135, 108), 30.0)
	expect.call(nearer_floor.snapped and nearer_floor.surface == floor_surface
			and nearer_floor.anchor == Vector2(135, 115), "Compatible surface distance beats iteration order")

	var corner: Variant = resolver.resolve(room, figure, Vector2(117, 76), 5.0)
	var outside: Variant = resolver.resolve(room, figure, Vector2(117, 76), 4.999)
	var distant: Variant = resolver.resolve(room, figure, Vector2(120, 130), 7.0)
	expect.call(corner.snapped and corner.surface == shelf and corner.anchor == Vector2(120, 80)
			and not outside.is_valid() and outside.desired_anchor == Vector2(117, 76)
			and not outside.anchor.is_finite() and not distant.is_valid(),
			"Euclidean corner projection reaches the threshold and rejects distant or incompatible targets")

	var edge: Variant = resolver.resolve(room, figure, Vector2(162, 88), 7.0)
	if edge.is_valid():
		var normalized: Vector2 = (edge.anchor - shelf.region.position) / shelf.region.size
		var restored := shelf.anchor_at(normalized)
		expect.call(edge.snapped and edge.surface == shelf and shelf.region.has_point(restored)
				and room.item_fits(figure, restored) and normalized.x < 1 and normalized.y < 1
				and restored.distance_to(Vector2(162, 88)) < 0.001,
				"Exclusive right and bottom edges remain legal after the normalized round trip")
	else:
		expect.call(false, "Exclusive shelf corner resolves to a legal normalized position")
	var wide: Variant = resolver.resolve(room, sofa, Vector2(21, 169), 7.0)
	var upper: Variant = resolver.resolve(room, poster, Vector2(12, 0), 0.0)
	expect.call(wide.snapped and wide.anchor == Vector2(26, 169) and wide.surface == floor_surface
			and upper.is_valid() and not upper.snapped and upper.anchor == Vector2(12, 0),
			"Large furniture and a top-anchored poster use their real footprint and inclusive limits")

	var oversized := sofa.duplicate() as ItemDefinition
	oversized.size.x = 181
	expect.call(not resolver.resolve(room, oversized, Vector2(90, 130), 15.0).is_valid()
			and not resolver.resolve(room, figure, Vector2(INF, 85), 7.0).is_valid()
			and not resolver.resolve(room, figure, Vector2(135, 85), NAN).is_valid(),
			"Oversized and non-finite placement inputs are invalid")

	var fixture := RoomDefinition.new()
	fixture.bounds = room.bounds
	var a := _surface(&"a", Rect2(35, 60, 25, 10), 1)
	var b := _surface(&"b", Rect2(60, 60, 25, 10), 2)
	var c := _surface(&"c", b.region, b.layer)
	fixture.surfaces.assign([c, a, b])
	var tie: Variant = resolver.resolve(fixture, plant, Vector2(60, 55), 6.0)
	var direct_tie: Variant = resolver.resolve(fixture, plant, Vector2(60, 61), 6.0)
	var nearest: Variant = resolver.resolve(fixture, plant, Vector2(59, 58), 6.0)
	fixture.surfaces.reverse()
	expect.call(tie.snapped and tie.surface == b and tie.anchor == Vector2(60, 60)
			and direct_tie.surface == b and not direct_tie.snapped and nearest.surface == a
			and resolver.resolve(fixture, plant, Vector2(60, 55), 6.0).surface == b,
			"Equal-distance candidates prefer layer then stable ID and a closer lower layer can win")
	var blocked := func(anchor: Vector2) -> bool: return anchor.x < 120.0
	expect.call(not resolver.resolve(room, figure, Vector2(118, 84), 7.0, blocked).is_valid()
			and not resolver.resolve(room, figure, Vector2(128, 84), 7.0, blocked).is_valid(),
			"A blocked desired or projected anchor cannot turn into a valid placement")


func _surface(id: StringName, bounds: Rect2, layer: int) -> SurfaceDefinition:
	var surface := SurfaceDefinition.new()
	surface.surface_id = id
	surface.surface_type = &"shelf"
	surface.region = bounds
	surface.layer = layer
	return surface


func _return_contract(expect: Callable) -> void:
	var directory := "user://ch03b-return"
	DirAccess.make_dir_recursive_absolute(directory)
	var repo := PausedRepository.new(CATALOG, directory)
	var session: Variant = GameSession.new(CATALOG, repo)
	expect.call(await session.return_item(&"sofa") == ERR_UNCONFIGURED,
			"Inventory return requires an active session")
	await session.start_new_game()
	var initial: Dictionary = session.snapshot()
	for id: StringName in [&"unknown", &"fixed_shelf", &"vintage_figure"]:
		expect.call(await session.return_item(id) == ERR_INVALID_PARAMETER and session.snapshot() == initial,
				"Return rejects non-movable or unavailable item %s" % id)
	expect.call(await session.return_item(&"sofa") == ERR_DOES_NOT_EXIST and session.snapshot() == initial,
			"Returning an unplaced item does not create a revision")

	await session.place_item(&"sofa", &"floor", Vector2(0.4, 0.4))
	await session.complete_activity(SEARCH)
	await session.place_item(&"vintage_figure", &"shelf", Vector2(0.5, 0.5))
	await session.place_item(&"plant", &"floor", Vector2(0.75, 0.6))
	var before: Dictionary = session.snapshot()
	repo.fail = true
	expect.call(await session.return_item(&"vintage_figure") == ERR_CANT_CREATE and session.snapshot() == before,
			"A failed inventory return retains the confirmed room and revision")
	repo.fail = false
	repo.paused = true
	var result: Array[Error] = []
	_request_return(session, &"vintage_figure", result)
	expect.call(result.is_empty() and session.snapshot() == before
			and await session.return_item(&"plant") == ERR_BUSY,
			"Return keeps the confirmed snapshot and rejects repeated input during the write")
	repo.paused = false
	repo.released.emit()
	var winner: Dictionary = session.snapshot()
	expect.call(result == [OK] and winner.revision == before.revision + 1
			and winner.placements == [before.placements[0], before.placements[2]]
			and winner.owned_item_ids == before.owned_item_ids
			and winner.completed_activity_ids == before.completed_activity_ids,
			"Returning a reward removes only its placement, preserving order, ownership and completion")
	expect.call(await session.return_item(&"vintage_figure") == ERR_DOES_NOT_EXIST and session.snapshot() == winner,
			"Repeated return of the same item writes nothing")
	var other := GameSession.new(CATALOG, SaveRepository.new(CATALOG, directory))
	expect.call(await other.continue_game() == OK and _equivalent(other.snapshot(), winner),
			"Reload preserves the returned reward in ownership and the other placements")
	await other.place_item(&"sofa", &"floor", Vector2(0.55, 0.55))
	var concurrent := other.snapshot()
	expect.call(await session.return_item(&"sofa") == ERR_BUSY and _equivalent(session.snapshot(), concurrent),
			"A stale inventory return adopts the winning snapshot without applying the removal")
	DirAccess.remove_absolute(directory.path_join("player_save.json"))
	DirAccess.remove_absolute(directory.path_join("player_save.backup.json"))
	expect.call(await session.return_item(&"sofa") == ERR_BUSY and session.snapshot().is_empty(),
			"An inventory-return conflict with no usable slots clears the active session")


func _equivalent(left: Dictionary, right: Dictionary) -> bool:
	if left.is_empty() or right.is_empty():
		return left.is_empty() and right.is_empty()
	for key in ["schema_version", "revision", "owned_item_ids", "completed_activity_ids"]:
		if left[key] != right[key]:
			return false
	if left.placements.size() != right.placements.size():
		return false
	for i in left.placements.size():
		var a: Dictionary = left.placements[i]
		var b: Dictionary = right.placements[i]
		for key in ["item_id", "room_id", "surface_id", "order"]:
			if a[key] != b[key]:
				return false
		if not is_equal_approx(float(a.x), float(b.x)) or not is_equal_approx(float(a.y), float(b.y)):
			return false
	return true

func _request_return(session: Variant, id: StringName, result: Array[Error]) -> void:
	result.append(await session.return_item(id))


func _empty_inventory(tree: SceneTree, expect: Callable) -> void:
	var directory := "user://ch03b-empty"
	DirAccess.make_dir_recursive_absolute(directory)
	var session := GameSession.new(CATALOG, SaveRepository.new(CATALOG, directory))
	await session.start_new_game()
	var home := HOME.instantiate()
	_attach(tree, home, Vector2(390, 844))
	home.present(CATALOG, session)
	await _frames(tree)
	await session.place_item(&"sofa", &"floor", Vector2(0.35, 0.5))
	await session.place_item(&"plant", &"floor", Vector2(0.73, 0.5))
	home.present(CATALOG, session)
	await _frames(tree)
	var tray: Control = home.get_node("%Inventory")
	var slots: Control = home.get_node("%Slots")
	var control: Control = tray.get_node("Empty")
	var room: Control = home.get_node("%Room")
	var lamp_name: Button = slots.get_child(0).get_child(1)
	lamp_name.pressed.emit()
	await _frames(tree)
	_click(home, room.canvas_point(Vector2(120, 149)), false)
	await _frames(tree)
	expect.call(session.snapshot().placements.size() == 3 and slots.get_child_count() == 0 and control.visible
			and tray.size.y <= 76.0 and not tray.covers(home.size / 2.0),
			"Placing the last movable object displays a compact empty tray instead of covering the room")
	var reloaded := GameSession.new(CATALOG, SaveRepository.new(CATALOG, directory))
	await reloaded.continue_game()
	home.present(CATALOG, reloaded)
	await _frames(tree)
	expect.call(control.visible and tray.size.y <= 76.0 and not tray.covers(home.size / 2.0),
			"Reloading keeps the empty tray compact in portrait")
	home.get_parent().size = Vector2(844, 390)
	await _frames(tree)
	expect.call(control.visible and tray.size.y <= 164.0 and not tray.covers(home.size / 2.0),
			"Rotation keeps the empty tray compact in landscape")
	if reloaded.has_method("return_item"):
		_click(home, room.canvas_point(Vector2(120, 133)), true)
		await _frames(tree)
		var store: Button = home.get_node("%HUD/ReturnItem")
		expect.call(store.is_visible_in_tree(), "Selecting a placed item offers an explicit inventory-return action")
		store.pressed.emit()
		await _frames(tree)
		expect.call(not control.visible and slots.get_child_count() == 1
				and slots.get_child(0).get_child(1).text == "ITEM_FLOOR_LAMP"
				and reloaded.snapshot().placements.size() == 2,
				"Returning one item replaces the empty notice with exactly one inventory entry")
	home.get_parent().queue_free()
	await _frames(tree)


func _gestures(tree: SceneTree, expect: Callable) -> void:
	var directory := "user://ch03b-gestures"
	DirAccess.make_dir_recursive_absolute(directory)
	var repo := PausedRepository.new(CATALOG, directory)
	var session := GameSession.new(CATALOG, repo)
	await session.start_new_game()
	await session.place_item(&"sofa", &"floor", Vector2(0.42, 0.53))
	await session.complete_activity(SEARCH)
	await session.place_item(&"vintage_figure", &"shelf", Vector2(0.5, 0.5))
	var home := HOME.instantiate()
	var host := _attach(tree, home, Vector2(390, 844))
	home.present(CATALOG, session)
	await _frames(tree)
	var room: Variant = home.get_node("%Room")
	var sofa := CATALOG.find_item(&"sofa")
	var figure := CATALOG.find_item(&"vintage_figure")
	var floor_surface := CATALOG.room.find_surface(&"floor")
	var source_anchor := floor_surface.anchor_at(Vector2(0.42, 0.53))
	var start: Vector2 = room.canvas_point(source_anchor - Vector2(-6, 12))
	_press(home, start, true, true)
	_move(home, start + Vector2(5, 0), true)
	expect.call(room.preview == null and room.drag_source == null, "A small touch movement does not start the drag or ghost the source")
	var desired := Vector2(98, 137)
	var target: Vector2 = room.canvas_point(desired - Vector2(-6, 12)) + Vector2(0, 48)
	_move(home, target, true)
	expect.call(room.preview.is_valid() and not room.preview.snapped and room.preview.anchor.is_equal_approx(desired)
			and room.drag_source == sofa, "Touch dragging combines the nonzero grab offset and the upward viewport offset")
	var unchanged := session.snapshot()
	_press(home, target, false, true, true)
	_press(home, target, false, false)
	await _frames(tree)
	expect.call(room.preview == null and room.drag_source == null and session.snapshot() == unchanged,
			"Touch cancellation and a following release restore the source without a write")
	for viewport: Vector2 in [Vector2(320, 568), Vector2(390, 844), Vector2(844, 390),
			Vector2(740, 320), Vector2(768, 1024), Vector2(1366, 768)]:
		host.size = viewport
		await _frames(tree)
		home.get_node("%RoomViewButton").pressed.emit()
		var frame: Rect2 = room.image_rect()
		start = room.canvas_point(source_anchor - Vector2(-6, 12))
		var pointer: Vector2 = room.canvas_point(desired - Vector2(-6, 12)) + Vector2(0, 48)
		_press(home, start, true, true)
		_move(home, pointer, true)
		var valid_touch: bool = room.preview != null and room.preview.is_valid() and room.preview.anchor.is_equal_approx(desired)
		home.get_node("%HUD/EditRoom").pressed.emit()
		_press(home, pointer, false, true)
		await _frames(tree)
		expect.call(valid_touch and room.image_rect() == frame and room.preview == null
				and room.drag_source == null and session.snapshot() == unchanged,
				"Touch offset scales correctly and Room View cancels the gesture at %s" % viewport)

	host.size = Vector2(390, 844)
	await _frames(tree)
	start = room.canvas_point(source_anchor - Vector2(-6, 12))
	var mouse_target: Vector2 = room.canvas_point(Vector2(23, 145) - Vector2(-6, 12))
	_press(home, start, true, false)
	_move(home, mouse_target, false)
	var snapped: Vector2 = room.preview.anchor
	expect.call(room.preview.snapped and snapped.is_equal_approx(Vector2(26, 145)),
			"Mouse preview uses bounded snapping without the touch offset")
	_press(home, mouse_target, false, false)
	await _frames(tree)
	var committed: Dictionary = session.snapshot()
	var saved: Dictionary = room.placement_of(sofa)
	expect.call(committed.revision == unchanged.revision + 1 and floor_surface.anchor_at(Vector2(saved.x, saved.y))
			.is_equal_approx(snapped), "Released snap persists its exact preview anchor")

	home.get_node("%HUD").set_status("")
	var figure_edge: Vector2 = room.canvas_point(Vector2(149, 74))
	_click(home, figure_edge, true)
	var action: Button = home.get_node("%HUD/ReturnItem")
	expect.call(room.selected == figure and room.drag_source == null and action.visible,
			"Touch tolerance selects the small figurine outside its footprint without fading it")
	home.cancel_interaction()
	expect.call(room.find_item(Vector2(139, 80), 10.0) == figure
			and room.find_item(Vector2(155, 77), 2.0) == null,
			"Exact hits win and small-object fallback is bounded")

	start = room.canvas_point(snapped - Vector2(0, 12))
	mouse_target = room.canvas_point(Vector2(80, 145) - Vector2(0, 12))
	repo.paused = true
	repo.fail = true
	_press(home, start, true, false)
	_move(home, mouse_target, false)
	_press(home, mouse_target, false, false)
	expect.call(home.is_saving() and room.preview == null and room.drag_source == null
			and session.snapshot() == committed, "A pending save renders only the confirmed source")
	repo.paused = false
	repo.released.emit()
	await _frames(tree)
	expect.call(not home.is_saving() and room.placement_of(sofa) == saved and session.snapshot() == committed,
			"A failed move restores the original room placement")

	# Place the real feedback panel just past the desired anchor. The release pointer
	# and desired anchor are clear, but the nearest compatible shelf point is covered.
	var hud: Control = home.get_node("%HUD")
	hud.set_status("DECOR_INVALID")
	await _frames(tree)
	var panel: Control = hud.get_node("Feedback")
	panel.position = room.canvas_point(Vector2(119, 80))
	start = room.canvas_point(Vector2(141, 77))
	mouse_target = room.canvas_point(Vector2(118, 77))
	_press(home, start, true, false)
	_move(home, mouse_target, false)
	expect.call(home._stage_is_open_at(mouse_target) and home._anchor_is_open(Vector2(118, 84))
			and not home._anchor_is_open(Vector2(120, 84)) and room.preview != null
			and not room.preview.is_valid(), "A clear pointer and desired anchor cannot snap underneath a visible overlay")
	_press(home, mouse_target, false, false)
	await _frames(tree)
	expect.call(session.snapshot() == committed, "An overlay-blocked snap cannot modify the save")

	repo.fail = false
	await session.place_item(&"plant", &"floor", Vector2(26.0 / 180.0, 30.0 / 65.0))
	home.present(CATALOG, session)
	expect.call(room.find_item(snapped - Vector2(10, 10), 4.0) == sofa
			and room.find_item(snapped - Vector2(0, 10), 4.0).item_id == &"plant",
			"An exact hit beats a tolerant candidate and overlapping exact hits choose the topmost item")

	await session.complete_activity(PUZZLE)
	home.present(CATALOG, session)
	home._select_item(CATALOG.find_item(&"framed_show_poster"))
	await _frames(tree)
	var tap := Vector2(93, 41)
	_click(home, room.canvas_point(tap), true)
	await _frames(tree)
	var poster_saved: Dictionary = room.placement_of(CATALOG.find_item(&"framed_show_poster"))
	var wall := CATALOG.room.find_surface(&"wall")
	expect.call(not poster_saved.is_empty() and wall.anchor_at(Vector2(poster_saved.x, poster_saved.y))
			.is_equal_approx(tap), "Touch tap-to-place keeps the intended anchor without a drag offset")

	home.get_node("%HUD").set_status("")
	var before_release := session.snapshot()
	start = room.canvas_point(snapped - Vector2(12, 20))
	_press(home, start, true, false)
	_move(home, room.canvas_point(Vector2(80, 135) - Vector2(12, 20)), false)
	var prior_preview: Vector2 = room.preview.anchor
	var released := Vector2(100, 157)
	_press(home, room.canvas_point(released - Vector2(12, 20)), false, false)
	await _frames(tree)
	saved = room.placement_of(sofa)
	expect.call(prior_preview.is_equal_approx(Vector2(80, 135)) and session.snapshot().revision == before_release.revision + 1
			and floor_surface.anchor_at(Vector2(saved.x, saved.y)).is_equal_approx(released),
			"The final pointer position is resolved even when it differs from the last motion event")
	host.queue_free()
	await _frames(tree)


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


func _press(home: Control, point: Vector2, pressed: bool, touch: bool, cancelled := false) -> void:
	if touch:
		var input := InputEventScreenTouch.new()
		input.position = point
		input.pressed = pressed
		input.canceled = cancelled
		home._input(input)
	else:
		var input := InputEventMouseButton.new()
		input.position = point
		input.global_position = point
		input.button_index = MOUSE_BUTTON_LEFT
		input.pressed = pressed
		home._input(input)


func _move(home: Control, point: Vector2, touch: bool) -> void:
	if touch:
		var input := InputEventScreenDrag.new()
		input.position = point
		home._input(input)
	else:
		var input := InputEventMouseMotion.new()
		input.position = point
		input.global_position = point
		input.button_mask = MOUSE_BUTTON_MASK_LEFT
		home._input(input)


func _click(home: Control, point: Vector2, touch: bool) -> void:
	_press(home, point, true, touch)
	_press(home, point, false, touch)
