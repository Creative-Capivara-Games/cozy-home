class_name ItemGeometry
extends Resource

## All rectangles and the pivot share an item-local logical coordinate system.
## The visual rectangle is the complete drawable artwork, the support rectangle
## is the contact/mounting patch, and selection is an independently authored hit
## region. A room placement anchor is the world position of this pivot.
@export var visual_bounds: Rect2
@export var pivot: Vector2
@export var support_region: Rect2
@export var selection_region: Rect2


func is_valid() -> bool:
	return (visual_bounds.is_finite() and visual_bounds.has_area() and pivot.is_finite()
			and pivot.x >= visual_bounds.position.x and pivot.y >= visual_bounds.position.y
			and pivot.x <= visual_bounds.end.x and pivot.y <= visual_bounds.end.y
			and support_region.is_finite() and support_region.has_area()
			and visual_bounds.encloses(support_region)
			and selection_region.is_finite() and selection_region.has_area()
			and visual_bounds.encloses(selection_region))
