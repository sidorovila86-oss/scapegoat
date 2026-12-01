extends SceneTree
## Screenshot: epic (±5) and legendary (±9) influence in the hand.
## Run (needs a window): Godot --path . -s res://tools/rare_shot.gd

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
	for i in 90:
		await process_frame
	t.court.player.hand.append("inf5")
	t.court.player.hand.append("inf9")
	t._rebuild_hand()
	for i in 20:
		await process_frame
	_save("res://refs/rare_flare.png")
	for i in 70:
		await process_frame
	_save("res://refs/rare_hand.png")
	quit()


func _save(path: String) -> void:
	var img := root.get_viewport().get_texture().get_image()
	img.save_png(ProjectSettings.globalize_path(path))
	print("saved ", path)
