class_name PaintPanel
extends PanelContainer

## The selected target stays fixed. Only Apply sends a change to the session.
signal preview_changed(target: StringName, color: Color)
signal confirmed(target: StringName, color_id: StringName)
signal dismissed

const HomeSkin := preload("res://scenes/home/home_skin.gd")
const CHECK_ICON := preload("res://assets/ui/icons/check.svg")
const RESTORE_ICON := preload("res://assets/ui/icons/rotate-ccw.svg")
const BOTTOM_PAD := 15.0

var _target: StringName
var _picked: StringName
var _title := Label.new()
var _region := Label.new()
var _legend := Label.new()
var _apply_button: Button
var _restore_button: Button
var _swatches: Array[Button] = []


func _ready() -> void:
	hide()
	var paper := HomeSkin.tray_style()
	paper.set_content_margin(SIDE_LEFT, HomeSkin.PAD)
	paper.set_content_margin(SIDE_RIGHT, HomeSkin.PAD)
	paper.set_content_margin(SIDE_BOTTOM, BOTTOM_PAD)
	add_theme_stylebox_override("panel", paper)
	var stack := VBoxContainer.new()
	stack.add_theme_constant_override("separation", 0)
	add_child(stack)
	var header := _row(stack)
	_label(header, _title, "PaintTitle", HomeSkin.INK, 18)
	_label(header, _region, "PaintRegion", Color("#895938"), 14)
	_region.size_flags_horizontal = SIZE_EXPAND_FILL
	var close := _action(header, "HOME_CLOSE_MARK", dismissed.emit)
	HomeSkin.button(close, StyleBoxEmpty.new(), HomeSkin.box(Color("#f5d195"), 24), false, 22)
	close.accessibility_name = tr("SHELL_CLOSE")
	close.tooltip_text = "SHELL_CLOSE"
	close.size_flags_horizontal = SIZE_FILL
	var grid := GridContainer.new()
	grid.columns = 4
	grid.add_theme_constant_override("v_separation", 0)
	grid.add_theme_constant_override("h_separation", 0)
	stack.add_child(grid)
	for i in PaintPalette.IDS.size():
		_add_swatch(grid, i)
	var details := _row(stack)
	_label(details, _legend, "PaintLegend", HomeSkin.TEAL, 15)
	_legend.size_flags_horizontal = SIZE_EXPAND_FILL
	_restore_button = _action(details, "PAINT_RESTORE", _restore)
	HomeSkin.button(_restore_button, StyleBoxEmpty.new(), HomeSkin.box(Color("#f5d195"), 16))
	_restore_button.icon = RESTORE_ICON
	_restore_button.add_theme_constant_override("icon_max_width", 17)
	_restore_button.custom_minimum_size.x = 106
	_restore_button.size_flags_horizontal = SIZE_FILL
	var actions := _row(stack)
	HomeSkin.action(_action(actions, "PAINT_CANCEL", dismissed.emit))
	_apply_button = _action(actions, "PAINT_APPLY", _confirm)
	HomeSkin.action(_apply_button, true)


func _add_swatch(grid: GridContainer, index: int) -> void:
	var id := PaintPalette.IDS[index]
	var button := _action(grid, "", _preview.bind(id))
	button.accessibility_name = tr("PAINT_" + String(id).to_upper())
	button.tooltip_text = button.accessibility_name
	button.toggle_mode = true
	button.icon_alignment = HORIZONTAL_ALIGNMENT_CENTER
	var chip := HomeSkin.box(PaintPalette.COLORS[index], 19, Color("#8a583b"), 1)
	chip.set_expand_margin_all(-6)
	var chosen := chip.duplicate() as StyleBoxFlat
	chosen.set_border_width_all(3)
	chosen.border_color = HomeSkin.TEAL
	HomeSkin.button(button, chip, chosen)
	_swatches.append(button)


func layout_for(viewport: Vector2) -> void:
	var tray := HomeSkin.tray_rect(viewport)
	# The header, two swatch rows, legend and actions all keep a full touch target.
	size = Vector2(tray.size.x, 5 * HomeSkin.TARGET + BOTTOM_PAD)
	position = Vector2(tray.position.x, viewport.y - size.y)


func _row(parent: Control) -> HBoxContainer:
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 10)
	parent.add_child(row)
	return row


func _label(parent: Control, label: Label, node_name: String, color: Color, font_size: int) -> void:
	label.name = node_name
	label.add_theme_font_size_override("font_size", font_size)
	label.add_theme_color_override("font_color", color)
	parent.add_child(label)


func _action(parent: Control, key: String, callback: Callable) -> Button:
	var button := Button.new()
	button.text = key
	button.custom_minimum_size = Vector2.ONE * HomeSkin.TARGET
	button.size_flags_horizontal = SIZE_EXPAND_FILL
	button.pressed.connect(callback)
	parent.add_child(button)
	return button


func present(snapshot: Dictionary, target: StringName, can_save: bool) -> void:
	_target = target
	_apply_button.disabled = not can_save
	_apply_button.text = "PAINT_APPLY" if can_save else "PAINT_PREVIEW_ONLY"
	_apply_button.icon = CHECK_ICON if can_save else null
	var suffix := String(target).to_upper()
	_title.text = "PAINT_WALL" if target == &"wall" else "ITEM_" + suffix
	_region.text = "PAINT_REGION_" + suffix
	show()
	_preview(PaintPalette.id_for(snapshot, target))
	var active := PaintPalette.IDS.find(_picked)
	(_swatches[active] if active >= 0 else _restore_button).grab_focus()


func _restore() -> void:
	_preview(PaintPalette.DEFAULTS[_target])


func _preview(id: StringName) -> void:
	_picked = id
	for i in _swatches.size():
		var active := PaintPalette.IDS[i] == id
		_swatches[i].set_pressed_no_signal(active)
		_swatches[i].icon = CHECK_ICON if active else null
	var tone := "PAINT_RESTORE" if id.is_empty() else "PAINT_" + String(id).to_upper()
	_legend.text = tr("PAINT_SELECTION") % [tr(_region.text), tr(tone)]
	var index := PaintPalette.IDS.find(id)
	var color := PaintPalette.COLORS[index] if index >= 0 else PaintPalette.original_color(_target)
	preview_changed.emit(_target, color)


func _confirm() -> void:
	if not _apply_button.disabled:
		confirmed.emit(_target, _picked)
