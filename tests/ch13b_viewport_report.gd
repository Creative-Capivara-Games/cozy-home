extends SceneTree
## Optional, reproducible CH-13B viewport coverage diagnostic; not a CI gate.
## Run against the verified baseline and matching runtime separately.
## Partition the viewport at projected anchor/landmark and actual overlay
## rectangle edges. Evaluate each cell against the real blocking predicate.

const CATALOG := preload("res://content/first_slice.tres")
const HOME := preload("res://scenes/home/home.tscn")
const SCREENS := [Vector2(320, 568), Vector2(390, 844), Vector2(844, 390),
	Vector2(768, 1024), Vector2(1366, 768), Vector2(740, 320)]


func _initialize() -> void:
	_run.call_deferred()


func _run() -> void:
	var profile := OS.get_environment("COZY_HOME_TEST_PROFILE")
	if profile.is_empty():
		push_error("Use a disposable COZY_HOME_TEST_PROFILE / XDG_DATA_HOME.")
		quit(1)
		return
	var path := "user://ch13b-coverage"
	if DirAccess.make_dir_recursive_absolute(path) != OK:
		quit(1)
		return
	var session := GameSession.new(CATALOG, SaveRepository.new(CATALOG, path))
	if await session.start_new_game() != OK or await session.complete_activity(&"davi_show_poster") != OK \
			or await session.complete_activity(&"nataliana_lake_creature") != OK:
		push_error("Could not seed isolated measurement save.")
		quit(1)
		return
	var before := session.snapshot()
	for screen: Vector2 in SCREENS:
		var scale_factor := minf(screen.x, screen.y) / 360.0
		var host := Control.new()
		host.size = screen / scale_factor
		root.add_child(host)
		var home := HOME.instantiate() as Control
		home.theme = preload("res://scenes/ui/cozy_shell.tres")
		host.add_child(home)
		home.call("present", CATALOG, session)
		await process_frame
		await process_frame
		if preload("res://tests/room_geometry_fixture.gd").has_dock():
			home.get_node("%InventoryButton").button_pressed = true
			await process_frame
			await process_frame
		_measure(home, screen, "open")
		home.get_node("%InventoryButton").button_pressed = false
		await process_frame
		_measure(home, screen, "collapsed")
		home.get_node("%RoomViewButton").pressed.emit()
		await process_frame
		_measure(home, screen, "overview")
		host.queue_free()
		await process_frame
	if session.snapshot() != before:
		push_error("Measurement unexpectedly mutated the save.")
		quit(1)
		return
	quit(0)


func _project(room: Control, rect: Rect2) -> Rect2:
	var top_left: Vector2 = room.call("canvas_point", rect.position)
	var bottom_right: Vector2 = room.call("canvas_point", rect.end)
	return Rect2(top_left, bottom_right - top_left)


func _measure(home: Control, screen: Vector2, mode: String) -> void:
	var room := home.get_node("%Room") as Control
	var stage := home.get_global_rect()
	var anchor_regions: Array[Rect2] = []
	for item: ItemDefinition in CATALOG.items:
		for surface: SurfaceDefinition in CATALOG.room.surfaces:
			var anchors := PlacementResolver.legal_anchors(CATALOG.room, item, surface)
			if anchors.has_area():
				anchor_regions.append(_project(room, anchors))
	var projected_room := _project(room, CATALOG.room.bounds)
	var window := Rect2(19, 18, 46, 43)
	var shelf := Rect2(120, 88, 42, 15)
	if CATALOG.room.has_method("landmark_rect"):
		window = CATALOG.room.call("landmark_rect", &"window")
		shelf = CATALOG.room.call("landmark_rect", &"fixed_shelf")
		if not shelf.has_area():
			shelf = CATALOG.room.call("landmark_rect", &"shelf")
	var window_rect := _project(room, window)
	var shelf_rect := _project(room, shelf)
	var regions := anchor_regions.duplicate()
	regions.append_array([window_rect, shelf_rect, projected_room])
	for action: Button in home.get_node("HUD").find_children("*", "Button", true, false):
		if action.is_visible_in_tree():
			regions.append(action.get_global_rect())
	for path: NodePath in ["HUD/Feedback", "Inventory"]:
		var overlay := home.get_node(path) as Control
		if overlay.is_visible_in_tree():
			regions.append(overlay.get_global_rect())
	var xs: Array[float] = [stage.position.x, stage.end.x]
	var ys: Array[float] = [stage.position.y, stage.end.y]
	for region: Rect2 in regions:
		var clipped := region.intersection(stage)
		if clipped.has_area():
			for x in [clipped.position.x, clipped.end.x]:
				if not xs.has(x):
					xs.append(x)
			for y in [clipped.position.y, clipped.end.y]:
				if not ys.has(y):
					ys.append(y)
	xs.sort()
	ys.sort()
	var legal := 0.0
	var clear := 0.0
	var window_visible := 0.0
	var shelf_visible := 0.0
	var window_clear := 0.0
	var shelf_clear := 0.0
	for y in range(ys.size() - 1):
		for x in range(xs.size() - 1):
			var cell := Rect2(Vector2(xs[x], ys[y]), Vector2(xs[x + 1] - xs[x], ys[y + 1] - ys[y]))
			var point := cell.get_center()
			var area := cell.get_area()
			var open: bool = home.call("_stage_is_open_at", point)
			if window_rect.has_point(point):
				window_visible += area
				window_clear += area if open else 0.0
			if shelf_rect.has_point(point):
				shelf_visible += area
				shelf_clear += area if open else 0.0
			for anchor_region in anchor_regions:
				if anchor_region.has_point(point):
					legal += area
					clear += area if open else 0.0
					break
	var total := stage.get_area()
	var result := {"viewport": [int(screen.x), int(screen.y)], "mode": mode,
		"projected_room_coverage_pct": _percent(projected_room.intersection(stage).get_area(), total),
		"legal_anchor_pct": _percent(legal, total), "open_anchor_pct": _percent(clear, total),
		"window_visible_pct": _percent(window_visible, window_rect.get_area()),
		"window_clear_pct": _percent(window_clear, window_rect.get_area()),
		"shelf_visible_pct": _percent(shelf_visible, shelf_rect.get_area()),
		"shelf_clear_pct": _percent(shelf_clear, shelf_rect.get_area())}
	print("CH13B_VIEWPORT " + JSON.stringify(result))


func _percent(numerator: float, denominator: float) -> float:
	return snappedf(clampf(100.0 * numerator / maxf(denominator, 0.001), 0.0, 100.0), 0.1)
