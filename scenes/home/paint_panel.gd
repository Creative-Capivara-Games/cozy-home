class_name PaintPanel
extends PanelContainer

## Changes stay local until Apply. Moving between targets discards the preview.
signal preview_changed(target: StringName, color: Color)
signal confirmed(target: StringName, color_id: StringName)
signal dismissed

const CHECK_ICON := preload("res://assets/ui/icons/check.svg")

var _snapshot: Dictionary
var _target: StringName
var _picked: StringName
var _tabs: Dictionary[StringName, Button] = {}
var _swatches: Array[Button] = []


func _ready() -> void:
	hide()
	var stack := VBoxContainer.new()
	add_child(stack)
	var choices := HBoxContainer.new()
	stack.add_child(choices)
	var tabs := VBoxContainer.new()
	choices.add_child(tabs)
	for id: StringName in [&"wall", &"sofa"]:
		var tab := _action(tabs, "PAINT_WALL" if id == &"wall" else "ITEM_SOFA", _select.bind(id))
		tab.toggle_mode = true
		tab.custom_minimum_size.x = 81
		_tabs[id] = tab
	var grid := GridContainer.new()
	grid.columns = 4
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
		chip.set_corner_radius_all(14)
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
	var actions := HBoxContainer.new()
	stack.add_child(actions)
	_action(actions, "PAINT_RESTORE", _restore)
	_action(actions, "PAINT_CANCEL", dismissed.emit)
	_action(actions, "PAINT_APPLY", _confirm).theme_type_variation = &"PrimaryButton"


func _action(parent: Container, key: String, callback: Callable) -> Button:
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
