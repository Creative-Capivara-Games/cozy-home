extends RefCounted

const CATALOG := preload("res://content/first_slice.tres")
const FLOW_PATH := "res://scenes/activities/activity_flow.tscn"
const NEIGHBORHOOD_PATH := "res://scenes/activities/neighborhood.tscn"
const SHELL_PATH := "res://scenes/shell/game_shell.tscn"
const DIRECTORY := "user://activity-integration"
const DIALOGUE := preload("res://tests/dialogue_contract.gd")
const NARRATIVE := preload("res://tests/narrative_fixture.gd")


class GatedRepository extends SaveRepository:
	signal release_write
	var pause_write := false
	var fail_write := false

	func save(state: SaveState) -> Error:
		if pause_write:
			await release_write
		if fail_write:
			return ERR_CANT_CREATE
		return await super.save(state)


func run(tree: SceneTree, expect: Callable) -> void:
	if not ResourceLoader.exists(FLOW_PATH):
		print("SKIP: shared activity flow is not present in this checkout")
		return
	var flow_scene := load(FLOW_PATH) as PackedScene
	var neighborhood_scene := load(NEIGHBORHOOD_PATH) as PackedScene
	var host := Control.new()
	tree.root.add_child(host)
	_check_catalog(host, neighborhood_scene, expect)

	var fixture := Minigame.new()
	var scene := PackedScene.new()
	var packed := scene.pack(fixture)
	fixture.free()
	expect.call(packed == OK, "Test-only minigame fixture packs")
	if packed == OK:
		var activity := CATALOG.find_activity(&"davi_show_poster").duplicate() as ActivityDefinition
		activity.minigame_scene = scene
		await _check_flow(tree, host, flow_scene, activity, expect)
		await _check_shell_navigation(tree, host, activity, expect)
	host.queue_free()
	await tree.process_frame


func _check_catalog(host: Control, scene: PackedScene, expect: Callable) -> void:
	var neighborhood := scene.instantiate()
	host.add_child(neighborhood)
	if NARRATIVE.available():
		neighborhood.call("populate", CATALOG, SaveState.initial(CATALOG).encode())
	else:
		neighborhood.populate(CATALOG.activities)
	var cards := neighborhood.get_node("%Encounters")
	if NARRATIVE.has_street():
		expect.call(cards.get_child_count() == 5, "Village presents all residences including the two playable roots")
	else:
		expect.call(cards.get_child_count() == CATALOG.activities.size(), "Neighborhood renders the two characters with registered activities" if NARRATIVE.available() else "Neighborhood renders the catalog activities")
	for index in range(mini(cards.get_child_count(), CATALOG.activities.size())):
		var button: Button = cards.get_child(index).get_node("Encounter/Activity")
		var definition: ActivityDefinition = CATALOG.activities[index]
		expect.call(button.disabled == (definition.minigame_scene == null),
				"Neighborhood uses the registered scene to determine availability for " + definition.activity_id)
		if definition.minigame_scene != null:
			var root := definition.minigame_scene.instantiate()
			var game := root as Minigame
			expect.call(game != null and game.configure(definition) == OK,
					"Registered minigame accepts its config for " + definition.activity_id)
			if root != null:
				root.free()
	neighborhood.queue_free()


func _check_flow(tree: SceneTree, host: Control, scene: PackedScene, activity: ActivityDefinition, expect: Callable) -> void:
	var reward := CATALOG.find_item(activity.reward_item_id)
	DirAccess.make_dir_recursive_absolute(DIRECTORY)
	var repository := GatedRepository.new(CATALOG, DIRECTORY)
	var session := GameSession.new(CATALOG, repository)
	var started := await session.start_new_game()
	expect.call(started == OK, "Activity integration starts an isolated game")
	if started != OK:
		return
	var flow := scene.instantiate()
	host.add_child(flow)
	var primary: Button = flow.get_node("%Primary")
	var back: Button = flow.get_node("%Back")
	var message: Label = flow.get_node("%Message")
	var game_host := flow.get_node("%GameHost")
	var exits: Array[StringName] = []
	flow.exit_requested.connect(func(id: StringName) -> void: exits.append(id))

	if DIALOGUE.available():
		var unchanged := _read_slots(DIRECTORY)
		flow.present(activity, reward, session)
		var presenter := flow.get_node("%DialoguePresenter") as Control
		var text := presenter.get_node("%DialogueText") as Label
		var first_key := text.text
		DIALOGUE.activate(presenter.get_node("%Advance") as Button)
		expect.call(text.text != first_key and game_host.get_child_count() == 0
				and _read_slots(DIRECTORY) == unchanged,
				"Advancing setup does not launch a minigame or persist progress")
		DIALOGUE.activate(back)
		expect.call(exits == [activity.activity_id] and _read_slots(DIRECTORY) == unchanged,
				"Back from setup emits one exit without a save")
		exits.clear()
		var resumed := GameSession.new(CATALOG, SaveRepository.new(CATALOG, DIRECTORY))
		expect.call(await resumed.continue_game() == OK and resumed.snapshot() == session.snapshot(),
				"Reload after a cancelled dialogue restores the unchanged save")
		flow.present(activity, reward, session)
		expect.call(text.text == first_key, "Reopening setup restarts from the first line")
		DIALOGUE.activate(back)
		exits.clear()
		var invalid := activity.duplicate() as ActivityDefinition
		var sequence_script = activity.get("setup_dialogue").get_script()
		var empty_sequence: Resource = sequence_script.new()
		invalid.set("setup_dialogue", empty_sequence)
		flow.present(invalid, reward, session)
		expect.call(message.text == "SHELL_ACTIVITY_UNAVAILABLE" and not primary.visible
				and not presenter.visible and game_host.get_child_count() == 0,
				"An invalid configured sequence refuses to launch instead of falling back silently")
		DIALOGUE.activate(back)
		expect.call(_read_slots(DIRECTORY) == unchanged, "An invalid dialogue does not write the save")
		exits.clear()
		var legacy := activity.duplicate() as ActivityDefinition
		legacy.set("setup_dialogue", null)
		legacy.set("resolution_dialogue", null)
		flow.present(legacy, reward, session)
		DIALOGUE.open_game(flow, legacy, expect)
		expect.call(game_host.get_child_count() == 1, "An activity without dialogue still starts the legacy template")
		DIALOGUE.activate(back)
		await tree.process_frame
		expect.call(_read_slots(DIRECTORY) == unchanged, "Cancelling the legacy route does not modify the save")
		exits.clear()

	flow.present(activity, reward, session)
	DIALOGUE.open_game(flow, activity, expect)
	var active := game_host.get_child(0) as Minigame if game_host.get_child_count() else null
	expect.call(active != null and active.activity == activity, "Activity flow configures the selected minigame")
	if active == null:
		return
	DIALOGUE.activate(back)
	await tree.process_frame
	expect.call(exits == [activity.activity_id] and session.snapshot().completed_activity_ids.is_empty(),
			"Activity cancellation returns without changing the save")

	flow.present(activity, reward, session)
	DIALOGUE.open_game(flow, activity, expect)
	active = game_host.get_child(0) as Minigame
	repository.pause_write = true
	active.finish()
	expect.call(message.text == "SHELL_ACTIVITY_SAVING" and back.disabled
			and session.snapshot().completed_activity_ids.is_empty(),
			"Activity reward stays hidden while persistence is pending")
	repository.pause_write = false
	repository.fail_write = true
	repository.release_write.emit()
	await tree.process_frame
	expect.call(message.text == "SHELL_ACTIVITY_SAVE_FAILED" and primary.visible
			and session.snapshot().completed_activity_ids.is_empty(),
			"Activity save failure exposes retry without awarding the item")

	repository.fail_write = false
	if NARRATIVE.available():
		var unsaved := _read_slots(DIRECTORY)
		primary.button_down.emit()
		flow.cancel_interaction()
		primary.pressed.emit()
		await tree.process_frame
		expect.call(message.text == "SHELL_ACTIVITY_SAVE_FAILED" and _read_slots(DIRECTORY) == unsaved,
				"A cancelled Retry press never submits the pending write")
	DIALOGUE.activate(primary)
	await tree.process_frame
	var persisted := GameSession.new(CATALOG, SaveRepository.new(CATALOG, DIRECTORY))
	var reopened := await persisted.continue_game()
	expect.call(reopened == OK and persisted.snapshot().owned_item_ids.has(reward.item_id)
			and message.text.contains(tr(reward.name_key)), "Activity retry writes the reward before presenting it")
	if DIALOGUE.available():
		var saved := _read_slots(DIRECTORY)
		expect.call(primary.visible and primary.text == "SHELL_DIALOGUE_CONTINUE",
				"The committed reward is shown before explicitly continuing to the resolution")
		DIALOGUE.activate(primary)
		var presenter := flow.get_node("%DialoguePresenter") as Control
		var closing := presenter.get_node("%DialogueText") as Label
		var sequence: Resource = activity.get("resolution_dialogue")
		var lines: Array = sequence.get("lines")
		expect.call(presenter.visible and closing.text == lines[0].get("text_key")
				and _read_slots(DIRECTORY) == saved,
				"Resolution starts with its own dialogue only after the durable reward")
		DIALOGUE.activate(back)
		expect.call(_read_slots(DIRECTORY) == saved and session.snapshot() == persisted.snapshot(),
				"Leaving the resolution preserves the committed reward and revision")
	else:
		DIALOGUE.activate(back)

	flow.present(activity, reward, session)
	DIALOGUE.open_game(flow, activity, expect)
	(game_host.get_child(0) as Minigame).finish()
	await tree.process_frame
	expect.call(message.text == "SHELL_ACTIVITY_ALREADY_REWARDED"
			and session.snapshot().owned_item_ids.count(reward.item_id) == 1,
			"Activity replay is acknowledged without duplicating the reward")
	if DIALOGUE.available():
		var saved := _read_slots(DIRECTORY)
		var exits_before := exits.size()
		expect.call(primary.visible and primary.text == "SHELL_DIALOGUE_CONTINUE",
				"Replay offers resolution without a second reward claim")
		DIALOGUE.activate(primary)
		var presenter := flow.get_node("%DialoguePresenter") as Control
		var advance := presenter.get_node("%Advance") as Button
		expect.call(presenter.visible and advance.text == "DIALOGUE_FINISH",
				"Replay presents the closing line and explicit finish")
		DIALOGUE.activate(advance)
		expect.call(exits.size() == exits_before + 1 and _read_slots(DIRECTORY) == saved,
				"Finishing replay resolution exits exactly once without writing")
	else:
		DIALOGUE.activate(back)
	await _check_conflicts(tree, flow, session, activity, expect)
	flow.queue_free()


func _check_conflicts(tree: SceneTree, flow: Node, session: GameSession,
		activity: ActivityDefinition, expect: Callable) -> void:
	var primary: Button = flow.get_node("%Primary")
	var back: Button = flow.get_node("%Back")
	var message: Label = flow.get_node("%Message")
	var game_host := flow.get_node("%GameHost")
	var competitor := GameSession.new(CATALOG, SaveRepository.new(CATALOG, DIRECTORY))
	var loaded := await competitor.continue_game()
	expect.call(loaded == OK, "Concurrent activity fixture loads the same save")
	if loaded != OK:
		return

	flow.present(activity, CATALOG.find_item(activity.reward_item_id), session)
	DIALOGUE.open_game(flow, activity, expect)
	var replaced := await competitor.start_new_game(competitor.replacement_token())
	expect.call(replaced == OK, "A competing session replaces the save during replay")
	if replaced != OK:
		return
	var replacement := _read_slots(DIRECTORY)
	(game_host.get_child(0) as Minigame).finish()
	await tree.process_frame
	if NARRATIVE.available():
		expect.call(message.text == "SHELL_SAVE_CHANGED" and not primary.visible
				and not session.snapshot().owned_item_ids.has(activity.reward_item_id)
				and session.snapshot().revision == competitor.snapshot().revision,
				"A stale replay refreshes the session without exposing a write retry")
		expect.call(_read_slots(DIRECTORY) == replacement, "A stale replay leaves both slots unchanged")
		DIALOGUE.activate(back)
		flow.present(activity, CATALOG.find_item(activity.reward_item_id), session)
		DIALOGUE.open_game(flow, activity, expect)
		(game_host.get_child(0) as Minigame).finish()
		await tree.process_frame
		expect.call(session.snapshot().owned_item_ids.count(activity.reward_item_id) == 1
				and session.snapshot().revision == competitor.snapshot().revision + 1,
				"A new explicitly selected visit may award the item to the replacement save once")
		DIALOGUE.activate(back)
	else:
		expect.call(message.text == "SHELL_SAVE_CHANGED" and primary.visible
				and not session.snapshot().owned_item_ids.has(activity.reward_item_id)
				and session.snapshot().revision == competitor.snapshot().revision,
				"A stale replay refreshes the session and asks for retry instead of claiming an acquired reward")
		expect.call(_read_slots(DIRECTORY) == replacement, "A stale replay leaves both slots unchanged")
		if not primary.visible:
			return
		DIALOGUE.activate(primary)
		await tree.process_frame
		expect.call(session.snapshot().owned_item_ids.count(activity.reward_item_id) == 1
				and session.snapshot().revision == competitor.snapshot().revision + 1,
				"An explicit retry awards the item to the replacement save once")
		DIALOGUE.activate(back)

	var other := CATALOG.find_activity(&"nataliana_lake_creature").duplicate() as ActivityDefinition
	other.minigame_scene = activity.minigame_scene
	var rival_loaded := await competitor.continue_game()
	expect.call(rival_loaded == OK, "Concurrent reward fixture reloads the replacement save")
	if rival_loaded != OK:
		return
	flow.present(other, CATALOG.find_item(other.reward_item_id), session)
	DIALOGUE.open_game(flow, other, expect)
	var granted := await competitor.complete_activity(other.activity_id)
	expect.call(granted == OK, "The competing session commits a different reward during an activity")
	if granted != OK:
		return
	var winner := _read_slots(DIRECTORY)
	(game_host.get_child(0) as Minigame).finish()
	await tree.process_frame
	expect.call(message.text == "SHELL_SAVE_CHANGED" and primary.visible
			and session.snapshot() == competitor.snapshot(),
			"A conflicting write reloads the winning session and exposes retry")
	expect.call(_read_slots(DIRECTORY) == winner, "A conflicting write preserves both winning slots")
	if not primary.visible:
		return
	DIALOGUE.activate(primary)
	await tree.process_frame
	expect.call(message.text == "SHELL_ACTIVITY_ALREADY_REWARDED" and _read_slots(DIRECTORY) == winner,
			"Retry recognizes an activity committed by another session without writing again")
	DIALOGUE.activate(back)


func _check_shell_navigation(tree: SceneTree, host: Control, activity: ActivityDefinition, expect: Callable) -> void:
	var catalog := CATALOG.duplicate() as ContentCatalog
	catalog.activities = CATALOG.activities.duplicate()
	var index := catalog.activities.find(CATALOG.find_activity(activity.activity_id))
	catalog.activities[index] = activity

	var scene := load(SHELL_PATH) as PackedScene
	var shell := scene.instantiate()
	shell.catalog = catalog
	host.add_child(shell)
	var directory := "user://mel" if shell._session.has_method("save_mel") else "user://"
	var saved := _read_slots(directory)
	var menu: Control = shell.get_node("%MainMenu")
	var resume: Button = menu.get_node("%ContinueButton")
	var home: Control = shell.get_node("%Home")
	var neighborhood: Control = shell.get_node("%Neighborhood")
	var flow: Control = shell.get_node("%ActivityFlow")
	var encounter: Button = neighborhood.get_node("%Encounters").get_child(index).get_node("Encounter/Activity")
	var primary: Button = flow.get_node("%Primary")
	var back: Button = flow.get_node("%Back")
	var cancel_message: Label = flow.get_node("%Message")
	var game_host := flow.get_node("%GameHost")

	expect.call(menu.visible and not resume.disabled, "GameShell recognizes a saved game in the test profile")
	resume.pressed.emit()
	expect.call(home.visible and not menu.visible, "GameShell Continue opens Home")
	home.get_node("%ToNeighborhood").pressed.emit()
	expect.call(neighborhood.visible and not encounter.disabled, "GameShell opens the playable Neighborhood card")
	DIALOGUE.activate(encounter)
	var intro_button := DIALOGUE.intro_button(flow, activity)
	expect.call(flow.visible and not neighborhood.visible and intro_button != null and intro_button.has_focus(),
			"GameShell routes the selected encounter to its introduction")
	DIALOGUE.open_game(flow, activity, expect)
	var game := game_host.get_child(0) as Minigame if game_host.get_child_count() else null
	expect.call(game != null and game.activity == activity, "GameShell hosts the configured scene")
	if game == null:
		return
	DIALOGUE.activate(back)
	await tree.process_frame
	expect.call(neighborhood.visible and not flow.visible and encounter.has_focus()
			and _read_slots(directory) == saved,
			"GameShell cancellation returns focus to the selected card without changing the save")

	DIALOGUE.activate(encounter)
	DIALOGUE.open_game(flow, activity, expect)
	var future := JSON.stringify({"schema_version": SaveState.SCHEMA_VERSION + 1})
	var slot := directory.path_join(SaveRepository.CURRENT)
	var written := _replace_file(slot, future)
	expect.call(written, "Shell recovery fixture replaces the current slot with a newer schema")
	if not written:
		return
	(game_host.get_child(0) as Minigame).finish()
	await tree.process_frame
	expect.call(flow.visible and cancel_message.text == "SHELL_ACTIVITY_NO_SESSION"
			and not primary.visible and _read_slots(directory) == [future, saved[1]],
			"Unusable persisted state offers a safe exit and preserves both slots")
	DIALOGUE.activate(back)
	expect.call(menu.visible and not flow.visible and resume.disabled
			and menu.get_node("%NoSave").text == "SHELL_SAVE_NEWER",
			"GameShell routes an invalidated session to the save menu with the storage status")
	expect.call(_replace_file(slot, saved[0]), "Shell recovery fixture restores the original current slot")

	var reopened := scene.instantiate()
	reopened.catalog = catalog
	shell.hide()
	host.add_child(reopened)
	var recovered_menu := reopened.get_node("%MainMenu")
	var recovered_resume: Button = recovered_menu.get_node("%ContinueButton")
	expect.call(not recovered_resume.disabled, "GameShell can reopen the restored save")
	recovered_resume.pressed.emit()
	expect.call(reopened.get_node("%Home").visible and _read_slots(directory) == saved,
			"Continue recovers Home without overwriting the restored slots")


func _read_slots(directory: String) -> Array[String]:
	return [
		FileAccess.get_file_as_string(directory.path_join(SaveRepository.CURRENT)),
		FileAccess.get_file_as_string(directory.path_join(SaveRepository.BACKUP)),
	]


func _replace_file(path: String, data: String) -> bool:
	var file := FileAccess.open(path, FileAccess.WRITE)
	if file == null:
		return false
	file.store_string(data)
	var error := file.get_error()
	file.close()
	return error == OK
