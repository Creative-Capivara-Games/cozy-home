class_name RoomCamera
extends RefCounted

## The overview is a complete fit; decoration zoom is relative to that fit.
## This pure transform owns no input, save state, or overlay layout.
const MIN_ZOOM := 1.0
const PORTRAIT_ZOOM := 1.5
const MAX_ZOOM := 2.5

var overview := false
var edit_zoom := MIN_ZOOM
var zoom: float:
	get:
		return MIN_ZOOM if overview else edit_zoom
var edit_center: Vector2:
	get:
		return _edit_center

var _bounds := Rect2()
var _viewport := Vector2.ZERO
var _edit_center := Vector2.ZERO
var _configured := false


func configure(bounds: Rect2, viewport: Vector2) -> void:
	if not bounds.has_area() or not bounds.is_finite() or not viewport.is_finite() \
			or viewport.x <= 0.0 or viewport.y <= 0.0:
		return
	if _configured and _bounds == bounds and _viewport == viewport:
		return
	var initialize := not _configured or _bounds != bounds
	_bounds = bounds
	_viewport = viewport
	_configured = true
	if initialize:
		reset()
	else:
		# Relative zoom and edit focus survive resize (including while in
		# overview); only the newly impossible pan components are clamped.
		_edit_center = _bounded_center(_edit_center, _fit_scale() * edit_zoom)


func reset() -> void:
	if not _configured:
		return
	overview = false
	edit_zoom = PORTRAIT_ZOOM if _viewport.y > _viewport.x else MIN_ZOOM
	_edit_center = _bounds.get_center()


func set_overview(enabled: bool) -> void:
	overview = enabled


func overview_rect() -> Rect2:
	if not _configured:
		return Rect2(Vector2.ZERO, Vector2.ONE)
	var fitted := _bounds.size * _fit_scale()
	return Rect2((_viewport - fitted) * 0.5, fitted)


func image_rect() -> Rect2:
	if not _configured:
		return Rect2(Vector2.ZERO, Vector2.ONE)
	if overview or edit_zoom == MIN_ZOOM:
		return overview_rect()
	var scale_factor := _fit_scale() * edit_zoom
	return Rect2(_viewport * 0.5 - (_edit_center - _bounds.position) * scale_factor,
			_bounds.size * scale_factor)


func room_point(view_point: Vector2) -> Vector2:
	var frame := image_rect()
	return _bounds.position + (view_point - frame.position) / frame.size * _bounds.size


func view_point(room_position: Vector2) -> Vector2:
	var frame := image_rect()
	if not _configured:
		return Vector2.ZERO
	return frame.position + (room_position - _bounds.position) / _bounds.size * frame.size


func visible_room_rect() -> Rect2:
	if not _configured:
		return Rect2()
	var top_left := room_point(Vector2.ZERO)
	return Rect2(top_left, room_point(_viewport) - top_left).intersection(_bounds)


func pan_by(view_delta: Vector2) -> void:
	if overview or edit_zoom == MIN_ZOOM or not _configured or not view_delta.is_finite():
		return
	var scale_factor := _fit_scale() * edit_zoom
	_edit_center = _bounded_center(_edit_center - view_delta / scale_factor, scale_factor)


func zoom_at(factor: float, view_focal: Vector2) -> void:
	pinch_between(view_focal, view_focal, factor)


func pinch_between(old_mid: Vector2, new_mid: Vector2, factor: float) -> void:
	if overview or not _configured or not old_mid.is_finite() or not new_mid.is_finite() \
			or not is_finite(factor) or factor <= 0.0:
		return
	# Track the logical location under the old midpoint. Keep that same
	# location at the new midpoint as scale changes, unless bounds intervene.
	var focal := room_point(old_mid)
	edit_zoom = clampf(edit_zoom * factor, MIN_ZOOM, MAX_ZOOM)
	if is_equal_approx(edit_zoom, MIN_ZOOM):
		edit_zoom = MIN_ZOOM
		_edit_center = _bounds.get_center()
		return
	var scale_factor := _fit_scale() * edit_zoom
	var center := focal - (new_mid - _viewport * 0.5) / scale_factor
	_edit_center = _bounded_center(center, scale_factor)


func _fit_scale() -> float:
	return minf(_viewport.x / _bounds.size.x, _viewport.y / _bounds.size.y)


func _bounded_center(desired: Vector2, scale_factor: float) -> Vector2:
	# Axes smaller than the viewport remain centered. Larger axes can pan
	# precisely to either logical room edge but cannot expose more scenery.
	var half_visible := _viewport * 0.5 / scale_factor
	var minimum := _bounds.position + half_visible
	var maximum := _bounds.end - half_visible
	var centered := _bounds.get_center()
	return Vector2(clampf(desired.x, minimum.x, maximum.x) if minimum.x < maximum.x and not is_equal_approx(minimum.x, maximum.x) else centered.x,
			clampf(desired.y, minimum.y, maximum.y) if minimum.y < maximum.y and not is_equal_approx(minimum.y, maximum.y) else centered.y)
