extends SceneTree
## Laptop-size CRT check: game screen at the window size, effect forced on vs auto.
## Run (window): Godot --path . -s res://tools/crt_shot.gd -- 1366x768

var t: Control


func _init() -> void:
	_run.call_deferred()


func _wait(n: int) -> void:
	for i in n:
		await process_frame


func _run() -> void:
	TutorialHint.memory_only = true
	TranslationServer.set_locale("ru")
	root.mode = Window.MODE_WINDOWED
	var res: Array = OS.get_cmdline_user_args()[0].split("x")
	root.size = Vector2i(int(res[0]), int(res[1]))
	t = load("res://scenes/table.tscn").instantiate()
	root.add_child(t)
	await _wait(20)
	t._close_title()
	await _wait(10)
	t._select_play()
	await _wait(10)
	t._on_done()
	await _wait(60)
	t._apply_crt()
	await _wait(5)
	_save("res://refs/crt_%s.png" % OS.get_cmdline_user_args()[0])
	print("scale ", t._screen_scale())
	quit()


func _save(path: String) -> void:
	root.get_viewport().get_texture().get_image().save_png(ProjectSettings.globalize_path(path))
