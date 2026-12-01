extends SceneTree
## Every card face side by side (x2), plus one revealed with its owner.
## Run (needs a window): Godot --path . -s res://tools/allcards_shot.gd -> refs/all_cards.png
const D := preload("res://scripts/court/court_data.gd")

func _init() -> void:
	_run.call_deferred()


func _run() -> void:
	TranslationServer.set_locale("ru")
	var bg := ColorRect.new()
	bg.color = Color("1d0a10")
	bg.size = Vector2(960, 540)
	root.add_child(bg)
	var ids: Array = D.CARDS.keys()
	ids.erase("inf2"); ids.erase("inf5"); ids.erase("inf9")
	var i := 0
	for id in ids:
		var v: Control = load("res://scripts/court/card_view.gd").new()
		v.setup(id)
		v.position = Vector2(8 + (i % 7) * 134, 6 + (i / 7) * 176) + Vector2(30, 42)
		v.scale = Vector2(2, 2)
		bg.add_child(v)
		i += 1
	var r: Control = load("res://scripts/court/card_view.gd").new()
	r.setup("inf3")
	r.played_by = load("res://scripts/court/courtier.gd").new("favourite")
	r.show_value = true
	r.value = -3
	r.position = Vector2(8 + (i % 7) * 134, 6 + (i / 7) * 176) + Vector2(30, 42)
	r.scale = Vector2(2, 2)
	bg.add_child(r)
	for k in 20:
		await process_frame
	var img := root.get_viewport().get_texture().get_image()
	img.save_png(ProjectSettings.globalize_path("res://refs/all_cards.png"))
	quit()
