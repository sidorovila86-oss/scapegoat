extends SceneTree
## Screenshots of the story page: short and long text (the frame hugs the text).
## Run (needs a window): Godot --path . -s res://tools/page_shot.gd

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
	_save("res://refs/page_long.png")
	t._show_page("[center][b][color=#e0b040]SUCCESS[/color][/b][/center]\n[center]The king laughs for the first time since the poison.[/center]")
	for i in 20:
		await process_frame
	_save("res://refs/page_short.png")
	quit()


func _save(path: String) -> void:
	var img := root.get_viewport().get_texture().get_image()
	img.save_png(ProjectSettings.globalize_path(path))
	print("saved ", path)
