class_name Minigame
extends Control

signal completed(activity_id: StringName)
signal cancelled(activity_id: StringName)

var activity: ActivityDefinition
var _finished := false


func configure(definition: ActivityDefinition) -> Error:
	if definition == null or definition.config == null or activity != null:
		return ERR_INVALID_PARAMETER
	activity = definition
	return OK


func finish() -> void:
	if activity != null and not _finished:
		_finished = true
		completed.emit(activity.activity_id)


func cancel_interaction() -> void:
	pass


func cancel() -> void:
	if activity != null and not _finished:
		_finished = true
		cancelled.emit(activity.activity_id)
