extends Control

## Shared sizes are in the 360-wide portrait canvas. At 320 px a 50-unit
## target still occupies at least 44 CSS pixels.
const INK := Color("#593c38")
const PAPER := Color("#fff5d9")
const GOLD := Color("#edb85b")
const TEAL := Color("#23656e")
const HEIGHT := 158.0
const PAD := 12.0
const TARGET := 50.0
const STATES := [&"normal", &"hover", &"pressed", &"hover_pressed", &"disabled"]


func _ready() -> void:
	var navigation: Button = $ToNeighborhood
	var inventory: Button = $InventoryButton
	var room_view: Button = $RoomViewButton
	for control in [navigation, inventory, room_view]:
		control.vertical_icon_alignment = VERTICAL_ALIGNMENT_TOP
		control.icon_alignment = HORIZONTAL_ALIGNMENT_CENTER
		control.texture_filter = TEXTURE_FILTER_LINEAR
		control.expand_icon = true
		control.add_theme_constant_override("icon_max_width", 55 if control == inventory else 44)
		control.add_theme_constant_override("v_separation", 1)
	var clear := StyleBoxEmpty.new()
	var hover := box(Color("#be7e3826"), 22, Color.TRANSPARENT, 0)
	for style in [clear, hover]:
		style.set_content_margin(SIDE_TOP, 10)
		style.set_content_margin(SIDE_BOTTOM, 6)
	for control in [navigation, room_view]:
		button(control, clear, hover)
	var decorate := box(TEAL, 29, Color("#ffd57b"), 3)
	var held := box(Color("#184e56"), 29, GOLD, 3)
	for style in [decorate, held]:
		style.set_content_margin(SIDE_TOP, 9)
		style.set_content_margin(SIDE_BOTTOM, 7)
	button(inventory, decorate, held, true, 17)
	for control in [navigation, inventory, room_view]:
		control.add_theme_color_override("icon_focus_color", Color.WHITE)
		for state in STATES:
			control.add_theme_color_override("icon_%s_color" % state, Color.WHITE)



static func box(fill: Color, radius: int, edge := INK, stroke := 2, lift := 0) -> StyleBoxFlat:
	var style := StyleBoxFlat.new()
	style.bg_color = fill
	style.set_corner_radius_all(radius)
	style.border_color = edge
	style.set_border_width_all(stroke)
	style.set_content_margin_all(0)
	if lift:
		style.shadow_size = 1
		style.shadow_offset = Vector2(0, lift)
		style.shadow_color = Color("#804931")
	return style


static func button(control: Button, normal: StyleBox, pressed: StyleBox,
		primary := false, font_size := 15) -> void:
	control.add_theme_font_size_override("font_size", font_size)
	control.add_theme_constant_override("h_separation", 4)
	control.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	var color := PAPER if primary else INK
	for state: StringName in STATES:
		var down := state == &"pressed" or state == &"hover_pressed"
		control.add_theme_stylebox_override(state, pressed if down else normal)
		var tint := Color(color, 0.5) if state == &"disabled" else color
		var suffix := "_color" if state == &"normal" else "_%s_color" % state
		control.add_theme_color_override("font" + suffix, tint)
		control.add_theme_color_override("icon_%s_color" % state, tint)
	control.add_theme_color_override("font_focus_color", color)
	control.add_theme_color_override("icon_focus_color", color)
	var focus := box(Color.TRANSPARENT, 16, Color("#d4832c"), 2)
	focus.set_expand_margin_all(-2)
	control.add_theme_stylebox_override("focus", focus)


static func action(control: Button, primary := false, radius := 16) -> void:
	var fill := TEAL if primary else PAPER
	var normal := box(fill, radius, INK, 2, 2)
	var pressed := box(fill.darkened(0.12), radius)
	for style in [normal, pressed]:
		style.set_content_margin(SIDE_LEFT, 10)
		style.set_content_margin(SIDE_RIGHT, 10)
	button(control, normal, pressed, primary)
	control.add_theme_constant_override("icon_max_width", 20)


static func tab(control: Button, active: bool) -> void:
	var selected := box(Color("#f5d195"), 15, Color("#b67540"), 1)
	button(control, selected if active else StyleBoxEmpty.new(), selected)


static func tray_rect(viewport: Vector2) -> Rect2:
	var width := minf(viewport.x, 448.0)
	return Rect2(floorf((viewport.x - width) / 2.0), viewport.y - HEIGHT, width, HEIGHT)


static func tray_style() -> StyleBoxFlat:
	var style := box(PAPER, 24)
	style.corner_radius_bottom_left = 0
	style.corner_radius_bottom_right = 0
	style.border_width_bottom = 0
	return style
