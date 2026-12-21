extends "res://scenes/home/room_view.gd"

const Layout := preload("res://experiments/home/grid/layout.gd")
## Godot retains these draw commands while the pointer moves. Only a change
## of selection, placement or projection invalidates the room-space overlay.
const LIGHT := Color("#fff8dc")
var layout: Layout
var active: StringName


func _draw() -> void:
	var room := Layout.CATALOG.room
	draw_texture_rect(room.wall_mask, room.bounds, false, Color("#ffedcb"))
	draw_texture_rect(room.background, room.bounds, false)
	_draw_architecture(room)
	if active:
		for area in room.surfaces:
			if layout.compatible(active, area.surface_id):
				_grid(area.surface_id)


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
			draw_line(layout.project(surface, start, layout.poses), layout.project(surface, end, layout.poses),
					Color("#653a2d91"), 0.52, true)
	for y in range(0, limit.y, unit):
		for x in range(0, limit.x, unit):
			var slot := Rect2i(x, y, unit, unit)
			if layout.obstacle(surface, slot, active) != &"":
				var points := layout.polygon(surface, slot, layout.poses)
				draw_colored_polygon(points, Color("#66352628"))
				draw_line(points[1], points[3], Color("#552a256b"), 0.6)
	region.append(region[0])
	draw_polyline(region, LIGHT, 0.8, true)
