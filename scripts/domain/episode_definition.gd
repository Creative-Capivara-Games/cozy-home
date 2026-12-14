class_name EpisodeDefinition
extends Resource

@export var episode_id: StringName
@export var arc_id: StringName
@export var host_npc_id: StringName
@export var participant_npc_ids: Array[StringName] = []
@export var title_key: StringName
@export var summary_key: StringName
## Both lists use AND semantics. A backed activity derives episode completion.
@export var prerequisite_episode_ids: Array[StringName] = []
@export var prerequisite_activity_ids: Array[StringName] = []
## Empty activity_id means a rewardless, dialogue-only episode.
@export var activity_id: StringName
## Activity-backed episodes can reuse the activity's existing dialogues.
@export var setup_dialogue: DialogueSequence
@export var resolution_dialogue: DialogueSequence


func is_dialogue_only() -> bool:
	return activity_id.is_empty()
