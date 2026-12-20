class_name DecorationRoom
extends Control

signal zoom_changed(zoom: float)

const BORDER := Color("#69483c")
const SOURCE_OPACITY := 0.22
const VALID_CUE := Color("#3c6448")
const SNAP_CUE := Color("#725019")
const INVALID_CUE := Color("#9c3a40")

var sample_sofa := false
var wall_color := Color.WHITE
var sofa_color := Color.WHITE
var catalog: ContentCatalog
var _source_room: RoomDefinition
var placements: Array[Dictionary] = []
var unresolved_placements: Array[Dictionary] = []
var camera := RoomCamera.new()
var _reset_on_visible_layout := false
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


func _ready() -> void:
	resized.connect(_on_resize)


func _on_resize() -> void:
	_sync_camera()
	queue_redraw()


func _sync_camera() -> void:
	if catalog != null:
		camera.configure(catalog.room.bounds, size)
		if _reset_on_visible_layout and is_visible_in_tree() and size.x > 0.0 and size.y > 0.0:
			# GameShell calls present while Home is hidden. Allow its first
			# visible projection to use the real responsive viewport rather
			# than a stale initial square layout. Later resize preserves edit.
			var was_overview := camera.overview
			camera.reset()
			camera.set_overview(was_overview)
			_reset_on_visible_layout = false


func show_snapshot(content: ContentCatalog, snapshot: Dictionary) -> void:
	_source_room = content.room
	catalog = FurnitureLayout.project(content, snapshot.get("furniture", {}), snapshot.get("placements", []))
	wall_color = PaintPalette.color_for(snapshot, &"wall")
	sofa_color = PaintPalette.color_for(snapshot, &"sofa")
	_sync_camera()
	placements.clear()
	unresolved_placements.clear()
	for entry: Dictionary in snapshot.get("placements", []):
		var item := catalog.find_item(entry["item_id"])
		var surface := catalog.room.find_surface(entry["surface_id"])
		if PlacementResolver.is_eligible_coordinates(catalog.room, item, surface,
				Vector2(entry["x"], entry["y"])):
			placements.append(entry)
		else:
			# A previously legal record may no longer fit. It is not a new
			# placement and remains in the authoritative session snapshot.
			unresolved_placements.append(entry)
	placements.sort_custom(_is_behind)
	queue_redraw()


func set_preview(item: ItemDefinition, result: PlacementResolver.Result = null,
		source: ItemDefinition = null) -> void:
	selected = item
	preview = result
	drag_source = source
	queue_redraw()


func reset_camera() -> void:
	_sync_camera()
	camera.reset()
	_reset_on_visible_layout = not is_visible_in_tree()
	zoom_changed.emit(camera.zoom)
	queue_redraw()


func set_overview(enabled: bool) -> void:
	_sync_camera()
	camera.set_overview(enabled)
	zoom_changed.emit(camera.zoom)
	queue_redraw()


func overview_rect() -> Rect2:
	_sync_camera()
	return camera.overview_rect()


func image_rect() -> Rect2:
	_sync_camera()
	return camera.image_rect()


func pan_by(canvas_delta: Vector2) -> void:
	_sync_camera()
	var inverse := get_global_transform_with_canvas().affine_inverse()
	camera.pan_by(inverse * canvas_delta - inverse.origin)
	queue_redraw()


func zoom_at(factor: float, canvas_focal: Vector2) -> void:
	pinch_between(canvas_focal, canvas_focal, factor)


func pinch_between(old_mid: Vector2, new_mid: Vector2, factor: float) -> void:
	_sync_camera()
	var inverse := get_global_transform_with_canvas().affine_inverse()
	var previous_zoom := camera.zoom
	camera.pinch_between(inverse * old_mid, inverse * new_mid, factor)
	if not is_equal_approx(camera.zoom, previous_zoom):
		zoom_changed.emit(camera.zoom)
	queue_redraw()


func room_point(canvas_point: Vector2) -> Vector2:
	_sync_camera()
	var local := get_global_transform_with_canvas().affine_inverse() * canvas_point
	return camera.room_point(local)


func canvas_point(point: Vector2) -> Vector2:
	_sync_camera()
	return get_global_transform_with_canvas() * camera.view_point(point)


func room_distance(viewport_units: float) -> float:
	var origin := canvas_point(catalog.room.bounds.position)
	return room_point(origin + Vector2(viewport_units, 0.0)).distance_to(catalog.room.bounds.position)


func find_item(point: Vector2, tolerance := 0.0) -> ItemDefinition:
	var nearest: ItemDefinition
	var nearest_distance := INF
	for i in range(placements.size() - 1, -1, -1):
		var entry := placements[i]
		var item := catalog.find_item(entry["item_id"])
		var area := item.selection_rect_at(_saved_anchor(entry))
		if area.has_point(point):
			return item
		if tolerance > 0.0:
			var distance := point.distance_to(point.clamp(area.position, area.end))
			if distance <= tolerance and distance < nearest_distance:
				nearest = item
				nearest_distance = distance
	# A direct grip on the shelf must win over the touch halo of a decoration.
	for fixture in catalog.room.fixed_fixtures:
		if fixture.mount_surface_id.is_empty():
			continue
		var owner := catalog.find_item(fixture.item_id)
		var hit := owner.selection_rect_at(fixture.pivot_position)
		if hit.has_point(point):
			return owner
		if tolerance > 0 and hit.grow(tolerance).has_point(point) and nearest == null:
			nearest = owner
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
	draw_set_transform(frame.position - bounds.position * scale_factor, 0.0, scale_factor)
	var background := catalog.room.background
	if background != null and background.get_size() == Vector2(catalog.room.expected_art_size()):
		if catalog.room.wall_mask:
			draw_texture_rect(catalog.room.wall_mask, bounds, false, wall_color)
		draw_texture_rect(background, bounds, false)
		if catalog.room.ceiling_art:
			_draw_architecture(catalog.room)
			_draw_floor_contacts()
		elif catalog.room.floor_art:
			draw_texture_rect(catalog.room.floor_art, bounds, false)
	else:
		var stage := Rect2(bounds.position - frame.position / scale_factor, size / scale_factor)
		_draw_placeholder_room(stage)
	for id in catalog.room.fixed_item_ids:
		var item := catalog.find_item(id)
		var anchor: Vector2 = catalog.room.fixed_anchor(id)
		if item != null and anchor.is_finite():
			paint_item(self, item, item.visual_rect_at(anchor), SOURCE_OPACITY if drag_source == item else 1.0)
			if selected == item and preview == null:
				_draw_selection_corners(item.visual_rect_at(anchor).grow(1.0))
	var moving := catalog.room.movable_fixture(drag_source.item_id) if drag_source != null else null
	for entry in placements:
		var item := catalog.find_item(entry["item_id"])
		var area := item.visual_rect_at(_saved_anchor(entry))
		var carried: bool = moving != null and moving.display_surface_id == entry.surface_id
		paint_item(self, item, area, SOURCE_OPACITY if drag_source == item or carried else 1.0, sofa_color)
		if selected == item and preview == null:
			_draw_selection_corners(area.grow(1.0))
	if sample_sofa:
		var sample := catalog.find_item(&"sofa")
		if placement_of(sample).is_empty():
			paint_item(self, sample, sample.visual_rect_at(Vector2(120, 144)), 1.0, sofa_color)
	if selected != null:
		_draw_placement_guides()
		if ghost.is_finite():
			_draw_candidate()
	draw_set_transform(Vector2.ZERO)


func _draw_selection_corners(area: Rect2) -> void:
	var corners := [area.position, Vector2(area.end.x, area.position.y),
		Vector2(area.position.x, area.end.y), area.end]
	var directions := [Vector2.ONE, Vector2(-1, 1), Vector2(1, -1), -Vector2.ONE]
	var arm := minf(8.0, minf(area.size.x, area.size.y) * 0.25)
	for i in corners.size():
		var point: Vector2 = corners[i]
		var direction: Vector2 = directions[i]
		var line := PackedVector2Array([point + Vector2(direction.x * arm, 0),
			point, point + Vector2(0, direction.y * arm)])
		draw_polyline(line, Color("#fff1d2"), 3.0)
		draw_polyline(line, VALID_CUE, 1.0)


# Use the wall's camera transform for all three planes. The front edge of
# the playable floor is inside the illustration, never a texture boundary.
func _draw_architecture(room: RoomDefinition) -> void:
	var upper := room.ceiling_art.get_size() / room.art_density
	var lower := room.floor_art.get_size() / room.art_density
	var ceiling_origin := room.bounds.position - Vector2(0, upper.y)
	var floor_origin := Vector2(room.bounds.position.x, room.horizon_y)
	var ceiling := Rect2(ceiling_origin, upper)
	var floorboards := Rect2(floor_origin, lower)
	draw_rect(ceiling, room.ceiling_color)
	draw_texture_rect(room.ceiling_art, ceiling, false)
	draw_rect(floorboards, room.floor_color)
	draw_texture_rect(room.floor_art, floorboards, false)


# Ground the feet in the window light. Paint under all sprites so that an
# adjacent object never receives another item's floor shadow.
func _draw_floor_contacts() -> void:
	for fixture in catalog.room.fixed_fixtures:
		if fixture.mount_surface_id == &"floor":
			_draw_contact(catalog.find_item(fixture.item_id), fixture.pivot_position)
	for entry in placements:
		if entry.surface_id == &"floor":
			_draw_contact(catalog.find_item(entry.item_id), _saved_anchor(entry))
	if sample_sofa and placement_of(catalog.find_item(&"sofa")).is_empty():
		_draw_contact(catalog.find_item(&"sofa"), Vector2(120, 144))


func _draw_contact(item: ItemDefinition, anchor: Vector2) -> void:
	var feet := item.support_rect_at(anchor)
	var center := Vector2(feet.get_center().x + 2.0, feet.end.y)
	var radii := Vector2(feet.size.x * 0.5 + 4.0, minf(3.0, feet.size.y * 0.5 + 0.6))
	var oval := PackedVector2Array()
	for i in 32:
		oval.append(center + Vector2.from_angle(TAU * i / 32.0) * radii)
	draw_colored_polygon(oval, Color(Color("#71392e"), 0.26 * (SOURCE_OPACITY if item == drag_source else 1.0)))


func _draw_placement_guides() -> void:
	var fixture := _source_room.movable_fixture(selected.item_id)
	if fixture != null:
		var mount := _source_room.find_surface(fixture.mount_surface_id)
		draw_rect(mount.contact_region(), Color("#faf2b9"), false, 1.0)
		return
	for surface in catalog.room.surfaces:
		var anchors := PlacementResolver.legal_anchors(catalog.room, selected, surface)
		if anchors.has_area():
			draw_rect(anchors, Color("#faf2b9"), false, 1.0)


func _draw_candidate() -> void:
	var area := selected.visual_rect_at(ghost)
	var cue := INVALID_CUE
	if ghost_valid:
		cue = SNAP_CUE if preview.snapped else VALID_CUE
	paint_item(self, selected, area, 1.0 if ghost_valid else 0.65, sofa_color)
	var fixture := catalog.room.movable_fixture(selected.item_id)
	if fixture != null:
		for entry in placements:
			if entry.surface_id == fixture.display_surface_id:
				var child := catalog.find_item(entry.item_id)
				var at := _saved_anchor(entry) + ghost - fixture.pivot_position
				paint_item(self, child, child.visual_rect_at(at), 1.0 if ghost_valid else 0.65)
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
	# The original procedural art extends the wall and floor outside the
	# logical room, without widening placement regions or stretching a raster.
	var horizon := catalog.room.horizon_y
	draw_rect(stage, Color("#f3d6a0"))
	var floor_top := maxf(stage.position.y, horizon)
	if stage.end.y > floor_top:
		draw_rect(Rect2(stage.position.x, floor_top, stage.size.x, stage.end.y - floor_top),
				Color("#c78b65"))
	if horizon >= stage.position.y and horizon <= stage.end.y:
		draw_line(Vector2(stage.position.x, horizon), Vector2(stage.end.x, horizon),
				Color("#96674d"), 3.0)
	var plank_spacing := (catalog.room.bounds.end.y - horizon) / 4.0
	if plank_spacing > 0.0:
		var y := horizon + plank_spacing
		while y < stage.end.y:
			if y >= stage.position.y:
				draw_line(Vector2(stage.position.x, y), Vector2(stage.end.x, y), Color("#af765a"), 1.0)
			y += plank_spacing
	var window := catalog.room.landmark_rect(&"window")
	if window.has_area():
		draw_rect(window, BORDER)
		var glass := window.grow(-3.0)
		if glass.has_area():
			draw_rect(glass, Color("#b6ccc1"))
			draw_rect(Rect2(glass.get_center().x - 1.0, glass.position.y, 2.0, glass.size.y), BORDER)
			draw_rect(Rect2(glass.position.x, glass.get_center().y - 1.0, glass.size.x, 2.0), BORDER)


static func paint_item(canvas: CanvasItem, item: ItemDefinition, area: Rect2, opacity := 1.0,
		paint := Color.WHITE) -> void:
	var visual_size := item.visual_rect_at(Vector2.ZERO).size
	if item.texture != null and item.texture.get_size().aspect() == visual_size.aspect() \
			and is_equal_approx(area.size.aspect(), visual_size.aspect()):
		var tint := Color(1.0, 1.0, 1.0, opacity)
		if item.paint_mask:
			canvas.draw_texture_rect(item.paint_mask, area, false, Color(paint, opacity))
		if item.texture_row_boundaries.is_empty():
			canvas.draw_texture_rect(item.texture, area, false, tint)
		else:
			_paint_texture_bands(canvas, item, area, tint)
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


static func _paint_texture_bands(canvas: CanvasItem, item: ItemDefinition, area: Rect2, tint: Color) -> void:
	var texture_size := item.texture.get_size()
	var limit := Vector2.ONE * texture_size.y
	var start := Vector2.ZERO
	for boundary in item.texture_row_boundaries:
		if not boundary.is_finite() or boundary.x <= start.x or boundary.y <= start.y \
				or boundary.x >= limit.x or boundary.y >= limit.y:
			canvas.draw_texture_rect(item.texture, area, false, tint)
			return
		start = boundary
	start = Vector2.ZERO
	var scale_y := area.size.y / texture_size.y
	for end in item.texture_row_boundaries + PackedVector2Array([limit]):
		var source := Rect2(0.0, start.x, texture_size.x, end.x - start.x)
		var destination := Rect2(area.position.x, area.position.y + start.y * scale_y,
				area.size.x, (end.y - start.y) * scale_y)
		canvas.draw_texture_rect_region(item.texture, destination, source, tint)
		start = end
