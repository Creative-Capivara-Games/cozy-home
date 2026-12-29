class_name DecorationRoom
extends Control

signal zoom_changed(zoom: float)

const HomeSkin := preload("res://scenes/home/home_skin.gd")
const GridBackdrop := preload("res://scenes/home/grid_backdrop.gd")
const BORDER := Color("#69483c")
const SOURCE_OPACITY := 0.22
const LIGHT := Color("#fff8dc")
const VALID_CUE := Color("#086559")
const SNAP_CUE := Color("#725019")
const INVALID_CUE := Color("#9c3a40")

@export var uses_surface_grid := false
var grid: SurfaceGrid
var _backdrop: GridBackdrop
var _camera_origin := Vector2.ZERO
var wall_selected := false
var wall_color := Color.WHITE:
	set(value):
		wall_color = value
		if _backdrop != null:
			_backdrop.wall_color = value
			_backdrop.queue_redraw()
var finishes: Dictionary = {}
var catalog: ContentCatalog
var _source_room: RoomDefinition
var placements: Array[Dictionary] = []
var unresolved_placements: Array[Dictionary] = []
var camera := RoomCamera.new()
var _reset_on_visible_layout := false
var selected: ItemDefinition
var preview: PlacementResolver.Result
var drag_source: ItemDefinition
var _pending_scene: Dictionary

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
		if grid != null:
			# Reserve the full drawer even when closed. Selection, painting
			# and withdrawing the tabs for a drop must not move the camera.
			var bottom := HomeSkin.HEIGHT if size.x <= size.y else 0.0
			var spare := size.y - bottom - size.x * SurfaceGrid.FRAME.size.y / SurfaceGrid.FRAME.size.x
			_camera_origin.y = clampf(spare - 48.0, 68.0, 216.0)
			camera.configure(SurfaceGrid.FRAME, size - _camera_origin - Vector2(0, bottom))
		else:
			_camera_origin = Vector2.ZERO
			camera.configure(catalog.room.bounds, size)
		if _reset_on_visible_layout and is_visible_in_tree() and size.x > 0.0 and size.y > 0.0:
			# GameShell calls present while Home is hidden. Allow its first
			# visible projection to use the real responsive viewport rather
			# than a stale initial square layout. Later resize preserves edit.
			var was_overview := camera.overview
			camera.reset()
			camera.set_overview(was_overview)
			_reset_on_visible_layout = false


# Keep the snapped destination on screen until the save returns. Only the
# session snapshot can make the move permanent or roll it back on failure.
func hold_drop(scene: Dictionary) -> void:
	_pending_scene = scene
	queue_redraw()


func show_snapshot(content: ContentCatalog, snapshot: Dictionary) -> void:
	_pending_scene = {}
	_source_room = content.room
	grid = null
	if uses_surface_grid and content.room.find_surface(&"cabinet_top") != null:
		grid = SurfaceGrid.new(content, snapshot)
		catalog = grid.projected
		if _backdrop == null:
			_backdrop = GridBackdrop.new()
			_backdrop.show_behind_parent = true
			add_child(_backdrop)
		_backdrop.show_grid(grid, _guide_item(selected, preview))
	else:
		if _backdrop != null:
			_backdrop.hide()
		catalog = FurnitureLayout.project(content, snapshot.get("furniture", {}), snapshot.get("placements", []))
	wall_color = PaintPalette.color_for(snapshot, &"wall")
	finishes = {}
	for id: StringName in PaintPalette.DEFAULTS:
		if id != &"wall":
			finishes[id] = PaintPalette.color_for(snapshot, id)
	_sync_camera()
	placements.clear()
	unresolved_placements.clear()
	if grid != null:
		unresolved_placements.assign(grid.unresolved_placements)
		for entry: Dictionary in snapshot.get("placements", []):
			if grid.poses.has(entry.item_id):
				placements.append(entry)
		queue_redraw()
		return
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


# A selected piece shows its outline. Reserve the placement grid for an
# actual drag or for an item armed in the tray.
func _guide_item(item: ItemDefinition, result: PlacementResolver.Result) -> ItemDefinition:
	if item != null and result == null and grid.poses.has(item.item_id):
		return null
	return item


func set_preview(item: ItemDefinition, result: PlacementResolver.Result = null,
		source: ItemDefinition = null) -> void:
	# Sub-cell motion changes the desired anchor but not the projected scene.
	# Outside the grid the ghost follows the pointer on every move.
	if grid != null and selected == item and drag_source == source \
			and preview != null and result != null and not result.candidate.is_empty() \
			and result.candidate.reason != &"outside" and preview.candidate == result.candidate \
			and preview.is_valid() == result.is_valid():
		preview = result
		return
	if grid != null:
		var guide := _guide_item(item, result)
		if _backdrop.active != (guide.item_id if guide else &""):
			_backdrop.show_grid(grid, guide)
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
	var frame := camera.overview_rect()
	frame.position += _camera_origin
	return frame


func image_rect() -> Rect2:
	_sync_camera()
	var frame := camera.image_rect()
	frame.position += _camera_origin
	return frame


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
	camera.pinch_between(inverse * old_mid - _camera_origin, inverse * new_mid - _camera_origin, factor)
	if not is_equal_approx(camera.zoom, previous_zoom):
		zoom_changed.emit(camera.zoom)
	queue_redraw()


func room_point(canvas_point: Vector2) -> Vector2:
	_sync_camera()
	var local := get_global_transform_with_canvas().affine_inverse() * canvas_point
	return camera.room_point(local - _camera_origin)


func canvas_point(point: Vector2) -> Vector2:
	_sync_camera()
	return get_global_transform_with_canvas() * (camera.view_point(point) + _camera_origin)


func room_distance(viewport_units: float) -> float:
	var origin := canvas_point(catalog.room.bounds.position)
	return room_point(origin + Vector2(viewport_units, 0.0)).distance_to(catalog.room.bounds.position)


func wall_area() -> Rect2:
	return Rect2(SurfaceGrid.WALL_ORIGIN, Vector2(SurfaceGrid.GRID.wall) * SurfaceGrid.PITCH)


func on_free_wall(point: Vector2) -> bool:
	return catalog.room.wall_mask != null and wall_area().has_point(point) \
			and not catalog.room.landmark_rect(&"window").has_point(point)


func find_item(point: Vector2, tolerance := 0.0) -> ItemDefinition:
	if grid != null:
		return catalog.find_item(grid.pick(point, tolerance))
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
	if grid != null:
		var result := grid.target(item.item_id, point)
		return _source_room.find_surface(result.at.surface) if result.valid else null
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
	if grid != null:
		_draw_grid_scene(frame)
		return
	var bounds := catalog.room.bounds
	var scale_factor := frame.size / bounds.size
	draw_set_transform(frame.position - bounds.position * scale_factor, 0.0, scale_factor)
	var background := catalog.room.background
	if background != null and background.get_size() == Vector2(catalog.room.expected_art_size()):
		if catalog.room.wall_mask:
			draw_texture_rect(catalog.room.wall_mask, bounds, false, wall_color)
		draw_texture_rect(background, bounds, false)
		if catalog.room.ceiling_art:
			GridBackdrop.draw_architecture(self, catalog.room)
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
			_paint_piece(item, item.visual_rect_at(anchor), SOURCE_OPACITY if drag_source == item else 1.0)
			if selected == item and preview == null:
				_draw_selection_corners(item.visual_rect_at(anchor).grow(1.0))
	var moving := catalog.room.movable_fixture(drag_source.item_id) if drag_source != null else null
	for entry in placements:
		var item := catalog.find_item(entry["item_id"])
		var area := item.visual_rect_at(_saved_anchor(entry))
		var carried: bool = moving != null and moving.display_surface_id == entry.surface_id
		_paint_piece(item, area, SOURCE_OPACITY if drag_source == item or carried else 1.0)
		if selected == item and preview == null:
			_draw_selection_corners(area.grow(1.0))
	if selected != null:
		_draw_placement_guides()
		if ghost.is_finite():
			_draw_candidate()
	draw_set_transform(Vector2.ZERO)


func _draw_grid_scene(frame: Rect2) -> void:
	var factor := frame.size / SurfaceGrid.FRAME.size
	_backdrop.position = frame.position
	_backdrop.scale = factor
	var active := selected.item_id if selected != null else &""
	var scene := grid.poses if _pending_scene.is_empty() else _pending_scene
	var outside: bool = preview != null and (preview.candidate.is_empty() or preview.candidate.reason == &"outside")
	if preview != null and not outside:
		scene = preview.candidate.scene
	var order := grid.draw_order(scene)
	for id in order:
		if scene[id].surface == &"floor":
			draw_set_transform(frame.position + grid.anchor(id, scene) * factor,
					0, factor * grid.scale_at(id, scene))
			_draw_contact(catalog.find_item(id), Vector2.ZERO)
	draw_set_transform(frame.position, 0, factor)
	if wall_selected:
		_draw_selection_corners(wall_area())
	# The candidate replaces the moving group in the projected scene.
	# Draw its committed pose underneath, including objects carried on top.
	if drag_source != null and preview != null and not outside:
		for id in order:
			if _in_drag_group(id) and grid.visual(id, grid.poses) != grid.visual(id, scene):
				_paint_piece(catalog.find_item(id), grid.visual(id, grid.poses), SOURCE_OPACITY)
	for id in order:
		var opacity := 1.0
		if outside and _in_drag_group(id):
			opacity = SOURCE_OPACITY
		elif id == active and preview != null and not ghost_valid:
			opacity = 0.5
		_paint_piece(catalog.find_item(id), grid.visual(id, scene), opacity)
	if active and outside and ghost.is_finite():
		var area := selected.visual_rect_at(ghost)
		_paint_piece(selected, area, 0.55)
		draw_circle(area.get_center(), 6, INVALID_CUE, true, -1, true)
		_mark(area.get_center(), 3)
	elif active and scene.has(active):
		if preview == null:
			_draw_selection_corners(grid.visual(selected.item_id, scene).grow(1.0))
		else:
			_highlight(scene[active], scene, ghost_valid)
	draw_set_transform(Vector2.ZERO)


func _in_drag_group(id: StringName) -> bool:
	if drag_source == null or not grid.poses.has(id):
		return false
	return id == drag_source.item_id or SurfaceGrid.TOPS.get(grid.poses[id].surface, &"") == drag_source.item_id


func _highlight(at: Dictionary, scene: Dictionary, valid: bool) -> void:
	var area := grid.footprint(selected.item_id, at)
	var unit := grid.step(at.surface)
	var cue := VALID_CUE if valid else INVALID_CUE
	var outline := grid.polygon(at.surface, area, scene)
	# A free footprint only needs one fill and a batch of internal lines.
	# Resolve individual obstructions only when a drop is invalid.
	if valid:
		draw_colored_polygon(outline, Color(VALID_CUE, 0.42))
		var lines := PackedVector2Array()
		for axis in 2:
			for i in range(area.position[axis] + unit, area.end[axis], unit):
				var start := Vector2(area.position)
				var end := Vector2(area.end)
				start[axis] = i
				end[axis] = i
				lines.append(grid.project(at.surface, start, scene))
				lines.append(grid.project(at.surface, end, scene))
		if not lines.is_empty():
			draw_multiline(lines, Color(LIGHT, 0.94), 0.4)
	else:
		_draw_conflicts(at.surface, area, unit, scene)
	outline.append(outline[0])
	draw_polyline(outline, cue, 1.0, true)
	var rect := grid.visual(selected.item_id, scene)
	var center := Vector2(rect.end.x - 2, rect.position.y + 1)
	draw_circle(center, 5, cue, true, -1, true)
	if valid:
		draw_polyline(PackedVector2Array([center + Vector2(-2.7, 0), center + Vector2(-1, 2),
				center + Vector2(2.7, -2)]), LIGHT, 1.4, true)
	else:
		_mark(center, 2)


func _draw_conflicts(surface: StringName, area: Rect2i, unit: int, scene: Dictionary) -> void:
	for y in range(area.position.y, area.end.y, unit):
		for x in range(area.position.x, area.end.x, unit):
			var slot := Rect2i(x, y, unit, unit)
			var polygon := grid.polygon(surface, slot, scene)
			var conflict := grid.obstacle(surface, slot, selected.item_id) != &""
			draw_colored_polygon(polygon, Color(INVALID_CUE if conflict else VALID_CUE, 0.65 if conflict else 0.42))
			polygon.append(polygon[0])
			draw_polyline(polygon, Color(LIGHT, 0.8), 0.36)
			if conflict:
				_mark((polygon[0] + polygon[2]) * 0.5, unit * 0.65)


func _mark(center: Vector2, radius: float) -> void:
	for d in [Vector2.ONE, Vector2(-1, 1)]:
		draw_line(center - d * radius, center + d * radius, LIGHT, 0.8, true)


func _draw_selection_corners(area: Rect2) -> void:
	draw_rect(area, Color("#fff1d2"), false, 1.9, true)
	draw_rect(area, VALID_CUE, false, 0.9, true)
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


# Ground the feet in the window light. Paint under all sprites so that an
# adjacent object never receives another item's floor shadow.
func _draw_floor_contacts() -> void:
	for fixture in catalog.room.fixed_fixtures:
		if fixture.mount_surface_id == &"floor":
			_draw_contact(catalog.find_item(fixture.item_id), fixture.pivot_position)
	for entry in placements:
		if entry.surface_id == &"floor":
			_draw_contact(catalog.find_item(entry.item_id), _saved_anchor(entry))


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
	_paint_piece(selected, area, 1.0 if ghost_valid else 0.65)
	var fixture := catalog.room.movable_fixture(selected.item_id)
	if fixture != null:
		for entry in placements:
			if entry.surface_id == fixture.display_surface_id:
				var child := catalog.find_item(entry.item_id)
				var at := _saved_anchor(entry) + ghost - fixture.pivot_position
				_paint_piece(child, child.visual_rect_at(at), 1.0 if ghost_valid else 0.65)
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


func _paint_piece(item: ItemDefinition, area: Rect2, opacity: float) -> void:
	paint_item(self, item, area, opacity, finishes.get(item.item_id, Color.WHITE))


static func paint_item(canvas: CanvasItem, item: ItemDefinition, area: Rect2, opacity := 1.0,
		paint := Color.WHITE) -> void:
	var visual_size := item.visual_rect_at(Vector2.ZERO).size
	if item.texture != null and item.texture.get_size().aspect() == visual_size.aspect() \
			and is_equal_approx(area.size.aspect(), visual_size.aspect()):
		var tint := Color(1.0, 1.0, 1.0, opacity)
		if item.paint_mask:
			if paint == Color.WHITE:
				paint = PaintPalette.original_color(item.item_id)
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
