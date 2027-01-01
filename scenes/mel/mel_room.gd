extends Control

signal exit_requested

const Art = preload("res://scenes/mel/mel_art.gd")
const Layout = preload("res://scenes/mel/mel_layout.gd")
const BACK = preload("res://assets/ui/icons/arrow-left.svg")
const NEXT = preload("res://assets/ui/icons/arrow-right.svg")
const UNDO = preload("res://assets/ui/icons/rotate-ccw.svg")
const ARCHIVE = preload("res://assets/ui/icons/archive.svg")
const PLUS = preload("res://assets/ui/icons/plus.svg")
const MINUS = preload("res://assets/ui/icons/minus.svg")
const INK := Color("#55372e")
const TEAL := Color("#226968")
const CREAM := Color("#fff9ea")
const HONEY := Color("#ffbf54")
const LABELS := {
	"cabinet":"ITEM_CABINET", "plant":"MEL_PLANT", "radio":"MEL_RADIO",
	"framed_show_poster":"MEL_POSTER", "clock":"MEL_CLOCK", "sofa":"ITEM_SOFA",
	"books":"MEL_BOOKS", "floor_lamp":"MEL_LAMP", "rug":"MEL_RUG",
	"fixed_shelf":"ITEM_FIXED_SHELF", "vintage_figure":"MEL_FIGURE",
}

var board := Layout.new()
var selected := ""
var page := 0
var zoom := 1.0
var pan := Vector2.ZERO
var _targets: Dictionary = {}
var _hit_masks: Dictionary[String, BitMap] = {}
var _stage: Rect2
var _finger := -1
var _start: Vector2
var _point: Vector2
var _grab: Vector2
var _pressed := ""
var _dragging := false
var _candidate: Dictionary = {}
var _message := ""
var _web_canvas: JavaScriptObject
var _web_cancel: JavaScriptObject


func _ready() -> void:
	texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR
	# Read each sprite once. Transparent margins must let taps reach lower layers.
	for id: String in Layout.ORDER:
		var texture: Texture2D = Art.PARTS[id].texture
		var mask := BitMap.new()
		mask.create_from_image_alpha(texture.get_image(), .15)
		_hit_masks[id] = mask
	resized.connect(_resize)
	_resize()
	if OS.has_feature("web"):
		# The Web template turns DOM touchcancel into a normal release.
		_web_canvas = JavaScriptBridge.get_interface("document").querySelector("canvas")
		_web_cancel = JavaScriptBridge.create_callback(func(_args: Array) -> void: cancel())
		_web_canvas.addEventListener("touchcancel", _web_cancel, true)


func _exit_tree() -> void:
	if _web_canvas != null:
		_web_canvas.removeEventListener("touchcancel", _web_cancel, true)


func _resize() -> void:
	cancel()
	_stage = Rect2(0, 66, size.x, maxf(1, size.y - 286))
	pan = Vector2.ZERO
	zoom = 1.0
	queue_redraw()


func cancel() -> void:
	if _dragging and _pressed.begins_with("item/"):
		selected = ""
	_reset_pointer()


func _reset_pointer() -> void:
	_finger = -1
	_pressed = ""
	_dragging = false
	_candidate = {}
	_message = ""
	queue_redraw()


func _notification(what: int) -> void:
	if what == NOTIFICATION_APPLICATION_FOCUS_OUT or what == NOTIFICATION_WM_WINDOW_FOCUS_OUT:
		cancel()


func _scale() -> float:
	return minf(_stage.size.x, _stage.size.y) / Art.SIZE * zoom


func _screen(at: Vector3) -> Vector2:
	return _stage.get_center() + pan + (Layout.project(at) - Vector2.ONE * Art.SIZE * .5) * _scale()


func _projected(p: Vector2) -> Vector2:
	return (p - _stage.get_center() - pan) / _scale() + Vector2.ONE * Art.SIZE * .5


func _limit_pan() -> void:
	var limit := ((_scale() * Art.SIZE * Vector2.ONE - _stage.size) * .5).max(Vector2.ZERO)
	pan = pan.clamp(-limit, limit)


func _zoom(factor: float, anchor: Vector2) -> void:
	var old := zoom
	zoom = clampf(factor, 1, 2.25)
	var offset := anchor - _stage.get_center()
	pan = offset - (offset - pan) * zoom / old
	_limit_pan()
	queue_redraw()


func _panel(rect: Rect2, fill: Color, radius: int, border := Color.TRANSPARENT) -> void:
	var box := StyleBoxFlat.new()
	box.bg_color = fill
	box.set_corner_radius_all(radius)
	if border.a > 0:
		box.set_border_width_all(2)
		box.border_color = border
	draw_style_box(box, rect)


func _text(rect: Rect2, label: String, height: int, color := INK, bold := false) -> void:
	var font := get_theme_default_font()
	while height > 10 and font.get_string_size(label, HORIZONTAL_ALIGNMENT_LEFT, -1, height).x > rect.size.x:
		height -= 1
	var pos := rect.position + Vector2(0, (rect.size.y - font.get_height(height)) * .5 + font.get_ascent(height))
	if bold:
		draw_string_outline(font, pos, label, HORIZONTAL_ALIGNMENT_CENTER, rect.size.x, height, 1, color)
	draw_string(font, pos, label, HORIZONTAL_ALIGNMENT_CENTER, rect.size.x, height, color)


func _button(id: String, rect: Rect2, icon: Texture2D, active := true, fill := TEAL) -> void:
	if active:
		_targets[id] = rect
	_panel(rect.grow(-4), fill if active else Color("#e5dac6"), 16)
	draw_texture_rect(icon, Rect2(rect.get_center() - Vector2(12,12), Vector2(24,24)), false,
			Color.WHITE if active else Color("#ad947a"))


func _draw_piece(id: String, pivot: Vector2, factor: float, tint: Color, highlight: bool) -> void:
	var part: Dictionary = Art.PARTS[id]
	var tex: Texture2D = part.texture
	if part.has("shadow"):
		var shadow: Texture2D = part.shadow
		draw_texture_rect(shadow, Rect2(pivot - part.shadow_pivot * factor, shadow.get_size() * factor), false, tint)
	var area := Rect2(pivot - part.pivot * factor, tex.get_size() * factor)
	if highlight:
		for offset in [Vector2.LEFT, Vector2.RIGHT, Vector2.UP, Vector2.DOWN]:
			draw_texture_rect(tex, Rect2(area.position + offset * 2.5, area.size), false, Color(4,3,1,.85))
	draw_texture_rect(tex, area, false, tint)


func _draw() -> void:
	_targets.clear()
	draw_rect(Rect2(Vector2.ZERO, size), Color("#faeacb"))
	for row in range(0, int(size.y), 24):
		for col in range(0, int(size.x), 24):
			draw_circle(Vector2(col + (int(row / 24.0) % 2) * 12, row), 1.2, Color("#eaceaa"))
	var factor := _scale()
	var side := Art.SIZE * factor
	var area := Rect2(_stage.get_center() + pan - Vector2.ONE * side * .5, Vector2.ONE * side)
	draw_texture_rect(Art.PARTS.room.texture, area, false)
	var scene := board.placed
	if _dragging and _pressed.begins_with("item/") and not _candidate.is_empty():
		scene = board.preview(selected, _candidate)
	for id in Layout.draw_order(scene):
		var alpha := .35 if id == selected and _dragging and _candidate.is_empty() else 1.0
		if selected == "rug" and id != "rug" and scene[id].on in ["floor", "cabinet"]:
			alpha = .52
		_draw_piece(id, _screen(scene[id].at), factor, Color(1,1,1,alpha), id == selected)
	if _dragging and _pressed.begins_with("item/") and _candidate.is_empty() and _stage.has_point(_point):
		_draw_piece(selected, _point + _grab, factor, Color(1,.62,.52,.78), false)
		draw_circle(_point, 12, Color("#983b32"))
		for sign in [-1,1]:
			draw_line(_point - Vector2(5,5*sign), _point + Vector2(5,5*sign), Color.WHITE, 2, true)
	_draw_header()
	_draw_tray()


func _draw_header() -> void:
	draw_rect(Rect2(0,0,size.x,66), CREAM)
	draw_rect(Rect2(0,64,size.x,2), Color("#e9cfaa"))
	_button("back", Rect2(6,7,52,52), BACK)
	_text(Rect2(60,4,size.x-120,34), tr("MEL_TITLE"), 23, INK, true)
	_text(Rect2(60,35,size.x-120,22), tr("MEL_TEMPORARY"), 13, Color("#80604e"))
	_button("undo", Rect2(size.x-58,7,52,52), UNDO, not board.history.is_empty())


func _hint() -> String:
	if _dragging and _pressed.begins_with("item/"):
		if _candidate.is_empty():
			return tr("MEL_NO_ROOM")
		return tr("MEL_DROP") % tr(LABELS[selected])
	if not _message.is_empty():
		return tr(_message)
	if selected.is_empty():
		return tr("MEL_HINT") if zoom == 1.0 else tr("MEL_PAN")
	if selected == "clock":
		return tr("MEL_LEFT")
	if selected in ["fixed_shelf", "framed_show_poster"]:
		return tr("MEL_RIGHT")
	if selected == "plant":
		return tr("MEL_PLANT_HELP")
	if selected == "rug":
		return tr("MEL_RUG_HELP")
	if selected in Layout.TOP_ITEMS:
		return tr("MEL_TOP")
	return tr("MEL_FLOOR")


func _draw_rug_control(y: float) -> void:
	var active := selected == "rug"
	var rect := Rect2(9, y + 2, 126, 50)
	_targets["item/rug"] = rect
	_panel(rect.grow(-4), HONEY if active else CREAM, 14)
	var tex: Texture2D = Art.PARTS.rug.texture
	var dims := tex.get_size() * (38.0 / tex.get_width())
	draw_texture_rect(tex, Rect2(Vector2(rect.position.x + 29, rect.get_center().y) - dims * .5, dims), false)
	_text(Rect2(rect.position.x + 49, y + 2, 54, 50), tr("MEL_RUG"), 14, INK, true)
	if active:
		var centre := rect.position + Vector2(110, 25)
		for sign in [-1,1]:
			var offset := Vector2(4, 4 * sign)
			draw_line(centre - offset, centre + offset, INK, 2, true)


func _draw_tray() -> void:
	var y := _stage.end.y
	draw_rect(Rect2(0,y,size.x,220), Color("#faeacb"))
	_button("minus", Rect2(6,y,52,52), MINUS, zoom > 1)
	_button("plus", Rect2(size.x-58,y,52,52), PLUS, zoom < 2.25)
	_text(Rect2(60,y,size.x-120,52), _hint(), 14, INK, true)
	y += 58
	_panel(Rect2(0,y,size.x,200), TEAL, 24)
	var items := board.stored()
	page = clampi(page, 0, maxi(0, ceili(items.size() / 4.0) - 1))
	var chosen := board.placed.has(selected)
	var action := "DECOR_STORE_ALL" if not chosen else "MEL_STORE"
	if not selected.is_empty() and not chosen:
		action = "SHELL_CANCEL"
	if board.placed.has("rug") and selected in ["", "rug"]:
		_draw_rug_control(y)
	else:
		var header := tr("SHELL_INVENTORY") if selected.is_empty() else tr(LABELS[selected])
		_text(Rect2(12,y+2,119,50), header, 17, CREAM, true)
	if not board.placed.is_empty() or not selected.is_empty():
		var rect := Rect2(size.x-133,y+2,124,50)
		_targets["store"] = rect
		_panel(rect.grow(-4), Color("#185654"), 14)
		draw_texture_rect(ARCHIVE, Rect2(rect.position + Vector2(10,15),Vector2(20,20)), false)
		_text(Rect2(rect.position + Vector2(32,0),Vector2(83,50)),tr(action),13,CREAM)
	if items.size() > 4:
		_button("page", Rect2(size.x*.5-24,y+2,50,50), NEXT, true, Color("#144c4d"))
		for i in ceili(items.size()/4.0):
			draw_circle(Vector2(size.x*.5-14 + i*13,y+52), 3, HONEY if page == i else Color("#77afaa"))
	if items.is_empty():
		_text(Rect2(20,y+58,size.x-40,88), tr("MEL_COMPLETE"), 16, CREAM)
	var width := (size.x-40)/4
	for i in mini(4, items.size()-page*4):
		var id := items[page*4+i]
		var rect := Rect2(8 + i*(width+8),y+60,width,88)
		_targets["item/"+id] = rect
		_panel(Rect2(rect.position + Vector2(0,3),rect.size), Color("#124443"), 13)
		_panel(rect, Color("#ffedc2") if id == selected else CREAM, 13,
				HONEY if id == selected else Color.TRANSPARENT)
		var tex: Texture2D = Art.PARTS[id].texture
		var dims := tex.get_size()
		dims *= minf((width-8)/dims.x, 56/dims.y)
		draw_texture_rect(tex, Rect2(rect.position + Vector2(width*.5,32)-dims*.5,dims),false)
		_text(Rect2(rect.position+Vector2(3,59),Vector2(width-6,25)),tr(LABELS[id]),13,INK)


func _pick(p: Vector2, cycle := false) -> String:
	var hits: Array[String] = []
	var nearby := ""
	var distance := INF
	var order := Layout.draw_order(board.placed)
	order.reverse()
	for id in order:
		var part: Dictionary = Art.PARTS[id]
		var tex: Texture2D = part.texture
		var local: Vector2 = _projected(p) - Layout.project(board.placed[id].at) + part.pivot
		var d := (local - tex.get_size()*.5).length() * _scale()
		if Rect2(Vector2.ZERO,tex.get_size()).has_point(local) and _hit_masks[id].get_bitv(Vector2i(local)):
			hits.append(id)
		if d < distance and d < 25 and id != "rug":
			distance = d
			nearby = id
	if hits.is_empty():
		return nearby
	if hits.has(selected):
		return hits[(hits.find(selected)+1) % hits.size()] if cycle else selected
	return hits[0]


func _input(event: InputEvent) -> void:
	if not is_visible_in_tree():
		return
	if event is InputEventScreenTouch:
		_pointer(event.index, event.position, event.pressed, false, event.canceled)
	elif event is InputEventScreenDrag:
		_pointer(event.index, event.position, true, true, false)
	elif event.device != InputEvent.DEVICE_ID_EMULATION and event is InputEventMouseButton:
		if event.button_index == MOUSE_BUTTON_LEFT:
			_pointer(-2,event.position,event.pressed,false,event.canceled)
		elif event.pressed and _stage.has_point(event.position) and _finger == -1:
			if event.button_index in [MOUSE_BUTTON_WHEEL_UP, MOUSE_BUTTON_WHEEL_DOWN]:
				_zoom(zoom + (.25 if event.button_index == MOUSE_BUTTON_WHEEL_UP else -.25),event.position)
	elif event.device != InputEvent.DEVICE_ID_EMULATION and event is InputEventMouseMotion:
		_pointer(-2,event.position,true,true,false)
	elif event.is_action_pressed("ui_cancel"):
		if selected.is_empty() and _finger == -1:
			_act("back")
		else:
			_finish("")
		get_viewport().set_input_as_handled()
		return
	else:
		return
	get_viewport().set_input_as_handled()


func _pointer(index: int, p: Vector2, down: bool, motion: bool, canceled: bool) -> void:
	if canceled:
		cancel()
		return
	if down and not motion:
		if _finger != -1:
			cancel()
			return
		_finger = index
		_start = p
		_point = p
		_message = ""
		_grab = Vector2.ZERO
		for key: String in _targets:
			if _targets[key].has_point(p):
				_pressed = key
				return
		if _stage.has_point(p):
			var hit := _pick(p)
			if not selected.is_empty() and hit != selected:
				_pressed = "place"
			elif hit.is_empty():
				_pressed = "pan"
			else:
				_pressed = "item/"+hit
				_grab = _screen(board.contact(hit)) - p
		return
	if index != _finger:
		return
	if _start.distance_to(p) > 6 and not _dragging:
		_dragging = true
		if _pressed.begins_with("item/"):
			selected = _pressed.trim_prefix("item/")
			GameAudio.play_cue("pickup")
	if _dragging:
		if _pressed in ["pan", "place"]:
			pan += p - _point
			_limit_pan()
		elif _pressed.begins_with("item/"):
			_candidate = _target(p)
		queue_redraw()
	_point = p
	if down:
		return
	var action := _pressed
	var moved := _dragging
	_reset_pointer()
	if action.begins_with("item/"):
		var id := action.trim_prefix("item/")
		if moved:
			_place(id,p)
		elif id == selected and board.placed.has(id) and _stage.has_point(_start):
			if id == "rug":
				_grab = Vector2.ZERO
				_place(id, p)
				return
			var next := _pick(_start, true)
			_finish("" if next == selected else next)
		else:
			_finish("" if id == selected else id)
	elif action == "place" and not moved:
		_place(selected,p)
	elif not moved and _targets.has(action) and _targets[action].has_point(p):
		_act(action)


func _target(p: Vector2) -> Dictionary:
	if not _stage.has_point(p):
		return {}
	return board.target(selected, _projected(p+_grab), 30.0 / _scale())


func _place(id: String, p: Vector2) -> void:
	var result := _target(p)
	if result.is_empty():
		_message = "MEL_NO_ROOM" if _stage.has_point(p) else ""
		GameAudio.play_cue("invalid")
	else:
		board.apply(id,result)
		selected = ""
		GameAudio.play_cue("place")
	queue_redraw()


func _finish(id: String) -> void:
	cancel()
	selected = id
	GameAudio.play_cue("select")


func _act(action: String) -> void:
	match action:
		"back":
			_finish("")
			exit_requested.emit()
			return
		"undo":
			var rug_was_placed := board.placed.has("rug")
			board.undo()
			if rug_was_placed and not board.placed.has("rug"):
				_show_stored_rug()
			_finish("")
		"store":
			if selected.is_empty() or board.placed.has(selected):
				board.store(selected)
				page = 0
				if selected == "rug":
					_show_stored_rug()
			_finish("")
		"page":
			page = (page + 1) % ceili(board.stored().size() / 4.0)
			_finish("")
		"plus": _zoom(zoom+.25, _stage.get_center())
		"minus": _zoom(zoom-.25, _stage.get_center())


func _show_stored_rug() -> void:
	page = floori(board.stored().find("rug") / 4.0)
