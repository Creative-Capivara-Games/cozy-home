class_name ItemDefinition
extends Resource

@export var item_id: StringName
@export var name_key: StringName
@export var memory_key: StringName
@export var texture: Texture2D
@export var size := Vector2i.ZERO
@export var anchor := Vector2.ZERO
@export var allowed_surface_types: Array[StringName] = []
