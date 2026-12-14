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
	upgraded.schema_version = 2
	upgraded.completed_dialogue_episode_ids = []
	_check(_semantic(snapshot) == _semantic(upgraded), "v1 maps to v2 in memory preserving ownership, placement and revision")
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
	_check(JSON.parse_string(committed[0]) == _semantic(expected), "first mutation is exactly v2 revision +1 with no additional reward or placement change")
	_check(committed[1] == raw, "original v1 primary becomes exact previous backup")
	var reopened := _new(directory)
	_check(await reopened.continue_game() == OK and _semantic(reopened.snapshot()) == _semantic(expected), "mixed v2/v1 slots reload with committed progress")
	_check(await reopened.call("complete_episode", REHEARSAL, true) == ERR_ALREADY_EXISTS and _slots(directory) == committed, "dialogue replay is read-only after reload")


func _check_slot_compatibility() -> void:
	var v1 := JSON.stringify(_fixture(), "\t")
	var v2 := JSON.stringify(_fixture(true, [String(REHEARSAL)]), "\t")
	var future := JSON.stringify({"schema_version": 99, "future": true})
	var cases := [[v1, v1, true], [v2, v1, true], [v2, v2, true], ["{", v1, true], ["{", v2, true],
		[v1, v2, false], [v1, future, false], [v2, future, false], [future, v1, false], [future, v2, false], ["{", future, false]]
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
	_check(cards.get_child_count() == 2, "hub groups the two lead characters rather than activities")
	var first_card := cards.get_child(0)
	var more := first_card.get_node("Encounter/Header/MoreStories") as Button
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
