extends SceneTree
## Screenshots of the settings panel (title, and in game). Run with a window.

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
	t._open_settings()
	for i in 20:
		await process_frame
	_save("res://refs/settings_title.png")
	t._settings.close()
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
	t._open_settings()
	for i in 20:
		await process_frame
	_save("res://refs/settings_game.png")
	quit()


func _save(path: String) -> void:
	var img := root.get_viewport().get_texture().get_image()
	img.resize(960, 540)
	img.save_png(ProjectSettings.globalize_path(path))
