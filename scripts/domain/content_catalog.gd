class_name ContentCatalog
extends Resource

enum EpisodeStatus { LOCKED, AVAILABLE, COMPLETED }

@export var room: RoomDefinition
@export var items: Array[ItemDefinition] = []
@export var activities: Array[ActivityDefinition] = []
@export var npcs: Array[NpcDefinition] = []
@export var story_arcs: Array[StoryArcDefinition] = []
@export var episodes: Array[EpisodeDefinition] = []
@export var residences: Array[ResidenceDefinition] = []


func find_item(id: StringName) -> ItemDefinition:
	for item in items:
		if item != null and item.item_id == id:
			return item
	return null


func find_activity(id: StringName) -> ActivityDefinition:
	for activity in activities:
		if activity != null and activity.activity_id == id:
			return activity
	return null


func find_npc(id: StringName) -> NpcDefinition:
	for npc in npcs:
		if npc != null and npc.npc_id == id:
			return npc
	return null


func find_arc(id: StringName) -> StoryArcDefinition:
	for arc in story_arcs:
		if arc != null and arc.arc_id == id:
			return arc
	return null


func find_episode(id: StringName) -> EpisodeDefinition:
	for episode in episodes:
		if episode != null and episode.episode_id == id:
			return episode
	return null


func find_episode_for_activity(id: StringName) -> EpisodeDefinition:
	if not id.is_empty():
		for episode in episodes:
			if episode != null and episode.activity_id == id:
				return episode
	return null


func effective_setup_dialogue(id: StringName) -> DialogueSequence:
	var episode := find_episode(id)
	if episode == null:
		return null
	var activity := find_activity(episode.activity_id)
	return episode.setup_dialogue if episode.setup_dialogue != null else (
			activity.setup_dialogue if activity != null else null)


func effective_resolution_dialogue(id: StringName) -> DialogueSequence:
	var episode := find_episode(id)
	if episode == null:
		return null
	var activity := find_activity(episode.activity_id)
	return episode.resolution_dialogue if episode.resolution_dialogue != null else (
			activity.resolution_dialogue if activity != null else null)


func is_episode_completed(id: StringName, snapshot: Dictionary) -> bool:
	var episode := find_episode(id)
	if episode == null:
		return false
	if episode.is_dialogue_only():
		return _has_completion(snapshot, &"completed_dialogue_episode_ids", id)
	return _has_completion(snapshot, &"completed_activity_ids", episode.activity_id)


func episode_status(id: StringName, snapshot: Dictionary) -> EpisodeStatus:
	var episode := find_episode(id)
	if episode == null:
		return EpisodeStatus.LOCKED
	if is_episode_completed(id, snapshot):
		return EpisodeStatus.COMPLETED
	for required_id: StringName in episode.prerequisite_episode_ids:
		if not is_episode_completed(required_id, snapshot):
			return EpisodeStatus.LOCKED
	for required_id: StringName in episode.prerequisite_activity_ids:
		if not _has_completion(snapshot, &"completed_activity_ids", required_id):
			return EpisodeStatus.LOCKED
	return EpisodeStatus.AVAILABLE


func _has_completion(snapshot: Dictionary, field: StringName, id: StringName) -> bool:
	var completed: Variant = snapshot.get(field, [])
	return completed is Array and completed.has(id)


## Called before narrative use and by catalog tests. The empty triplet preserves
## pre-CH-11 synthetic catalogs (e.g. domain tests of an independent activity).
func validate_narrative() -> Array[String]:
	var errors: Array[String] = []
	if npcs.is_empty() and story_arcs.is_empty() and episodes.is_empty():
		return errors
	if npcs.is_empty() or story_arcs.is_empty() or episodes.is_empty():
		errors.append("Incomplete narrative catalog")
	var translation := load("res://content/ui/shell.pt_BR.po") as Translation
	var keys: Dictionary[StringName, bool] = {}
	if translation != null:
		for key: String in translation.get_message_list():
			if not translation.get_message(key).strip_edges().is_empty():
				keys[StringName(key)] = true
	else:
		errors.append("Missing Portuguese translation catalog")

	var npc_ids: Dictionary[StringName, bool] = {}
	for npc in npcs:
		if npc == null or not _register_id(npc.npc_id, npc_ids):
			errors.append("Missing or duplicate NPC ID")
		elif not keys.has(npc.name_key):
			errors.append("Missing NPC name translation: %s" % npc.npc_id)

	var arc_ids: Dictionary[StringName, bool] = {}
	var listed: Dictionary[StringName, StringName] = {}
	for arc in story_arcs:
		if arc == null or not _register_id(arc.arc_id, arc_ids):
			errors.append("Missing or duplicate arc ID")
			continue
		if not npc_ids.has(arc.lead_npc_id) or not keys.has(arc.title_key) \
				or arc.episode_ids.is_empty():
			errors.append("Invalid arc metadata: %s" % arc.arc_id)
		for episode_id in arc.episode_ids:
			var episode := find_episode(episode_id)
			if episode == null or episode.arc_id != arc.arc_id or listed.has(episode_id):
				errors.append("Invalid or duplicate arc membership: %s" % episode_id)
			else:
				listed[episode_id] = arc.arc_id

	var item_ids: Dictionary[StringName, bool] = {}
	for item in items:
		if item == null or not _register_id(item.item_id, item_ids):
			errors.append("Missing or duplicate item ID")
			continue
		if not keys.has(item.name_key) or (not item.memory_key.is_empty() and not keys.has(item.memory_key)):
			errors.append("Missing item translation: %s" % item.item_id)

	var activity_ids: Dictionary[StringName, bool] = {}
	var playable: Dictionary[StringName, bool] = {}
	var rewards: Dictionary[StringName, bool] = {}
	for activity in activities:
		if activity == null or not _register_id(activity.activity_id, activity_ids):
			errors.append("Missing or duplicate activity ID")
			continue
		if not item_ids.has(activity.reward_item_id) or rewards.has(activity.reward_item_id) \
				or room == null or room.starter_item_ids.has(activity.reward_item_id):
			errors.append("Missing, duplicate or starter reward: %s" % activity.activity_id)
		rewards[activity.reward_item_id] = true
		var host := find_npc(activity.npc_id)
		if host == null or host.name_key != activity.npc_name_key \
				or not keys.has(activity.title_key):
			errors.append("Invalid activity identity or title: %s" % activity.activity_id)
		if activity.minigame_scene != null:
			if not _valid_minigame(activity):
				errors.append("Invalid minigame scene or configuration: %s" % activity.activity_id)
			else:
				playable[activity.activity_id] = true
			if activity.config is SearchConfig:
				for target: SearchTarget in activity.config.targets:
					if target == null or not keys.has(target.name_key):
						errors.append("Missing search target translation: %s" % activity.activity_id)

	var episode_ids: Dictionary[StringName, bool] = {}
	var mapped: Dictionary[StringName, StringName] = {}
	for episode in episodes:
		if episode == null or not _register_id(episode.episode_id, episode_ids):
			errors.append("Missing or duplicate episode ID")
			continue
		if not arc_ids.has(episode.arc_id) or listed.get(episode.episode_id) != episode.arc_id:
			errors.append("Episode not listed in own arc: %s" % episode.episode_id)
		if not npc_ids.has(episode.host_npc_id) \
				or not episode.participant_npc_ids.has(episode.host_npc_id):
			errors.append("Missing episode host/participant: %s" % episode.episode_id)
		var participants: Dictionary[StringName, bool] = {}
		for participant in episode.participant_npc_ids:
			if not npc_ids.has(participant) or not _register_id(participant, participants):
				errors.append("Invalid or duplicate participant: %s" % episode.episode_id)
		if not keys.has(episode.title_key) or not keys.has(episode.summary_key):
			errors.append("Missing episode title or summary translation: %s" % episode.episode_id)

		if not episode.is_dialogue_only():
			if not playable.has(episode.activity_id) or mapped.has(episode.activity_id):
				errors.append("Invalid or duplicate mapped activity: %s" % episode.activity_id)
			else:
				mapped[episode.activity_id] = episode.episode_id
			var activity := find_activity(episode.activity_id)
			if activity != null:
				if activity.npc_id != episode.host_npc_id:
					errors.append("Mismatched activity host: %s" % episode.episode_id)
				_validate_sequence(activity.setup_dialogue, participants, keys, errors, episode.episode_id)
				_validate_sequence(activity.resolution_dialogue, participants, keys, errors, episode.episode_id)
				if effective_setup_dialogue(episode.episode_id) == null and not keys.has(activity.intro_key):
					errors.append("Missing activity introduction: %s" % episode.activity_id)
		elif episode.setup_dialogue == null:
			errors.append("Dialogue-only episode needs a sequence: %s" % episode.episode_id)
		_validate_sequence(episode.setup_dialogue, participants, keys, errors, episode.episode_id)
		_validate_sequence(episode.resolution_dialogue, participants, keys, errors, episode.episode_id)
	for id: StringName in playable:
		if not mapped.has(id):
			errors.append("Playable activity has no episode: %s" % id)

	# Normalize both prerequisite lists to episode edges. A mapped activity
	# edge must resolve to a playable episode, not a preview or a bypass.
	var edges: Dictionary[StringName, Array] = {}
	for episode in episodes:
		if episode == null or not episode_ids.has(episode.episode_id):
			continue
		var requirements: Array[StringName] = []
		for id in episode.prerequisite_episode_ids:
			if not episode_ids.has(id) or id == episode.episode_id or requirements.has(id):
				errors.append("Invalid episode prerequisite: %s -> %s" % [episode.episode_id, id])
			else:
				requirements.append(id)
		for activity_id in episode.prerequisite_activity_ids:
			var id: StringName = mapped.get(activity_id, &"")
			if id.is_empty() or id == episode.episode_id or requirements.has(id):
				errors.append("Invalid activity prerequisite: %s -> %s" % [episode.episode_id, activity_id])
			else:
				requirements.append(id)
		edges[episode.episode_id] = requirements

	# The AND graph is reachable iff every dependency can be resolved from
	# roots. An unresolved set on this finite graph indicates a cycle or its
	# downstream dependants. No recursion limit or implicit arc order.
	var reachable: Dictionary[StringName, bool] = {}
	var grew := true
	while grew:
		grew = false
		for id: StringName in edges:
			if reachable.has(id):
				continue
			var ready := true
			for requirement: StringName in edges[id]:
				if not reachable.has(requirement):
					ready = false
					break
			if ready:
				reachable[id] = true
				grew = true
	for id: StringName in episode_ids:
		if not reachable.has(id):
			errors.append("Unreachable episode (prerequisite cycle or dependency): %s" % id)
	_validate_residences(errors)
	return errors


func _validate_residences(errors: Array[String]) -> void:
	var residents: Dictionary[StringName, bool] = {}
	var visits: Dictionary[StringName, bool] = {}
	var homes := 0
	for house in residences:
		if house == null or not house.house_rect.has_area() or not Rect2(0, 0, 1, 1).encloses(house.house_rect):
			errors.append("Invalid map location")
			continue
		if house.resident_ids.is_empty():
			homes += 1
		if house.resident_ids.is_empty() != house.episode_ids.is_empty():
			errors.append("Only the player home has no visits")
		for resident in house.resident_ids:
			if find_npc(resident) == null or not _register_id(resident, residents):
				errors.append("Unknown or duplicate resident: %s" % resident)
		var local: Dictionary[StringName, bool] = {}
		for id in house.episode_ids:
			var episode := find_episode(id)
			if episode == null or not _register_id(id, local) or not house.resident_ids.any(
					func(resident: StringName) -> bool: return episode.participant_npc_ids.has(resident)):
				errors.append("Unknown, duplicate or unrelated visit: %s" % id)
			visits[id] = true
	if homes != 1:
		errors.append("The street needs one player home")
	for episode in episodes:
		if episode != null and not visits.has(episode.episode_id):
			errors.append("Unmapped episode: %s" % episode.episode_id)


func _register_id(id: StringName, seen: Dictionary[StringName, bool]) -> bool:
	if String(id).strip_edges().is_empty() or seen.has(id):
		return false
	seen[id] = true
	return true


func _validate_sequence(sequence: DialogueSequence, participants: Dictionary[StringName, bool],
		keys: Dictionary[StringName, bool], errors: Array[String], episode_id: StringName) -> void:
	if sequence == null:
		return
	if not sequence.is_valid():
		errors.append("Invalid dialogue sequence: %s" % episode_id)
		return
	for line: DialogueLine in sequence.lines:
		var speaker := find_npc(line.speaker_id)
		if speaker == null or not participants.has(line.speaker_id) \
				or line.speaker_name_key != speaker.name_key \
				or not keys.has(line.speaker_name_key) or not keys.has(line.text_key):
			errors.append("Invalid dialogue speaker or translation: %s" % episode_id)


func _valid_minigame(activity: ActivityDefinition) -> bool:
	# The existing Minigame contract owns validation of each template/config.
	# Configure a temporary off-tree instance; no input or save side effects.
	var instance := activity.minigame_scene.instantiate()
	var minigame := instance as Minigame
	var valid := minigame != null and minigame.configure(activity) == OK
	if instance != null:
		instance.free()
	return valid
