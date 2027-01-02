class_name SaveRepository
extends RefCounted

enum Status { MISSING, READY, RECOVERED, CORRUPT, NEWER, UNAVAILABLE }

const CURRENT := "player_save.json"
const BACKUP := "player_save.backup.json"
const WebStorage := preload("res://scripts/services/indexeddb_save.gd")

var mel_profile := false
var status := Status.MISSING
var loaded_state: SaveState
var _catalog: ContentCatalog
var _directory: String
var _web: WebStorage
var _slots: Dictionary


static func for_mel(catalog: ContentCatalog) -> SaveRepository:
	var directory := "user://mel"
	if not OS.has_feature("web"):
		DirAccess.make_dir_recursive_absolute(directory)
	var repo := SaveRepository.new(catalog, directory)
	repo.mel_profile = true
	return repo


func _init(catalog: ContentCatalog, directory: String = "user://") -> void:
	_catalog = catalog
	_directory = directory
	if OS.has_feature("web"):
		_web = WebStorage.new()


func load_state(repair_backup: bool = true) -> Error:
	loaded_state = null
	var slots: Variant = await _read_slots()
	if slots == null:
		_slots.clear()
		status = Status.UNAVAILABLE
		return ERR_UNAVAILABLE
	_slots = slots
	var primary := _parse(slots["current"])
	var backup := _parse(slots["backup"])
	# Check both slots before accepting either. A newer backup or a rolled
	# back primary with valid higher-schema progress must not be lost.
	if _is_newer(primary) or _is_newer(backup):
		status = Status.NEWER
		return ERR_FILE_UNRECOGNIZED
	var current := SaveState.decode(primary, _catalog)
	var recovered := SaveState.decode(backup, _catalog)
	if current != null and recovered != null \
			and primary["schema_version"] < backup["schema_version"]:
		status = Status.NEWER
		return ERR_FILE_UNRECOGNIZED
	if current != null:
		loaded_state = current
		status = Status.READY
		return OK
	if recovered != null:
		if repair_backup:
			# Restore the exact last valid snapshot, including its original
			# version and revision; repair is not an eager schema migration.
			var repaired := {"current": slots["backup"], "backup": slots["backup"]}
			var error := await _commit(repaired)
			if error != OK:
				status = Status.UNAVAILABLE
				return error
		loaded_state = recovered
		status = Status.RECOVERED
		return OK
	if slots["current"] == null and slots["backup"] == null:
		status = Status.MISSING
		return ERR_FILE_NOT_FOUND
	status = Status.CORRUPT
	return ERR_FILE_CORRUPT


func replacement_token() -> String:
	if status in [Status.READY, Status.RECOVERED, Status.CORRUPT]:
		return JSON.stringify(_slots).sha256_text()
	return ""


func save(state: SaveState) -> Error:
	if status == Status.NEWER or _slots.is_empty():
		return ERR_UNAVAILABLE
	var previous_revision := loaded_state.revision if loaded_state != null else 0
	if mel_profile and state.version != SaveState.SCHEMA_VERSION:
		return ERR_INVALID_DATA
	if state.revision != previous_revision + 1:
		return ERR_BUSY
	var data := state.encode()
	if SaveState.decode(data, _catalog) == null:
		return ERR_INVALID_DATA
	var next := {"current": JSON.stringify(data), "backup": _slots["backup"]}
	# A read-only recovery may still have a damaged primary.
	if status == Status.READY:
		next["backup"] = _slots["current"]
	var error := await _commit(next)
	if error == OK:
		loaded_state = state
		status = Status.READY
	return error


func _commit(next: Dictionary) -> Error:
	var error: Error
	if _web != null:
		error = await _web.commit(_slots, next)
	else:
		error = _write_native(next)
	if error == OK:
		_slots = next
	return error


func _read_slots() -> Variant:
	if _web != null:
		return await _web.read()
	return _read_native()


func _read_native() -> Variant:
	var slots := {"current": null, "backup": null}
	for slot: String in slots:
		var path := _directory.path_join(CURRENT if slot == "current" else BACKUP)
		if FileAccess.file_exists(path):
			var file := FileAccess.open(path, FileAccess.READ)
			if file == null:
				return null
			slots[slot] = file.get_as_text()
	return slots


func _write_native(next: Dictionary) -> Error:
	if not DirAccess.dir_exists_absolute(_directory):
		return ERR_CANT_OPEN
	var current: Variant = _read_native()
	if current == null:
		return ERR_CANT_OPEN
	if current != _slots:
		return ERR_BUSY
	# Keep the previous valid primary available before replacing the current file.
	if next["backup"] != _slots["backup"]:
		var backup_error := _replace(BACKUP, next["backup"])
		if backup_error != OK:
			return backup_error
		_slots["backup"] = next["backup"]
	return _replace(CURRENT, next["current"])


func _replace(filename: String, contents: String) -> Error:
	var path := _directory.path_join(filename)
	var temporary := path + ".tmp"
	var file := FileAccess.open(temporary, FileAccess.WRITE)
	if file == null:
		return FileAccess.get_open_error()
	file.store_string(contents)
	file.flush()
	var result := file.get_error()
	file.close()
	if result == OK:
		result = DirAccess.rename_absolute(temporary, path)
	if result != OK:
		DirAccess.remove_absolute(temporary)
	return result


func _parse(raw: Variant) -> Dictionary:
	if not raw is String:
		return {}
	var json := JSON.new()
	if json.parse(raw) != OK or not json.data is Dictionary:
		return {}
	if mel_profile and SaveState.is_integer(json.data.get("schema_version"), 1) and json.data.schema_version < SaveState.SCHEMA_VERSION:
		return {}
	return json.data


func _is_newer(data: Dictionary) -> bool:
	var version: Variant = data.get("schema_version")
	return SaveState.is_integer(version, 1) and version > SaveState.SCHEMA_VERSION
