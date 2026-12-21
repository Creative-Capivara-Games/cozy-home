extends SceneTree

const Layout := preload("res://experiments/home/grid/layout.gd")

func _initialize() -> void:
	var study := Layout.new()
	for fine in [false, true]:
		study.fine = fine
		print("Pitch ", 10 if fine else 20, " cm")
		for id: StringName in Layout.ITEMS:
			for surface: StringName in [&"floor", &"wall", &"shelf", &"cabinet_top"]:
				if not study.compatible(id, surface):
					continue
				var limit := study.extent(surface) - study.shape(id, surface)
				var total := 0
				var allowed := 0
				for x in range(0, limit.x + 1, study.step(surface)):
					for y in range(0, limit.y + 1, study.step(surface)):
						total += 1
						if study.evaluate(id, Layout.pose(surface, x, y)).valid:
							allowed += 1
				print(id, " on ", surface, " ", allowed, "/", total, " legal origins")
	quit()
