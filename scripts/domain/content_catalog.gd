class_name ContentCatalog
extends Resource

@export var room: RoomDefinition
@export var items: Array[ItemDefinition] = []
@export var activities: Array[ActivityDefinition] = []


func find_item(id: StringName) -> ItemDefinition:
	for item in items:
		if item.item_id == id:
			return item
	return null


func find_activity(id: StringName) -> ActivityDefinition:
	for activity in activities:
		if activity.activity_id == id:
			return activity
	return null
