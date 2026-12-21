class_name PaintPanel
extends PanelContainer

## Changes stay local until Apply. Moving between targets discards the preview.
signal preview_changed(target: StringName, color: Color)
signal confirmed(target: StringName, color_id: StringName)
signal dismissed

const HomeSkin := preload("res://scenes/home/home_skin.gd")
const CHECK_ICON := preload("res://assets/ui/icons/check.svg")

var _actions := Control.new()
var _restore_button: Button
var _cancel_button: Button
var _snapshot: Dictionary
var _target: StringName
var _picked: StringName
var _tabs: Dictionary[StringName, Button] = {}
var _swatches: Array[Button] = []


func _ready() -> void:
	hide()
	var paper := HomeSkin.tray_style()
	paper.set_content_margin(SIDE_LEFT, HomeSkin.PAD)
	paper.set_content_margin(SIDE_RIGHT, HomeSkin.PAD)
	add_theme_stylebox_override("panel", paper)
	var stack := VBoxContainer.new()
	stack.add_theme_constant_override("separation", 0)
	add_child(stack)
	_actions.custom_minimum_size.y = 56
	_actions.mouse_filter = Control.MOUSE_FILTER_IGNORE
	stack.add_child(_actions)
	var choices := HBoxContainer.new()
	choices.add_theme_constant_override("separation", 10)
	stack.add_child(choices)
	var tabs := VBoxContainer.new()
	tabs.add_theme_constant_override("separation", 0)
	choices.add_child(tabs)
	for id: StringName in [&"wall", &"sofa"]:
		var tab := _action(tabs, "PAINT_WALL" if id == &"wall" else "ITEM_SOFA", _select.bind(id))
		tab.toggle_mode = true
		tab.custom_minimum_size.x = 90
		_tabs[id] = tab
	var grid := GridContainer.new()
	grid.columns = 4
	grid.add_theme_constant_override("v_separation", 0)
	grid.add_theme_constant_override("h_separation", 0)
	grid.size_flags_horizontal = SIZE_EXPAND_FILL
	choices.add_child(grid)
	for i in PaintPalette.IDS.size():
		var id := PaintPalette.IDS[i]
		var button := _action(grid, "", _preview.bind(id))
		button.accessibility_name = tr("PAINT_" + String(id).to_upper())
		button.tooltip_text = button.accessibility_name
		button.toggle_mode = true
		button.icon_alignment = HORIZONTAL_ALIGNMENT_CENTER
		var chip := StyleBoxFlat.new()
		chip.bg_color = PaintPalette.COLORS[i]
		chip.set_corner_radius_all(20)
		chip.set_expand_margin_all(-5)
		chip.set_border_width_all(1)
		chip.border_color = Color("#64483855")
		for state in [&"normal", &"hover"]:
			button.add_theme_stylebox_override(state, chip)
		var chosen := chip.duplicate() as StyleBoxFlat
		chosen.set_border_width_all(3)
		chosen.border_color = Color("#402f34")
		for state in [&"pressed", &"hover_pressed"]:
			button.add_theme_stylebox_override(state, chosen)
		_swatches.append(button)
	var furniture := _action(_actions, "HOME_FURNITURE", dismissed.emit)
	HomeSkin.tab(furniture, false)
	furniture.size = Vector2(86, 50)
	furniture.position = Vector2(0, 5)
	var colors := _action(_actions, "HOME_COLORS", _restore_current)
	HomeSkin.tab(colors, true)
	colors.size = Vector2(78, 50)
	colors.position = Vector2(90, 5)
	_restore_button = _action(_actions, "PAINT_RESTORE", _restore)
	_cancel_button = _action(_actions, "PAINT_CANCEL", dismissed.emit)
	for control in [_restore_button, _cancel_button]:
		HomeSkin.action(control, false, 25)
		control.size = Vector2(112, 50)
	var apply := _action(_actions, "PAINT_APPLY", _confirm)
	HomeSkin.action(apply, true)
	apply.icon = CHECK_ICON
	apply.size = Vector2(104, 50)
	apply.set_anchors_preset(Control.PRESET_TOP_RIGHT)
	apply.position = Vector2(_actions.size.x - 104, 5)


func layout_for(viewport: Vector2) -> void:
	var tray := HomeSkin.tray_rect(viewport)
	size = tray.size
	position = tray.position
	_cancel_button.position = Vector2(0, HomeSkin.PAD - position.y)
	_restore_button.position = Vector2(size.x - 2 * HomeSkin.PAD - 112, HomeSkin.PAD - position.y)


func _restore_current() -> void:
	_select(_target)


func _action(parent: Control, key: String, callback: Callable) -> Button:
	var button := Button.new()
	button.text = key
	button.custom_minimum_size = Vector2(50, 50)
	button.add_theme_font_size_override("font_size", 14)
	button.size_flags_horizontal = SIZE_EXPAND_FILL
	button.mouse_default_cursor_shape = CURSOR_POINTING_HAND
	button.pressed.connect(callback)
	parent.add_child(button)
	return button


func present(snapshot: Dictionary, target: StringName) -> void:
	_snapshot = snapshot
	show()
	_select(target)
	_tabs[target].grab_focus()


func _select(target: StringName) -> void:
	_target = target
	for id in _tabs:
		HomeSkin.tab(_tabs[id], id == target)
		_tabs[id].set_pressed_no_signal(id == target)
	_preview(PaintPalette.id_for(_snapshot, target))


func _restore() -> void:
	_preview(PaintPalette.DEFAULTS[_target])


func _preview(id: StringName) -> void:
	_picked = id
	for i in _swatches.size():
		var active := PaintPalette.IDS[i] == id
		_swatches[i].set_pressed_no_signal(active)
		_swatches[i].icon = CHECK_ICON if active else null
	preview_changed.emit(_target, PaintPalette.COLORS[PaintPalette.IDS.find(id)])


func _confirm() -> void:
	confirmed.emit(_target, _picked)
