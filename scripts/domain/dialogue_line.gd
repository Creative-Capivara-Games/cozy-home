class_name DialogueLine
extends Resource

@export var speaker_id: StringName
@export var speaker_name_key: StringName
@export var text_key: StringName
@export var portrait: Texture2D


func is_valid() -> bool:
	return not (String(speaker_id).strip_edges().is_empty()
			or String(speaker_name_key).strip_edges().is_empty()
			or String(text_key).strip_edges().is_empty())
