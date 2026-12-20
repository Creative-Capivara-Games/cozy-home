extends SceneTree

## Read-only layout report for portrait_study.tscn. It measures visible target
## points before panning. It does not infer collision-free floor capacity.
const STUDY := preload("res://experiments/home/portrait_study.tscn")
const PAIRS := [[&"sofa", &"floor"], [&"floor_lamp", &"floor"], [&"plant", &"floor"],
	[&"plant", &"shelf"], [&"plant", &"cabinet_top"], [&"vintage_figure", &"cabinet_top"]]


func _initialize() -> void:
	call_deferred("_measure")


func _measure() -> void:
	print("Field | mode | origin and size in CSS px | ", PAIRS, " | window | shelf")
	# Desktop 1280 x 720 uses a centered 405 x 720 field in the Web shell.
	for field: Vector2 in [Vector2(320, 568), Vector2(390, 844), Vector2(405, 720)]:
		var host := Control.new()
		var scale_factor := minf(field.x / 360, field.y / 640)
		host.size = field / scale_factor
		root.add_child(host)
		var scene := STUDY.instantiate()
		host.add_child(scene)
		var home: DecorationHome = scene.get_node("Home")
		var view: DecorationRoom = scene.get_node("Home/Room")
		for mode: String in ["edit", "closed", "closer", "overview", "paint"]:
			match mode:
				"closed":
					home._set_inventory_open(false)
				"closer":
					home._set_inventory_open(true)
					view.zoom_at(1.35, view.get_global_rect().get_center())
				"overview":
					home._set_room_view(true)
				"paint":
					home._set_room_view(false)
					home._start_paint()
			# Allow the nested HUD and inventory containers to lay out.
			await process_frame
			await process_frame
			await process_frame
			var room := view.catalog.room
			var visible: Array[int] = []
			for pair: Array in PAIRS:
				var area := PlacementResolver.legal_anchors(room, view.catalog.find_item(pair[0]),
						room.find_surface(pair[1]))
				visible.append(_sample(home, view, area, 5))
			for key: StringName in [&"window", &"fixed_shelf"]:
				visible.append(_sample(home, view, room.landmark_rect(key), 3))
			var frame := view.image_rect()
			print(field, " | ", mode, " | ", (frame.position + view.position) * scale_factor,
					" ", frame.size * scale_factor, " | ", visible)
		host.queue_free()
		await process_frame
	quit()


func _sample(home: DecorationHome, view: DecorationRoom, area: Rect2, divisions: int) -> int:
	var count := 0
	for i in divisions:
		for j in divisions:
			var fraction := (Vector2(i, j) + Vector2(0.5, 0.5)) / float(divisions)
			var point := view.canvas_point(area.position + area.size * fraction)
			if not Rect2(Vector2.ZERO, home.size).has_point(point):
				continue
			if home._paint.visible:
				if point.y < home._paint.position.y:
					count += 1
			elif home._room_is_open_at(point):
				count += 1
	return count
