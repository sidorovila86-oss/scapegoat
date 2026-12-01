extends SceneTree
## Frames of the title screen as the player sees it (animation + title CRT)
## for a GIF: refs/title_gif/fNNN.png at 960x540, every 5th frame (12 fps).
## Run (needs a window): Godot --path . -s res://tools/title_gif.gd
## then: python tools/make_gif.py

const FRAMES := 108   # 9 s: every gust and glint shows up at least once

func _init() -> void:
	_run.call_deferred()


func _run() -> void:
	var dir := ProjectSettings.globalize_path("res://refs/title_gif")
	DirAccess.make_dir_recursive_absolute(dir)
	var t: Control = load("res://scenes/table.tscn").instantiate()
	root.add_child(t)
	for i in 20:
		await process_frame
	for i in FRAMES:
		for k in 5:
			await process_frame
		var img := root.get_viewport().get_texture().get_image()
		img.resize(960, 540, Image.INTERPOLATE_BILINEAR)
		img.save_png(dir + "/f%03d.png" % i)
	quit()
