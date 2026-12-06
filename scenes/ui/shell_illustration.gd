@tool
extends Control

enum Illustration { BACKDROP, HOUSE, ROOM }

@export var illustration: Illustration = Illustration.BACKDROP:
	set(value):
		illustration = value
		queue_redraw()


func _ready() -> void:
	resized.connect(queue_redraw)


func _draw() -> void:
	match illustration:
		Illustration.BACKDROP:
			draw_rect(Rect2(Vector2.ZERO, size), Color("#C2CAA3"))
			for row in range(ceili(size.y / 32.0)):
				var y := 16 + row * 32
				for x in range(16 + (row % 2) * 16, int(size.x), 32):
					draw_rect(Rect2(x - 2, y, 5, 1), Color("#ADB98D"))
					draw_rect(Rect2(x, y - 2, 1, 5), Color("#ADB98D"))
		Illustration.HOUSE:
			_center_art(Vector2(48, 48))
			_draw_house()
		Illustration.ROOM:
			draw_rect(Rect2(Vector2.ZERO, size), Color("#DAC099"))
			_center_art(Vector2(192, 110))
			_draw_room()


func _center_art(design_size: Vector2) -> void:
	var factor := minf(size.x / design_size.x, size.y / design_size.y)
	draw_set_transform((size - design_size * factor) * 0.5, 0, Vector2.ONE * factor)


func _draw_house() -> void:
	_block(Rect2(2, 4, 44, 42), "#3C2530")
	_block(Rect2(4, 4, 40, 39), "#EDCF9C")
	_block(Rect2(8, 7, 32, 32), "#F9E1BA")
	draw_colored_polygon(
		PackedVector2Array([Vector2(9, 24), Vector2(24, 11), Vector2(39, 24)]),
		Color("#A65036")
	)
	_block(Rect2(14, 23, 20, 13), "#FFF1D2")
	_block(Rect2(21, 27, 6, 9), "#527638")
	_block(Rect2(16, 25, 3, 3), "#D1A452")
	_block(Rect2(29, 25, 3, 3), "#D1A452")


func _draw_room() -> void:
	_block(Rect2(0, 0, 192, 110), "#63423B")
	_block(Rect2(3, 3, 186, 69), "#E7BF94")
	_block(Rect2(3, 74, 186, 33), "#AB7356")
	_block(Rect2(3, 69, 186, 4), "#BA8A60")
	for x in range(9, 188, 16):
		_block(Rect2(x, 4, 1, 64), "#DAB087")
	for y in [83, 95]:
		_block(Rect2(3, y, 186, 1), "#8C5646")
	# Window, reading lamp, and plant are part of the room preview silhouette.
	_block(Rect2(74, 9, 44, 37), "#63423B")
	_block(Rect2(77, 12, 38, 31), "#A8C1A5")
	_block(Rect2(77, 12, 38, 12), "#CFD9AC")
	_block(Rect2(94, 12, 3, 31), "#F9E1BA")
	_block(Rect2(77, 25, 38, 2), "#F9E1BA")
	_block(Rect2(71, 44, 50, 3), "#94634E")
	_block(Rect2(46, 48, 3, 31), "#63423B")
	_block(Rect2(41, 78, 13, 3), "#63423B")
	_block(Rect2(40, 40, 15, 11), "#F8D285")
	_block(Rect2(42, 38, 11, 2), "#FFF1D2")
	_block(Rect2(148, 64, 12, 15), "#A65036")
	_block(Rect2(146, 62, 16, 4), "#C36C4F")
	_block(Rect2(152, 49, 3, 14), "#46623B")
	_block(Rect2(146, 49, 7, 6), "#63804D")
	_block(Rect2(155, 46, 7, 6), "#658652")
	# Rug and sofa are fixed illustration shapes with no gameplay geometry.
	_block(Rect2(69, 90, 58, 11), "#C89A67")
	_block(Rect2(73, 92, 50, 7), "#E5B779")
	_block(Rect2(65, 58, 65, 28), "#5B3E43")
	_block(Rect2(68, 57, 59, 20), "#AD6B56")
	_block(Rect2(72, 59, 24, 13), "#C6886F")
	_block(Rect2(99, 59, 24, 13), "#C6886F")
	_block(Rect2(61, 71, 10, 12), "#96604F")
	_block(Rect2(124, 71, 10, 12), "#96604F")
	_block(Rect2(71, 74, 53, 8), "#D19A7F")


func _block(rect: Rect2, color: String) -> void:
	draw_rect(rect, Color(color))
