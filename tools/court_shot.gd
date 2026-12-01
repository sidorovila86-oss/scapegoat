extends SceneTree
## Screenshots of the card table: select screen, play phase, after reveal.
## Run (needs a window): Godot --path . -s res://tools/court_shot.gd

func _init() -> void:
	_run.call_deferred()


func _run() -> void:
	TutorialHint.memory_only = true
	TutorialHint._loaded = true
	TutorialHint._seen = {"blame": true, "city": true}   # hints would cover the shots
	var t: Control = load("res://scenes/table.tscn").instantiate()
	root.add_child(t)
	for i in 30:
		await process_frame
	_save("res://refs/court_title.png")
	t._close_title()
	for i in 10:
		await process_frame
	_save("res://refs/court_select.png")
	t._select.queue_free()
	t._select = null
	t._start("queen")
	for i in 20:
		await process_frame
	_save("res://refs/court_prologue.png")
	t._on_done()   # close the prologue page
	for i in 14:
		await process_frame
	_save("res://refs/court_fly.png")   # cards flying from the courtiers
	for i in 76:
		await process_frame
	_save("res://refs/court_play.png")
	t._on_done()
	for i in 360:
		await process_frame
	_save("res://refs/court_reveal.png")
	quit()


func _save(path: String) -> void:
	var img := root.get_viewport().get_texture().get_image()
	img.save_png(ProjectSettings.globalize_path(path))
	print("saved ", path)
