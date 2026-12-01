extends SceneTree
## Frames of the card juice: dealing, a card flying to the pile.
## Run (needs a window): Godot --path . -s res://tools/cards_shot.gd -> refs/cards_anim/

func _init() -> void:
	_run.call_deferred()


func _run() -> void:
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path("res://refs/cards_anim"))
	var t: Control = load("res://scenes/table.tscn").instantiate()
	root.add_child(t)
	await process_frame
	t._close_title()
	t._select.queue_free()
	t._select = null
	t._start("queen")
	var n := 0
	for i in 16:
		for k in 4:
			await process_frame
		_save("deal_%02d" % i)
	for i in 30:
		await process_frame
	# play the first card that needs no target
	for v in t.hand_views:
		if t.court.can_play(t.court.player, v.entry) == "" and not t.D.CARDS[v.card_id()].has("target"):
			t._on_card_clicked(v)
			break
	for i in 12:
		for k in 3:
			await process_frame
		_save("play_%02d" % i)
	quit()


func _save(name: String) -> void:
	var img := root.get_viewport().get_texture().get_image()
	img.save_png(ProjectSettings.globalize_path("res://refs/cards_anim/%s.png" % name))
