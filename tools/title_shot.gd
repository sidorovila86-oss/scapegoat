extends SceneTree
## Frames of the animated title (no CRT): refs/title_anim/fNN.png.
## Run (needs a window): Godot --path . -s res://tools/title_shot.gd

func _init() -> void:
	_run.call_deferred()


func _run() -> void:
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path("res://refs/title_anim"))
	var v := TitleView.new()
	root.add_child(v)
	for i in 24:
		for k in 15:
			await process_frame
		var img := root.get_viewport().get_texture().get_image()
		img.save_png(ProjectSettings.globalize_path("res://refs/title_anim/f%02d.png" % i))
	quit()
