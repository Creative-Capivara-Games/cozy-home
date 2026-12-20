extends RefCounted

const PRESENTER := "res://scenes/ui/dialogue_presenter.tscn"
const LINE := "res://scripts/domain/dialogue_line.gd"
const SEQUENCE := "res://scripts/domain/dialogue_sequence.gd"


# The protected fixture lands before the runtime. Never preload a future Resource
# or scene, and do not infer support from the displayed words.
static func available() -> bool:
	return ResourceLoader.exists(PRESENTER)


static func setup(activity: ActivityDefinition) -> Resource:
	return activity.get("setup_dialogue") as Resource if available() else null


static func intro_button(flow: Node, activity: ActivityDefinition) -> Button:
	if setup(activity) == null:
		return flow.get_node("%Primary") as Button
	var presenter := flow.get_node_or_null("%DialoguePresenter")
	return presenter.get_node_or_null("%Advance") as Button if presenter != null else null


static func activate(button: Button) -> void:
	# The presenter requires a real press paired with a release; stale releases
	# after viewport changes or cancellation must not advance a dialogue.
	button.button_down.emit()
	button.pressed.emit()


static func open_game(flow: Node, activity: ActivityDefinition, expect: Callable) -> void:
	var sequence := setup(activity)
	var button := intro_button(flow, activity)
	if sequence == null:
		var message := flow.get_node("%Message") as Label
		expect.call(message.text == activity.intro_key and button != null and button.is_visible_in_tree(),
				"Legacy introduction remains available without a dialogue sequence")
		if button != null:
			activate(button)
		return
	var presenter := flow.get_node_or_null("%DialoguePresenter") as Control
	expect.call(presenter != null and button != null and presenter.is_visible_in_tree(),
			"Registered introduction opens its dialogue presenter")
	if presenter == null or button == null:
		return
	var speaker := presenter.get_node("%Speaker") as Label
	var text := presenter.get_node("%DialogueText") as Label
	var lines: Array = sequence.get("lines")
	for index in lines.size():
		var line: Resource = lines[index]
		var label := &"SHELL_ACTIVITY_PLAY" if index == lines.size() - 1 else &"DIALOGUE_NEXT"
		expect.call(speaker.text == line.get("speaker_name_key") and text.text == line.get("text_key")
				and button.text == label and button.is_visible_in_tree(),
				"Setup presents the ordered speaker/text and explicit action for " + String(activity.activity_id))
		activate(button)


func run(tree: SceneTree, expect: Callable) -> void:
	var name := "Dona Natalina" if available() else "Dona Nataliana"
	var translations := {
		&"SHELL_NATALIANA": name,
		&"MEMORY_LAKE_CREATURE": ("Dona Natalina jurou que a dona desse assobio mora no lago. A miniatura, por enquanto, anda quieta."
			if ResourceLoader.exists("res://assets/art/v02/wall.svg") else "Uma lembrança da história que %s contou sobre o lago." % name),
		&"ACTIVITY_NATALIANA_INTRO": "%s quer ajuda para encontrar objetos da sua história sobre o lago." % name,
		&"SEARCH_INSTRUCTIONS": "Encontre os três objetos na cena para ouvir a história da %s." % name,
	}
	for key: StringName in translations:
		expect.call(TranslationServer.translate(key) == translations[key],
				"Character display copy matches the checked-out runtime: " + String(key))
	if not available():
		print("SKIP: CH-10 dialogue presenter is not present in this checkout")
		return
	var line_script = load(LINE)
	var sequence_script = load(SEQUENCE)
	var scene := load(PRESENTER) as PackedScene
	expect.call(line_script != null and sequence_script != null and scene != null,
			"Dialogue resources and presentation scene are loadable")
	if line_script == null or sequence_script == null or scene == null:
		return
	var first: Resource = line_script.new()
	first.set("speaker_id", &"davi")
	first.set("speaker_name_key", &"SHELL_DAVI")
	first.set("text_key", &"DIALOGUE_DAVI_SETUP_1")
	var second: Resource = line_script.new()
	second.set("speaker_id", &"dona_nataliana")
	second.set("speaker_name_key", &"SHELL_NATALIANA")
	second.set("text_key", &"TEST_DIALOGUE_LONG")
	var portrait_image := Image.create_empty(16, 16, false, Image.FORMAT_RGBA8)
	portrait_image.fill(Color.WHITE)
	var portrait := ImageTexture.create_from_image(portrait_image)
	second.set("portrait", portrait)
	var sequence: Resource = sequence_script.new()
	var lines: Array = sequence.get("lines")
	expect.call(not sequence.call("is_valid"), "Empty dialogue sequence is rejected")
	lines.append(null)
	expect.call(not sequence.call("is_valid"), "Dialogue with a missing line is rejected")
	lines.clear()
	lines.append(first)
	lines.append(second)
	expect.call(sequence.call("is_valid"), "Ordered speakers and an optional portrait form a valid sequence")
	first.set("speaker_id", &"")
	expect.call(not sequence.call("is_valid"), "Dialogue line without a speaker ID is rejected")
	first.set("speaker_id", &"davi")
	first.set("text_key", &"")
	expect.call(not sequence.call("is_valid"), "Dialogue line without a text key is rejected")
	first.set("text_key", &"DIALOGUE_DAVI_SETUP_1")

	var translation := Translation.new()
	translation.locale = "pt_BR"
	translation.add_message(&"TEST_DIALOGUE_LONG", "A conversa comprida continua até o final. ".repeat(40) + "Última palavra.")
	TranslationServer.add_translation(translation)
	var host := Control.new()
	host.size = Vector2(300, 250)
	tree.root.add_child(host)
	var presenter := scene.instantiate() as Control
	presenter.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	host.add_child(presenter)
	var speaker := presenter.get_node("%Speaker") as Label
	var body := presenter.get_node("%DialogueText") as Label
	var advance := presenter.get_node("%Advance") as Button
	var picture := presenter.get_node("%Portrait") as TextureRect
	var scroll := presenter.get_node("%DialogueScroll") as ScrollContainer
	var finished: Array[bool] = []
	var cancelled: Array[bool] = []
	presenter.connect("finished", func() -> void: finished.append(true))
	presenter.connect("cancelled", func() -> void: cancelled.append(true))
	expect.call(presenter.call("present", sequence, &"DIALOGUE_FINISH"),
			"The same presenter opens a standalone sequence")
	await tree.process_frame
	expect.call(speaker.text == first.get("speaker_name_key") and body.text == first.get("text_key")
			and not picture.visible and advance.text == "DIALOGUE_NEXT",
			"Standalone starts at line one with the first speaker and no invented portrait")
	advance.button_down.emit()
	presenter.call("cancel_interaction")
	advance.pressed.emit()
	expect.call(body.text == first.get("text_key") and finished.is_empty(),
			"Cancellation clears an in-flight advance without consuming the next line")
	activate(advance)
	await tree.process_frame
	await tree.process_frame
	expect.call(speaker.text == second.get("speaker_name_key") and body.text == second.get("text_key")
			and picture.visible and picture.texture == portrait and advance.text == "DIALOGUE_FINISH",
			"Standalone advances exactly once to its second speaker, text and optional portrait")
	var bar := scroll.get_v_scroll_bar()
	expect.call(bar.max_value > bar.page and body.get_global_rect().size.y > scroll.get_global_rect().size.y,
			"Long localized text scrolls rather than exceeding the dialogue viewport")
	var button_rect := advance.get_global_rect()
	expect.call(presenter.get_global_rect().encloses(button_rect), "Finish control stays inside the dialogue viewport")
	scroll.scroll_vertical = int(bar.max_value)
	await tree.process_frame
	expect.call(scroll.scroll_vertical > 0 and body.text == second.get("text_key"),
			"Scrolling the long body neither advances dialogue nor loses the text")
	advance.button_down.emit()
	host.size = Vector2(540, 190)
	await tree.process_frame
	await tree.process_frame
	advance.pressed.emit()
	expect.call(finished.is_empty() and body.text == second.get("text_key")
			and presenter.get_global_rect().encloses(advance.get_global_rect()),
			"A short landscape viewport preserves long text and its action; stale release does not finish")
	activate(advance)
	activate(advance)
	expect.call(finished.size() == 1 and cancelled.is_empty(),
			"Standalone completes exactly once only after explicit final advance")

	expect.call(presenter.call("present", sequence, &"DIALOGUE_FINISH"), "Standalone sequence can reopen")
	expect.call(body.text == first.get("text_key") and not picture.visible,
			"Reopening restarts the ordered sequence and hides the previous speaker portrait")
	presenter.call("cancel")
	presenter.call("cancel")
	activate(advance)
	expect.call(cancelled.size() == 1 and finished.size() == 1,
			"Standalone cancellation occurs once and does not complete the sequence")
	host.queue_free()
	TranslationServer.remove_translation(translation)
	await tree.process_frame
