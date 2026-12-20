class_name NeighborhoodView
extends VBoxContainer

signal episode_requested(episode_id: StringName)

const VISIT_ICON := preload("res://assets/ui/icons/arrow-right.svg")
const REPLAY_ICON := preload("res://assets/ui/icons/rotate-ccw.svg")

@export var encounter_card: PackedScene
@onready var _cards: BoxContainer = %Encounters
@onready var _status: Label = %HubStatus
@onready var _scroll: ScrollContainer = $Cards
var _catalog: ContentCatalog
var _snapshot: Dictionary = {}
var _buttons: Dictionary[StringName, Button] = {}
var _labels: Dictionary[StringName, Label] = {}
var _extra_lists: Dictionary[StringName, VBoxContainer] = {}
var _more_buttons: Dictionary[StringName, Button] = {}
var _extra_ids: Dictionary = {}
var _root_ids: Array[StringName] = []
var _busy := false
var _armed_button: Button
var _web_canvas: JavaScriptObject
var _web_cancel: JavaScriptObject


func _ready() -> void:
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


func _arm(button: Button) -> void:
	if not _busy and button.is_visible_in_tree() and not button.disabled:
		_armed_button = button


func _take_press(button: Button) -> bool:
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
	# Build once; refresh from one snapshot without losing disclosure or focus.
	if _catalog != catalog:
		for child in _cards.get_children():
			_cards.remove_child(child)
			child.queue_free()
		_buttons.clear()
		_labels.clear()
		_extra_lists.clear()
		_more_buttons.clear()
		_extra_ids.clear()
		_root_ids.clear()
		_catalog = catalog
		for npc: NpcDefinition in catalog.npcs:
			var visits: Array[EpisodeDefinition] = []
			for arc: StoryArcDefinition in catalog.story_arcs:
				for id: StringName in arc.episode_ids:
					var episode := catalog.find_episode(id)
					if episode != null and episode.host_npc_id == npc.npc_id:
						visits.append(episode)
			if not visits.is_empty():
				_add_character(npc, visits)
	refresh(snapshot)


func _add_character(npc: NpcDefinition, visits: Array[EpisodeDefinition]) -> void:
	var card := encounter_card.instantiate()
	var container: VBoxContainer = card.get_node("Encounter")
	var header: HBoxContainer = container.get_node("Header")
	var name_label: Label = header.get_node("Name")
	name_label.text = npc.name_key
	var portrait: TextureRect = header.get_node("Portrait")
	portrait.texture = npc.portrait
	portrait.visible = npc.portrait != null
	var root_button: Button = container.get_node("Activity")
	var root_status: Label = container.get_node("Availability")
	root_status.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_bind_episode(visits[0], root_button, root_status)
	_root_ids.append(visits[0].episode_id)
	if visits.size() > 1:
		var more := Button.new()
		more.name = "MoreStories"
		more.custom_minimum_size.y = 50
		more.theme_type_variation = &"QuietButton"
		more.add_theme_font_size_override("font_size", 14)
		more.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
		header.add_child(more)
		var extras := VBoxContainer.new()
		extras.name = "Episodes"
		extras.add_theme_constant_override("separation", 6)
		container.add_child(extras)
		extras.hide()
		_extra_lists[npc.npc_id] = extras
		_more_buttons[npc.npc_id] = more
		var ids: Array[StringName] = []
		for episode: EpisodeDefinition in visits.slice(1):
			var button := Button.new()
			button.name = "Episode_" + String(episode.episode_id)
			button.custom_minimum_size.y = 50
			button.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
			button.add_theme_constant_override("icon_max_width", 17)
			extras.add_child(button)
			var label := Label.new()
			label.name = "Status_" + String(episode.episode_id)
			label.theme_type_variation = &"Note"
			label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
			extras.add_child(label)
			_bind_episode(episode, button, label)
			ids.append(episode.episode_id)
		_extra_ids[npc.npc_id] = ids
		more.button_down.connect(_arm.bind(more))
		more.focus_exited.connect(cancel_interaction)
		more.pressed.connect(_toggle_extras.bind(npc.npc_id))
	_cards.add_child(card)


func _bind_episode(episode: EpisodeDefinition, button: Button, label: Label) -> void:
	_buttons[episode.episode_id] = button
	_labels[episode.episode_id] = label
	button.button_down.connect(_arm.bind(button))
	button.focus_exited.connect(cancel_interaction)
	button.pressed.connect(_request_episode.bind(episode.episode_id))


func _request_episode(id: StringName) -> void:
	if _take_press(_buttons[id]) and not _snapshot.is_empty() and _catalog.episode_status(id, _snapshot) != ContentCatalog.EpisodeStatus.LOCKED:
		episode_requested.emit(id)


func _toggle_extras(npc_id: StringName) -> void:
	if not _take_press(_more_buttons[npc_id]):
		return
	var extras := _extra_lists[npc_id]
	extras.visible = not extras.visible
	_update_disclosure(npc_id)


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
	for id: StringName in _buttons:
		var episode := _catalog.find_episode(id)
		var state := _catalog.episode_status(id, _snapshot)
		var button := _buttons[id]
		var label := _labels[id]
		button.disabled = _busy or _snapshot.is_empty() or state == ContentCatalog.EpisodeStatus.LOCKED
		button.mouse_default_cursor_shape = Control.CURSOR_ARROW if button.disabled else Control.CURSOR_POINTING_HAND
		button.theme_type_variation = &"PrimaryButton" if state == ContentCatalog.EpisodeStatus.AVAILABLE else &"QuietButton"
		button.text = tr("SHELL_EPISODE_REPLAY") % tr(episode.title_key) if state == ContentCatalog.EpisodeStatus.COMPLETED else tr(episode.title_key)
		# Enabled root and explicit Replay title show state without a second row.
		label.visible = not _root_ids.has(id) or state == ContentCatalog.EpisodeStatus.LOCKED
		match state:
			ContentCatalog.EpisodeStatus.COMPLETED:
				button.icon = REPLAY_ICON
				label.text = &"SHELL_EPISODE_COMPLETED_STATUS"
			ContentCatalog.EpisodeStatus.AVAILABLE:
				button.icon = VISIT_ICON
				label.text = &"SHELL_EPISODE_AVAILABLE"
			_:
				button.icon = null
				label.text = _locked_hint(episode)
		button.accessibility_description = tr(label.text)
	for npc_id: StringName in _more_buttons:
		_update_disclosure(npc_id)
	%ToHome.disabled = _busy
	%ToHome.mouse_default_cursor_shape = Control.CURSOR_ARROW if _busy else Control.CURSOR_POINTING_HAND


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


func _update_disclosure(npc_id: StringName) -> void:
	var count := 0
	for id: StringName in _extra_ids[npc_id]:
		if _catalog.episode_status(id, _snapshot) == ContentCatalog.EpisodeStatus.AVAILABLE:
			count += 1
	var button := _more_buttons[npc_id]
	if _extra_lists[npc_id].visible:
		button.text = &"SHELL_LESS_STORIES"
	elif count == 1:
		button.text = &"SHELL_MORE_STORIES_ONE"
	elif count == 0:
		button.text = &"SHELL_MORE_STORIES_LABEL"
	else:
		button.text = tr("SHELL_MORE_STORIES") % count
	button.disabled = _busy
	button.mouse_default_cursor_shape = Control.CURSOR_ARROW if _busy else Control.CURSOR_POINTING_HAND


func focus_episode(episode_id: StringName) -> void:
	if not _buttons.has(episode_id):
		return
	var button := _buttons[episode_id]
	for npc_id: StringName in _extra_ids:
		if _extra_ids[npc_id].has(episode_id):
			_extra_lists[npc_id].show()
			_update_disclosure(npc_id)
	if not button.disabled:
		button.grab_focus()
		_scroll.ensure_control_visible.call_deferred(button)
	else:
		%ToHome.grab_focus()


func focus_activity(activity_id: StringName) -> void:
	var episode := _catalog.find_episode_for_activity(activity_id)
	if episode != null:
		focus_episode(episode.episode_id)
