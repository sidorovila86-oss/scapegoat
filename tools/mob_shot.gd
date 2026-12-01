extends SceneTree
## Screenshot: angry crowds round the table at low contentment.
## Run (needs a window): Godot --path . -s res://tools/mob_shot.gd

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
	t.court.mood = 2
	t._refresh()
	for i in 700:
		await process_frame
	_save("res://refs/mob.png")
	quit()


func _save(path: String) -> void:
	var img := root.get_viewport().get_texture().get_image()
	img.save_png(ProjectSettings.globalize_path(path))
	print("saved ", path)
