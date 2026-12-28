extends RefCounted

const GEOMETRY_FIXTURE := preload("res://tests/room_geometry_fixture.gd")
var CATALOG: ContentCatalog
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
	CATALOG = GEOMETRY_FIXTURE.historical_catalog()
	await _empty_inventory(tree, expect)
	if not ResourceLoader.exists(RESOLVER):
		print("SKIP: CH-03B placement assistance and inventory return require the runtime")
		return
	_resolver(load(RESOLVER), expect)
	await _return_contract(expect)
	await _gestures(tree, expect)
	if load("res://scenes/home/decoration_home.gd").has_method("_adaptive_touch_lift"):
		await _adaptive_matrix(tree, expect)
		await _adaptive_reposition(tree, expect)
		await _selection_priority(tree, expect)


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
	GEOMETRY_FIXTURE.at_historical_scale(home)
	await _frames(tree)
	await session.place_item(&"sofa", &"floor", Vector2(0.35, 0.5))
	await session.place_item(&"plant", &"floor", Vector2(0.73, 0.5))
	home.present(CATALOG, session)
	GEOMETRY_FIXTURE.at_historical_scale(home)
	await _frames(tree)
	var tray: Control = home.get_node("%Inventory")
	var slots: Control = home.get_node("%Slots")
	var dock := GEOMETRY_FIXTURE.has_dock()
	var control: Control = tray.get_node_or_null("Empty")
	var room: Control = home.get_node("%Room")
	var lamp_name := GEOMETRY_FIXTURE.item_button(slots.get_child(0))
	if dock:
		home.get_node("%InventoryButton").button_pressed = true
		await _frames(tree)
		_click(home, lamp_name.get_global_rect().get_center(), true)
	else:
		lamp_name.pressed.emit()
	await _frames(tree)
	_click(home, room.canvas_point(Vector2(120, 149)), false)
	await _frames(tree)
	var local_paint := GEOMETRY_FIXTURE.has_local_paint()
	var compact := _empty_tray(home, tray, slots, control, dock, local_paint)
	expect.call(session.snapshot().placements.size() == 3 and GEOMETRY_FIXTURE.stored_keys(home).is_empty()
			and compact and tray.size.y <= 76.0 and not tray.covers(home.size / 2.0),
			"Placing the last movable object leaves the room clear and no items in storage")
	var reloaded := GameSession.new(CATALOG, SaveRepository.new(CATALOG, directory))
	await reloaded.continue_game()
	home.present(CATALOG, reloaded)
	GEOMETRY_FIXTURE.at_historical_scale(home)
	await _frames(tree)
	if dock:
		home.get_node("%InventoryButton").button_pressed = true
		await _frames(tree)
	compact = _empty_tray(home, tray, slots, control, dock, local_paint)
	expect.call(compact and GEOMETRY_FIXTURE.stored_keys(home).is_empty()
			and tray.size.y <= 76.0 and not tray.covers(home.size / 2.0),
			"Reloading keeps the tray compact in portrait when all furniture is in the room")
	home.get_parent().size = Vector2(844, 390)
	await _frames(tree)
	if local_paint:
		compact = _empty_tray(home, tray, slots, control, dock, local_paint)
	elif dock:
		compact = tray.visible and slots.get_child_count() == 3 and tray.size.x <= 70.0 \
				and not tray.get_global_rect().intersects(room.image_rect())
	else:
		compact = control.visible and tray.size.y <= 164.0
	expect.call(compact and not tray.covers(home.size / 2.0),
			"Rotation keeps the tray compact in landscape when all furniture is in the room")
	if reloaded.has_method("return_item"):
		_click(home, room.canvas_point(Vector2(120, 133)), true)
		await _frames(tree)
		var store: Button = home.get_node("%HUD/ReturnItem")
		expect.call(store.is_visible_in_tree(), "Selecting a placed item offers an explicit inventory-return action")
		store.pressed.emit()
		await _frames(tree)
		expect.call((dock or not control.visible) and slots.get_child_count() == (3 if dock and not local_paint else 1)
				and GEOMETRY_FIXTURE.stored_keys(home) == ["ITEM_FLOOR_LAMP"]
				and GEOMETRY_FIXTURE.item_key(slots.get_child(0)) == "ITEM_FLOOR_LAMP"
				and reloaded.snapshot().placements.size() == 2,
				"Returning one item puts exactly one object in storage at the start of the tray")
	home.get_parent().queue_free()
	await _frames(tree)


func _empty_tray(home: Control, tray: Control, slots: Control, control: Control, dock: bool, local_paint: bool) -> bool:
	if not dock:
		return slots.get_child_count() == 0 and control.visible
	if not local_paint:
		return tray.visible and slots.get_child_count() == 3
	var title: Label = home.get_node("HUD/SelectionTitle")
	return slots.get_child_count() == 0 and not tray.visible and title.is_visible_in_tree() \
			and title.text == "DECOR_EMPTY_LANDSCAPE" and home.get_node("%Done").is_visible_in_tree()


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
	GEOMETRY_FIXTURE.at_historical_scale(home)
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
		if home.has_method("_adaptive_touch_lift"):
			pointer = _seek_touch(home, room, desired, Vector2(-6, 12))
		else:
			_move(home, pointer, true)
		var valid_touch: bool = room.preview != null and room.preview.is_valid() and room.preview.anchor.distance_to(desired) < 0.01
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
	start = room.canvas_point(Vector2(141, 77))
	mouse_target = room.canvas_point(Vector2(118, 77))
	_press(home, start, true, false)
	# The dock retracts on pickup. Move the obstruction into the resulting
	# layout so the snap test exercises a genuinely covered destination.
	_move(home, start - Vector2(12, 0), false)
	panel.position = room.canvas_point(Vector2(119, 80))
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
	GEOMETRY_FIXTURE.at_historical_scale(home)
	expect.call(room.find_item(snapped - Vector2(10, 10), 4.0) == sofa
			and room.find_item(snapped - Vector2(0, 10), 4.0).item_id == &"plant",
			"An exact hit beats a tolerant candidate and overlapping exact hits choose the topmost item")

	await session.complete_activity(PUZZLE)
	home.present(CATALOG, session)
	GEOMETRY_FIXTURE.at_historical_scale(home)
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


# Invert the observed preview by sending in-viewport events. The fixture uses the
# gesture's monotone response rather than duplicating its displacement formula.
func _seek_touch(home: Control, room: Variant, requested: Vector2, grab: Vector2) -> Vector2:
	var stage: Rect2 = room.get_global_rect()
	var x: float = room.canvas_point(requested - grab).x
	var lo := stage.position.y + 0.001
	var hi := stage.end.y - 0.001
	var pointer := Vector2(x, (lo + hi) * 0.5)
	for step in range(19):
		pointer.y = (lo + hi) * 0.5
		_move(home, pointer, true)
		if room.preview.desired_anchor.y < requested.y:
			lo = pointer.y
		else:
			hi = pointer.y
	return pointer


func _adaptive_matrix(tree: SceneTree, expect: Callable) -> void:
	var directory := "user://ch03b-adaptive"
	DirAccess.make_dir_recursive_absolute(directory)
	var session := GameSession.new(CATALOG, SaveRepository.new(CATALOG, directory))
	await session.start_new_game()
	await session.complete_activity(PUZZLE)
	await session.complete_activity(SEARCH)
	var home := HOME.instantiate()
	var host := _attach(tree, home, Vector2(390, 844))
	var room: Variant = home.get_node("%Room")
	var inventory: Control = home.get_node("%Inventory")
	var slots: Control = home.get_node("%Slots")
	var controller: Variant = home.get_script()
	var resolver: Variant = load(RESOLVER)
	var pairs := [[&"sofa", &"floor"], [&"plant", &"floor"], [&"plant", &"shelf"],
			[&"floor_lamp", &"floor"], [&"framed_show_poster", &"wall"], [&"vintage_figure", &"shelf"]]
	for screen: Vector2 in [Vector2(320, 568), Vector2(390, 844), Vector2(844, 390),
			Vector2(740, 320), Vector2(768, 1024), Vector2(1366, 768)]:
		host.size = screen
		for pair in pairs:
			var item := CATALOG.find_item(pair[0])
			var surface := CATALOG.room.find_surface(pair[1])
			home.present(CATALOG, session)
			GEOMETRY_FIXTURE.at_historical_scale(home)
			if GEOMETRY_FIXTURE.has_dock():
				home.get_node("%InventoryButton").button_pressed = true
			var only_item: Array[ItemDefinition] = [item]
			inventory.show_items(only_item)
			await _frames(tree)
			var legal: Rect2 = resolver.legal_anchors(CATALOG.room, item, surface)
			var stage: Rect2 = room.get_global_rect()
			var scale: float = room.canvas_point(Vector2(0, 1)).y - room.canvas_point(Vector2.ZERO).y
			var geometry_ok := true
			for grab_y: float in [0.0, item.anchor.y - item.size.y * 0.1, item.anchor.y - item.size.y * 0.7]:
				var prior := -INF
				var span := 0.0
				var first := 0.0
				var last := 0.0
				for pixel in range(1, floori(stage.size.y)):
					var y := stage.position.y + pixel
					var base := y + (grab_y - item.anchor.y) * scale
					var footprint := Rect2(0, base, float(item.size.x) * scale, float(item.size.y) * scale)
					var lift: float = controller._adaptive_touch_lift(y, footprint, stage, 48.0)
					var anchor := y + grab_y * scale - lift
					var direct: Vector2 = room.room_point(Vector2(stage.get_center().x, anchor))
					if pixel == 1:
						first = direct.y
					else:
						span = anchor - prior
						geometry_ok = geometry_ok and span >= 0.249 and span <= 1.751
					last = direct.y
					prior = anchor
					geometry_ok = geometry_ok and lift >= 0.0 and lift <= maxf(0.0, base - stage.position.y) + 0.001
				geometry_ok = geometry_ok and first <= legal.position.y + 0.6 and last >= legal.end.y - 0.6
			expect.call(geometry_ok, "%s/%s reachability and monotone footprint mapping at %s" % [item.item_id, surface.surface_id, screen])

			var grip: Control = slots.get_child(0).get_child(0)
			var source := grip.get_global_rect().get_center()
			var before := session.snapshot()
			_press(home, source, true, true)
			var reached := 0
			var covered := 0
			var last_open := Vector2.ZERO
			for f: float in [0.02, 0.5, 0.98]:
				var goal := Vector2(legal.get_center().x, legal.position.y + legal.size.y * f)
				var target := _seek_touch(home, room, goal, Vector2.ZERO)
				if not home._stage_is_open_at(target) or not home._anchor_is_open(goal):
					if inventory.covers(target) or inventory.covers(room.canvas_point(goal)):
						covered += 1
					continue
				var preview: Variant = room.preview
				if preview.is_valid() and not preview.snapped and preview.surface == surface 						and preview.anchor.distance_to(goal) < 0.01:
					reached += 1
					last_open = target
			expect.call(reached >= 2 and reached + covered == 3 and session.snapshot() == before,
					"%s/%s upper, middle and lower in-viewport touch destinations at %s (%s open, %s tray-blocked)" % [
						item.item_id, surface.surface_id, screen, reached, covered])
			_move(home, last_open, true)
			var preview: Variant = room.preview
			_press(home, last_open, false, true)
			await _frames(tree)
			var placed: Dictionary = room.placement_of(item)
			expect.call(not placed.is_empty() and placed.surface_id == surface.surface_id
					and surface.anchor_at(Vector2(placed.x, placed.y)).distance_to(preview.anchor) < 0.01
					and session.snapshot().revision == before.revision + 1,
					"%s/%s preview commits exactly once at %s" % [item.item_id, surface.surface_id, screen])
			await (session as Variant).return_item(item.item_id)
	host.queue_free()
	await _frames(tree)


func _adaptive_reposition(tree: SceneTree, expect: Callable) -> void:
	var directory := "user://ch03b-adaptive-move"
	DirAccess.make_dir_recursive_absolute(directory)
	var session := GameSession.new(CATALOG, SaveRepository.new(CATALOG, directory))
	await session.start_new_game()
	await session.complete_activity(PUZZLE)
	await session.complete_activity(SEARCH)
	await session.place_item(&"sofa", &"floor", Vector2(0.45, 0.55))
	await session.place_item(&"floor_lamp", &"floor", Vector2(0.76, 0.60))
	await session.place_item(&"framed_show_poster", &"wall", Vector2(0.56, 0.39))
	await session.place_item(&"vintage_figure", &"shelf", Vector2(0.5, 0.5))
	var home := HOME.instantiate()
	var host := _attach(tree, home, Vector2(844, 390))
	home.present(CATALOG, session)
	GEOMETRY_FIXTURE.at_historical_scale(home)
	await _frames(tree)
	var room: Variant = home.get_node("%Room")
	var before := session.snapshot()
	var floor_surface := CATALOG.room.find_surface(&"floor")
	var sofa := CATALOG.find_item(&"sofa")
	var grab := Vector2(-7, 15)
	var sofa_source: Vector2 = room.canvas_point(floor_surface.anchor_at(Vector2(0.45, 0.55)) - grab)
	_press(home, sofa_source, true, true)
	var boundary := _seek_touch(home, room, Vector2(94, 178), grab)
	var low: Variant = room.preview
	expect.call(low.is_valid() and not low.snapped and low.anchor.distance_to(Vector2(94, 178)) < 0.01
			and room.drag_source == sofa and session.snapshot() == before,
			"An off-center touch grip on the placed sofa reaches the lower floor before saving")
	_press(home, boundary, false, true, true)
	expect.call(room.preview == null and room.drag_source == null and session.snapshot() == before,
			"Cancel during boundary adaptation clears the lift and the prospective placement")

	_press(home, sofa_source, true, true)
	var snap_release := _seek_touch(home, room, Vector2(22, 177), grab)
	var snap: Variant = room.preview
	expect.call(snap.is_valid() and snap.snapped and snap.anchor.distance_to(Vector2(26, 177)) < 0.01,
			"Boundary-adapted dragging still snaps a small footprint miss")
	_seek_touch(home, room, Vector2(17, 172), grab)
	expect.call(not room.preview.is_valid() and session.snapshot() == before,
			"An adaptive drag rejects a destination beyond the unchanged tolerance")
	_press(home, snap_release, false, true)
	await _frames(tree)
	var after := session.snapshot()
	var sofa_placement := after.placements.back() as Dictionary
	expect.call(after.revision == before.revision + 1 and sofa_placement.item_id == &"sofa"
			and floor_surface.anchor_at(Vector2(sofa_placement.x, sofa_placement.y)).distance_to(snap.anchor) < 0.01,
			"A touch release different from the last motion commits its own resolved anchor once")

	host.size = Vector2(390, 844)
	home.present(CATALOG, session)
	GEOMETRY_FIXTURE.at_historical_scale(home)
	await _frames(tree)
	var wall := CATALOG.room.find_surface(&"wall")
	var poster := CATALOG.find_item(&"framed_show_poster")
	var poster_anchor := wall.anchor_at(Vector2(0.56, 0.39))
	for grab_y: float in [3.0, 26.0]:
		var point: Vector2 = room.canvas_point(Vector2(100, 75))
		var source: Vector2 = room.canvas_point(poster_anchor + Vector2(4, grab_y))
		_press(home, source, true, true)
		_move(home, point, true)
		var preview: Variant = room.preview
		var base: Vector2 = room.canvas_point(preview.anchor - poster.anchor + Vector2(poster.size))
		expect.call(preview.is_valid() and room.drag_source == poster and point.y - base.y >= 9.99,
				"Poster grab %s preserves its geometry-aware finger clearance in portrait" % grab_y)
		_press(home, point, false, true, true)
	var lamp := CATALOG.find_item(&"floor_lamp")
	var lamp_anchor := floor_surface.anchor_at(Vector2(0.76, 0.60))
	var lamp_source: Vector2 = room.canvas_point(lamp_anchor - Vector2(0, 38))
	var lamp_target: Vector2 = room.canvas_point(Vector2(80, 145))
	_press(home, lamp_source, true, true)
	_move(home, lamp_target, true)
	var lamp_bottom: Vector2 = room.canvas_point(room.preview.anchor - lamp.anchor + Vector2(lamp.size))
	expect.call(room.preview.is_valid() and room.drag_source == lamp and lamp_target.y - lamp_bottom.y >= 9.99,
			"The projected floor lamp clears a near-top finger grab")
	_press(home, lamp_target, false, true, true)

	var figure := CATALOG.find_item(&"vintage_figure")
	var shelf := CATALOG.room.find_surface(&"shelf")
	var figure_source: Vector2 = room.canvas_point(Vector2(141, 77))
	_press(home, figure_source, true, true)
	var shelf_request := Vector2(149, 85)
	var figure_target := _seek_touch(home, room, shelf_request, Vector2(0, 7))
	var effective_lift: float = figure_target.y + room.canvas_point(Vector2(0, 7)).y 			- room.canvas_point(Vector2.ZERO).y - room.canvas_point(room.preview.anchor).y
	expect.call(room.preview.is_valid() and room.preview.surface == shelf and room.drag_source == figure
			and absf(effective_lift - 48.0) < 0.01 and session.snapshot() == after,
			"The small figurine keeps the preferred lift after larger, cancelled touch drags")
	_press(home, figure_target, false, true, true)

	var hud: Control = home.get_node("%HUD")
	var panel: Control = hud.get_node("Feedback")
	for x: float in [118.0, 120.0]:
		hud.set_status("X")
		await _frames(tree)
		_press(home, figure_source, true, true)
		_move(home, figure_source - Vector2(12, 0), true)
		panel.position = room.canvas_point(Vector2(119, 83.5))
		var target := _seek_touch(home, room, Vector2(x, 84), Vector2(0, 7))
		expect.call(home._stage_is_open_at(target) and not home._anchor_is_open(Vector2(120, 84))
				and home._anchor_is_open(Vector2(x, 84)) == (x < 120.0)
				and not room.preview.is_valid(),
				"Adaptive touch rejects a covered %s anchor with the actual pointer clear" % (
					"snapped" if x < 120.0 else "desired"))
		_press(home, target, false, true)
		await _frames(tree)
	expect.call(session.snapshot() == after, "Overlay rejections leave the confirmed adaptive-move snapshot untouched")
	host.queue_free()
	await _frames(tree)

func _selection_priority(tree: SceneTree, expect: Callable) -> void:
	var directory := "user://ch03b-selection"
	DirAccess.make_dir_recursive_absolute(directory)
	var session := GameSession.new(CATALOG, SaveRepository.new(CATALOG, directory))
	await session.start_new_game()
	await session.complete_activity(PUZZLE)
	await session.complete_activity(SEARCH)
	for fixture in [[&"sofa", 71.0], [&"plant", 110.0], [&"floor_lamp", 128.0]]:
		await session.place_item(fixture[0], &"floor", Vector2(fixture[1] / 180.0, 36.0 / 65.0))
	await session.place_item(&"vintage_figure", &"shelf", Vector2(0.5, 0.5))
	var home := HOME.instantiate()
	var host := _attach(tree, home, Vector2(390, 844))
	home.present(CATALOG, session)
	GEOMETRY_FIXTURE.at_historical_scale(home)
	await _frames(tree)
	var room: Variant = home.get_node("%Room")
	var before := session.snapshot()
	for trial in [[Vector2(71, 134), &"sofa"], [Vector2(149, 75), &"vintage_figure"],
			[Vector2(117.5, 136), &"plant"], [Vector2(119.4, 136), &"floor_lamp"]]:
		_click(home, room.canvas_point(trial[0]), true)
		expect.call(room.selected != null and room.selected.item_id == trial[1] and session.snapshot() == before,
				"Selection switches to %s without moving furniture or writing" % trial[1])
	home.cancel_interaction()
	_click(home, room.canvas_point(Vector2(153, 75)), true)
	expect.call(room.selected == null and session.snapshot() == before, "A point beyond tolerance selects nothing")
	_click(home, room.canvas_point(Vector2(149, 75)), true)
	expect.call(room.selected != null and room.selected.item_id == &"vintage_figure" and session.snapshot() == before,
			"An unselected small object still accepts a near miss without writing")
	_click(home, room.canvas_point(Vector2(71, 134)), true)
	var hud: Control = home.get_node("%HUD")
	var return_button: Control = hud.get_node("ReturnItem")
	return_button.position = room.canvas_point(Vector2(140, 73))
	_click(home, room.canvas_point(Vector2(149, 75)), true)
	expect.call(room.selected.item_id == &"sofa" and session.snapshot() == before,
			"The contextual overlay blocks switching through it")
	_click(home, room.canvas_point(Vector2(148, 162)), true)
	await _frames(tree)
	var repositioned := session.snapshot()
	expect.call(repositioned.revision == before.revision + 1 and repositioned.placements.back().item_id == &"sofa"
			and is_equal_approx(repositioned.placements.back().x, 148.0 / 180.0),
			"Empty-space tap still moves the previously selected furniture")
	home._select_item(CATALOG.find_item(&"framed_show_poster"))
	await _frames(tree)
	_click(home, room.canvas_point(Vector2(141, 78)), true)
	await _frames(tree)
	var after := session.snapshot()
	expect.call(after.revision == repositioned.revision + 1 and after.placements.back().item_id == &"framed_show_poster"
			and after.placements.back().surface_id == &"wall" and after.placements.size() == 5,
			"An armed unplaced inventory item takes priority over the figurine underneath")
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
