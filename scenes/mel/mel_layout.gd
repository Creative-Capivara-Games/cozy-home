## Disposable metric layout for the Mel playtest. No connection to GameSession.
extends RefCounted

const Art = preload("res://scenes/mel/mel_art.gd")
const ORDER := ["cabinet", "plant", "framed_show_poster", "radio", "sofa", "floor_lamp",
		"rug", "fixed_shelf", "books", "vintage_figure", "clock"]
const EXTENT := Vector2(3.6, 3.2)
const FLOOR := {"sofa": Vector2(.81, 1.79), "cabinet": Vector2(1.32, .60),
	"plant": Vector2(.40, .40), "floor_lamp": Vector2(.45, .45), "rug": Vector2(1.56, 2.29)}
const TOP_ITEMS := ["plant", "books", "radio", "vintage_figure"]
const SUPPORTS := ["cabinet", "fixed_shelf"]
const ROTATABLE := ["sofa", "cabinet", "rug"]
const BACK := 3.2
const WINDOW := Rect2(.75, .98, 1.76, 1.31)

var placed: Dictionary = {}
var finishes: Dictionary = {}
var _turns: Dictionary = {}
var history: Array[Dictionary] = []


func _init() -> void:
	for id: String in ORDER.slice(4):
		placed[id] = {"at": Art.PARTS[id].home, "on": Art.PARTS[id].surface}


static func project(at: Vector3) -> Vector2:
	return Art.ORIGIN + Art.AXES[0] * at.x + Art.AXES[1] * at.y + Art.AXES[2] * at.z


static func floor_at(point: Vector2, z := 0.0) -> Vector2:
	var relative: Vector2 = point - Art.ORIGIN - Art.AXES[2] * z
	var sum: float = relative.x / Art.AXES[0].x
	var difference: float = relative.y / Art.AXES[0].y
	return Vector2(sum + difference, sum - difference) * .5


static func wall_at(point: Vector2, left: bool) -> Vector2:
	var u: float = (point.x - Art.ORIGIN.x) / Art.AXES[0].x
	var base := Vector3(0, u, 0) if left else Vector3(u - BACK, BACK, 0)
	return Vector2(u if left else u - BACK, (point.y - project(base).y) / Art.AXES[2].y)


func stored() -> Array[String]:
	var result: Array[String] = []
	for id: String in ORDER:
		if not placed.has(id):
			result.append(id)
	return result


func _save_step() -> void:
	history.append({"placed": placed.duplicate(true), "turns": _turns.duplicate(),
			"finishes": finishes.duplicate()})
	if history.size() > 40:
		history.pop_front()


func undo() -> void:
	if not history.is_empty():
		var previous: Dictionary = history.pop_back()
		placed = previous.placed
		_turns = previous.turns
		finishes = previous.finishes


func paint(colors: Dictionary) -> void:
	if colors != finishes:
		_save_step()
		finishes = colors.duplicate()


static func view(id: String, turn: int) -> String:
	return id if turn == 0 else Art.TURNS[id][turn]


func inventory_view(id: String) -> String:
	return view(id, _turns.get(id, 0))


static func _floor_size(id: String, turn: int) -> Vector2:
	var dims: Vector2 = FLOOR[id]
	return dims if turn % 2 == 0 else Vector2(dims.y, dims.x)


static func _floor_pose(id: String, centre: Vector2, turn: int) -> Dictionary:
	var half := _floor_size(id, turn) * .5
	var xy := centre.clamp(half, EXTENT - half)
	return {"at": Vector3(xy.x, xy.y, 0), "on": "floor", "turn": turn}


func rotate_item(id: String) -> bool:
	if id not in ROTATABLE:
		return false
	# The sofa and cabinet face opposite walls in their original views.
	var turn := posmod(int(_turns.get(id, 0)) + (-1 if id == "sofa" else 1), 4)
	if placed.has(id):
		var at: Vector3 = placed[id].at
		var candidate := _floor_pose(id, Vector2(at.x, at.y), turn)
		if not _fits(id, candidate):
			return false
		apply(id, candidate)
	else:
		_save_step()
	_turns[id] = turn
	return true


func store(id: String) -> void:
	if placed.is_empty() or (not id.is_empty() and not placed.has(id)):
		return
	_save_step()
	if id.is_empty():
		placed.clear()
		return
	placed.erase(id)
	for child: String in placed.keys():
		if placed[child].on == id:
			placed.erase(child)


func apply(id: String, candidate: Dictionary) -> void:
	if candidate.is_empty() or placed.get(id) == candidate:
		return
	_save_step()
	placed = preview(id, candidate)


func preview(id: String, candidate: Dictionary) -> Dictionary:
	var scene := placed.duplicate()
	if placed.has(id):
		var turn: int = candidate.get("turn", 0)
		var delta := posmod(turn - int(placed[id].get("turn", 0)), 4)
		for child: String in placed:
			if placed[child].on == id:
				var offset: Vector3 = placed[child].at - placed[id].at
				for step in delta:
					offset = Vector3(-offset.y, offset.x, offset.z)
				scene[child] = {"at": candidate.at + offset, "on": id, "turn": turn}
	scene[id] = candidate
	return scene


static func _behind(a: Rect2, b: Rect2) -> bool:
	# The camera looks along (-X, +Y, -Z). Disjoint projected columns
	# cannot obscure one another. A long sofa's centre alone is misleading.
	if a.end.x + a.end.y <= b.position.x + b.position.y or \
			b.end.x + b.end.y <= a.position.x + a.position.y:
		return false
	return a.end.x <= b.position.x + .001 or a.position.y >= b.end.y - .001


static func draw_order(scene: Dictionary) -> Array[String]:
	var roots: Array[String] = []
	var floor_boxes := {}
	if scene.has("rug"):
		roots.append("rug")
	for id: String in scene:
		if scene[id].on in ["left", "back"]:
			roots.append(id)
		elif scene[id].on == "floor" and id != "rug":
			floor_boxes[id] = footprint(id, scene[id])
	# Emit unoccluded rear pieces first. Keep the closest support and its
	# contents together, in the same order used for hit testing.
	while not floor_boxes.is_empty():
		var next: String = floor_boxes.keys()[0]
		for id: String in floor_boxes:
			var blocked := false
			for other: String in floor_boxes:
				if other != id and _behind(floor_boxes[other], floor_boxes[id]):
					blocked = true
					break
			if not blocked:
				next = id
				break
		roots.append(next)
		floor_boxes.erase(next)
	var result: Array[String] = []
	for id in roots:
		result.append(id)
		if id not in SUPPORTS:
			continue
		var children: Array[String] = []
		for other: String in scene:
			if scene[other].on == id:
				children.append(other)
		children.sort_custom(func(a: String, b: String) -> bool:
			return project(_contact(a, scene[a])).y < project(_contact(b, scene[b])).y)
		result.append_array(children)
	return result


static func _flat(at: Vector3, on: String) -> Vector2:
	match on:
		"back": return Vector2(at.x, at.z)
		"left": return Vector2(at.y, at.z)
	return Vector2(at.x, at.y)


static func footprint(id: String, pose: Dictionary) -> Rect2:
	var centre := _flat(pose.at, pose.on)
	var turn: int = pose.get("turn", 0)
	var part: Dictionary = Art.PARTS[view(id, turn)]
	var extent: Vector2 = _floor_size(id, turn) if pose.on == "floor" else part.patch
	if pose.on != "floor":
		centre += part.centre
	if id == "fixed_shelf":
		extent.y = .27
		centre.y = pose.at.z - .135
	return Rect2(centre - extent * .5, extent)


func _fits(id: String, pose: Dictionary) -> bool:
	var area := footprint(id, pose)
	if pose.on == "left" and WINDOW.intersects(area):
		return false
	for other: String in placed:
		if other == id or placed[other].on != pose.on or "rug" in [id, other]:
			continue
		if area.grow(-.001).intersects(footprint(other, placed[other])):
			return false
	return true


func contact(id: String) -> Vector3:
	return _contact(id, placed[id])


static func _contact(id: String, pose: Dictionary) -> Vector3:
	var at: Vector3 = pose.at
	if pose.on in SUPPORTS:
		var offset: Vector2 = Art.PARTS[view(id, pose.get("turn", 0))].centre
		at += Vector3(offset.x, offset.y, 0)
	return at


func _top(id: String, point: Vector2, reach: float) -> Dictionary:
	var result := {}
	var best := reach
	for owner: String in SUPPORTS:
		if not placed.has(owner):
			continue
		var turn: int = placed[owner].get("turn", 0)
		var support: Dictionary = Art.PARTS[view(owner, turn)]
		var part: Dictionary = Art.PARTS[view(id, turn)]
		var top: Vector3 = placed[owner].at + support.top
		var extent: Vector2 = support.extent
		var patch: Vector2 = part.patch
		if patch.x > extent.x or patch.y > extent.y:
			continue
		var along_y := turn % 2 == 1
		var half := (extent.y - patch.y if along_y else extent.x - patch.x) * .5
		for step in range(-6, 7):
			var axis := Vector3.UP if along_y else Vector3.RIGHT
			var centre := top + axis * clampf(step * .1, -half, half)
			var distance := project(centre).distance_to(point)
			if distance > best:
				continue
			var offset: Vector2 = part.centre
			var pose := {"at": centre - Vector3(offset.x, offset.y, 0), "on": owner, "turn": turn}
			if _fits(id, pose):
				result = pose
				best = distance
	return result


func target(id: String, point: Vector2, reach: float) -> Dictionary:
	if TOP_ITEMS.has(id):
		var mounted := _top(id, point, reach)
		if not mounted.is_empty() or id != "plant":
			return mounted
	var pose: Dictionary
	if FLOOR.has(id):
		var floor_point := floor_at(point)
		pose = _floor_pose(id, floor_point.snapped(Vector2(.1, .1)), _turns.get(id, 0))
		# The rug covers most of the floor depth. Let any floor tap reach the
		# nearest fitting centre, even near a corner or at maximum zoom.
		if id == "rug" and Rect2(Vector2.ZERO, EXTENT).has_point(floor_point):
			return pose
	else:
		var left := id == "clock"
		var uv := wall_at(point, left).snapped(Vector2(.1, .1))
		var half: Vector2 = Art.PARTS[id].patch * .5
		uv.x = clampf(uv.x, half.x + .08, (BACK if left else EXTENT.x) - half.x - .08)
		uv.y = clampf(uv.y, 1.25 if id == "fixed_shelf" else .2 + half.y,
				1.85 if id == "fixed_shelf" else 2.62 - half.y)
		pose = {"at": Vector3(.021, uv.x, uv.y) if left else Vector3(uv.x, BACK, uv.y),
				"on": "left" if left else "back"}
	if project(pose.at).distance_to(point) > reach or not _fits(id, pose):
		return {}
	return pose
