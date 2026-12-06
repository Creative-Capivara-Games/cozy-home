extends RefCounted

const CATALOG := preload("res://content/first_slice.tres")
const FLOW_PATH := "res://scenes/activities/activity_flow.tscn"
const NEIGHBORHOOD_PATH := "res://scenes/activities/neighborhood.tscn"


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
	await _check_flow(tree, host, flow_scene, neighborhood_scene, expect)
	host.queue_free()
	await tree.process_frame


func _check_flow(
		tree: SceneTree, host: Control, flow_scene: PackedScene, neighborhood_scene: PackedScene, expect: Callable) -> void:
	var neighborhood := neighborhood_scene.instantiate()
	host.add_child(neighborhood)
	neighborhood.populate(CATALOG.activities)
	var cards := neighborhood.get_node("%Encounters")
	expect.call(cards.get_child_count() == CATALOG.activities.size(), "Neighborhood renders the catalog activities")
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

	var fixture := Minigame.new()
	var scene := PackedScene.new()
	var packed := scene.pack(fixture)
	fixture.free()
	expect.call(packed == OK, "Test-only minigame fixture packs")
	if packed != OK:
		return
	var activity := CATALOG.find_activity(&"davi_show_poster").duplicate() as ActivityDefinition
	activity.minigame_scene = scene
	var reward: ItemDefinition = CATALOG.find_item(activity.reward_item_id)

	var directory := "user://activity-integration"
	DirAccess.make_dir_recursive_absolute(directory)
	var repository := GatedRepository.new(CATALOG, directory)
	var session := GameSession.new(CATALOG, repository)
	var started := await session.start_new_game()
	expect.call(started == OK, "Activity integration starts an isolated game")
	if started != OK:
		return
	var flow := flow_scene.instantiate()
	host.add_child(flow)
	var primary: Button = flow.get_node("%Primary")
	var back: Button = flow.get_node("%Back")
	var message: Label = flow.get_node("%Message")
	var game_host := flow.get_node("%GameHost")
	var exits: Array[StringName] = []
	flow.exit_requested.connect(func(id: StringName) -> void: exits.append(id))

	flow.present(activity, reward, session)
	expect.call(message.text == activity.intro_key, "Activity flow shows the catalog introduction")
	primary.pressed.emit()
	var active := game_host.get_child(0) as Minigame if game_host.get_child_count() else null
	expect.call(active != null and active.activity == activity, "Activity flow configures the selected minigame")
	if active == null:
		return
	back.pressed.emit()
	await tree.process_frame
	expect.call(exits == [activity.activity_id] and session.snapshot().completed_activity_ids.is_empty(),
			"Activity cancellation returns without changing the save")

	flow.present(activity, reward, session)
	primary.pressed.emit()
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
	primary.pressed.emit()
	await tree.process_frame
	var persisted := GameSession.new(CATALOG, SaveRepository.new(CATALOG, directory))
	var reopened := await persisted.continue_game()
	expect.call(reopened == OK and persisted.snapshot().owned_item_ids.has(reward.item_id)
			and message.text.contains(tr(reward.name_key)), "Activity retry writes the reward before presenting it")
	back.pressed.emit()

	flow.present(activity, reward, session)
	primary.pressed.emit()
	(game_host.get_child(0) as Minigame).finish()
	await tree.process_frame
	expect.call(message.text == "SHELL_ACTIVITY_ALREADY_REWARDED"
			and session.snapshot().owned_item_ids.count(reward.item_id) == 1,
			"Activity replay is acknowledged without duplicating the reward")
