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


func refresh_active_snapshot() -> Error:
	if _busy:
		return ERR_BUSY
	if _state == null:
		return ERR_UNCONFIGURED
	_busy = true
	await _reload_active_snapshot()
	_busy = false
	return OK if _state != null else ERR_UNCONFIGURED


func check_episode_launch(episode_id: StringName, replay: bool) -> Error:
	if _busy:
		return ERR_BUSY
	if _state == null:
		return ERR_UNCONFIGURED
	if _catalog.find_episode(episode_id) == null:
		return ERR_INVALID_PARAMETER
	# A launch is based on the latest authoritative snapshot, not on a cached
	# card state. This inspection never writes or repairs either slot.
	var refreshed := await refresh_active_snapshot()
	if refreshed != OK:
		return refreshed
	var desired := ContentCatalog.EpisodeStatus.COMPLETED if replay \
			else ContentCatalog.EpisodeStatus.AVAILABLE
	return OK if _catalog.episode_status(episode_id, _state.encode()) == desired else ERR_BUSY


func complete_episode(episode_id: StringName, replay: bool = false) -> Error:
	if _busy:
		return ERR_BUSY
	if _state == null:
		return ERR_UNCONFIGURED
	var episode := _catalog.find_episode(episode_id)
	if episode == null:
		return ERR_INVALID_PARAMETER
	if replay or _catalog.is_episode_completed(episode_id, _state.encode()):
		# Replay is a fixed launch mode. Even if a concurrent replacement
		# removes the recorded completion, this branch can never commit it.
		_busy = true
		await _reload_active_snapshot()
		_busy = false
		if _state == null:
			return ERR_UNCONFIGURED
		return ERR_ALREADY_EXISTS if _catalog.is_episode_completed(episode_id, _state.encode()) else ERR_BUSY
	if _catalog.episode_status(episode_id, _state.encode()) != ContentCatalog.EpisodeStatus.AVAILABLE:
		return ERR_INVALID_PARAMETER

	var next := SaveState.decode(_state.encode(), _catalog)
	if next == null:
		return ERR_INVALID_DATA
	next.revision += 1
	if episode.activity_id.is_empty():
		next.completed_dialogue_episode_ids.append(episode_id)
	else:
		var activity := _catalog.find_activity(episode.activity_id)
		if activity == null:
			return ERR_INVALID_PARAMETER
		next.completed_activity_ids.append(activity.activity_id)
		next.owned_item_ids.append(activity.reward_item_id)
	# The inspected slots underlying _state are the CAS expectation. A
	# stale eligibility decision cannot write: conflict refreshes the winning
	# snapshot, and any explicit retry must pass the same prerequisite check.
	return await _commit_mutation(next)


func complete_activity(activity_id: StringName, replay: bool = false) -> Error:
	if _busy:
		return ERR_BUSY
	if _state == null:
		return ERR_UNCONFIGURED
	var activity := _catalog.find_activity(activity_id)
	if activity == null:
		return ERR_INVALID_PARAMETER
	var episode := _catalog.find_episode_for_activity(activity_id)
	if episode != null:
		return await complete_episode(episode.episode_id, replay)

	# Keep the existing activity API for standalone legacy/template fixtures.
	# It is subject to the same explicit read-only replay and CAS guarantees.
	if replay or _state.completed_activity_ids.has(activity_id):
		_busy = true
		await _reload_active_snapshot()
		_busy = false
		if _state == null:
			return ERR_UNCONFIGURED
		return ERR_ALREADY_EXISTS if _state.completed_activity_ids.has(activity_id) else ERR_BUSY
	var next := SaveState.decode(_state.encode(), _catalog)
	if next == null:
		return ERR_INVALID_DATA
	next.revision += 1
	next.completed_activity_ids.append(activity_id)
	next.owned_item_ids.append(activity.reward_item_id)
	return await _commit_mutation(next)


func set_color(target: StringName, color_id: StringName) -> Error:
	if _busy:
		return ERR_BUSY
	if _state == null:
		return ERR_UNCONFIGURED
	if not PaintPalette.accepts(_catalog, _state.owned_item_ids, target, color_id):
		return ERR_INVALID_PARAMETER
	var saved := _state.encode()
	if PaintPalette.id_for(saved, target) == color_id:
		# Confirming an untouched swatch must not upgrade a legacy save.
		var refreshed := await refresh_active_snapshot()
		if refreshed != OK:
			return refreshed
		return OK if PaintPalette.id_for(snapshot(), target) == color_id else ERR_BUSY
	var next := SaveState.decode(saved, _catalog)
	if next == null:
		return ERR_INVALID_DATA
	var room_id := _catalog.room.room_id
	var room: Dictionary = next.personalization.get(room_id, {})
	if color_id == PaintPalette.DEFAULTS[target]:
		room.erase(target)
	else:
		room[target] = color_id
	if room.is_empty():
		next.personalization.erase(room_id)
	else:
		next.personalization[room_id] = room
	next.revision += 1
	return await _commit_mutation(next)


func place_item(item_id: StringName, surface_id: StringName, coordinates: Vector2) -> Error:
	if _busy:
		return ERR_BUSY
	if _state == null:
		return ERR_UNCONFIGURED
	var room := _catalog.room
	var item := _catalog.find_item(item_id)
	var surface := room.find_surface(surface_id)
	# SaveState.decode keeps legacy placements readable and does not apply
	# new geometry to untouched records. Only this explicit mutation must
	# pass the same contact/visual/normalized predicate as preview and snap.
	if (not _state.owned_item_ids.has(item_id)
			or not PlacementResolver.is_eligible_coordinates(room, item, surface, coordinates)):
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

	return await _commit_mutation(next)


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
	return await _commit_mutation(next)


func _commit_mutation(next: SaveState) -> Error:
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
