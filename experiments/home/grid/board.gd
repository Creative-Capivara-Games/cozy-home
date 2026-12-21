extends "res://scenes/home/room_view.gd"

const Layout := preload("res://experiments/home/grid/layout.gd")
const TEAL := Color("#086559")
const LIGHT := Color("#fff8dc")
const RED := Color("#b73124")
const TINT := Color("#ed806d")

const TOP := Vector2(0, 104)
const BOTTOM := 98
var camera_origin := TOP
var backdrop := preload("res://experiments/home/grid/backdrop.gd").new()
var layout := Layout.new()
var active: StringName
var candidate: Dictionary
var outside := Vector2.INF


func _ready() -> void:
	super()
	catalog = Layout.CATALOG
	clip_contents = true
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	backdrop.mouse_filter = Control.MOUSE_FILTER_IGNORE
	backdrop.show_behind_parent = true
	add_child(backdrop)
	reset_camera()
	refresh_grid()


func refresh_grid() -> void:
	backdrop.layout = layout
	backdrop.active = active
	backdrop.queue_redraw()
	queue_redraw()


func _sync_camera() -> void:
	# Spend spare height on the pendant and preserve the old wall framing
	# on tall phones. Always leave the front row above the tray at 1×.
	var free := size.y - TOP.y - BOTTOM - size.x * Layout.FRAME.size.y / Layout.FRAME.size.x
	camera_origin = TOP + Vector2(0, clampf(free - 48, 0, 112))
	camera.configure(Layout.FRAME, size - camera_origin - Vector2(0, BOTTOM))


func room_point(point: Vector2) -> Vector2:
	return camera.room_point(get_global_transform_with_canvas().affine_inverse() * point - camera_origin)


func canvas_point(point: Vector2) -> Vector2:
	return get_global_transform_with_canvas() * (camera_origin + camera.view_point(point))


func _draw() -> void:
	var frame := image_rect()
	frame.position += camera_origin
	var factor := frame.size / Layout.FRAME.size
	backdrop.position = frame.position
	backdrop.scale = factor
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
			var depth := layout.scale_at(id, scene)
			draw_set_transform(frame.position + layout.anchor(id, scene) * factor,
					0, factor * depth)
			_draw_contact(catalog.find_item(id), Vector2.ZERO)
	draw_set_transform(frame.position, 0, factor)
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


func _highlight(at: Dictionary, scene: Dictionary, valid: bool) -> void:
	var area := layout.footprint(active, at)
	var unit := layout.step(at.surface)
	var cue := TEAL if valid else RED
	var outline := layout.polygon(at.surface, area, scene)
	# A free footprint only needs one fill and a batch of internal lines.
	# Resolve individual obstructions only when a drop is invalid.
	if valid:
		draw_colored_polygon(outline, Color(TEAL, 0.42))
		var lines := PackedVector2Array()
		for axis in 2:
			for i in range(area.position[axis] + unit, area.end[axis], unit):
				var start := Vector2(area.position)
				var end := Vector2(area.end)
				start[axis] = i
				end[axis] = i
				lines.append(layout.project(at.surface, start, scene))
				lines.append(layout.project(at.surface, end, scene))
		if not lines.is_empty():
			draw_multiline(lines, Color(LIGHT, 0.94), 0.4)
	else:
		_draw_conflicts(at.surface, area, unit, scene)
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


func _draw_conflicts(surface: StringName, area: Rect2i, unit: int, scene: Dictionary) -> void:
	for y in range(area.position.y, area.end.y, unit):
		for x in range(area.position.x, area.end.x, unit):
			var slot := Rect2i(x, y, unit, unit)
			var polygon := layout.polygon(surface, slot, scene)
			var conflict := layout.obstacle(surface, slot, active) != &""
			draw_colored_polygon(polygon, Color(RED if conflict else TEAL, 0.65 if conflict else 0.42))
			polygon.append(polygon[0])
			draw_polyline(polygon, Color(LIGHT, 0.8), 0.36)
			if conflict:
				_mark((polygon[0] + polygon[2]) * 0.5, unit * 0.65)


func _mark(center: Vector2, radius: float) -> void:
	for d in [Vector2.ONE, Vector2(-1, 1)]:
		draw_line(center - d * radius, center + d * radius, LIGHT, 0.8, true)
