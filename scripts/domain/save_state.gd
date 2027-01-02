class_name SaveState
extends RefCounted

const SCHEMA_VERSION := 6
const GRID_VERSION := 5
const MelLayout = preload("res://scenes/mel/mel_layout.gd")
const FURNITURE_VERSION := 4
const BASE_VERSION := 3
const LEGACY_SCHEMA_VERSION := 1
const MAX_SAFE_INTEGER := 9007199254740991

var mel: Dictionary = {}
var revision := 1
var version := BASE_VERSION
var furniture: Dictionary = {}
var grid: Dictionary = {}
var owned_item_ids: Array[StringName] = []
var completed_activity_ids: Array[StringName] = []
var completed_dialogue_episode_ids: Array[StringName] = []
var placements: Array[Dictionary] = []
var personalization: Dictionary = {}


static func initial(catalog: ContentCatalog) -> SaveState:
	var state := SaveState.new()
	state.owned_item_ids.assign(catalog.room.starter_item_ids)
	return state


static func initial_mel() -> SaveState:
	var state := SaveState.new()
	state.version = SCHEMA_VERSION
	state.owned_item_ids.assign(MelLayout.STARTERS)
	state.mel = MelLayout.new().encode()
	return state


static func is_integer(value: Variant, minimum: int) -> bool:
	return (value is int or value is float) and is_finite(value) and floor(value) == value \
			and value >= minimum and value <= MAX_SAFE_INTEGER


static func decode(data: Dictionary, catalog: ContentCatalog) -> SaveState:
	var saved_version: Variant = data.get("schema_version")
	var saved_revision: Variant = data.get("revision")
	if not is_integer(saved_version, 1) \
			or saved_version > SCHEMA_VERSION \
			or not is_integer(saved_revision, 1):
		return null
	var saved_items: Variant = data.get("owned_item_ids")
	var saved_activities: Variant = data.get("completed_activity_ids")
	var is_mel: bool = saved_version == SCHEMA_VERSION
	var saved_placements: Variant = [] if is_mel else data.get("placements")
	# A valid v1 snapshot is upgraded in memory only. Its activity completions
	# already identify the corresponding episodes; do not duplicate them here.
	var saved_dialogues: Variant = [] if saved_version == LEGACY_SCHEMA_VERSION \
			else data.get("completed_dialogue_episode_ids")
	if not (saved_items is Array and saved_activities is Array and saved_placements is Array \
			and saved_dialogues is Array):
		return null

	var state := SaveState.new()
	state.revision = int(saved_revision)
	for id: Variant in saved_items:
		if not (id is String or id is StringName) or state.owned_item_ids.has(id):
			return null
		if (is_mel and id not in MelLayout.ORDER) or (not is_mel and catalog.find_item(id) == null):
			return null
		state.owned_item_ids.append(id)
	for id: Variant in saved_activities:
		if not (id is String or id is StringName) or catalog.find_activity(id) == null \
				or state.completed_activity_ids.has(id):
			return null
		state.completed_activity_ids.append(id)
	for id: Variant in saved_dialogues:
		if not (id is String or id is StringName) or state.completed_dialogue_episode_ids.has(id):
			return null
		var episode := catalog.find_episode(id)
		if episode == null or not episode.activity_id.is_empty():
			return null
		state.completed_dialogue_episode_ids.append(id)
	var starters: Array = MelLayout.STARTERS if is_mel else catalog.room.starter_item_ids
	for starter_id: StringName in starters:
		if not state.owned_item_ids.has(starter_id):
			return null
	for activity: ActivityDefinition in catalog.activities:
		if state.owned_item_ids.has(activity.reward_item_id) \
				!= state.completed_activity_ids.has(activity.activity_id):
			return null

	if is_mel:
		if data.size() != 6 or not data.get("mel") is Dictionary:
			return null
		var board := MelLayout.new()
		if not board.restore(data.mel, state.owned_item_ids):
			return null
		state.version = SCHEMA_VERSION
		state.mel = board.encode()
		return state

	# v1/v2 acquire the default palette in memory. No eager migration write.
	if saved_version >= 3:
		var stored: Variant = data.get("personalization")
		if not stored is Dictionary:
			return null
		for room_id: Variant in stored:
			var overrides: Variant = stored[room_id]
			if not (room_id is String or room_id is StringName) or room_id != PaintPalette.ROOM_ID \
					or room_id != catalog.room.room_id or not overrides is Dictionary:
				return null
			for target: Variant in overrides:
				var color_id: Variant = overrides[target]
				if not (target is String or target is StringName) \
						or not (color_id is String or color_id is StringName) \
						or not PaintPalette.accepts(catalog, state.owned_item_ids, target, color_id):
					return null
		state.personalization = stored.duplicate(true)

	var placed: Array[StringName] = []
	for entry: Variant in saved_placements:
		if not entry is Dictionary or not _valid_placement(entry, catalog, state.owned_item_ids):
			return null
		var item_id := StringName(entry["item_id"])
		if placed.has(item_id):
			return null
		placed.append(item_id)
		state.placements.append(entry.duplicate(true))
	if saved_version >= FURNITURE_VERSION:
		var layout: Variant = data.get("furniture")
		if not layout is Dictionary:
			return null
		for owner: Variant in layout:
			if not state.owned_item_ids.has(owner):
				return null
		state.version = int(saved_version)
		state.furniture = layout.duplicate(true)
	elif data.has("furniture"):
		return null
	if saved_version == GRID_VERSION:
		var cells: Variant = data.get("grid")
		if not cells is Dictionary:
			return null
		# Validate wire types and bounds before narrowing JSON numbers to
		# Vector2i. SurfaceGrid checks alignment, mounts and occupancy.
		for id: Variant in cells:
			var record: Variant = cells[id]
			if (not (id is String or id is StringName) or not state.owned_item_ids.has(id)
					or not record is Dictionary or record.size() != 3
					or not (record.get("surface_id") is String or record.get("surface_id") is StringName)
					or not is_integer(record.get("column"), 0) or record.column > SurfaceGrid.GRID.wall.x
					or not is_integer(record.get("row"), 0) or record.row > SurfaceGrid.DEPTH):
				return null
		state.grid = cells.duplicate(true)
		if not SurfaceGrid.new(catalog, state.encode()).valid_snapshot:
			return null
	elif data.has("grid") or FurnitureLayout.project(catalog, state.furniture, state.placements) == null:
		return null
	return state


static func _valid_placement(entry: Dictionary, catalog: ContentCatalog, owned: Array[StringName]) -> bool:
	var item_id: Variant = entry.get("item_id")
	var surface_id: Variant = entry.get("surface_id")
	if not (item_id is String or item_id is StringName) or not (surface_id is String or surface_id is StringName) \
			or entry.get("room_id") != catalog.room.room_id or not owned.has(item_id) \
			or catalog.room.fixed_item_ids.has(item_id):
		return false
	var surface := catalog.room.find_surface(surface_id)
	if surface == null or not catalog.find_item(item_id).allowed_surface_types.has(surface.surface_type):
		return false
	return _normalized(entry.get("x")) and _normalized(entry.get("y")) and is_integer(entry.get("order"), 0)


static func _normalized(value: Variant) -> bool:
	return (value is int or value is float) and is_finite(value) and value >= 0.0 and value <= 1.0


func encode() -> Dictionary:
	var result := {
		"schema_version": version,
		"revision": revision,
		"owned_item_ids": owned_item_ids.duplicate(),
		"completed_activity_ids": completed_activity_ids.duplicate(),
		"completed_dialogue_episode_ids": completed_dialogue_episode_ids.duplicate(),
	}
	if version == SCHEMA_VERSION:
		result["mel"] = mel.duplicate(true)
		return result
	result["placements"] = placements.duplicate(true)
	result["personalization"] = personalization.duplicate(true)
	if version == GRID_VERSION:
		result["grid"] = grid.duplicate(true)
	if version >= FURNITURE_VERSION:
		result["furniture"] = furniture.duplicate(true)
	return result
