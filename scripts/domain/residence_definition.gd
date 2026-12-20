class_name ResidenceDefinition
extends Resource

## The player's home has no residents or episodes. The first resident labels
## a shared home; subsequent residents can appear in the same story.
@export var resident_ids: Array[StringName] = []
## The first story opens directly. The same story may be visited at two homes.
@export var episode_ids: Array[StringName] = []
## Normalized over the complete street drawing, not the visible scroll area.
@export var house_rect: Rect2
