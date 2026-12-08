class_name DecorationRoom
extends Control

const BORDER := Color("#69483c")
const SOURCE_OPACITY := 0.22
const VALID_CUE := Color("#3c6448")
const SNAP_CUE := Color("#725019")
const INVALID_CUE := Color("#9c3a40")

var catalog: ContentCatalog
var placements: Array[Dictionary] = []
var selected: ItemDefinition
var preview: PlacementResolver.Result
var drag_source: ItemDefinition

var ghost: Vector2:
	get:
		if preview == null:
			return Vector2.INF
		return preview.anchor if preview.is_valid() else preview.desired_anchor

var ghost_valid: bool:
	get:
		return preview != null and preview.is_valid()


func show_snapshot(content: ContentCatalog, snapshot: Dictionary) -> void:
	catalog = content
	placements.clear()
	for entry: Dictionary in snapshot.get("placements", []):
		var item := catalog.find_item(entry["item_id"])
		if catalog.room.item_fits(item, _saved_anchor(entry)):
			placements.append(entry)
	placements.sort_custom(_is_behind)
	queue_redraw()


func set_preview(item: ItemDefinition, result: PlacementResolver.Result = null,
		source: ItemDefinition = null) -> void:
	selected = item
	preview = result
	drag_source = source
	queue_redraw()


func image_rect() -> Rect2:
	var extent := catalog.room.bounds.size
	var scale_factor := minf(size.x / extent.x, size.y / extent.y)
	var fitted := extent * maxf(scale_factor, 0.01)
	return Rect2((size - fitted) * 0.5, fitted)


func room_point(canvas_point: Vector2) -> Vector2:
	var local := get_global_transform_with_canvas().affine_inverse() * canvas_point
	var frame := image_rect()
	var bounds := catalog.room.bounds
	return bounds.position + (local - frame.position) / frame.size * bounds.size


func canvas_point(point: Vector2) -> Vector2:
	var frame := image_rect()
	var bounds := catalog.room.bounds
	var local := frame.position + (point - bounds.position) / bounds.size * frame.size
	return get_global_transform_with_canvas() * local


func room_distance(viewport_units: float) -> float:
	var origin := canvas_point(catalog.room.bounds.position)
	return room_point(origin + Vector2(viewport_units, 0.0)).distance_to(catalog.room.bounds.position)


func find_item(point: Vector2, tolerance := 0.0) -> ItemDefinition:
	var nearest: ItemDefinition
	var nearest_distance := INF
	for i in range(placements.size() - 1, -1, -1):
		var entry := placements[i]
		var item := catalog.find_item(entry["item_id"])
		var area := Rect2(_saved_anchor(entry) - item.anchor, Vector2(item.size))
		if area.has_point(point):
			return item
		if tolerance > 0.0:
			var distance := point.distance_to(point.clamp(area.position, area.end))
			if distance <= tolerance and distance < nearest_distance:
				nearest = item
				nearest_distance = distance
	return nearest


func placement_of(item: ItemDefinition) -> Dictionary:
	if item != null:
		for entry in placements:
			if entry["item_id"] == item.item_id:
				return entry
	return {}


func drop_surface(item: ItemDefinition, point: Vector2) -> SurfaceDefinition:
	return PlacementResolver.direct_surface(catalog.room, item, point)

func _saved_anchor(entry: Dictionary) -> Vector2:
	var surface := catalog.room.find_surface(entry["surface_id"])
	return surface.anchor_at(Vector2(entry["x"], entry["y"]))


func _is_behind(a: Dictionary, b: Dictionary) -> bool:
	var layer_a := catalog.room.find_surface(a["surface_id"]).layer
	var layer_b := catalog.room.find_surface(b["surface_id"]).layer
	if layer_a != layer_b:
		return layer_a < layer_b
	if a["order"] != b["order"]:
		return a["order"] < b["order"]
	return String(a["item_id"]) < String(b["item_id"])


func _draw() -> void:
	if catalog == null:
		return
	var frame := image_rect()
	var bounds := catalog.room.bounds
	var scale_factor := frame.size / bounds.size
	var stage := Rect2(bounds.position - frame.position / scale_factor, size / scale_factor)
	draw_set_transform(frame.position - bounds.position * scale_factor, 0.0, scale_factor)
	_draw_placeholder_room(stage)
	if catalog.room.background != null:
		draw_texture_rect(catalog.room.background, bounds, false)
	for id in catalog.room.fixed_item_ids:
		var item := catalog.find_item(id)
		var shelf := catalog.room.find_surface(&"shelf").region
		var anchor := Vector2(shelf.get_center().x, shelf.end.y + item.size.y)
		paint_item(self, item, Rect2(anchor - item.anchor, Vector2(item.size)))
	for entry in placements:
		var item := catalog.find_item(entry["item_id"])
		var area := Rect2(_saved_anchor(entry) - item.anchor, Vector2(item.size))
		paint_item(self, item, area, SOURCE_OPACITY if drag_source == item else 1.0)
		if selected == item and preview == null:
			draw_rect(area.grow(1.0), VALID_CUE, false, 1.0)
	if selected != null:
		_draw_placement_guides()
		if ghost.is_finite():
			_draw_candidate()
	draw_set_transform(Vector2.ZERO)


func _draw_placement_guides() -> void:
	for surface in catalog.room.surfaces:
		var anchors := PlacementResolver.legal_anchors(catalog.room, selected, surface)
		if anchors.has_area():
			draw_rect(anchors, Color("#faf2b9"), false, 1.0)


func _draw_candidate() -> void:
	var area := Rect2(ghost - selected.anchor, Vector2(selected.size))
	var cue := INVALID_CUE
	if ghost_valid:
		cue = SNAP_CUE if preview.snapped else VALID_CUE
	paint_item(self, selected, area, 1.0 if ghost_valid else 0.65)
	draw_rect(area.grow(1.0), cue, false, 1.5)
	var mark := area.position + Vector2(area.size.x - 1.0, 1.0)
	draw_circle(mark, 5.0, cue)
	var ink := Color("#fff2d2")
	if not ghost_valid:
		draw_line(mark + Vector2(-2, -2), mark + Vector2(2, 2), ink, 1.25)
		draw_line(mark + Vector2(-2, 2), mark + Vector2(2, -2), ink, 1.25)
	elif preview.snapped:
		draw_polyline(PackedVector2Array([mark + Vector2(0, -3), mark + Vector2(3, 0),
				mark + Vector2(0, 3), mark + Vector2(-3, 0), mark + Vector2(0, -3)]), ink, 1.0)
	else:
		draw_polyline(PackedVector2Array([mark + Vector2(-3, 0), mark + Vector2(-1, 2),
				mark + Vector2(3, -2)]), ink, 1.2)

func _draw_placeholder_room(stage: Rect2) -> void:
	var floor := catalog.room.find_surface(&"floor").region
	var horizon := floor.position.y
	draw_rect(stage, Color("#f3d6a0"))
	draw_rect(Rect2(stage.position.x, horizon, stage.size.x, stage.end.y - horizon),
			Color("#c78b65"))
	draw_line(Vector2(stage.position.x, horizon), Vector2(stage.end.x, horizon),
			Color("#96674d"), 3.0)
	var plank_spacing := floor.size.y / 4.0
	var y := horizon + plank_spacing
	while y < stage.end.y:
		draw_line(Vector2(stage.position.x, y), Vector2(stage.end.x, y), Color("#af765a"), 1.0)
		y += plank_spacing
	draw_rect(Rect2(19, 18, 46, 43), BORDER)
	draw_rect(Rect2(22, 21, 40, 37), Color("#b6ccc1"))
	draw_rect(Rect2(41, 21, 2, 37), BORDER)
	draw_rect(Rect2(22, 39, 40, 2), BORDER)


static func paint_item(canvas: CanvasItem, item: ItemDefinition, area: Rect2, opacity := 1.0) -> void:
	if item.texture != null:
		canvas.draw_texture_rect(item.texture, area, false, Color(1.0, 1.0, 1.0, opacity))
		return
	var fills := {
		&"sofa": Color("#b66664"), &"fixed_shelf": Color("#9b6447"),
		&"plant": Color("#71845e"), &"floor_lamp": Color("#e6b866"),
		&"framed_show_poster": Color("#c98166"), &"vintage_figure": Color("#8ba19a"),
	}
	var fill := Color(fills.get(item.item_id, Color("#a4816a")), opacity)
	var border := Color(BORDER, opacity)
	var p := area.position
	var s := area.size
	match item.item_id:
		&"plant":
			canvas.draw_circle(p + s * Vector2(0.5, 0.31), s.x * 0.42, fill)
			canvas.draw_rect(Rect2(p + s * Vector2(0.24, 0.58), s * Vector2(0.52, 0.42)), border)
			canvas.draw_rect(Rect2(p + s * Vector2(0.32, 0.64), s * Vector2(0.36, 0.29)), Color(Color("#b76d57"), opacity))
		&"floor_lamp":
			canvas.draw_rect(Rect2(p + s * Vector2(0.43, 0.22), s * Vector2(0.14, 0.72)), border)
			canvas.draw_rect(Rect2(p + s * Vector2(0.11, 0.89), s * Vector2(0.78, 0.11)), border)
			canvas.draw_colored_polygon(PackedVector2Array([p + s * Vector2(0.23, 0.03),
					p + s * Vector2(0.77, 0.03), p + s * Vector2(0.98, 0.38),
					p + s * Vector2(0.02, 0.38)]), fill)
		&"vintage_figure":
			canvas.draw_circle(p + s * Vector2(0.5, 0.34), s.x * 0.34, fill)
			canvas.draw_rect(Rect2(p + s * Vector2(0.16, 0.54), s * Vector2(0.68, 0.39)), fill)
			canvas.draw_rect(Rect2(p + s * Vector2(0.1, 0.88), s * Vector2(0.8, 0.12)), border)
		_:
			canvas.draw_rect(area, border)
			canvas.draw_rect(area.grow(-2.0), fill)
			if item.item_id == &"sofa":
				canvas.draw_rect(Rect2(p + s * Vector2(0.1, 0.53), s * Vector2(0.8, 0.28)), Color(Color("#e7a08a"), opacity))
			elif item.item_id == &"framed_show_poster":
				canvas.draw_circle(area.get_center(), s.x * 0.26, Color(Color("#f4da84"), opacity))
