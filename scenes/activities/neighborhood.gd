class_name NeighborhoodView
extends VBoxContainer

signal episode_requested(episode_id: StringName)

const VISIT_ICON := preload("res://assets/ui/icons/arrow-right.svg")
const REPLAY_ICON := preload("res://assets/ui/icons/rotate-ccw.svg")

@export var encounter_card: PackedScene
@onready var _map: TextureRect = %Map
@onready var _cards: Control = %Encounters
@onready var _status: Label = %HubStatus
@onready var _scroll: ScrollContainer = $Street
var _catalog: ContentCatalog
var _snapshot: Dictionary = {}
# A visit can have multiple entrances (the broadcast at both Davi and Bia).
var _visits: Dictionary[Button, StringName] = {}
var _status_labels: Dictionary[Button, Label] = {}
var _houses: Dictionary[Button, TextureButton] = {}
var _more_buttons: Dictionary[Control, Button] = {}
var _expanded: Control
var _last_visit: Button
var _busy := false
var _armed_button: BaseButton
var _web_canvas: JavaScriptObject
var _web_cancel: JavaScriptObject


func _ready() -> void:
	_map.resized.connect(_arrange)
	_scroll.resized.connect(_arrange)
	_scroll.scroll_started.connect(cancel_interaction)
	resized.connect(cancel_interaction)
	visibility_changed.connect(cancel_interaction)
	get_viewport().size_changed.connect(cancel_interaction)
	if OS.has_feature("web"):
		_web_canvas = JavaScriptBridge.get_interface("document").querySelector("canvas")
		_web_cancel = JavaScriptBridge.create_callback(func(_args: Array) -> void: cancel_interaction())
		_web_canvas.addEventListener("touchcancel", _web_cancel, true)


func _exit_tree() -> void:
	if _web_canvas != null:
		_web_canvas.removeEventListener("touchcancel", _web_cancel, true)
		_web_canvas = null
		_web_cancel = null


func _arm(button: BaseButton) -> void:
	if not _busy and button.is_visible_in_tree() and not button.disabled:
		_armed_button = button


func _take_press(button: BaseButton) -> bool:
	var accepted := _armed_button == button and not _busy and button.is_visible_in_tree() and not button.disabled
	_armed_button = null
	return accepted


func cancel_interaction() -> void:
	if not is_instance_valid(_armed_button):
		_armed_button = null
		return
	var button := _armed_button
	_armed_button = null
	if not button.disabled:
		button.disabled = true
		button.disabled = false


func _input(event: InputEvent) -> void:
	if (event is InputEventScreenTouch or event is InputEventMouseButton) and event.canceled:
		cancel_interaction()


func _notification(what: int) -> void:
	if what == NOTIFICATION_APPLICATION_FOCUS_OUT or what == NOTIFICATION_WM_WINDOW_FOCUS_OUT:
		cancel_interaction()


func populate(catalog: ContentCatalog, snapshot: Dictionary = {}) -> void:
	if _catalog != catalog:
		_expanded = null
		_last_visit = null
		for child in _cards.get_children():
			_cards.remove_child(child)
			child.queue_free()
		for target in _houses.values():
			target.queue_free()
		_visits.clear()
		_houses.clear()
		_more_buttons.clear()
		_status_labels.clear()
		_catalog = catalog
		for residence in catalog.residences:
			_add_residence(residence)
		_arrange()
	refresh(snapshot)


func _add_residence(residence: ResidenceDefinition) -> void:
	var card := encounter_card.instantiate() as PanelContainer
	var container: VBoxContainer = card.get_node("Encounter")
	var title: Label = container.get_node("Header/Name")
	var portrait: TextureRect = container.get_node("Header/Portrait")
	var primary: Button = container.get_node("Activity")
	var hint: Label = container.get_node("Availability")
	var id := &""
	if residence.resident_ids.is_empty():
		title.text = &"MAP_HOME"
		primary.text = &"MAP_DECORATE"
		primary.icon = %ToHome.icon
		primary.theme_type_variation = &"PrimaryButton"
		hint.hide()
	else:
		var npc := _catalog.find_npc(residence.resident_ids[0])
		title.text = npc.name_key
		portrait.texture = npc.portrait
		id = residence.episode_ids[0]
	portrait.visible = portrait.texture != null
	_bind_visit(primary, id, hint)
	var target := TextureButton.new()
	target.focus_mode = Control.FOCUS_NONE
	target.accessibility_name = tr(title.text)
	target.button_down.connect(_arm.bind(target))
	target.pressed.connect(_visit.bind(target, primary))
	_map.add_child(target)
	_houses[primary] = target
	if residence.episode_ids.size() > 1:
		var more := Button.new()
		more.name = "MoreStories"
		more.custom_minimum_size.y = 50
		more.theme_type_variation = &"QuietButton"
		more.add_theme_font_size_override("font_size", 14)
		more.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
		container.add_child(more)
		_more_buttons[card] = more
		more.button_down.connect(_arm.bind(more))
		more.focus_exited.connect(cancel_interaction)
		more.pressed.connect(_toggle_extras.bind(card))
		var extras := VBoxContainer.new()
		extras.name = "Episodes"
		extras.add_theme_constant_override("separation", 6)
		container.add_child(extras)
		extras.hide()
		for extra_id in residence.episode_ids.slice(1):
			var button := Button.new()
			button.name = "Episode_" + String(extra_id)
			button.custom_minimum_size.y = 50
			button.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
			button.add_theme_constant_override("icon_max_width", 17)
			extras.add_child(button)
			var label := Label.new()
			label.name = "Status_" + String(extra_id)
			label.theme_type_variation = &"Note"
			label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
			extras.add_child(label)
			_bind_visit(button, extra_id, label)
	_cards.add_child(card)
	card.minimum_size_changed.connect(_place_card.bind(card, residence))


func _arrange() -> void:
	if not _catalog or _map.size.x <= 0.0:
		return
	var ratio := _map.texture.get_height() / float(_map.texture.get_width())
	# Keep small-phone signs clear of one another when replay labels wrap.
	if not _expanded:
		_map.custom_minimum_size.y = maxf(400.0, _map.size.x) * ratio
	for i in _cards.get_child_count():
		_place_card(_cards.get_child(i), _catalog.residences[i])


func _place_card(card: Control, residence: ResidenceDefinition) -> void:
	var target := _houses[card.get_node("Encounter/Activity") as Button]
	target.size = residence.house_rect.size * _map.size
	target.position = residence.house_rect.position * _map.size
	target.visible = _expanded == null
	card.visible = _expanded == null or _expanded == card
	if card == _expanded:
		card.size = Vector2(_map.size.x - 24, 0)
		card.position = Vector2(12, 20)
		_map.custom_minimum_size.y = maxf(_scroll.size.y, card.size.y + 40.0)
	elif card.visible:
		var width := maxf(166.0, _map.size.x * 0.55)
		card.size = Vector2(width, 0)
		var side := 8.0 if residence.house_rect.position.x > 0.5 else _map.size.x - card.size.x - 8
		var center_y := target.position.y + (target.size.y - card.size.y) * 0.5
		card.position = Vector2(side, center_y - (8.0 if _more_buttons.has(card) else 0.0))


func _bind_visit(button: Button, id: StringName, label: Label) -> void:
	_visits[button] = id
	_status_labels[button] = label
	button.button_down.connect(_arm.bind(button))
	button.focus_exited.connect(cancel_interaction)
	button.pressed.connect(_visit.bind(button, button))


func _visit(source: BaseButton, primary: Button) -> void:
	if not _take_press(source) or _snapshot.is_empty() or primary.disabled:
		return
	var id := _visits[primary]
	if id.is_empty():
		%ToHome.pressed.emit()
	elif _catalog.episode_status(id, _snapshot) != ContentCatalog.EpisodeStatus.LOCKED:
		_last_visit = primary
		episode_requested.emit(id)


func _toggle_extras(card: Control) -> void:
	if not _take_press(_more_buttons[card]):
		return
	_expanded = null if card == _expanded else card
	card.get_node("Encounter/Episodes").visible = _expanded == card
	_scroll.scroll_vertical = 0
	_map.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_COVERED if _expanded else TextureRect.STRETCH_SCALE
	%Future.visible = _expanded == null
	_refresh_controls()


func refresh(snapshot: Dictionary, changed: bool = false) -> void:
	_snapshot = snapshot.duplicate(true)
	_status.text = &"SHELL_SAVE_CHANGED"
	_status.visible = changed
	_refresh_controls()


func set_busy(busy: bool) -> void:
	cancel_interaction()
	_busy = busy
	_refresh_controls()


func _refresh_controls() -> void:
	if _catalog == null:
		return
	for button in _visits:
		var id := _visits[button]
		button.disabled = _busy or _snapshot.is_empty()
		if not id.is_empty():
			_render_visit(button, id)
		button.mouse_default_cursor_shape = Control.CURSOR_ARROW if button.disabled else Control.CURSOR_POINTING_HAND
		if _houses.has(button):
			var target := _houses[button]
			target.disabled = button.disabled
			target.mouse_default_cursor_shape = button.mouse_default_cursor_shape
	for card in _more_buttons:
		var count := 0
		for id in _catalog.residences[card.get_index()].episode_ids.slice(1):
			if _catalog.episode_status(id, _snapshot) == ContentCatalog.EpisodeStatus.AVAILABLE:
				count += 1
		var more := _more_buttons[card]
		if card == _expanded:
			more.text = &"SHELL_LESS_STORIES"
		elif count == 1:
			more.text = &"SHELL_MORE_STORIES_ONE"
		elif count == 0:
			more.text = &"SHELL_MORE_STORIES_LABEL"
		else:
			more.text = tr("SHELL_MORE_STORIES") % count
		more.disabled = _busy
	%ToHome.disabled = _busy
	%ToHome.mouse_default_cursor_shape = Control.CURSOR_ARROW if _busy else Control.CURSOR_POINTING_HAND
	_arrange()


func _render_visit(button: Button, id: StringName) -> void:
	var episode := _catalog.find_episode(id)
	var state := _catalog.episode_status(id, _snapshot)
	var label := _status_labels[button]
	var primary := _houses.has(button)
	button.text = tr(episode.title_key)
	button.theme_type_variation = &"PrimaryButton" if state == ContentCatalog.EpisodeStatus.AVAILABLE else &"QuietButton"
	label.visible = not primary or state == ContentCatalog.EpisodeStatus.LOCKED
	match state:
		ContentCatalog.EpisodeStatus.COMPLETED:
			button.text = tr("SHELL_EPISODE_REPLAY") % tr(episode.title_key)
			button.icon = REPLAY_ICON
			label.text = &"SHELL_EPISODE_COMPLETED_STATUS"
		ContentCatalog.EpisodeStatus.AVAILABLE:
			button.icon = VISIT_ICON
			label.text = &"SHELL_EPISODE_AVAILABLE"
		_:
			button.icon = null
			button.disabled = true
			var both_games: bool = primary and episode.prerequisite_episode_ids.size() == 2 and _snapshot.get("completed_activity_ids", []).is_empty()
			label.text = &"MAP_LOCKED_BOTH" if both_games else _locked_hint(episode)
	button.accessibility_description = tr(label.text)


func _locked_hint(episode: EpisodeDefinition) -> String:
	var titles: PackedStringArray = []
	for id: StringName in episode.prerequisite_episode_ids:
		var prerequisite := _catalog.find_episode(id)
		if prerequisite != null and not _catalog.is_episode_completed(id, _snapshot):
			titles.append(tr(prerequisite.title_key))
	for id: StringName in episode.prerequisite_activity_ids:
		var prerequisite := _catalog.find_episode_for_activity(id)
		if prerequisite != null and not _catalog.is_episode_completed(prerequisite.episode_id, _snapshot):
			var title := tr(prerequisite.title_key)
			if not titles.has(title):
				titles.append(title)
	return tr("SHELL_EPISODE_LOCKED") % ", ".join(titles)


func focus_episode(episode_id: StringName) -> void:
	# Return to the exact entrance used, including a shared story.
	if _last_visit and _visits[_last_visit] == episode_id and not _last_visit.disabled:
		_last_visit.grab_focus()
		_scroll.ensure_control_visible.call_deferred(_last_visit)
	else:
		%ToHome.grab_focus()


func focus_activity(activity_id: StringName) -> void:
	var episode := _catalog.find_episode_for_activity(activity_id)
	if episode != null:
		focus_episode(episode.episode_id)
