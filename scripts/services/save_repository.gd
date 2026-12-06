class_name SaveRepository
extends RefCounted

enum Status { MISSING, READY, RECOVERED, CORRUPT, NEWER, UNAVAILABLE }

const CURRENT := "player_save.json"
const BACKUP := "player_save.backup.json"
const WebStorage := preload("res://scripts/services/indexeddb_save.gd")

var status := Status.MISSING
var loaded_state: SaveState
var _catalog: ContentCatalog
var _directory: String
var _web: WebStorage
var _slots: Dictionary


func _init(catalog: ContentCatalog, directory: String = "user://") -> void:
	_catalog = catalog
	_directory = directory
	if OS.has_feature("web"):
		_web = WebStorage.new()


func load_state() -> Error:
	loaded_state = null
	var slots: Variant = await _read_slots()
	if slots == null:
		status = Status.UNAVAILABLE
		return ERR_UNAVAILABLE
	_slots = slots
	var primary := _parse(slots["current"])
	if _is_newer(primary):
		status = Status.NEWER
		return ERR_FILE_UNRECOGNIZED
	loaded_state = SaveState.decode(primary, _catalog)
	if loaded_state != null:
		status = Status.READY
		return OK
	var backup := _parse(slots["backup"])
	if _is_newer(backup):
		status = Status.NEWER
		return ERR_FILE_UNRECOGNIZED
	var recovered := SaveState.decode(backup, _catalog)
	if recovered != null:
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


func save(state: SaveState) -> Error:
	if status == Status.NEWER or _slots.is_empty():
		return ERR_UNAVAILABLE
	var previous_revision := loaded_state.revision if loaded_state != null else 0
	if state.revision != previous_revision + 1:
		return ERR_BUSY
	var data := state.encode()
	if SaveState.decode(data, _catalog) == null:
		return ERR_INVALID_DATA
	var next := {"current": JSON.stringify(data), "backup": _slots["backup"]}
	if loaded_state != null:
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
	if _read_native() != _slots:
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
	return json.data


func _is_newer(data: Dictionary) -> bool:
	var version: Variant = data.get("schema_version")
	return SaveState.is_integer(version, 1) and version > SaveState.SCHEMA_VERSION
