extends SceneTree
## Checks the city building rules for every player choice (author):
## no building on a street, under a portrait or the UI, on the square, outside the wall.
## Run: Godot --headless --path . -s res://tools/city_check.gd

func _init() -> void:
	var D := preload("res://scripts/court/court_data.gd")
	var total := 0
	for id in D.PLAYABLE:
		var court := Court.new()
		court.start(id, 1)
		var city := CityView.new()
		root.add_child(city)
		city.setup(court)
		var bad := city.check_layout()
		total += bad.size()
		print(id, ": ", "ok" if bad.is_empty() else str(bad))
		city.queue_free()
	print("problems: ", total)
	quit()
