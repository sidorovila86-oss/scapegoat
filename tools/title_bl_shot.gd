extends SceneTree
## Screenshot of the title screen as the game shows it (CRT included).
## Run (needs a window): Godot --path . -s res://tools/title_bl_shot.gd

func _init() -> void:
	_run.call_deferred()


func _run() -> void:
	var t: Control = load("res://scenes/table.tscn").instantiate()
	root.add_child(t)
	for i in 40:
		await process_frame
	root.get_viewport().get_texture().get_image().save_png(ProjectSettings.globalize_path("res://refs/title_blacklight_game.png"))
	quit()
