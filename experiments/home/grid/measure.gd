extends SceneTree

const Layout := preload("res://experiments/home/grid/layout.gd")


func _initialize() -> void:
	var study := Layout.new()
	for percent: int in Layout.LEVELS:
		study.growth_percent = percent
		print("Depth ", percent, "%")
		for id: StringName in Layout.ITEMS:
			for surface: StringName in [&"floor", &"wall", &"shelf", &"cabinet_top"]:
				if study.compatible(id, surface):
					_measure(study, id, surface)
	quit()


func _measure(study: Layout, id: StringName, surface: StringName) -> void:
	var size := study.shape(id, surface)
	var limit := study.extent(surface) - size
	var step := study.step(surface)
	var total := 0
	var allowed := 0
	var reachable := 0
	for x in range(0, limit.x + 1, step):
		for y in range(0, limit.y + 1, step):
			total += 1
			var at := Layout.pose(surface, x, y)
			var result := study.evaluate(id, at)
			if result.valid:
				allowed += 1
				var anchor := study.anchor(id, result.scene)
				var pick := study.target(id, anchor)
				if pick.valid and pick.at == at:
					reachable += 1
	print(id, " on ", surface, " ", allowed, "/", total, " legal origins, ", reachable, " reachable")
	if surface == &"floor":
		var fit := study.extent(surface) / size
		var back := study.magnification(size.y)
		var front := study.magnification(Layout.DEPTH)
		print("  Empty floor tiling ", fit.x, " x ", fit.y,
				", apparent growth %.1f%%" % ((front / back - 1.0) * 100))
