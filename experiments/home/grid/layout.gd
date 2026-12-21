extends RefCounted

## Isolated placement study. Nothing here reads or writes a GameSession.
const CATALOG := preload("res://content/first_slice.tres")
const ITEMS := [&"sofa", &"floor_lamp", &"cabinet", &"plant", &"fixed_shelf",
		&"framed_show_poster", &"vintage_figure"]
const TOPS := {&"shelf": &"fixed_shelf", &"cabinet_top": &"cabinet"}
# Tentative physical envelopes, in 10 cm units. Floor dimensions are width
# and depth. The wall uses width and height. Tops are separate 1D rails.
const ENVELOPES := {
	&"sofa": Vector2i(18, 8), &"floor_lamp": Vector2i(6, 4), &"cabinet": Vector2i(14, 5),
	&"plant": Vector2i(4, 4), &"fixed_shelf": Vector2i(13, 4),
	&"framed_show_poster": Vector2i(8, 10),
}
const PITCH := 3.8
const WALL_ORIGIN := Vector2(6, 31)
# The open floor uses 24 rows of 20 cm. Keep the legacy catalog bounds
# untouched. Only this scene frames and projects the extra foreground.
const DEPTH := 48
const RISE := DEPTH * 2.425
const FRAME := Rect2(0, 0, 240, 254)
# Percentage growth over the sofa's full travel. One depth projection
# drives every floor object. The plant leaves set the front corner limit.
const LEVELS := [0, 10, 20, 30]
const MAX_FRONT_SCALE := 1.08
const GRID := {&"floor": Vector2i(56, DEPTH), &"wall": Vector2i(60, 24)}
const RAIL := Vector2i(11, 1)


var growth_percent := 20
var _slope: float:
	get:
		return growth_percent * 0.01 / (DEPTH - ENVELOPES[&"sofa"].y)
var poses := {
	&"sofa": pose(&"floor", 18, 4),
	&"floor_lamp": pose(&"floor", 6, 8),
	&"cabinet": pose(&"floor", 40, 4),
	&"plant": pose(&"cabinet_top", 0, 0),
	&"fixed_shelf": pose(&"wall", 40, 10),
	&"framed_show_poster": pose(&"wall", 26, 4),
	&"vintage_figure": pose(&"shelf", 6, 0),
}


static func pose(surface: StringName, x: int, y: int) -> Dictionary:
	return {"surface": surface, "cell": Vector2i(x, y)}


func compatible(id: StringName, surface: StringName) -> bool:
	var fixture := CATALOG.room.movable_fixture(id)
	if fixture:
		return fixture.mount_surface_id == surface
	var area := CATALOG.room.find_surface(surface)
	return area != null and CATALOG.find_item(id).allowed_surface_types.has(area.surface_type)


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
	var slope := _slope
	# Preserve the original neutral row until the near corners run out
	# of space. Shift the reference plane instead of cropping the grid.
	var front := minf(1.0 + 0.55 * DEPTH * slope, MAX_FRONT_SCALE)
	return front / (1.0 + (DEPTH - row) * slope)


func scale_at(id: StringName, scene: Dictionary) -> float:
	var at: Dictionary = scene[id]
	if TOPS.has(at.surface):
		return scale_at(TOPS[at.surface], scene)
	return magnification(footprint(id, at).end.y) if at.surface == &"floor" else 1.0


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
		var slope := _slope
		var row := t * (1.0 + DEPTH * slope) / maxf(0.01, 1.0 + t * slope)
		return Vector2(28 + (p.x - 120) / (PITCH * magnification(row)), row)
	if surface == &"wall":
		return (p - WALL_ORIGIN) / PITCH
	var offset := p - project(surface, Vector2.ZERO, poses)
	return offset / (Vector2(PITCH, 5) * scale_at(TOPS[surface], poses))


func anchor(id: StringName, scene: Dictionary) -> Vector2:
	var at: Dictionary = scene[id]
	var area := footprint(id, at)
	var center := Vector2(area.position) + 0.5 * Vector2(area.size)
	if at.surface == &"wall":
		return project(at.surface, center, scene) - Vector2(0, CATALOG.find_item(id).size.y * 0.5)
	return project(at.surface, Vector2(center.x, area.end.y), scene)


func visual(id: StringName, scene: Dictionary) -> Rect2:
	var item := CATALOG.find_item(id)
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
		if bounds.intersects(CATALOG.room.landmark_rect(&"window")):
			return &"window"
	for other: StringName in poses:
		var at: Dictionary = poses[other]
		if other != except and at.surface == surface and footprint(other, at).intersects(area):
			return other
	return &""


func _clearance(scene: Dictionary) -> StringName:
	# A hanging item's contents must clear trim, openings and other wall items.
	# Natural screen overlap of a floor object with the wall is allowed.
	for id: StringName in scene:
		if scene[id].surface != &"shelf":
			continue
		var art := visual(id, scene)
		if art.position.y < WALL_ORIGIN.y:
			return &"trim"
		if art.intersects(CATALOG.room.landmark_rect(&"window")):
			return &"window"
		if art.intersects(visual(&"framed_show_poster", scene)):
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
	if blocked == &"" and (at.surface in [&"wall", &"shelf"] or poses[id].surface == &"shelf"):
		blocked = _clearance(scene)
	result.valid = blocked == &""
	result.reason = blocked
	return result


func target(id: StringName, desired: Vector2) -> Dictionary:
	var surface: StringName = &"wall" if compatible(id, &"wall") else &"floor"
	var best := 11.0
	if compatible(id, &"shelf"):
		for top: StringName in TOPS:
			var line := project(top, Vector2(0, 1), poses)
			var end := project(top, Vector2(RAIL.x, 1), poses)
			var distance := desired.distance_to(Vector2(clampf(desired.x, line.x, end.x), line.y))
			if distance < best:
				best = distance
				surface = top
	if not compatible(id, surface):
		return evaluate(id, pose(surface, 0, 0))
	var point := desired
	if surface == &"wall":
		point.y += CATALOG.find_item(id).size.y * 0.5
	var size := shape(id, surface)
	var cell := unproject(surface, point)
	cell -= Vector2(size.x * 0.5, size.y * 0.5 if surface == &"wall" else size.y)
	if TOPS.has(surface):
		cell.y = 0
	var unit := step(surface)
	var snapped := Vector2i((cell / unit).round()) * unit
	var corner := snapped.clamp(Vector2i.ZERO, extent(surface) - size)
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
	var order: Array[StringName] = [&"framed_show_poster", &"fixed_shelf"]
	var floor_items: Array[StringName] = []
	for id: StringName in ITEMS:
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
				if scene[child].surface == &"cabinet_top":
					order.append(child)
	return order


func pick(point: Vector2) -> StringName:
	var order := draw_order(poses)
	order.reverse()
	for id in order:
		var item := CATALOG.find_item(id)
		var relative := (point - anchor(id, poses)) / scale_at(id, poses)
		if item.selection_rect_at(Vector2.ZERO).has_point(relative):
			return id
	return &""
