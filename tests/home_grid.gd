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
