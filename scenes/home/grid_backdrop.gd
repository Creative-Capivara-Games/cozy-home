extends Node2D

## Godot retains these draw commands throughout a drag. The furniture and
## current footprint are redrawn separately in DecorationRoom.
const LIGHT := Color("#fff8dc")
var layout: SurfaceGrid
var active: StringName
var wall_color := Color.WHITE


func show_grid(grid: SurfaceGrid, item: ItemDefinition) -> void:
	layout = grid
	active = item.item_id if item != null else &""
	show()
	queue_redraw()


func _draw() -> void:
	var room := layout.catalog.room
	draw_texture_rect(room.wall_mask, room.bounds, false, wall_color)
	draw_texture_rect(room.background, room.bounds, false)
	draw_architecture(self, room)
	if active:
		for area in room.surfaces:
			if layout.compatible(active, area.surface_id):
				_grid(area.surface_id)


static func draw_architecture(canvas: CanvasItem, room: RoomDefinition) -> void:
	var upper := room.ceiling_art.get_size() / room.art_density
	var lower := room.floor_art.get_size() / room.art_density
	var ceiling_origin := room.bounds.position - Vector2(0, upper.y)
	var floor_origin := Vector2(room.bounds.position.x, room.horizon_y)
	var ceiling := Rect2(ceiling_origin, upper)
	var floorboards := Rect2(floor_origin, lower)
	canvas.draw_rect(ceiling, room.ceiling_color)
	canvas.draw_texture_rect(room.ceiling_art, ceiling, false)
	canvas.draw_rect(floorboards, room.floor_color)
	canvas.draw_texture_rect(room.floor_art, floorboards, false)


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
