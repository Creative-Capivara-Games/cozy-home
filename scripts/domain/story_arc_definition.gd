class_name StoryArcDefinition
extends Resource

@export var arc_id: StringName
@export var lead_npc_id: StringName
@export var title_key: StringName
## Order for display only; prerequisites belong to episodes.
@export var episode_ids: Array[StringName] = []
