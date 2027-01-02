extends RefCounted

const CATALOG := preload("res://content/first_slice.tres")
const Layout := preload("res://scenes/mel/mel_layout.gd")


func run(session: GameSession, expect: Callable) -> void:
	var initial := session.snapshot()
	var board := Layout.new()
	expect.call(initial.schema_version == 6 and initial.mel == board.encode()
			and initial.owned_item_ids.size() == 9 and not initial.owned_item_ids.has(&"vintage_figure")
			and not initial.owned_item_ids.has(&"framed_show_poster"), "Mel starts without earned souvenirs")
	for step in 4:
		expect.call(board.rotate_item("sofa") and board.rotate_item("rug"), "Mel rotates over the rug")
		_round_trip(board, initial, expect)
	board.store("")
	board.apply("cabinet", board.target("cabinet", Layout.project(Vector3(2, 2, 0)), 20))
	board.apply("plant", board.target("plant", Layout.project(Vector3(2, 2, .95)), 20))
	expect.call(board.placed.get("plant", {}).get("on") == "cabinet", "Mel mounts a plant on the cabinet")
	for step in 4:
		expect.call(board.rotate_item("cabinet"), "Mel turns the occupied cabinet")
		_round_trip(board, initial, expect)
	board.store("cabinet")
	expect.call(board.placed.is_empty(), "Storing the cabinet also returns its plant")
	board.undo()
	_round_trip(board, initial, expect)

	for bad in [
		{"plant": {"mm": [100, 100, 0], "on": "cabinet"}},
		{"plant": {"mm": [524, 1632, 0], "on": "floor"}},
		{"sofa": {"mm": [-1, 1632, 0], "on": "floor"}},
		{"clock": {"mm": [21, 1280, 1570], "on": "left"}},
		{"vintage_figure": {"mm": [1320, 3055, 1710], "on": "fixed_shelf"}},
	]:
		var data := initial.duplicate(true)
		data.mel.positions.merge(bad, true)
		expect.call(SaveState.decode(data, CATALOG) == null, "Mel rejects invalid placement %s" % bad)
	for bad in [{"turns": {"sofa": 4}}, {"turns": {"plant": 1}}, {"finishes": {"floor": "sage"}},
			{"finishes": {"rug": "lilac"}}, {"finishes": {"unknown": "sage"}}]:
		var data := initial.duplicate(true)
		data.mel.merge(bad, true)
		expect.call(SaveState.decode(data, CATALOG) == null, "Mel rejects invalid edit %s" % bad)


func _round_trip(board: RefCounted, initial: Dictionary, expect: Callable) -> void:
	var data := initial.duplicate(true)
	data.mel = board.encode()
	var decoded := SaveState.decode(JSON.parse_string(JSON.stringify(data)), CATALOG)
	expect.call(decoded != null and decoded.encode() == data, "Mel preserves supports and turns through JSON")
