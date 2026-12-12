class_name ActivityDefinition
extends Resource

@export var activity_id: StringName
@export var npc_id: StringName
@export var npc_name_key: StringName
@export var title_key: StringName
## Fallback for compatible activity definitions authored before CH-10.
@export var intro_key: StringName
## Optional ordered dialogue around the existing minigame. No persistence.
@export var setup_dialogue: DialogueSequence
@export var resolution_dialogue: DialogueSequence
@export var reward_item_id: StringName
@export var config: ActivityConfig
## The scene root must extend Minigame and accept this activity's config.
## Leave this empty while the activity is unavailable in the shell.
@export var minigame_scene: PackedScene
