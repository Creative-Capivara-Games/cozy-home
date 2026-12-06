class_name GameSession
extends RefCounted

var _catalog: ContentCatalog
var _repository: SaveRepository
var _state: SaveState
var _busy := false


func _init(catalog: ContentCatalog, repository: SaveRepository) -> void:
	_catalog = catalog
	_repository = repository


func refresh_save() -> SaveRepository.Status:
	if not _busy and _state == null:
		_busy = true
		await _repository.load_state()
		_busy = false
	return _repository.status


func continue_game() -> Error:
	if _busy:
		return ERR_BUSY
	_busy = true
	var error := await _repository.load_state()
	_state = _repository.loaded_state if error == OK else null
	_busy = false
	return error


func start_new_game(replace_existing: bool = false) -> Error:
	if _busy:
		return ERR_BUSY
	_busy = true
	var error := await _start_new_game(replace_existing)
	_busy = false
	return error


func _start_new_game(replace_existing: bool) -> Error:
	if _state != null and not replace_existing:
		return ERR_ALREADY_EXISTS
	var result := await _repository.load_state()
	match _repository.status:
		SaveRepository.Status.READY, SaveRepository.Status.RECOVERED, SaveRepository.Status.CORRUPT:
			if not replace_existing:
				return ERR_ALREADY_EXISTS
		SaveRepository.Status.MISSING:
			pass
		_:
			return result
	var state := SaveState.initial(_catalog)
	if _repository.loaded_state != null:
		state.revision = _repository.loaded_state.revision + 1
	result = await _repository.save(state)
	if result == OK:
		_state = state
	return result


func complete_activity(activity_id: StringName) -> Error:
	if _busy:
		return ERR_BUSY
	if _state == null:
		return ERR_UNCONFIGURED
	var activity := _catalog.find_activity(activity_id)
	if activity == null:
		return ERR_INVALID_PARAMETER
	if _state.completed_activity_ids.has(activity_id):
		return ERR_ALREADY_EXISTS

	_busy = true
	var next := SaveState.decode(_state.encode(), _catalog)
	next.revision += 1
	next.completed_activity_ids.append(activity_id)
	next.owned_item_ids.append(activity.reward_item_id)
	var error := await _repository.save(next)
	if error == OK:
		_state = next
	_busy = false
	return error


func snapshot() -> Dictionary:
	return _state.encode() if _state != null else {}
