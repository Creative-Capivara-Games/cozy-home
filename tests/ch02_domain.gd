extends RefCounted

const CATALOG := "res://content/first_slice.tres"
const SESSION := "res://scripts/services/game_session.gd"
const REPOSITORY := "res://scripts/services/save_repository.gd"
const CURRENT := "player_save.json"
const BACKUP := "player_save.backup.json"
const DAVI := &"davi_show_poster"
const REWARD := "framed_show_poster"
const STARTERS := ["fixed_shelf", "floor_lamp", "plant", "sofa"]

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
	await _check_failed_write("user://test-write-failure")


func _check_round_trip(directory: String) -> void:
	var game: RefCounted = _new_session(directory)
	var file := directory.path_join(CURRENT)
	_check.call(await game.continue_game() != OK and not FileAccess.file_exists(file),
			"Continue on a missing slot does not create a save")
	_check.call(await game.start_new_game() == OK, "A new game commits its starter state")
	var initial := _read(file)
	var ids: Array = initial.get("owned_item_ids", []).duplicate()
	ids.sort()
	_check.call(initial.get("schema_version") == 1 and ids == STARTERS
			and initial.get("completed_activity_ids") == [] and initial.get("placements") == [],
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
	_check.call(await game.start_new_game() == OK, "Recovery fixture starts with valid data")
	var good := FileAccess.get_file_as_string(file)
	_check.call(_write(backup, good) and _write(file, "{"), "Recovery fixture has a damaged primary")
	_check.call(await _new_session(directory).continue_game() == OK, "A corrupt primary falls back to a valid backup")

	_check.call(_write(backup, "{"), "Recovery fixture can damage the backup")
	var state := _read_from_text(good)
	state["owned_item_ids"] = ["unknown_item"]
	_check.call(_write(file, JSON.stringify(state)), "Invalid-ID fixture was written")
	_check.call(await _new_session(directory).continue_game() != OK, "A save with an unknown item cannot continue")
	state = _read_from_text(good)
	state["schema_version"] = 99
	var future := JSON.stringify(state)
	_check.call(_write(file, future), "Unsupported-version fixture was written")
	_check.call(await _new_session(directory).continue_game() != OK and FileAccess.get_file_as_string(file) == future,
			"An unsupported schema cannot continue and its data is preserved")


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
