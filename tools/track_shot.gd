extends SceneTree
## Screenshot of the story strip in the top bar (start and the last decree).
## Run (needs a window): Godot --path . -s res://tools/track_shot.gd

func _init() -> void:
	_run.call_deferred()


func _run() -> void:
	TranslationServer.set_locale("ru")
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
	for i in 60:
		await process_frame
	_save("res://refs/track_a.png")
	t.court.story_part = 4
	t.court.story_queue.clear()
	t._refresh()
	for i in 5:
		await process_frame
	_save("res://refs/track_b.png")
	quit()


func _save(path: String) -> void:
	var img := root.get_viewport().get_texture().get_image()
	img.save_png(ProjectSettings.globalize_path(path))
