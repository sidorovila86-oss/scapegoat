extends SceneTree
## Screenshot of the "at once" tutorial hint over a card of the hand.
## Run (needs a window): Godot --path . -s res://tools/instant_shot.gd

func _init() -> void:
	_run.call_deferred()


func _run() -> void:
	TutorialHint.memory_only = true
	TutorialHint._loaded = true
	TutorialHint._seen = {"blame": true, "city": true, "instant": true}
	var t: Control = load("res://scenes/table.tscn").instantiate()
	root.add_child(t)
	for i in 30:
		await process_frame
	t._close_title()
	for i in 10:
		await process_frame
	t._select.queue_free()
	t._select = null
	t._start("queen")
	for i in 20:
		await process_frame
	t._on_done()
	for i in 120:
		await process_frame
	TutorialHint._seen.erase("instant")
	t._hint_instant(t.hand_views[1])
	for i in 100:
		await process_frame
	var img := root.get_viewport().get_texture().get_image()
	img.save_png(ProjectSettings.globalize_path("res://refs/hint_instant.png"))
	quit()
