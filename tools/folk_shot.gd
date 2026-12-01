extends SceneTree
## Townsfolk check: screenshots of the city after a while, plus who is where.
## Run (needs a window): Godot --path . --fixed-fps 60 -s res://tools/folk_shot.gd

func _init() -> void:
	_run.call_deferred()


func _run() -> void:
	var t: Control = load("res://scenes/table.tscn").instantiate()
	root.add_child(t)
	for i in 10:
		await process_frame
	t._select.queue_free()
	t._select = null
	t._start("queen")
	var city: CityView = null
	for n in t.world.get_children():
		if n is CityView:
			city = n
	for shot in 7:
		for i in 60 * 22:
			await process_frame
		var states := {}
		for w in city._walkers:
			var k: String = ["in", "walk", "loiter"][w.state] + ":" + (w.place if w.out else "home")
			states[k] = states.get(k, 0) + 1
		var outside := 0
		var tavern := 0
		for w in city._walkers:
			if w.state != 1 and not w.out:
				pass
			if w.state != 0:
				outside += 1
			if w.out and w.place == "tavern":
				tavern += 1
		print("t=", (shot + 1) * 22, "s ", city._day_phase(), " event=", city._event.get("name", "-"), "  on the street: ", outside, "/", city._walkers.size(), "  tavern: ", tavern)
		var img := root.get_viewport().get_texture().get_image()
		img.save_png(ProjectSettings.globalize_path("res://refs/folk_%d.png" % shot))
	quit()
