extends "res://scenes/home/room_view.gd"

const Layout := preload("res://experiments/home/grid/layout.gd")
const TEAL := Color("#086559")
const LIGHT := Color("#fff8dc")
const RED := Color("#b73124")
const TINT := Color("#ed806d")

var layout := Layout.new()
var active: StringName
var candidate: Dictionary
var outside := Vector2.INF


func _ready() -> void:
	super()
	catalog = Layout.CATALOG
	clip_contents = true
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	reset_camera()


func _draw() -> void:
	var room := Layout.CATALOG.room
	var frame := image_rect()
	draw_set_transform(frame.position, 0, frame.size / room.bounds.size)
	draw_texture_rect(room.wall_mask, room.bounds, false, Color("#ffedcb"))
	draw_texture_rect(room.background, room.bounds, false)
	_draw_architecture(room)
	var at: Dictionary = layout.poses.get(active, {})
	var scene := layout.poses
	var valid := true
	if not candidate.is_empty():
		valid = candidate.valid
		if candidate.reason != &"outside":
			at = candidate.at
			scene = candidate.scene
		else:
			at = {}
	var order := layout.draw_order(scene)
	for id in order:
		if scene[id].surface == &"floor":
			var factor := layout.scale_at(id, scene)
			draw_set_transform(frame.position + layout.anchor(id, scene) * frame.size / room.bounds.size,
					0, frame.size / room.bounds.size * factor)
			_draw_contact(catalog.find_item(id), Vector2.ZERO)
	draw_set_transform(frame.position, 0, frame.size / room.bounds.size)
	if active:
		for area in room.surfaces:
			if layout.compatible(active, area.surface_id):
				_grid(area.surface_id)
	for id in order:
		var opacity := 1.0
		if id == active and not valid:
			opacity = 0.5 if not at.is_empty() else 0.21
		paint_item(self, catalog.find_item(id), layout.visual(id, scene), opacity, TINT)
	if active and not at.is_empty():
		_highlight(at, scene, valid)
	elif active and outside.is_finite():
		var area := catalog.find_item(active).visual_rect_at(outside)
		paint_item(self, catalog.find_item(active), area, 0.55, TINT)
		_mark(area.get_center(), 3)
	draw_set_transform(Vector2.ZERO)


func _grid(surface: StringName) -> void:
	var limit := layout.extent(surface)
	var unit := layout.step(surface)
	var region := layout.polygon(surface, Rect2i(Vector2i.ZERO, limit), layout.poses)
	draw_colored_polygon(region, Color("#fff8dc38"))
	for axis in 2:
		for i in range(0, limit[axis] + 1, unit):
			var start := Vector2.ZERO
			start[axis] = i
			var end := start
			end[1 - axis] = limit[1 - axis]
			var major := i % 2 == 0 or Layout.TOPS.has(surface)
			draw_line(layout.project(surface, start, layout.poses), layout.project(surface, end, layout.poses),
					Color("#653a2d91") if major else Color("#653a2d57"), 0.52 if major else 0.36, true)
	for y in range(0, limit.y, unit):
		for x in range(0, limit.x, unit):
			var slot := Rect2i(x, y, unit, unit)
			if layout.obstacle(surface, slot, active) != &"":
				var points := layout.polygon(surface, slot, layout.poses)
				draw_colored_polygon(points, Color("#66352628"))
				draw_line(points[1], points[3], Color("#552a256b"), 0.6)
	region.append(region[0])
	draw_polyline(region, LIGHT, 0.8, true)


func _highlight(at: Dictionary, scene: Dictionary, valid: bool) -> void:
	var area := layout.footprint(active, at)
	var unit := layout.step(at.surface)
	var cue := TEAL if valid else RED
	for y in range(area.position.y, area.end.y, unit):
		for x in range(area.position.x, area.end.x, unit):
			var slot := Rect2i(x, y, unit, unit)
			var polygon := layout.polygon(at.surface, slot, scene)
			var conflict := layout.obstacle(at.surface, slot, active) != &""
			draw_colored_polygon(polygon, Color(RED if conflict else TEAL, 0.65 if conflict else 0.42))
			polygon.append(polygon[0])
			draw_polyline(polygon, Color(LIGHT, 0.8), 0.36)
			if conflict:
				_mark((polygon[0] + polygon[2]) * 0.5, unit * 0.65)
	var outline := layout.polygon(at.surface, area, scene)
	outline.append(outline[0])
	draw_polyline(outline, cue, 1.0, true)
	var rect := layout.visual(active, scene)
	var center := Vector2(rect.end.x - 2, rect.position.y + 1)
	draw_circle(center, 5, cue, true, -1, true)
	if valid:
		draw_polyline(PackedVector2Array([center + Vector2(-2.7, 0), center + Vector2(-1, 2),
				center + Vector2(2.7, -2)]), LIGHT, 1.4, true)
	else:
		_mark(center, 2)


func _mark(center: Vector2, radius: float) -> void:
	for d in [Vector2.ONE, Vector2(-1, 1)]:
		draw_line(center - d * radius, center + d * radius, LIGHT, 0.8, true)
