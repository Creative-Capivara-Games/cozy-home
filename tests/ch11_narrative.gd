extends RefCounted

# This protected test is parsed on both sides of the runtime gate. Do not
# statically reference a CH-11 class/property or preload a future resource.
const FIXTURE := preload("res://tests/narrative_fixture.gd")
const DIALOGUE := preload("res://tests/dialogue_contract.gd")
const CATALOG := preload("res://content/first_slice.tres")
const POSTER := &"episode_davi_poster"
const LAKE := &"episode_natalina_lake"
const REHEARSAL := &"episode_davi_rehearsal"
const BROADCAST := &"episode_davi_broadcast"
const CHICA := &"episode_chica_visit"
const LOCKED := 0
const AVAILABLE := 1
const COMPLETED := 2

var _expect: Callable


class GatedRepository extends SaveRepository:
	signal release_write
	var fail_write := false
	var pause_write := false
	var writes := 0
	func save(state: SaveState) -> Error:
		writes += 1
		if pause_write:
			await release_write
		if fail_write:
			return ERR_CANT_CREATE
		return await super.save(state)


func run(tree: SceneTree, expect: Callable) -> void:
	if not FIXTURE.available():
		print("SKIP: CH-11 narrative runtime is not present in this checkout")
		return
	_expect = expect
	_check_graph()
	await _check_migration()
	if FIXTURE.schema_version() == 3:
		await _check_personalization()
	await _check_slot_compatibility()
	_check_invalid_dialogue_ids()
	await _check_progression()
	await _check_conflict_and_failure(tree)
	await _check_hub_and_flow(tree)


func _check(condition: bool, label: String) -> void:
	_expect.call(condition, "CH-11: " + label)


func _episode(id: StringName) -> Resource:
	return CATALOG.call("find_episode", id) as Resource


func _status(id: StringName, snapshot: Dictionary) -> int:
	return int(CATALOG.call("episode_status", id, snapshot))


func _validation(catalog: Resource) -> Array:
	return catalog.call("validate_narrative")


func _check_graph() -> void:
	_check(_validation(CATALOG).is_empty(), "the exact configured narrative graph is valid")
	var npcs: Array = CATALOG.get("npcs")
	var arcs: Array = CATALOG.get("story_arcs")
	var episodes: Array = CATALOG.get("episodes")
	if FIXTURE.has_street():
		_check(npcs.size() == 6 and arcs.size() == 4 and episodes.size() == 5, "Chica joins the five original residents")
		_check(_episode(CHICA).get("activity_id") == &"" and _episode(CHICA).get("host_npc_id") == &"dona_chica", "Chica hosts a dialogue-only visit")
		var homes: Array = CATALOG.get("residences")
		_check(homes.size() == 5 and homes[4].resident_ids.is_empty(), "map ends at the player's home")
		var home: Resource = homes[3]
		var bounds: Rect2 = home.get("house_rect")
		home.set("house_rect", Rect2(-0.1, 0, 0.1, 0.1))
		_check(not _validation(CATALOG).is_empty(), "off-map house rejected")
		home.set("house_rect", bounds)
		var resident_ids: Array = home.get("resident_ids")
		var previous: StringName = resident_ids[0]
		resident_ids[0] = &"davi"
		_check(not _validation(CATALOG).is_empty(), "a house needs the correct resident")
		resident_ids[0] = previous
	else:
		_check(npcs.size() == 5 and arcs.size() == 3 and episodes.size() == 4, "only four approved episodes and supporting NPC identities are configured")
	for id: StringName in [POSTER, LAKE, REHEARSAL, BROADCAST]:
		_check(_episode(id) != null, "stable episode reference exists: " + String(id))
	_check(_episode(POSTER).get("activity_id") == &"davi_show_poster" and _episode(LAKE).get("activity_id") == &"nataliana_lake_creature", "legacy activity IDs are backed by the two root episodes")
	_check(_episode(REHEARSAL).get("activity_id") == &"" and _episode(BROADCAST).get("activity_id") == &"", "dialogue-only episodes have no reward activity")
	var fresh := SaveState.initial(CATALOG).encode()
	_check(_status(POSTER, fresh) == AVAILABLE and _status(LAKE, fresh) == AVAILABLE, "fresh root stories are independent")
	_check(_status(REHEARSAL, fresh) == LOCKED and _status(BROADCAST, fresh) == LOCKED, "fresh continuations are locked")
	_check(_status(&"unknown_episode", fresh) == LOCKED, "unknown episode is never eligible")

	# Change one authored resource at a time and restore it immediately. This
	# deliberately checks the production catalog validator, not a second graph.
	var rehearsal := _episode(REHEARSAL)
	var old: Array = rehearsal.get("prerequisite_episode_ids").duplicate()
	var invalid: Array[StringName] = [&"unknown_episode"]
	rehearsal.set("prerequisite_episode_ids", invalid)
	_check(not _validation(CATALOG).is_empty(), "dangling prerequisite is rejected")
	invalid.assign([REHEARSAL])
	rehearsal.set("prerequisite_episode_ids", invalid)
	_check(not _validation(CATALOG).is_empty(), "self prerequisite is rejected")
	invalid.assign([POSTER, POSTER])
	rehearsal.set("prerequisite_episode_ids", invalid)
	_check(not _validation(CATALOG).is_empty(), "duplicate prerequisite is rejected")
	rehearsal.set("prerequisite_episode_ids", old)
	var poster := _episode(POSTER)
	var old_poster: Array = poster.get("prerequisite_episode_ids").duplicate()
	invalid.assign([REHEARSAL])
	poster.set("prerequisite_episode_ids", invalid)
	_check(not _validation(CATALOG).is_empty(), "episode prerequisite cycle is rejected")
	poster.set("prerequisite_episode_ids", old_poster)
	var old_activity: Array = rehearsal.get("prerequisite_activity_ids").duplicate()
	var activity_edges: Array[StringName] = [&"davi_show_poster"]
	invalid.assign([REHEARSAL])
	poster.set("prerequisite_episode_ids", invalid)
	var empty_episode_edges: Array[StringName] = []
	rehearsal.set("prerequisite_episode_ids", empty_episode_edges)
	rehearsal.set("prerequisite_activity_ids", activity_edges)
	_check(not _validation(CATALOG).is_empty(), "mixed episode/activity cycle is rejected")
	poster.set("prerequisite_episode_ids", old_poster)
	rehearsal.set("prerequisite_episode_ids", old)
	rehearsal.set("prerequisite_activity_ids", old_activity)
	var old_title: StringName = rehearsal.get("title_key")
	rehearsal.set("title_key", &"CH11_NONEXISTENT_TITLE")
	_check(not _validation(CATALOG).is_empty(), "missing localized title is rejected")
	rehearsal.set("title_key", old_title)
	var old_participants: Array = rehearsal.get("participant_npc_ids").duplicate()
	var sole_host: Array[StringName] = [&"davi"]
	rehearsal.set("participant_npc_ids", sole_host)
	_check(not _validation(CATALOG).is_empty(), "speakers must be registered participants")
	rehearsal.set("participant_npc_ids", old_participants)
	var old_id: StringName = rehearsal.get("episode_id")
	rehearsal.set("episode_id", POSTER)
	_check(not _validation(CATALOG).is_empty(), "duplicate episode ID is rejected")
	rehearsal.set("episode_id", old_id)
	var old_reward: StringName = CATALOG.find_activity(&"nataliana_lake_creature").reward_item_id
	CATALOG.find_activity(&"nataliana_lake_creature").reward_item_id = &"framed_show_poster"
	_check(not _validation(CATALOG).is_empty(), "duplicate reward mapping is rejected")
	CATALOG.find_activity(&"nataliana_lake_creature").reward_item_id = old_reward
	_check(_validation(CATALOG).is_empty(), "authored graph restored after negative cases")


func _fixture(lake: bool = false, dialogues: Variant = null) -> Dictionary:
	var data := SaveState.initial(CATALOG).encode()
	data.erase("personalization")
	data["schema_version"] = 1 if dialogues == null else 2
	if dialogues == null:
		data.erase("completed_dialogue_episode_ids")
	else:
		data["completed_dialogue_episode_ids"] = dialogues
	data["revision"] = 7
	var owned: Array = data["owned_item_ids"]
	owned.append(&"framed_show_poster")
	var activities: Array = data["completed_activity_ids"]
	activities.append(&"davi_show_poster")
	if lake:
		owned.append(&"vintage_figure")
		activities.append(&"nataliana_lake_creature")
	data["placements"] = [{"item_id": "sofa", "room_id": "living_room", "surface_id": "floor", "x": 0.5, "y": 0.8, "order": 3}]
	return data


func _semantic(data: Dictionary) -> Dictionary:
	return JSON.parse_string(JSON.stringify(data)) as Dictionary


func _path(name: String) -> String:
	return "user://ch11-" + name


func _slots(directory: String) -> Array[String]:
	return [FileAccess.get_file_as_string(directory.path_join(SaveRepository.CURRENT)),
		FileAccess.get_file_as_string(directory.path_join(SaveRepository.BACKUP))]


func _seed(directory: String, current: String, backup: String) -> bool:
	if DirAccess.make_dir_recursive_absolute(directory) != OK:
		return false
	for entry: Array in [[SaveRepository.CURRENT, current], [SaveRepository.BACKUP, backup]]:
		var file := FileAccess.open(directory.path_join(entry[0]), FileAccess.WRITE)
		if file == null:
			return false
		file.store_string(entry[1])
		file.close()
	return true


func _new(directory: String) -> GameSession:
	DirAccess.make_dir_recursive_absolute(directory)
	return GameSession.new(CATALOG, SaveRepository.new(CATALOG, directory))


func _check_migration() -> void:
	var directory := _path("migration")
	var old := _fixture(true)
	var raw := JSON.stringify(old, "\t")
	var backup := JSON.stringify(_fixture(false))
	_check(_seed(directory, raw, backup), "seed noncanonical v1 bytes in both slots")
	var session := _new(directory)
	_check(await session.continue_game() == OK, "valid v1 Continue succeeds")
	var snapshot := session.snapshot()
	var upgraded := old.duplicate(true)
	upgraded.schema_version = FIXTURE.schema_version()
	if upgraded.schema_version == 3:
		upgraded.personalization = {}
	upgraded.completed_dialogue_episode_ids = []
	_check(_semantic(snapshot) == _semantic(upgraded), "v1 upgrades in memory preserving ownership, placement and revision")
	_check(_slots(directory) == [raw, backup], "loading v1 does not rewrite either slot")
	_check(_status(POSTER, snapshot) == COMPLETED and _status(LAKE, snapshot) == COMPLETED, "legacy roots are derived, never double-stored")
	_check(_status(REHEARSAL, snapshot) == AVAILABLE and _status(BROADCAST, snapshot) == AVAILABLE, "both continuations unlock from existing activity completions")
	_check(await session.call("check_episode_launch", POSTER, true) == OK, "existing root supports read-only launch")
	_check(await session.call("complete_episode", POSTER, true) == ERR_ALREADY_EXISTS and _slots(directory) == [raw, backup], "legacy replay leaves original schema and bytes intact")
	_check(await session.call("complete_episode", REHEARSAL, false) == OK, "next successful mutation persists dialogue completion")
	var expected := upgraded.duplicate(true)
	expected.revision += 1
	expected.completed_dialogue_episode_ids = [String(REHEARSAL)]
	var committed := _slots(directory)
	_check(JSON.parse_string(committed[0]) == _semantic(expected), "first mutation is exactly current schema revision +1 with no additional reward or placement change")
	_check(committed[1] == raw, "original v1 primary becomes exact previous backup")
	var reopened := _new(directory)
	_check(await reopened.continue_game() == OK and _semantic(reopened.snapshot()) == _semantic(expected), "mixed current/v1 slots reload with committed progress")
	_check(await reopened.call("complete_episode", REHEARSAL, true) == ERR_ALREADY_EXISTS and _slots(directory) == committed, "dialogue replay is read-only after reload")


func _check_personalization() -> void:
	var palette: Script = load(FIXTURE.PALETTE)
	var local_paint := preload("res://tests/room_geometry_fixture.gd").has_local_paint()
	var unsupported := &"vintage_figure" if local_paint else &"plant"
	_check(palette.IDS == [&"cream", &"peach", &"coral", &"honey", &"sage", &"lagoon", &"sky", &"lilac"]
			and palette.COLORS.size() == 8, "palette has eight stable identifiers and swatches")
	var directory := _path("personalization")
	var old := _fixture(true, [String(REHEARSAL)])
	var raw := JSON.stringify(old, "\t")
	var backup := JSON.stringify(_fixture())
	_check(_seed(directory, raw, backup), "seed v2 with dialogue, items and a placement")
	var repository := GatedRepository.new(CATALOG, directory)
	var game := GameSession.new(CATALOG, repository)
	var rival := _new(directory)
	_check(await game.continue_game() == OK and await rival.continue_game() == OK, "two sessions load v2")
	var expected := old.duplicate(true)
	expected.schema_version = 3
	expected.personalization = {}
	_check(_semantic(game.snapshot()) == _semantic(expected)
			and palette.id_for(game.snapshot(), &"wall") == &"cream"
			and palette.id_for(game.snapshot(), &"sofa") == &"coral", "v2 acquires default colors in memory")
	_check(await game.call("set_color", &"wall", &"cream") == OK
			and await game.call("set_color", unsupported, &"sky") == ERR_INVALID_PARAMETER
			and await game.call("set_color", &"sofa", &"unknown") == ERR_INVALID_PARAMETER
			and _slots(directory) == [raw, backup], "unchanged or invalid colors do not migrate v2")
	repository.fail_write = true
	_check(await game.call("set_color", &"wall", &"sage") == ERR_CANT_CREATE
			and _semantic(game.snapshot()) == _semantic(expected) and _slots(directory) == [raw, backup],
			"failed color commit leaves the room, revision and both slots intact")
	repository.fail_write = false
	expected.personalization = {"living_room": {"wall": "sage"}}
	expected.revision += 1
	_check(await game.call("set_color", &"wall", &"sage") == OK
			and _semantic(game.snapshot()) == _semantic(expected) and _slots(directory)[1] == raw,
			"first confirmed paint adopts v3, changing only color and revision with exact v2 backup")
	var winner := _slots(directory)
	_check(await rival.call("set_color", &"sofa", &"sky") == ERR_BUSY
			and _semantic(rival.snapshot()) == _semantic(expected) and _slots(directory) == winner,
			"stale color mutation adopts the winning palette without overwriting it")
	_check(await rival.call("set_color", &"sofa", &"sky") == OK
			and await rival.return_item(&"sofa") == OK
			and await rival.place_item(&"sofa", &"floor", Vector2(0.5, 0.5)) == OK,
			"explicit retry colors sofa before storing and repositioning")
	_check(await game.continue_game() == OK and palette.color_for(game.snapshot(), &"sofa") == palette.COLORS[6]
			and palette.color_for(game.snapshot(), &"wall") == palette.COLORS[4],
			"both overrides survive reposition and reload")
	var detached := game.snapshot()
	detached.personalization.living_room.clear()
	_check(palette.id_for(game.snapshot(), &"wall") == &"sage", "preview cannot mutate saved colors")
	_check(await game.call("set_color", &"wall", &"cream") == OK
			and palette.id_for(game.snapshot(), &"sofa") == &"sky"
			and await game.call("set_color", &"sofa", &"coral") == OK
			and game.snapshot().personalization == {}, "restoring individual colors removes only their overrides")
	if local_paint:
		var untouched := _slots(directory)
		_check(await game.call("set_color", &"cabinet", &"sky") == ERR_INVALID_PARAMETER
				and await game.call("set_color", &"cabinet", &"") == ERR_INVALID_PARAMETER
				and await game.call("set_color", &"wall", &"") == ERR_INVALID_PARAMETER
				and _slots(directory) == untouched, "unowned finishes and invalid resets cannot write")
		repository.fail_write = true
		_check(await game.call("set_color", &"plant", &"sky") == ERR_CANT_CREATE
				and game.snapshot().personalization == {} and _slots(directory) == untouched,
				"failed pot finish preserves both slots")
		repository.fail_write = false
		_check(await game.call("set_color", &"plant", &"sky") == OK
				and await game.call("set_color", &"floor_lamp", &"honey") == OK
				and await game.call("set_color", &"fixed_shelf", &"sage") == OK
				and await game.continue_game() == OK, "starter finishes survive a save round trip")
		var colors := game.snapshot()
		_check(await rival.call("set_color", &"fixed_shelf", &"sky") == ERR_BUSY
				and rival.snapshot() == colors, "stale shelf paint adopts all winning finishes")
		_check(palette.id_for(colors, &"plant") == &"sky" and palette.id_for(colors, &"floor_lamp") == &"honey"
				and palette.id_for(colors, &"fixed_shelf") == &"sage"
				and colors.placements == detached.placements, "three independent finishes preserve exact poses")
		_check(await game.call("set_color", &"plant", &"") == OK
				and await game.continue_game() == OK and not game.snapshot().personalization.living_room.has("plant")
				and palette.id_for(game.snapshot(), &"floor_lamp") == &"honey",
				"Original removes only the selected pot override")
	for invalid in [null, [], {"attic": {}}, {"living_room": 2}, {"living_room": {"sofa": 3}},
			{"living_room": {"plant": ""}}, {"living_room": {"cabinet": "sky"}},
			{"living_room": {unsupported: "sky"}}, {"living_room": {"wall": "unknown"}}]:
		var data := expected.duplicate(true)
		data.personalization = invalid
		_check(SaveState.decode(data, CATALOG) == null, "invalid v3 palette rejected: " + str(invalid))


func _check_slot_compatibility() -> void:
	var v1 := JSON.stringify(_fixture(), "\t")
	var v2 := JSON.stringify(_fixture(true, [String(REHEARSAL)]), "\t")
	var future := JSON.stringify({"schema_version": 99, "future": true})
	var cases := [[v1, v1, true], [v2, v1, true], [v2, v2, true], ["{", v1, true], ["{", v2, true],
		[v1, v2, false], [v1, future, false], [v2, future, false], [future, v1, false], [future, v2, false], ["{", future, false]]
	if FIXTURE.schema_version() == 3:
		var painted := _fixture(true, [String(REHEARSAL)])
		painted.schema_version = 3
		painted.personalization = {"living_room": {"sofa": "lagoon"}}
		var v3 := JSON.stringify(painted, "\t")
		cases.append_array([[v3, v1, true], [v3, v2, true], [v3, v3, true], ["{", v3, true],
				[v1, v3, false], [v2, v3, false], [future, v3, false], [v3, future, false]])
	for index in cases.size():
		var entry: Array = cases[index]
		var directory := _path("slots-" + str(index))
		_check(_seed(directory, entry[0], entry[1]), "slot compatibility fixture " + str(index))
		var repository := SaveRepository.new(CATALOG, directory)
		var session := GameSession.new(CATALOG, repository)
		var result := await session.continue_game()
		_check((result == OK) == entry[2], "slot compatibility result " + str(index))
		if entry[2]:
			var primary: String = entry[1] if entry[0] == "{" else entry[0]
			_check(_slots(directory) == [primary, entry[1]], "compatible slots preserve or recover exact bytes " + str(index))
		else:
			_check(repository.status == SaveRepository.Status.NEWER and session.replacement_token().is_empty(), "blocked pair is not exposed for replacement " + str(index))
			_check(await session.start_new_game() != OK and _slots(directory) == [entry[0], entry[1]], "blocked pair refuses New Game and preserves bytes " + str(index))


func _check_invalid_dialogue_ids() -> void:
	var valid := _fixture(true, [String(REHEARSAL)])
	_check(SaveState.decode(valid, CATALOG) != null, "valid v2 accepts a known dialogue episode")
	for invalid in [[String(REHEARSAL), String(REHEARSAL)], [String(POSTER)], ["unknown_episode"], [1], {}, true, null]:
		var data := valid.duplicate(true)
		data.completed_dialogue_episode_ids = invalid
		_check(SaveState.decode(data, CATALOG) == null, "invalid v2 dialogue completion rejected: " + str(invalid))
	valid.erase("completed_dialogue_episode_ids")
	_check(SaveState.decode(valid, CATALOG) == null, "v2 requires its dialogue field")


func _check_progression() -> void:
	for first: StringName in [POSTER, LAKE]:
		var directory := _path("order-" + String(first))
		var session := _new(directory)
		_check(await session.start_new_game() == OK, "fresh story order fixture " + String(first))
		var initial := _slots(directory)
		_check(await session.call("check_episode_launch", BROADCAST, false) != OK and await session.call("complete_episode", BROADCAST, false) != OK and _slots(directory) == initial, "locked story cannot be launched or completed")
		_check(await session.call("complete_episode", first, false) == OK, "either root can be completed first: " + String(first))
		var second: StringName = LAKE if first == POSTER else POSTER
		_check(_status(first, session.snapshot()) == COMPLETED and _status(second, session.snapshot()) == AVAILABLE, "first root never excludes the other")
		_check(_status(REHEARSAL, session.snapshot()) == (AVAILABLE if first == POSTER else LOCKED), "rehearsal needs poster, not lake")
		_check(_status(BROADCAST, session.snapshot()) == LOCKED, "broadcast needs both roots")
		if FIXTURE.has_street():
			_check(_status(CHICA, session.snapshot()) == LOCKED, "Chica stays locked after either first visit")
		_check(await session.call("complete_episode", second, false) == OK, "second root completes independently")
		var before := session.snapshot()
		_check(_status(REHEARSAL, before) == AVAILABLE and _status(BROADCAST, before) == AVAILABLE, "both Davi stories are independently available after roots")
		_check(await session.call("complete_episode", BROADCAST, false) == OK, "cross-character broadcast can finish before rehearsal")
		_check(await session.call("complete_episode", REHEARSAL, false) == OK, "rehearsal remains independently eligible")
		var finished := session.snapshot()
		_check(finished.revision == before.revision + 2 and finished.owned_item_ids == before.owned_item_ids and finished.completed_activity_ids == before.completed_activity_ids, "two rewardless dialogues change only narrative completion and revision")
		_check(finished.get("completed_dialogue_episode_ids") == [BROADCAST, REHEARSAL], "only dialogue-only IDs are persisted")
		var stable := _slots(directory)
		_check(await session.call("complete_episode", BROADCAST, true) == ERR_ALREADY_EXISTS and _slots(directory) == stable, "finished cross-character replay does not write")
		if FIXTURE.has_street():
			_check(_status(CHICA, before) == AVAILABLE, "both challenges unlock Chica independently")
			_check(await session.call("complete_episode", CHICA, false) == OK, "Chica visit commits")
			var after := session.snapshot()
			_check(_status(CHICA, after) == COMPLETED and after.owned_item_ids == before.owned_item_ids, "no extra items awarded for the introduction")
			var bytes := _slots(directory)
			_check(await session.call("complete_episode", CHICA, true) == ERR_ALREADY_EXISTS and _slots(directory) == bytes, "revisiting Chica preserves both save slots")


func _check_conflict_and_failure(tree: SceneTree) -> void:
	var directory := _path("conflict")
	var raw := JSON.stringify(_fixture(true))
	_check(_seed(directory, raw, raw), "seed dialogue transaction conflict fixture")
	var repository := GatedRepository.new(CATALOG, directory)
	var first := GameSession.new(CATALOG, repository)
	var rival := _new(directory)
	_check(await first.continue_game() == OK and await rival.continue_game() == OK, "two sessions inspect the same v1 slots")
	repository.fail_write = true
	var observed := _slots(directory)
	_check(await first.call("complete_episode", REHEARSAL, false) != OK and _slots(directory) == observed and _status(REHEARSAL, first.snapshot()) == AVAILABLE, "failed dialogue commit preserves eligibility, revision and bytes")
	repository.fail_write = false
	repository.pause_write = true
	var outcomes: Array[int] = []
	var complete := func() -> void: outcomes.append(await first.call("complete_episode", REHEARSAL, false))
	complete.call()
	_check(outcomes.is_empty() and _slots(directory) == observed, "dialogue acknowledgement waits for durable commit")
	complete.call()
	_check(outcomes == [ERR_BUSY], "overlapping acknowledgement is rejected")
	_check(await rival.call("complete_episode", BROADCAST, false) == OK, "other session wins with cross-character completion")
	var winner := _slots(directory)
	repository.pause_write = false
	repository.release_write.emit()
	await tree.process_frame
	_check(outcomes.size() == 2 and outcomes.count(OK) == 0 and _slots(directory) == winner, "stale CAS cannot overwrite the winner")
	_check(_semantic(first.snapshot()) == _semantic(rival.snapshot()) and _status(REHEARSAL, first.snapshot()) == AVAILABLE, "conflict refreshes the authoritative snapshot")
	_check(await first.call("complete_episode", REHEARSAL, false) == OK, "explicit eligible retry commits once")
	_check(await rival.continue_game() == OK, "competing session reloads recorded dialogue")
	_check(await first.call("check_episode_launch", REHEARSAL, true) == OK, "dialogue replay can be launched explicitly")
	_check(await rival.start_new_game(rival.replacement_token()) == OK, "external reset removes dialogue completion")
	var replacement := _slots(directory)
	_check(await first.call("complete_episode", REHEARSAL, true) != OK and _slots(directory) == replacement, "stale replay cannot become a new completion after reset")
	_check(await first.call("complete_episode", REHEARSAL, true) != OK and _slots(directory) == replacement, "repeated stale replay is still read-only")
	_check(_status(REHEARSAL, first.snapshot()) == LOCKED, "refreshed reset state locks rehearsal")


func _check_hub_and_flow(tree: SceneTree) -> void:
	var directory := _path("ui")
	var raw := JSON.stringify(_fixture())
	_check(_seed(directory, raw, raw), "seed compact narrative hub fixture")
	var repository := GatedRepository.new(CATALOG, directory)
	var session := GameSession.new(CATALOG, repository)
	_check(await session.continue_game() == OK, "hub fixture loads legacy progress")
	var host := Control.new()
	host.size = Vector2(360, 568)
	tree.root.add_child(host)
	var hub := preload("res://scenes/activities/neighborhood.tscn").instantiate() as Control
	hub.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	host.add_child(hub)
	hub.call("populate", CATALOG, session.snapshot())
	await tree.process_frame
	var cards := hub.get_node("%Encounters")
	if FIXTURE.has_street():
		_check(cards.get_child_count() == 5, "five addresses on the street")
		for width in [320, 336, 400]:
			host.size.x = width
			await tree.process_frame
			await tree.process_frame
			var last := Rect2()
			for node in cards.get_children():
				var card := node as Control
				_check(not card.get_rect().intersects(last) and card.position.x >= 0 and card.get_rect().end.x <= width,
						"no overlap or clipping of map signs at " + str(width))
				last = card.get_rect()
		for index in [2, 3]:
			_check(cards.get_child(index).get_node("Encounter/Activity").disabled, "locked house cannot launch its visit")
	else:
		_check(cards.get_child_count() == 2, "hub groups the two lead characters rather than activities")
	var first_card := cards.get_child(0)
	var more := first_card.get_node("Encounter/MoreStories" if FIXTURE.has_street() else "Encounter/Header/MoreStories") as Button
	var extras := first_card.get_node("Encounter/Episodes") as Control
	var rehearsal := extras.get_node("Episode_" + String(REHEARSAL)) as Button
	var broadcast := extras.get_node("Episode_" + String(BROADCAST)) as Button
	_check(more != null and more.visible and not extras.visible, "initial root buttons remain compact; additional stories are disclosed")
	more.button_down.emit()
	hub.call("cancel_interaction")
	more.pressed.emit()
	_check(not extras.visible, "stale disclosure release after cancellation does nothing")
	DIALOGUE.activate(more)
	_check(extras.visible and not rehearsal.disabled and broadcast.disabled, "disclosure shows rehearsal available and broadcast locked")
	var locked_status := extras.get_node("Status_" + String(BROADCAST)) as Label
	_check(TranslationServer.translate(locked_status.text).contains("Antes:") and TranslationServer.translate(locked_status.text).contains("lago"), "locked prerequisite gives a non-spoiler hint")
	_check(await session.call("complete_episode", LAKE, false) == OK, "other root commits a reward")
	hub.call("refresh", session.snapshot())
	_check(not broadcast.disabled and extras.visible, "refresh unlocks the same control without replacing disclosure state")
	var requests: Array[StringName] = []
	hub.connect("episode_requested", func(id: StringName) -> void: requests.append(id))
	rehearsal.button_down.emit()
	hub.call("cancel_interaction")
	rehearsal.pressed.emit()
	_check(requests.is_empty(), "cancelled episode press cannot launch")
	DIALOGUE.activate(rehearsal)
	_check(requests == [REHEARSAL], "one fresh release selects an episode")
	if FIXTURE.has_street():
		DIALOGUE.activate(more)
		_check(not extras.visible, "folding the extra stories reveals the street")
		var houses: Array = hub.get("_houses").values()
		_check(houses.size() == 5, "each house illustration is interactive")
		for index in [2, 3]:
			var target := houses[index] as TextureButton
			_check(not target.disabled and target.visible, "both challenges open the remaining houses")
			target.button_down.emit()
			target.pressed.emit()
		_check(requests == [REHEARSAL, BROADCAST, CHICA], "house shortcuts launch Bia's shared story and Chica's introduction")
		var home_requests: Array[bool] = []
		hub.get_node("%ToHome").pressed.connect(func() -> void: home_requests.append(true))
		houses[4].button_down.emit()
		hub.get_node("Street").scroll_started.emit()
		houses[4].pressed.emit()
		_check(home_requests.is_empty(), "scrolling from a pressed house cancels the pending tap")
		houses[4].button_down.emit()
		houses[4].pressed.emit()
		_check(home_requests == [true], "player's house returns to decoration")
	hub.hide()
	var flow := preload("res://scenes/activities/activity_flow.tscn").instantiate() as Control
	flow.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	host.add_child(flow)
	var presenter := flow.get_node("%DialoguePresenter") as Control
	var advance := presenter.get_node("%Advance") as Button
	var primary := flow.get_node("%Primary") as Button
	var back := flow.get_node("%Back") as Button
	var message := flow.get_node("%Message") as Label
	var episode := _episode(REHEARSAL)
	var sequence: Resource = CATALOG.call("effective_setup_dialogue", REHEARSAL)
	var lines: Array = sequence.get("lines")
	var before := _slots(directory)
	var exits: Array[StringName] = []
	flow.connect("exit_requested", func(id: StringName) -> void: exits.append(id))
	flow.call("present_episode", episode, CATALOG, session, false)
	_check(presenter.visible and advance.text == "DIALOGUE_NEXT", "dialogue-only episode presents a standalone sequence")
	DIALOGUE.activate(advance)
	DIALOGUE.activate(back)
	_check(exits == [REHEARSAL] and _slots(directory) == before, "Back before the final acknowledgement writes nothing")
	flow.call("present_episode", episode, CATALOG, session, false)
	for index in lines.size():
		var line: Resource = lines[index]
		_check(presenter.get_node("%Speaker").text == line.get("speaker_name_key") and presenter.get_node("%DialogueText").text == line.get("text_key"), "dialogue line order and speaker " + str(index))
		if index < lines.size() - 1:
			DIALOGUE.activate(advance)
	_check(advance.text == "DIALOGUE_FINISH" and _slots(directory) == before, "only final acknowledgement can submit dialogue progress")
	advance.button_down.emit()
	flow.call("cancel_interaction")
	advance.pressed.emit()
	_check(_slots(directory) == before and presenter.visible, "cancelled final acknowledgement writes nothing")
	repository.fail_write = true
	DIALOGUE.activate(advance)
	await tree.process_frame
	_check(message.text == "SHELL_ACTIVITY_SAVE_FAILED" and primary.visible and _slots(directory) == before, "failed completion exposes explicit Retry and no success result")
	repository.fail_write = false
	primary.button_down.emit()
	flow.call("cancel_interaction")
	primary.pressed.emit()
	_check(_slots(directory) == before, "cancelled Retry release cannot commit dialogue")
	DIALOGUE.activate(primary)
	await tree.process_frame
	_check(message.text == "SHELL_EPISODE_COMPLETED_MESSAGE" and _status(REHEARSAL, session.snapshot()) == COMPLETED, "successful retry shows the durable dialogue result")
	var committed := _slots(directory)
	DIALOGUE.activate(primary)
	_check(exits == [REHEARSAL, REHEARSAL] and _slots(directory) == committed, "return from result does not write again")
	flow.call("present_episode", episode, CATALOG, session, true)
	for index in lines.size():
		DIALOGUE.activate(advance)
	await tree.process_frame
	_check(message.text == "SHELL_EPISODE_ALREADY_COMPLETED" and _slots(directory) == committed, "replay result acknowledges completion without changing slots")
	DIALOGUE.activate(primary)
	flow.call("present_episode", episode, CATALOG, session, true)
	var rival := _new(directory)
	_check(await rival.continue_game() == OK and await rival.start_new_game(rival.replacement_token()) == OK, "replacement during open dialogue replay succeeds elsewhere")
	var replacement := _slots(directory)
	for index in lines.size():
		DIALOGUE.activate(advance)
	await tree.process_frame
	_check(message.text == "SHELL_SAVE_CHANGED" and not primary.visible and _slots(directory) == replacement, "stale dialogue replay has only a safe exit and preserves reset bytes")
	DIALOGUE.activate(back)
	host.queue_free()
	await tree.process_frame
