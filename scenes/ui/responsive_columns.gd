extends BoxContainer

@export var vertical_when_narrow := false


func _ready() -> void:
	resized.connect(_fit_columns)
	_fit_columns()


func _fit_columns() -> void:
	# A compact row keeps the actions in reach on short viewports.
	vertical = get_viewport_rect().size.x < 580.0 and (vertical_when_narrow or get_viewport_rect().size.y > 415.0)
