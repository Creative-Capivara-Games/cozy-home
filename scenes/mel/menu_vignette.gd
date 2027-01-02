extends Control

const Art = preload("res://scenes/mel/mel_art.gd")
const Layout = preload("res://scenes/mel/mel_layout.gd")
var _scene: Dictionary = Layout.new().placed


func _ready() -> void:
	resized.connect(queue_redraw)


func _draw() -> void:
	var side := minf(size.x, size.y)
	var origin := (size - Vector2.ONE * side) * .5
	var factor := side / Art.SIZE
	draw_texture_rect(Art.PARTS.room.texture, Rect2(origin, Vector2.ONE * side), false)
	for id in Layout.draw_order(_scene):
		var part: Dictionary = Art.PARTS[id]
		var at: Vector2 = origin + (Layout.project(_scene[id].at) - part.pivot) * factor
		draw_texture_rect(part.texture, Rect2(at, part.texture.get_size() * factor), false)
