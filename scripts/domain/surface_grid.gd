class_name SurfaceGrid
extends RefCounted

## Cell indices count 10 cm units. Floor and wall origins advance two
## units per step. Projection does not change the occupied cells.
const ITEMS := [&"sofa", &"floor_lamp", &"cabinet", &"plant", &"fixed_shelf",
		&"framed_show_poster", &"vintage_figure"]
const TOPS := {&"shelf": &"fixed_shelf", &"cabinet_top": &"cabinet"}
# Physical envelopes, in 10 cm units. Floor dimensions are width
# and depth. The wall uses width and height. Tops are separate 1D rails.
const ENVELOPES := {
	&"sofa": Vector2i(18, 8), &"floor_lamp": Vector2i(6, 4), &"cabinet": Vector2i(14, 5),
	&"plant": Vector2i(4, 4), &"fixed_shelf": Vector2i(13, 4),
	&"framed_show_poster": Vector2i(8, 10),
}
const PITCH := 3.8
const WALL_ORIGIN := Vector2(6, 31)
# The open floor uses 24 rows of 20 cm. Keep the legacy catalog bounds
# untouched. The camera frames the extra foreground separately.
const DEPTH := 48
const RISE := DEPTH * 2.425
const FRAME := Rect2(0, 0, 240, 254)
# Percentage growth over the sofa's full travel. One depth projection
# drives every floor object. The plant leaves set the front corner limit.
const SLOPE := 0.20 / (DEPTH - 8)
const MAX_FRONT_SCALE := 1.08
const GRID := {&"floor": Vector2i(56, DEPTH), &"wall": Vector2i(60, 24)}
const RAIL := Vector2i(11, 1)


var catalog: ContentCatalog
# Legacy surfaces only. Grid-mounted furniture is resolved through poses.
var projected: ContentCatalog
var poses := {}
var unresolved_placements: Array[Dictionary] = []
var valid_snapshot := false


func _init(content: ContentCatalog, snapshot: Dictionary = {}) -> void:
	catalog = content
	var grid: Dictionary = snapshot.get("grid", {})
	var furniture: Dictionary = snapshot.get("furniture", {}).duplicate()
	# Exclude migrated groups from the legacy room's mount and collision
	# pass. Their tops (including any unmoved children) travel with them.
	for id: StringName in grid:
		if furniture.has(id) or not ITEMS.has(id):
			return
		var record: Dictionary = grid[id]
		var fixture := catalog.room.movable_fixture(id)
		if fixture:
			# Validate before projecting descendants to prevent cyclic mounts.
			if fixture.mount_surface_id != record.surface_id:
				return
			furniture[id] = {"stored": true}
		poses[id] = pose(record.surface_id, int(record.column), int(record.row))
	var placements: Array = snapshot.get("placements", [])
	var legacy := placements.filter(func(entry: Dictionary) -> bool:
		return not grid.has(TOPS.get(entry.surface_id, &"")))
	projected = FurnitureLayout.project(catalog, furniture, legacy)
	if projected == null:
		return
	for fixture in projected.room.fixed_fixtures:
		if not fixture.mount_surface_id.is_empty():
			_add_legacy(fixture.item_id, fixture.mount_surface_id, fixture.pivot_position)
	for entry: Dictionary in placements:
		var id := StringName(entry.item_id)
		if grid.has(id):
			return
		var owner: StringName = TOPS.get(entry.surface_id, &"")
		# Read a carried child's local offset against the authored support,
		# even if its parent is now beyond the legacy bounds.
		var room := catalog.room if grid.has(owner) else projected.room
		var surface := room.find_surface(entry.surface_id)
		var coords := Vector2(entry.x, entry.y)
		if PlacementResolver.is_eligible_coordinates(room, catalog.find_item(id), surface, coords):
			_add_legacy(id, entry.surface_id, surface.anchor_at(coords), room.fixed_anchor(owner))
		else:
			unresolved_placements.append(entry)
	# An overlap check reads other items' shapes. Validate every surface
	# first, including those later in the file (e.g. a figure on the floor).
	for id: StringName in grid:
		if not compatible(id, poses[id].surface):
			return
	for id: StringName in grid:
		if not evaluate(id, poses[id]).valid:
			return
	valid_snapshot = true


func _add_legacy(id: StringName, surface: StringName, point: Vector2,
		owner_anchor := Vector2.ZERO) -> void:
	# Only occupancy is quantized. A legacy anchor stays exact until the
	# player commits a new pose for that particular object.
	var offset := point
	if TOPS.has(surface):
		offset -= owner_anchor
		point = anchor(TOPS[surface], poses) + offset * scale_at(TOPS[surface], poses)
	poses[id] = {"surface": surface, "cell": _nearest_cell(id, surface, point), "legacy": offset}


static func pose(surface: StringName, x: int, y: int) -> Dictionary:
	return {"surface": surface, "cell": Vector2i(x, y)}


func compatible(id: StringName, surface: StringName) -> bool:
	if not ITEMS.has(id) or catalog.find_item(id) == null:
		return false
	if TOPS.has(surface) and not poses.has(TOPS[surface]):
		return false
	var fixture := catalog.room.movable_fixture(id)
	if fixture:
		return fixture.mount_surface_id == surface
	var area := catalog.room.find_surface(surface)
	return area != null and catalog.find_item(id).allowed_surface_types.has(area.surface_type)


func step(surface: StringName) -> int:
	return 1 if TOPS.has(surface) else 2


func extent(surface: StringName) -> Vector2i:
	return GRID.get(surface, RAIL)


func shape(id: StringName, surface: StringName) -> Vector2i:
	if TOPS.has(surface):
		return Vector2i(6 if id == &"plant" else 5, 1)
	var unit := step(surface)
	return Vector2i((Vector2(ENVELOPES[id]) / unit).ceil()) * unit


func footprint(id: StringName, at: Dictionary) -> Rect2i:
	return Rect2i(at.cell, shape(id, at.surface))


func magnification(row: float) -> float:
	return MAX_FRONT_SCALE / (1.0 + (DEPTH - row) * SLOPE)


func scale_at(id: StringName, scene: Dictionary) -> float:
	var at: Dictionary = scene[id]
	if TOPS.has(at.surface):
		return scale_at(TOPS[at.surface], scene)
	if at.has("legacy") or at.surface != &"floor":
		return 1.0
	return magnification(footprint(id, at).end.y)


func project(surface: StringName, v: Vector2, scene: Dictionary) -> Vector2:
	if surface == &"floor":
		var factor := magnification(v.y)
		return Vector2(120 + (v.x - 28) * PITCH * factor,
				131 + RISE * v.y * factor / (DEPTH * magnification(DEPTH)))
	if surface == &"wall":
		return WALL_ORIGIN + v * PITCH
	var owner: StringName = TOPS[surface]
	# The painted board starts inside the texture. Rest the pot on its top lip.
	var body := visual(owner, scene)
	return Vector2(body.get_center().x, body.position.y) + Vector2(
			(v.x - RAIL.x * 0.5) * PITCH, (v.y - 1) * 5 + 2) * scale_at(owner, scene)


func unproject(surface: StringName, p: Vector2) -> Vector2:
	if surface == &"floor":
		var t := (p.y - 131) * DEPTH / RISE
		var row := t * (1.0 + DEPTH * SLOPE) / maxf(0.01, 1.0 + t * SLOPE)
		return Vector2(28 + (p.x - 120) / (PITCH * magnification(row)), row)
	if surface == &"wall":
		return (p - WALL_ORIGIN) / PITCH
	var offset := p - project(surface, Vector2.ZERO, poses)
	return offset / (Vector2(PITCH, 5) * scale_at(TOPS[surface], poses))


func anchor(id: StringName, scene: Dictionary) -> Vector2:
	var at: Dictionary = scene[id]
	if at.has("legacy"):
		if not TOPS.has(at.surface):
			return at.legacy
		var owner: StringName = TOPS[at.surface]
		return anchor(owner, scene) + at.legacy * scale_at(owner, scene)
	var area := footprint(id, at)
	var center := Vector2(area.position) + 0.5 * Vector2(area.size)
	if at.surface == &"wall":
		return project(at.surface, center, scene) - Vector2(0, catalog.find_item(id).size.y * 0.5)
	return project(at.surface, Vector2(center.x, area.end.y), scene)


func visual(id: StringName, scene: Dictionary) -> Rect2:
	var item := catalog.find_item(id)
	var factor := scale_at(id, scene)
	return Rect2(anchor(id, scene) - item.anchor * factor, Vector2(item.size) * factor)


func polygon(surface: StringName, area: Rect2i, scene: Dictionary) -> PackedVector2Array:
	var p := Vector2(area.position)
	var q := Vector2(area.end)
	return PackedVector2Array([project(surface, p, scene), project(surface, Vector2(q.x, p.y), scene),
			project(surface, q, scene), project(surface, Vector2(p.x, q.y), scene)])


func obstacle(surface: StringName, area: Rect2i, except: StringName) -> StringName:
	if surface == &"wall":
		var bounds := Rect2(WALL_ORIGIN + Vector2(area.position) * PITCH, Vector2(area.size) * PITCH)
		if bounds.intersects(catalog.room.landmark_rect(&"window")):
			return &"window"
	for other: StringName in poses:
		var at: Dictionary = poses[other]
		if other != except and at.surface == surface and footprint(other, at).intersects(area):
			return other
	return &""


func _clearance(scene: Dictionary, moving: StringName) -> StringName:
	# A hanging item's contents must clear trim, openings and other wall items.
	# Natural screen overlap of a floor object with the wall is allowed.
	for id: StringName in scene:
		if scene[id].surface != &"shelf" or moving not in [id, &"fixed_shelf", &"framed_show_poster"]:
			continue
		var art := visual(id, scene)
		if moving == &"framed_show_poster":
			if art.intersects(visual(moving, scene)):
				return id
			continue
		if art.position.y < WALL_ORIGIN.y:
			return &"trim"
		if art.intersects(catalog.room.landmark_rect(&"window")):
			return &"window"
		if scene.has(&"framed_show_poster") and art.intersects(visual(&"framed_show_poster", scene)):
			return &"framed_show_poster"
	return &""


func evaluate(id: StringName, at: Dictionary) -> Dictionary:
	var result := {"valid": false, "reason": &"outside", "scene": poses, "at": at}
	if not compatible(id, at.surface) or at.cell % step(at.surface) != Vector2i.ZERO:
		return result
	var area := footprint(id, at)
	var scene := poses.duplicate()
	scene[id] = at
	result.scene = scene
	if not Rect2i(Vector2i.ZERO, extent(at.surface)).encloses(area):
		return result
	var blocked := obstacle(at.surface, area, id)
	if blocked == &"" and at.surface in [&"wall", &"shelf"]:
		blocked = _clearance(scene, id)
	for entry in unresolved_placements:
		if TOPS.get(entry.surface_id, &"") == id:
			blocked = entry.item_id
	result.valid = blocked == &""
	result.reason = blocked
	return result


func _nearest_cell(id: StringName, surface: StringName, point: Vector2) -> Vector2i:
	if surface == &"wall":
		point.y += catalog.find_item(id).size.y * 0.5
	var size := shape(id, surface)
	var cell := unproject(surface, point)
	cell -= Vector2(size.x * 0.5, size.y * 0.5 if surface == &"wall" else size.y)
	if TOPS.has(surface):
		cell.y = 0
	var unit := step(surface)
	var snapped := Vector2i((cell / unit).round()) * unit
	return snapped.clamp(Vector2i.ZERO, extent(surface) - size)


func target(id: StringName, desired: Vector2) -> Dictionary:
	var surface: StringName = &"wall" if compatible(id, &"wall") else &"floor"
	if not desired.is_finite():
		return {"valid": false, "reason": &"outside", "scene": poses, "at": {}}
	var best := 11.0
	if compatible(id, &"shelf") or compatible(id, &"cabinet_top"):
		for top: StringName in TOPS:
			if not poses.has(TOPS[top]):
				continue
			var line := project(top, Vector2(0, 1), poses)
			var end := project(top, Vector2(RAIL.x, 1), poses)
			var distance := desired.distance_to(Vector2(clampf(desired.x, line.x, end.x), line.y))
			if distance < best:
				best = distance
				surface = top
	if not compatible(id, surface):
		return evaluate(id, pose(surface, 0, 0))
	var corner := _nearest_cell(id, surface, desired)
	var candidate := evaluate(id, {"surface": surface, "cell": corner})
	# Rails are tiny on a compact phone. Accept a free adjacent slot only
	# within one pitch of the pointer. Never change support or jump over an item.
	if TOPS.has(surface) and not candidate.valid:
		var nearest := PITCH * scale_at(TOPS[surface], poses)
		for dx in [-1, 1]:
			var next := evaluate(id, pose(surface, corner.x + dx, 0))
			if next.valid:
				var gap := anchor(id, next.scene).distance_to(desired)
				if gap < nearest:
					nearest = gap
					candidate = next
	if anchor(id, candidate.scene).distance_to(desired) > (12.0 if TOPS.has(surface) else 8.0):
		candidate.valid = false
		candidate.reason = &"outside"
	return candidate


func draw_order(scene: Dictionary) -> Array[StringName]:
	var order: Array[StringName] = []
	for id in [&"framed_show_poster", &"fixed_shelf"]:
		if scene.has(id):
			order.append(id)
	var floor_items: Array[StringName] = []
	for id: StringName in ITEMS:
		if not scene.has(id):
			continue
		match scene[id].surface:
			&"shelf":
				order.append(id)
			&"floor":
				floor_items.append(id)
	floor_items.sort_custom(func(a: StringName, b: StringName) -> bool:
		var row_a := footprint(a, scene[a]).end.y
		var row_b := footprint(b, scene[b]).end.y
		return row_a < row_b if row_a != row_b else String(a) < String(b))
	for id in floor_items:
		order.append(id)
		if id == &"cabinet":
			for child: StringName in ITEMS:
				if scene.has(child) and scene[child].surface == &"cabinet_top":
					order.append(child)
	return order


func hits_at(point: Vector2) -> Array[StringName]:
	var hits: Array[StringName] = []
	for id in draw_order(poses):
		var relative := (point - anchor(id, poses)) / scale_at(id, poses)
		if catalog.find_item(id).selection_rect_at(Vector2.ZERO).has_point(relative):
			hits.push_front(id)
	return hits


func pick(point: Vector2, tolerance := 0.0) -> StringName:
	var order := draw_order(poses)
	order.reverse()
	var nearest := &""
	var best := INF
	for id in order:
		var item := catalog.find_item(id)
		var factor := scale_at(id, poses)
		var relative := (point - anchor(id, poses)) / factor
		var area := item.selection_rect_at(Vector2.ZERO)
		if area.has_point(relative):
			return id
		var distance := relative.distance_to(relative.clamp(area.position, area.end)) * factor
		if tolerance > 0 and distance <= tolerance and distance < best:
			best = distance
			nearest = id
	return nearest
