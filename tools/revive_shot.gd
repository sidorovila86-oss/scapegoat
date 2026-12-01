extends SceneTree
## Screenshots: Old soldier - the portrait dies and gets up, the fortress falls.
## Run (needs a window): Godot --path . -s res://tools/revive_shot.gd

func _init() -> void:
	_run.call_deferred()


func _run() -> void:
	TutorialHint.memory_only = true
	TutorialHint._loaded = true
	TutorialHint._seen = {"blame": true, "city": true}
	var t: Control = load("res://scenes/table.tscn").instantiate()
	root.add_child(t)
	for i in 10:
		await process_frame
	t._close_title()
	t._select.queue_free()
	t._select = null
	t._start("bishop")
	t._on_done()   # prologue
	var who: Courtier = t.court.get_c("marshal")
	for b in t.court.buildings:
		if b["id"] == "fortress":
			b["owner"] = "marshal"
			b["used"] = true
	t._refresh()
	for i in 30:
		await process_frame
	t.seats[who.id].revive()
	t.city.collapse_fortress()
	t._shake = 1.4
	var marks := {12: "a", 50: "b", 80: "c", 110: "d"}
	for i in 140:
		await process_frame
		if marks.has(i):
			_save("res://refs/revive_%s.png" % marks[i])
	quit()


func _save(path: String) -> void:
	var img := root.get_viewport().get_texture().get_image()
	img.save_png(ProjectSettings.globalize_path(path))
	print("saved ", path)
