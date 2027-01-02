class_name MelRoom
extends Control

signal session_lost

const Art = preload("res://scenes/mel/mel_art.gd")
const Layout = preload("res://scenes/mel/mel_layout.gd")
const CHECK = preload("res://assets/ui/icons/check.svg")
const SURFACES := {"left": "MEL_WALL_LEFT", "back": "MEL_WALL_RIGHT", "floor": "MEL_FLOOR_TAB"}
const REGIONS := {
	"sofa": "PAINT_REGION_SOFA", "cabinet": "MEL_CABINET_BODY",
	"floor_lamp": "PAINT_REGION_FLOOR_LAMP", "fixed_shelf": "PAINT_REGION_FIXED_SHELF",
	"plant": "PAINT_REGION_PLANT",
}
const PAGE_SIZE := 4
const WALL_TONES = Layout.WALL_TONES
const WOOD_TONES = Layout.WOOD_TONES
const TONE_LABELS := {
	"cream": "PAINT_CREAM", "coral": "PAINT_CORAL",
	"original": "PAINT_RESTORE", "peach": "PAINT_PEACH", "sage": "PAINT_SAGE",
	"lagoon": "PAINT_LAGOON", "sky": "PAINT_SKY", "lilac": "PAINT_LILAC",
	"maple": "MEL_MAPLE", "honey": "PAINT_HONEY", "cherry": "MEL_CHERRY",
	"walnut": "MEL_WALNUT", "ash": "MEL_ASH",
}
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
	"framed_show_poster":"ITEM_FRAMED_SHOW_POSTER", "clock":"MEL_CLOCK", "sofa":"ITEM_SOFA",
	"books":"MEL_BOOKS", "floor_lamp":"MEL_LAMP", "rug":"MEL_RUG",
	"fixed_shelf":"ITEM_FIXED_SHELF", "vintage_figure":"ITEM_VINTAGE_FIGURE",
}

@onready var _village: Button = %ToNeighborhood
@onready var _settings: Button = %SettingsButton

var _session: GameSession
var _saving := false
var _overview := false
var _notice := ""
var board := Layout.new()
var selected := ""
var page := 0
var _in_room := false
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
var _painting := false
var _surface := "left"
var _draft: Dictionary = {}
var _web_canvas: JavaScriptObject
var _web_cancel: JavaScriptObject


func present(session: GameSession) -> bool:
	_session = session
	_reset_editor()
	var snapshot := _session.snapshot()
	return snapshot.has("mel") and board.restore(snapshot.mel, snapshot.owned_item_ids)


func _reset_editor() -> void:
	_painting = false
	_draft.clear()
	_in_room = false
	page = 0
	selected = ""
	_notice = ""
	_set_overview(false)


func reveal_reward(item_id: StringName) -> void:
	if item_id in board.owned:
		_show_item(item_id)
		selected = item_id
		queue_redraw()


func is_saving() -> bool:
	return _saving


func cancel_interaction() -> void:
	cancel()


func _set_overview(active: bool) -> void:
	_overview = active
	_resize()


func _save(previous_history: Array[Dictionary]) -> void:
	_saving = true
	_village.disabled = true
	_settings.disabled = true
	var result := await _session.save_mel(board.encode())
	_saving = false
	_village.disabled = false
	_settings.disabled = false
	if result != OK:
		var snapshot := _session.snapshot()
		_reset_editor()
		if not snapshot.has("mel") or not board.restore(snapshot.mel, snapshot.owned_item_ids):
			session_lost.emit()
			return
		if result != ERR_BUSY:
			board.history = previous_history
		_notice = "SHELL_SAVE_CHANGED" if result == ERR_BUSY else "MEL_SAVE_FAILED"
	queue_redraw()


func _ready() -> void:
	texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR
	# Read each sprite once. Transparent margins must let taps reach lower layers.
	for id: String in Art.PARTS:
		if id == "room":
			continue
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
	_stage = Rect2(0, 66, size.x, maxf(1, size.y - (130 if _overview else 286)))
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
	_draw_texture(part, area, tint)


func _draw_texture(part: Dictionary, area: Rect2, tint := Color.WHITE) -> void:
	draw_texture_rect(part.texture, area, false, tint)
	var finishes := _draft if _painting else board.finishes
	if part.has("finish") and finishes.has(part.target):
		draw_texture_rect(part.finish, area, false, tint * _tone(finishes[part.target]))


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
	var finishes := _draft if _painting else board.finishes
	for surface: String in SURFACES:
		if finishes.has(surface):
			draw_texture_rect(Art.FINISHES[surface], area, false, _tone(finishes[surface]))
	var scene := board.placed
	if _dragging and _pressed.begins_with("item/") and not _candidate.is_empty():
		scene = board.preview(selected, _candidate)
	for id in Layout.draw_order(scene):
		var alpha := .35 if id == selected and _dragging and _candidate.is_empty() else 1.0
		if selected == "rug" and id != "rug" and scene[id].on in ["floor", "cabinet"]:
			alpha = .52
		var key := Layout.view(id, scene[id].get("turn", 0))
		_draw_piece(key, _screen(scene[id].at), factor, Color(1,1,1,alpha), id == selected)
	if _dragging and _pressed.begins_with("item/") and _candidate.is_empty() and _stage.has_point(_point):
		var key := board.inventory_view(selected)
		if board.placed.has(selected):
			key = Layout.view(selected, board.placed[selected].get("turn", 0))
		_draw_piece(key, _point + _grab, factor, Color(1,.62,.52,.78), false)
		draw_circle(_point, 12, Color("#983b32"))
		for sign in [-1,1]:
			draw_line(_point - Vector2(5,5*sign), _point + Vector2(5,5*sign), Color.WHITE, 2, true)
	_draw_header()
	if _overview:
		var y := _stage.end.y
		_button("minus", Rect2(6,y,52,52), MINUS, zoom > 1)
		_label_button("edit", Rect2(66,y,size.x-132,52), tr("HOME_DECORATE"), TEAL, CREAM)
		_button("plus", Rect2(size.x-58,y,52,52), PLUS, zoom < 2.25)
	elif _painting:
		_draw_paint()
	else:
		_draw_tray()


func _draw_header() -> void:
	draw_rect(Rect2(0,0,size.x,66), CREAM)
	draw_rect(Rect2(0,64,size.x,2), Color("#e9cfaa"))
	var middle := Rect2(98,7,size.x-220,52)
	if _painting or _overview:
		var title := "MEL_TITLE" if _overview else ("MEL_COLORS" if selected.is_empty() else "PAINT_OPEN")
		_text(middle, tr(title), 18, INK, true)
	else:
		_label_button("overview", middle, tr("DECOR_ROOM_VIEW"), TEAL, CREAM)
	_button("undo", Rect2(size.x-118,7,52,52), UNDO,
			not _painting and not _overview and not board.history.is_empty())
	if not _notice.is_empty():
		var area := Rect2(10,70,size.x-20,38)
		_panel(area, CREAM, 15, Color("#983b32"))
		_text(area.grow(-3), tr(_notice), 14, Color("#983b32"), true)


func _hint() -> String:
	if _dragging and _pressed.begins_with("item/"):
		if _candidate.is_empty():
			return tr("MEL_NO_ROOM")
		return tr("MEL_DROP") % tr(LABELS[selected])
	if not _message.is_empty():
		return tr(_message)
	if selected.is_empty():
		if zoom > 1.0:
			return tr("MEL_PAN")
		if (_in_room and not board.placed.is_empty()) or board.placed.size() == board.owned.size():
			return tr("MEL_EDIT_HINT")
		return tr("MEL_HINT")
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


func _draw_action(rect: Rect2) -> void:
	if _dragging or not selected.is_empty():
		_text(rect, _hint(), 14, INK if _message.is_empty() else Color("#983b32"), true)
		return
	_targets["paint"] = rect
	_panel(rect.grow(-1), CREAM, 18, Color("#e5c395"))
	for i in 3:
		draw_circle(rect.get_center() + Vector2(-71 + 9*i, -9), 6, _tone(WALL_TONES[i]), true, -1, true)
	_text(Rect2(rect.position + Vector2(26,4), Vector2(rect.size.x-26,23)),
			tr("MEL_COLORS"), 16, TEAL, true)
	_text(Rect2(rect.position + Vector2(6,25), Vector2(rect.size.x-12,22)), _hint(), 13, INK)


func _tone(id: String) -> Color:
	if WOOD_TONES.has(id):
		return WOOD_TONES[id]
	return PaintPalette.COLORS[PaintPalette.IDS.find(id)]


func _draw_paint() -> void:
	var y := _stage.end.y
	draw_rect(Rect2(0,y,size.x,220), Color("#faeacb"))
	var chosen: String = _draft.get(_surface, "original")
	var cancel_rect := Rect2(8,y,104,52)
	var apply_rect := Rect2(size.x-112,y,104,52)
	_targets["cancel"] = cancel_rect
	_targets["apply"] = apply_rect
	_panel(cancel_rect.grow(-4), CREAM, 15)
	_panel(apply_rect.grow(-4), TEAL, 15)
	_text(cancel_rect, tr("PAINT_CANCEL"), 15, INK, true)
	_text(apply_rect, tr("PAINT_APPLY"), 15, CREAM, true)
	_text(Rect2(112,y,size.x-224,52), tr(TONE_LABELS[chosen]), 17, INK, true)
	y += 58
	_panel(Rect2(0,y,size.x,200), TEAL, 24)
	if not selected.is_empty():
		_draw_item_palette(y, chosen)
		return
	var tab_width := (size.x-16)/3
	var index := 0
	for surface: String in SURFACES:
		var rect := Rect2(8+index*tab_width,y+9,tab_width,54)
		_targets["tab/"+surface] = rect
		var active := surface == _surface
		_panel(rect.grow(-3), HONEY if active else Color("#185654"), 14)
		_text(rect.grow(-6), tr(SURFACES[surface]), 14, INK if active else CREAM, true)
		index += 1
	var tones := ["original"] + (WOOD_TONES.keys() if _surface == "floor" else WALL_TONES)
	var width := (size.x-16)/tones.size()
	for i in tones.size():
		var id: String = tones[i]
		var rect := Rect2(8+i*width,y+72,width,70)
		var centre := rect.get_center()
		_targets["tone/"+id] = rect
		draw_circle(centre, 26, HONEY if chosen == id else CREAM, true, -1, true)
		draw_circle(centre, 23, TEAL, true, -1, true)
		draw_circle(centre, 21, CREAM if i == 0 else _tone(id), true, -1, true)
		if i == 0:
			draw_texture_rect(UNDO, Rect2(centre-Vector2(11,11),Vector2(22,22)), false, INK)
		if chosen == id:
			draw_circle(centre+Vector2(13,15), 10, INK, true, -1, true)
			draw_texture_rect(CHECK, Rect2(centre+Vector2(5,7),Vector2(16,16)), false)


func _label_button(action: String, rect: Rect2, label: String, fill: Color, ink: Color) -> void:
	_targets[action] = rect
	_panel(rect.grow(-3), fill, 13)
	_text(rect.grow(-6), label, 14, ink, true)


func _draw_item_palette(y: float, chosen: String) -> void:
	var label := tr("PAINT_SELECTION") % [tr(LABELS[selected]), tr(REGIONS[selected])]
	_text(Rect2(12,y,size.x-130,52), label, 16, CREAM, true)
	_label_button("tone/original", Rect2(size.x-114,y+1,106,50), tr("PAINT_RESTORE"),
			HONEY if chosen == "original" else CREAM, INK)
	var width := (size.x-16)/4.0
	for i in PaintPalette.IDS.size():
		var id := String(PaintPalette.IDS[i])
		var rect := Rect2(8+(i%4)*width, y+52+floori(i/4.0)*51, width, 51)
		_targets["tone/"+id] = rect
		_panel(rect.grow(-4), _tone(id), 15, CREAM if id == chosen else Color.TRANSPARENT)
		if id == chosen:
			draw_circle(rect.get_center(), 12, INK, true, -1, true)
			draw_texture_rect(CHECK, Rect2(rect.get_center()-Vector2(10,10),Vector2(20,20)), false)


func _thumbnail(id: String, area: Rect2) -> void:
	var key := board.inventory_view(id)
	if board.placed.has(id):
		key = Layout.view(id, board.placed[id].get("turn", 0))
	var part: Dictionary = Art.PARTS[key]
	var tex: Texture2D = part.texture
	var dim := tex.get_size()
	dim *= minf(area.size.x/dim.x, area.size.y/dim.y)
	_draw_texture(part, Rect2(area.get_center()-dim*.5,dim))


func _draw_selection(y: float) -> void:
	var placed := board.placed.has(selected)
	_thumbnail(selected, Rect2(15,y+9,68,62))
	_text(Rect2(86,y+11,size.x-190,55), tr(LABELS[selected]), 19, CREAM, true)
	_label_button("close", Rect2(size.x-101,y+13,92,54), tr("HOME_BACK"), Color("#185654"), CREAM)
	var actions := {}
	if placed:
		actions["store"] = "MEL_STORE"
	if selected in Layout.ROTATABLE:
		actions["rotate"] = "MEL_ROTATE"
	if placed and selected in REGIONS:
		actions["customize"] = "PAINT_OPEN"
	if actions.is_empty():
		_text(Rect2(12,y+82,size.x-24,54), tr("MEL_PLACE_HINT"), 14, CREAM)
		return
	var width := (size.x-16)/actions.size()
	var i := 0
	for action: String in actions:
		var rect := Rect2(8+i*width,y+81,width,64)
		_label_button(action, rect, tr(actions[action]), HONEY if action == "customize" else CREAM, INK)
		i += 1


func _items() -> Array[String]:
	if not _in_room:
		return board.stored()
	var items: Array[String] = []
	for id: String in Layout.ORDER:
		if board.placed.has(id):
			items.append(id)
	return items


func _show_item(id: String) -> void:
	_in_room = board.placed.has(id)
	page = maxi(0, floori(_items().find(id) / float(PAGE_SIZE)))


func _draw_tray() -> void:
	var y := _stage.end.y
	draw_rect(Rect2(0,y,size.x,220), Color("#faeacb"))
	_button("minus", Rect2(6,y,52,52), MINUS, zoom > 1)
	_button("plus", Rect2(size.x-58,y,52,52), PLUS, zoom < 2.25)
	_draw_action(Rect2(60,y,size.x-120,52))
	y += 58
	_panel(Rect2(0,y,size.x,200), TEAL, 24)
	if not selected.is_empty():
		_draw_selection(y)
		return
	var count := board.placed.size()
	var tab_width := (size.x-16)/3
	var dark := Color("#185654")
	_label_button("stored", Rect2(8,y+4,tab_width,52),
			tr("MEL_STORED_COUNT") % (board.owned.size()-count),
			dark if _in_room else HONEY, CREAM if _in_room else INK)
	_label_button("placed", Rect2(8+tab_width,y+4,tab_width,52), tr("MEL_PLACED_COUNT") % count,
			HONEY if _in_room else dark, INK if _in_room else CREAM)
	if count > 0:
		var store := Rect2(8+2*tab_width,y+4,tab_width,52)
		_targets["store"] = store
		draw_texture_rect(ARCHIVE, Rect2(store.position+Vector2(5,17),Vector2(18,18)), false)
		_text(Rect2(store.position+Vector2(25,0),Vector2(tab_width-25,52)),tr("DECOR_STORE_ALL"),13,CREAM)
	var items := _items()
	if items.is_empty():
		_text(Rect2(12,y+58,size.x-24,88), tr("MEL_EMPTY_ROOM" if _in_room else "MEL_COMPLETE"), 15, CREAM)
		return
	var pages := ceili(items.size()/float(PAGE_SIZE))
	page = clampi(page, 0, pages-1)
	var width := (size.x-40-(52 if pages > 1 else 0))/PAGE_SIZE
	if pages > 1:
		_button("page", Rect2(size.x-57,y+69,52,54), NEXT, true, dark)
		for i in pages:
			draw_circle(Vector2(size.x-31+(i-(pages-1)*.5)*12,y+135), 3, HONEY if page == i else CREAM)
	for i in mini(PAGE_SIZE, items.size()-page*PAGE_SIZE):
		var id := items[page*PAGE_SIZE+i]
		var rect := Rect2(8+i*(width+8),y+60,width,88)
		_targets["item/"+id] = rect
		_panel(Rect2(rect.position+Vector2(0,3),rect.size), Color("#124443"), 13)
		_panel(rect, CREAM, 13)
		_thumbnail(id, Rect2(rect.position+Vector2(4,4), Vector2(width-8,56)))
		_text(Rect2(rect.position+Vector2(3,59),Vector2(width-6,25)),tr(LABELS[id]),13,INK)


func _pick(p: Vector2, cycle := false) -> String:
	var hits: Array[String] = []
	var nearby := ""
	var distance := INF
	var order := Layout.draw_order(board.placed)
	order.reverse()
	for id in order:
		var key := Layout.view(id, board.placed[id].get("turn", 0))
		var part: Dictionary = Art.PARTS[key]
		var tex: Texture2D = part.texture
		var local: Vector2 = _projected(p) - Layout.project(board.placed[id].at) + part.pivot
		var d := (local - tex.get_size()*.5).length() * _scale()
		if Rect2(Vector2.ZERO,tex.get_size()).has_point(local) and _hit_masks[key].get_bitv(Vector2i(local)):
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
	if not is_visible_in_tree() or _session == null or _saving:
		return
	# Let native buttons receive motion and release even when the pointer leaves them.
	if _finger == -1:
		if event is InputEventMouseMotion or event is InputEventScreenDrag:
			return
		if event is InputEventScreenTouch or event is InputEventMouseButton:
			if not event.pressed or _village.get_rect().has_point(event.position) or _settings.get_rect().has_point(event.position):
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
		if _painting:
			_act("cancel")
		elif _overview:
			_set_overview(false)
		else:
			_finish("")
		get_viewport().set_input_as_handled()
		return
	else:
		return
	get_viewport().set_input_as_handled()


func _pointer(index: int, p: Vector2, down: bool, motion: bool, canceled: bool) -> void:
	if down or canceled or index != _finger:
		_track(index, p, down, motion, canceled)
		return
	# A release may commit a placement, finish, turn, return or undo.
	var before := board.encode()
	var history: Array[Dictionary] = board.history.duplicate()
	_track(index, p, down, motion, canceled)
	if before != board.encode():
		_save(history)


func _track(index: int, p: Vector2, down: bool, motion: bool, canceled: bool) -> void:
	if canceled:
		cancel()
		return
	if down and not motion:
		if _finger != -1:
			cancel()
			return
		_finger = index
		_notice = ""
		queue_redraw()
		_start = p
		_point = p
		_message = ""
		_grab = Vector2.ZERO
		for key: String in _targets:
			if _targets[key].has_point(p):
				_pressed = key
				return
		if _stage.has_point(p):
			if _painting or _overview:
				_pressed = "pan"
				return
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
	if _painting:
		if action.begins_with("tab/"):
			_surface = action.trim_prefix("tab/")
		elif action.begins_with("tone/"):
			var tone := action.trim_prefix("tone/")
			if tone == "original":
				_draft.erase(_surface)
			else:
				_draft[_surface] = tone
		elif action in ["apply", "cancel"]:
			if action == "apply":
				board.paint(_draft)
			_painting = false
			_draft.clear()
			if action == "apply":
				selected = ""
		_finish(selected)
		return
	match action:
		"paint", "customize":
			_surface = selected if action == "customize" else "left"
			_draft = board.finishes.duplicate()
			_painting = true
			_finish(selected)
		"rotate":
			if board.rotate_item(selected):
				GameAudio.play_cue("place")
			else:
				_message = "MEL_ROTATE_BLOCKED"
				GameAudio.play_cue("invalid")
			queue_redraw()
		"close":
			_finish("")
		"overview", "edit":
			_finish("")
			_set_overview(action == "overview")
		"undo":
			var previous := board.placed
			board.undo()
			for id: String in Layout.ORDER:
				if previous.has(id) != board.placed.has(id):
					_show_item(id)
					break
			_finish("")
		"store":
			board.store(selected)
			if selected.is_empty():
				_in_room = false
				page = 0
			else:
				_show_item(selected)
			_finish("")
		"stored", "placed":
			_in_room = action == "placed"
			page = 0
			_finish("")
		"page":
			page = (page + 1) % ceili(_items().size() / float(PAGE_SIZE))
			_finish("")
		"plus": _zoom(zoom+.25, _stage.get_center())
		"minus": _zoom(zoom-.25, _stage.get_center())
