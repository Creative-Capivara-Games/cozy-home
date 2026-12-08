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
	if error == ERR_BUSY:
		await _reload_active_snapshot()
	_busy = false
	return error


func replacement_token() -> String:
	return _repository.replacement_token()


func start_new_game(confirmed_token: String = "") -> Error:
	if _busy:
		return ERR_BUSY
	_busy = true
	var error := await _start_new_game(confirmed_token)
	if error == ERR_BUSY:
		await _reload_active_snapshot()
	_busy = false
	return error


func _start_new_game(confirmed_token: String) -> Error:
	if confirmed_token.is_empty():
		if _state != null:
			return ERR_ALREADY_EXISTS
		var result := await _repository.load_state(false)
		match _repository.status:
			SaveRepository.Status.READY, SaveRepository.Status.RECOVERED, SaveRepository.Status.CORRUPT:
				return ERR_ALREADY_EXISTS
			SaveRepository.Status.MISSING:
				pass
			_:
				return result
	elif confirmed_token != replacement_token():
		return ERR_BUSY
	# Keep the slots that were inspected for confirmation. The commit compares
	# them again inside the storage transaction before changing either slot.
	var state := SaveState.initial(_catalog)
	if _repository.loaded_state != null:
		state.revision = _repository.loaded_state.revision + 1
	var result := await _repository.save(state)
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

	_busy = true
	if _state.completed_activity_ids.has(activity_id):
		# Another tab may have replaced the save since this session earned it.
		await _reload_active_snapshot()
		_busy = false
		if _state != null and _state.completed_activity_ids.has(activity_id):
			return ERR_ALREADY_EXISTS
		return ERR_BUSY

	var next := SaveState.decode(_state.encode(), _catalog)
	next.revision += 1
	next.completed_activity_ids.append(activity_id)
	next.owned_item_ids.append(activity.reward_item_id)
	var error := await _repository.save(next)
	if error == OK:
		_state = next
	elif error == ERR_BUSY:
		await _reload_active_snapshot()
	_busy = false
	return error


func place_item(item_id: StringName, surface_id: StringName, coordinates: Vector2) -> Error:
	if _busy:
		return ERR_BUSY
	if _state == null:
		return ERR_UNCONFIGURED
	var room := _catalog.room
	var item := _catalog.find_item(item_id)
	var surface := room.find_surface(surface_id)
	if (item == null or surface == null or not coordinates.is_finite()
			or not room.item_fits(item, surface.anchor_at(coordinates))):
		return ERR_INVALID_PARAMETER

	var data := _state.encode()
	var placements: Array = data["placements"]
	var order := 0
	for placement: Dictionary in placements:
		order = maxi(order, int(placement["order"]) + 1)
	placements = placements.filter(func(entry: Dictionary) -> bool: return entry["item_id"] != item_id)
	placements.append({
		"item_id": item_id, "room_id": room.room_id, "surface_id": surface_id,
		"x": coordinates.x, "y": coordinates.y, "order": order,
	})
	data["placements"] = placements
	data["revision"] += 1
	var next := SaveState.decode(data, _catalog)
	if next == null:
		return ERR_INVALID_PARAMETER

	return await _save_decoration(next)


func return_item(item_id: StringName) -> Error:
	if _busy:
		return ERR_BUSY
	if _state == null:
		return ERR_UNCONFIGURED
	if (_catalog.find_item(item_id) == null or not _state.owned_item_ids.has(item_id)
			or _catalog.room.fixed_item_ids.has(item_id)):
		return ERR_INVALID_PARAMETER

	var data := _state.encode()
	var placements: Array = data["placements"]
	var index := placements.find_custom(func(entry: Dictionary) -> bool: return entry["item_id"] == item_id)
	if index == -1:
		return ERR_DOES_NOT_EXIST
	placements.remove_at(index)
	data["revision"] += 1
	var next := SaveState.decode(data, _catalog)
	if next == null:
		return ERR_INVALID_PARAMETER
	return await _save_decoration(next)


func _save_decoration(next: SaveState) -> Error:
	_busy = true
	var error := await _repository.save(next)
	if error == OK:
		_state = next
	elif error == ERR_BUSY:
		await _reload_active_snapshot()
	_busy = false
	return error


func _reload_active_snapshot() -> void:
	var was_active := _state != null
	var result := await _repository.load_state(false)
	_state = _repository.loaded_state if was_active and result == OK else null


func snapshot() -> Dictionary:
	return _state.encode() if _state != null else {}
