class_name GameSession
extends RefCounted

var _catalog: ContentCatalog
var _repository: SaveRepository
var _state: SaveState
var _busy := false
var _undo_from: SaveState
var _undo_to: SaveState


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
	var state := SaveState.initial_mel() if _repository.mel_profile else SaveState.initial(_catalog)
	if _repository.loaded_state != null:
		state.revision = _repository.loaded_state.revision + 1
		# A reset retains the schema of the prior backup (rollback protection).
		state.version = _repository.loaded_state.version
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


func save_mel(layout: Dictionary) -> Error:
	if _busy:
		return ERR_BUSY
	if _state == null or not _repository.mel_profile:
		return ERR_UNCONFIGURED
	if _state.mel == layout:
		return OK
	var data := _state.encode()
	data.mel = layout
	data.revision += 1
	var next := SaveState.decode(data, _catalog)
	if next == null:
		return ERR_INVALID_DATA
	return await _commit_mutation(next)


func set_color(target: StringName, color_id: StringName) -> Error:
	if _busy:
		return ERR_BUSY
	if _state == null:
		return ERR_UNCONFIGURED
	if _repository.mel_profile:
		return ERR_INVALID_PARAMETER
	# Only the editor may use an empty ID to clear an authored finish.
	# The decoder still requires a known swatch for every saved override.
	if color_id.is_empty():
		if not PaintPalette.ORIGINALS.has(target) \
				or not PaintPalette.can_save_target(_catalog, _state.owned_item_ids, target):
			return ERR_INVALID_PARAMETER
	elif not PaintPalette.accepts(_catalog, _state.owned_item_ids, target, color_id):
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


## Only the explicitly moved item changes coordinate systems. In particular,
## a child keeps its local offset when its owner moves onto the grid.
func place_grid(item_id: StringName, surface_id: StringName, cell: Vector2i) -> Error:
	if _busy:
		return ERR_BUSY
	if _state == null:
		return ERR_UNCONFIGURED
	if _repository.mel_profile:
		return ERR_INVALID_PARAMETER
	var data := _state.encode()
	if not data.owned_item_ids.has(item_id):
		var fixture := _catalog.room.movable_fixture(item_id)
		if fixture == null or not fixture.starts_stored:
			return ERR_INVALID_PARAMETER
		data.owned_item_ids.append(item_id)
	var grid: Dictionary = data.get("grid", {})
	var destination := {"surface_id": surface_id, "column": cell.x, "row": cell.y}
	var prior: Dictionary = grid.get(item_id, {})
	if (not prior.is_empty() and prior.surface_id == surface_id
			and int(prior.column) == cell.x and int(prior.row) == cell.y):
		return OK
	var furniture: Dictionary = data.get("furniture", {})
	furniture.erase(item_id)
	data.placements = data.placements.filter(func(entry: Dictionary) -> bool:
		return entry.item_id != item_id)
	grid[item_id] = destination
	data.grid = grid
	data.schema_version = SaveState.GRID_VERSION
	# Decode validates the complete layout again, independent of the UI.
	return await _commit_furniture(data, furniture)


func place_item(item_id: StringName, surface_id: StringName, coordinates: Vector2) -> Error:
	if _busy:
		return ERR_BUSY
	if _state == null:
		return ERR_UNCONFIGURED
	if _state.version >= SaveState.GRID_VERSION:
		return ERR_INVALID_PARAMETER
	if _catalog.room.movable_fixture(item_id) != null:
		return await _move_fixture(item_id, surface_id, coordinates)
	var next := _with_decoration(item_id, surface_id, coordinates)
	if next == null:
		return ERR_INVALID_PARAMETER
	return await _commit_mutation(next)


func can_place_decoration(id: StringName, surface_id: StringName, coords: Vector2) -> bool:
	return _state != null and _state.version < SaveState.GRID_VERSION and _with_decoration(id, surface_id, coords) != null


func _with_decoration(item_id: StringName, surface_id: StringName, coordinates: Vector2) -> SaveState:
	var projected := FurnitureLayout.project(_catalog, _state.furniture, _state.placements)
	if projected == null:
		return null
	var room := projected.room
	var item := _catalog.find_item(item_id)
	var surface := room.find_surface(surface_id)
	# SaveState.decode keeps legacy placements readable and does not apply
	# new geometry to untouched records. Only this explicit mutation must
	# pass the same contact/visual/normalized predicate as preview and snap.
	if (not _state.owned_item_ids.has(item_id)
			or not PlacementResolver.is_eligible_coordinates(room, item, surface, coordinates)
			or not FurnitureLayout.display_has_space(projected, _state.placements, item, surface, coordinates)):
		return null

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
	return SaveState.decode(data, _catalog)



func _move_fixture(id: StringName, mount_id: StringName, coords: Vector2) -> Error:
	var fixture := _catalog.room.movable_fixture(id)
	if ((not fixture.starts_stored and not _state.owned_item_ids.has(id)) or fixture.mount_surface_id != mount_id
			or not coords.is_finite() or coords.x < 0 or coords.x >= 1 or coords.y < 0 or coords.y >= 1):
		return ERR_INVALID_PARAMETER
	var mount := _catalog.room.find_surface(mount_id)
	var current := FurnitureLayout.project(_catalog, _state.furniture, _state.placements)
	var pivot := current.room.fixed_anchor(id)
	if pivot.is_finite() and pivot.is_equal_approx(mount.anchor_at(coords)):
		return OK
	var data := _state.encode()
	if not data.owned_item_ids.has(id):
		data.owned_item_ids.append(id)
	var furniture: Dictionary = data.get("furniture", {})
	furniture[id] = {"surface_id": mount_id, "x": coords.x, "y": coords.y}
	return await _commit_furniture(data, furniture)


func _commit_furniture(data: Dictionary, furniture: Dictionary) -> Error:
	data.schema_version = maxi(data.schema_version, SaveState.FURNITURE_VERSION)
	data.furniture = furniture
	data.revision += 1
	var next := SaveState.decode(data, _catalog)
	if next == null:
		return ERR_INVALID_PARAMETER
	var previous := _state
	var result := await _commit_mutation(next)
	if result == OK:
		_undo_from = next
		_undo_to = previous
	return result


func can_undo_furniture() -> bool:
	return not _busy and _state != null and _state == _undo_from


func undo_furniture() -> Error:
	if not can_undo_furniture():
		return ERR_BUSY
	var data := _undo_to.encode()
	data.revision = _state.revision + 1
	data.schema_version = _state.version
	if _state.version == SaveState.GRID_VERSION:
		data.grid = _undo_to.grid.duplicate(true)
	data.furniture = _undo_to.furniture.duplicate(true)
	var next := SaveState.decode(data, _catalog)
	if next == null:
		return ERR_INVALID_DATA
	return await _commit_mutation(next)


func return_item(item_id: StringName, include_contents := false) -> Error:
	if _busy:
		return ERR_BUSY
	if _state == null:
		return ERR_UNCONFIGURED
	if _repository.mel_profile:
		return ERR_INVALID_PARAMETER
	var fixture := _catalog.room.movable_fixture(item_id)
	if fixture != null:
		if (not _state.owned_item_ids.has(item_id)
				or (fixture.starts_stored and not _state.furniture.has(item_id) and not _state.grid.has(item_id))
				or _state.furniture.get(item_id, {}).get("stored", false)):
			return ERR_INVALID_PARAMETER
		var saved := _state.encode()
		var furniture: Dictionary = saved.get("furniture", {})
		var retained: Array = saved.placements.filter(func(entry: Dictionary) -> bool:
			return entry.surface_id != fixture.display_surface_id)
		if not include_contents and retained.size() != saved.placements.size():
			return ERR_INVALID_PARAMETER
		var grid: Dictionary = saved.get("grid", {})
		grid.erase(item_id)
		for child: StringName in grid.keys():
			if grid[child].surface_id == fixture.display_surface_id:
				if not include_contents:
					return ERR_INVALID_PARAMETER
				grid.erase(child)
		saved.placements = retained
		furniture[item_id] = {"stored": true}
		return await _commit_furniture(saved, furniture)
	if (_catalog.find_item(item_id) == null or not _state.owned_item_ids.has(item_id)
			or _catalog.room.fixed_item_ids.has(item_id)):
		return ERR_INVALID_PARAMETER

	var data := _state.encode()
	var placements: Array = data["placements"]
	var index := placements.find_custom(func(entry: Dictionary) -> bool: return entry["item_id"] == item_id)
	if index != -1:
		placements.remove_at(index)
	elif not data.get("grid", {}).erase(item_id):
		return ERR_DOES_NOT_EXIST
	if _state.version == SaveState.GRID_VERSION:
		return await _commit_furniture(data, data.furniture)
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
