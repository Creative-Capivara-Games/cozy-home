extends RefCounted

const CATALOG := "res://content/first_slice.tres"
const SESSION := "res://scripts/services/game_session.gd"
const REPOSITORY := "res://scripts/services/save_repository.gd"
const CURRENT := "player_save.json"
const BACKUP := "player_save.backup.json"
const DAVI := &"davi_show_poster"
const REWARD := "framed_show_poster"
const NARRATIVE := preload("res://tests/narrative_fixture.gd")
const STARTERS := ["fixed_shelf", "floor_lamp", "plant", "sofa"]
# Compiled at the CH-02 gate, when these runtime types are available.
const DELAYED_REPOSITORY := """
extends "res://scripts/services/save_repository.gd"

signal released

var paused := false
var writes := 0

func _init(catalog, directory: String) -> void:
	super(catalog, directory)

func save(state: SaveState) -> Error:
	writes += 1
	if paused:
		await released
	return await super.save(state)
"""

var _catalog: Resource
var _session: Script
var _repository: Script
var _check: Callable


func run(check: Callable) -> void:
	_check = check
	for path in [CATALOG, SESSION, REPOSITORY]:
		if not ResourceLoader.exists(path):
			_check.call(false, "Missing CH-02 runtime contract: " + path)
			return
	_catalog = load(CATALOG) as Resource
	_session = load(SESSION) as Script
	_repository = load(REPOSITORY) as Script
	if _catalog == null or _session == null or _repository == null:
		_check.call(false, "CH-02 runtime contracts load")
		return

	await _check_round_trip("user://test-round-trip")
	await _check_recovery("user://test-recovery")
	await _check_future_schema("user://test-future-schema")
	await _check_invalid_saves("user://test-validation")
	await _check_failed_write("user://test-write-failure")
	await _check_concurrent_completion("user://test-concurrent-completion")


func _check_round_trip(directory: String) -> void:
	var game: RefCounted = _new_session(directory)
	var file := directory.path_join(CURRENT)
	_check.call(await game.continue_game() != OK and not FileAccess.file_exists(file),
			"Continue on a missing slot does not create a save")
	_check.call(await game.start_new_game() == OK, "A new game commits its starter state")
	var initial := _read(file)
	var ids: Array = initial.get("owned_item_ids", []).duplicate()
	ids.sort()
	_check.call(initial.get("schema_version") == NARRATIVE.schema_version() and ids == STARTERS
			and initial.get("completed_activity_ids") == [] and initial.get("placements") == []
			and (initial.get("personalization") == {} if NARRATIVE.schema_version() == 3 else not initial.has("personalization"))
			and (initial.get("completed_dialogue_episode_ids") == [] if NARRATIVE.available() else not initial.has("completed_dialogue_episode_ids")),
			"The initial save contains the versioned starter state")
	var before := FileAccess.get_file_as_string(file)
	_check.call(await game.complete_activity(&"missing_activity") != OK
			and FileAccess.get_file_as_string(file) == before,
			"An unknown activity cannot change the save")
	_check.call(await game.complete_activity(DAVI) == OK, "The first completion reports success")
	var granted := _read(file)
	var owned: Array = granted.get("owned_item_ids", [])
	_check.call(owned.count(REWARD) == 1 and granted.get("completed_activity_ids") == [String(DAVI)]
			and granted.get("revision", 0) > initial.get("revision", 0),
			"The successful completion has already persisted ownership and completion together")
	var persisted := FileAccess.get_file_as_string(file)
	_check.call(await game.complete_activity(DAVI) != OK, "A repeat completion reports no new reward")
	var reopened: RefCounted = _new_session(directory)
	_check.call(await reopened.continue_game() == OK, "The committed state loads in a fresh session")
	_check.call(await reopened.complete_activity(DAVI) != OK and FileAccess.get_file_as_string(file) == persisted,
			"The activity remains ineligible after reload and a repeat changes no saved data")


func _check_recovery(directory: String) -> void:
	var file := directory.path_join(CURRENT)
	var backup := directory.path_join(BACKUP)
	var game: RefCounted = _new_session(directory)
	if await game.start_new_game() != OK or await game.complete_activity(DAVI) != OK:
		_check.call(false, "Recovery fixture has committed progress")
		return
	var committed := FileAccess.get_file_as_string(file)
	var expected := _read_from_text(committed)
	if not _write(backup, committed) or not _write(file, "{"):
		_check.call(false, "Recovery fixture has a corrupt primary and progressed backup")
		return
	var reopened: RefCounted = _new_session(directory)
	_check.call(await reopened.continue_game() == OK, "A corrupt primary falls back to a valid backup")
	_check.call(_read(file) == expected, "Recovery restores the full committed snapshot")
	var recovered := FileAccess.get_file_as_string(file)
	_check.call(await reopened.complete_activity(DAVI) != OK
			and FileAccess.get_file_as_string(file) == recovered,
			"The recovered completion cannot grant its already owned reward again")
	if _write(file, "{") and _write(backup, "{"):
		_check.call(await _new_session(directory).continue_game() != OK,
				"A corrupt primary and corrupt backup cannot continue")
	else:
		_check.call(false, "Recovery fixture can corrupt both slots")


func _check_future_schema(directory: String) -> void:
	var file := directory.path_join(CURRENT)
	var backup := directory.path_join(BACKUP)
	var game: RefCounted = _new_session(directory)
	if await game.start_new_game() != OK:
		_check.call(false, "Future-schema fixture has a valid older backup")
		return
	var previous := FileAccess.get_file_as_string(file)
	if await game.complete_activity(DAVI) != OK:
		_check.call(false, "Future-schema fixture has newer progress")
		return
	var future_state := _read(file)
	future_state["schema_version"] = 99
	future_state["future_field"] = "Preserve this data"
	var future := JSON.stringify(future_state)
	if not _write(file, future) or not _write(backup, previous):
		_check.call(false, "Future-schema fixture has both versions present")
		return
	var reopened: RefCounted = _new_session(directory)
	_check.call(await reopened.continue_game() != OK, "An unsupported primary cannot fall back to the older schema")
	_check.call(FileAccess.get_file_as_string(file) == future
			and FileAccess.get_file_as_string(backup) == previous,
			"An unsupported primary and the older backup are both preserved byte for byte")


func _check_invalid_saves(directory: String) -> void:
	var game: RefCounted = _new_session(directory)
	if await game.start_new_game() != OK:
		_check.call(false, "Validation fixtures start from a valid save")
		return
	var valid := _read(directory.path_join(CURRENT))
	var owned_reward := STARTERS + [REWARD]
	var invalid_overrides := {
		"unknown item ID": {"owned_item_ids": STARTERS + ["unknown_item"]},
		"unknown activity ID": {"completed_activity_ids": ["unknown_activity"]},
		"duplicate owned item IDs": {"owned_item_ids": STARTERS + [STARTERS[0]]},
		"duplicate completed activity IDs": {
			"owned_item_ids": owned_reward,
			"completed_activity_ids": [String(DAVI), String(DAVI)],
		},
		"completed activity missing its reward": {"completed_activity_ids": [String(DAVI)]},
		"activity reward without completion": {"owned_item_ids": owned_reward},
	}
	for description: String in invalid_overrides:
		var invalid := valid.duplicate()
		invalid.merge(invalid_overrides[description], true)
		await _reject_save(directory.path_join(description), invalid, description)
	var wrong_types := {
		"schema_version": "1", "revision": "1", "owned_item_ids": {},
		"completed_activity_ids": true, "placements": 0,
	}
	if NARRATIVE.schema_version() == 3:
		wrong_types["personalization"] = []
	for field: String in wrong_types:
		var missing := valid.duplicate()
		missing.erase(field)
		await _reject_save(directory.path_join("missing-" + field), missing, "missing " + field)
		var invalid := valid.duplicate()
		invalid[field] = wrong_types[field]
		await _reject_save(directory.path_join("invalid-" + field), invalid, "invalid type for " + field)


func _reject_save(directory: String, state: Dictionary, description: String) -> void:
	var game: RefCounted = _new_session(directory)
	if not _write(directory.path_join(CURRENT), JSON.stringify(state)):
		_check.call(false, "Cannot create validation fixture: " + description)
		return
	_check.call(await game.continue_game() != OK, "Rejects save with " + description)


func _check_failed_write(directory: String) -> void:
	var game: RefCounted = _new_session(directory)
	if await game.start_new_game() != OK:
		_check.call(false, "Write-failure fixture starts with a committed game")
		return
	var parked := directory + "-original"
	if DirAccess.rename_absolute(directory, parked) != OK:
		_check.call(false, "Write-failure fixture can move its save directory")
		return
	# A file in place of the directory denies writes even on CI running as root.
	if not _write(directory, "blocked"):
		_check.call(false, "Write-failure fixture blocks the expected directory")
		return
	var original := parked.path_join(CURRENT)
	var before := FileAccess.get_file_as_string(original)
	_check.call(await game.complete_activity(DAVI) != OK and FileAccess.get_file_as_string(original) == before,
			"Write failure reports no reward and preserves the committed state")
	var restored := DirAccess.remove_absolute(directory) == OK \
			and DirAccess.rename_absolute(parked, directory) == OK
	_check.call(restored, "Write-failure fixture restores access")
	if restored:
		_check.call(await game.complete_activity(DAVI) == OK
				and _read(directory.path_join(CURRENT)).get("owned_item_ids", []).count(REWARD) == 1,
				"A failed write leaves completion eligible for a successful retry")


func _check_concurrent_completion(directory: String) -> void:
	var delayed_repository := GDScript.new()
	delayed_repository.source_code = DELAYED_REPOSITORY
	if delayed_repository.reload() != OK:
		_check.call(false, "Delayed repository fixture matches the save contract")
		return
	DirAccess.make_dir_recursive_absolute(directory)
	var repository: RefCounted = delayed_repository.new(_catalog, directory)
	var game: RefCounted = _session.new(_catalog, repository)
	if await game.start_new_game() != OK:
		_check.call(false, "Concurrency fixture starts with a committed game")
		return

	var file := directory.path_join(CURRENT)
	var before := FileAccess.get_file_as_string(file)
	var initial_writes: int = repository.writes
	var results: Array[int] = []
	var complete := func() -> void:
		var result: int = await game.complete_activity(DAVI)
		results.append(result)
	var tree := Engine.get_main_loop() as SceneTree

	repository.paused = true
	complete.call()
	for frame in range(60):
		if repository.writes > initial_writes:
			break
		await tree.process_frame
	_check.call(repository.writes == initial_writes + 1 and results.is_empty(),
			"The first request is suspended at the save boundary")
	complete.call()
	_check.call(results.count(OK) == 0 and FileAccess.get_file_as_string(file) == before,
			"Neither overlapping request confirms a reward while the commit is pending")
	repository.paused = false
	repository.released.emit()
	for frame in range(60):
		if results.size() == 2:
			break
		await tree.process_frame
	_check.call(results.size() == 2 and results.count(OK) == 1 and repository.writes == initial_writes + 1,
			"Two overlapping completions report exactly one success and perform one commit")
	var committed := _read(file)
	var ownership: Array = committed.get("owned_item_ids", []).duplicate()
	ownership.sort()
	var expected: Array = STARTERS + [REWARD]
	expected.sort()
	_check.call(ownership == expected and committed.get("completed_activity_ids") == [String(DAVI)]
			and committed.get("revision", 0) > _read_from_text(before).get("revision", 0),
			"The one committed revision preserves all starter items and grants one completion and reward")
	var reopened: RefCounted = _new_session(directory)
	_check.call(await reopened.continue_game() == OK, "The result of overlapping requests loads again")
	_check.call(await reopened.complete_activity(DAVI) != OK and _read(file) == committed,
			"Reopening the result cannot create a second reward")


func _new_session(directory: String) -> RefCounted:
	DirAccess.make_dir_recursive_absolute(directory)
	return _session.new(_catalog, _repository.new(_catalog, directory))


func _read(path: String) -> Dictionary:
	return _read_from_text(FileAccess.get_file_as_string(path))


func _read_from_text(text: String) -> Dictionary:
	var parsed: Variant = JSON.parse_string(text)
	return parsed if parsed is Dictionary else {}


func _write(path: String, text: String) -> bool:
	var file := FileAccess.open(path, FileAccess.WRITE)
	if file == null:
		return false
	file.store_string(text)
	file.close()
	return true
