extends SceneTree
## Screenshot: houses by owner + the circle preview when placing influence.
## Run (needs a window): Godot --path . -s res://tools/houses_shot.gd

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
	if t._title != null:
		t._close_title()
	t._select.queue_free()
	t._select = null
	t._start("queen")
	t._on_done()   # prologue
	t.court.house_area = 33.0
	t._update_house_pick()
	var front: Array[int] = t.court.house_frontier(t.court.player)
	t.city._pick_hover = front[front.size() / 2]
	for i in 40:
		await process_frame
	var img := root.get_viewport().get_texture().get_image()
	img.save_png(ProjectSettings.globalize_path("res://refs/houses.png"))
	print("saved")
	quit()
