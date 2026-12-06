class_name NeighborhoodView
extends VBoxContainer

signal activity_requested(activity_id: StringName)

@export var encounter_card: PackedScene

@onready var _cards: BoxContainer = %Encounters
var _play_buttons: Dictionary[StringName, Button] = {}


func populate(activities: Array[ActivityDefinition]) -> void:
	for activity in activities:
		var card := encounter_card.instantiate()
		var name_label: Label = card.get_node("Encounter/Name")
		var play: Button = card.get_node("Encounter/Activity")
		var availability: Label = card.get_node("Encounter/Availability")
		name_label.text = activity.npc_name_key
		play.text = activity.title_key
		play.disabled = activity.minigame_scene == null
		if play.disabled:
			play.mouse_default_cursor_shape = Control.CURSOR_ARROW
			availability.text = "SHELL_ENCOUNTER_STATUS"
		else:
			availability.hide()
			play.pressed.connect(activity_requested.emit.bind(activity.activity_id))
			_play_buttons[activity.activity_id] = play
		_cards.add_child(card)


func focus_activity(activity_id: StringName) -> void:
	if _play_buttons.has(activity_id):
		_play_buttons[activity_id].grab_focus()
