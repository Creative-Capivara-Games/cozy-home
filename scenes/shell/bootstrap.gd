extends Control

@export var counter_format: String

@onready var counter_label: Label = %Counter

var count: int = 0


func _ready() -> void:
	counter_label.text = counter_format % count


func _on_increment_pressed() -> void:
	count += 1
	counter_label.text = counter_format % count
