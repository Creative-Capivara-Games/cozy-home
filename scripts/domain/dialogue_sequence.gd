class_name DialogueSequence
extends Resource

@export var lines: Array[DialogueLine] = []


func is_valid() -> bool:
	if lines.is_empty():
		return false
	for line: DialogueLine in lines:
		if line == null or not line.is_valid():
			return false
	return true
