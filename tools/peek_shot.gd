extends SceneTree
## Screenshots: Rumour turns a pile card over, Night whisper shows a hand.
## Run (needs a window): Godot --path . -s res://tools/peek_shot.gd

func _init() -> void:
	_run.call_deferred()


func _run() -> void:
	TutorialHint.memory_only = true
	TutorialHint._loaded = true
	TutorialHint._seen = {"blame": true, "city": true}
	var t: Control = load("res://scenes/table.tscn").instantiate()
	root.add_child(t)
	for i in 10:
		await process_frame
	t._close_title()
	t._select.queue_free()
	t._select = null
	t._start("queen")
	t._on_done()   # prologue
	for i in 120:
		await process_frame
	var target = null
	for c in t.court.courtiers:
		if not c.is_player and not t.court._cards_by(c).is_empty():
			target = c
	if target == null:
		target = t.court.courtiers[0] if not t.court.courtiers[0].is_player else t.court.courtiers[1]
	t.court.player.hand.append("rumour")
	t._rebuild_hand()
	for i in 30:
		await process_frame
	t._do_play("rumour", target)
	for i in 30:
		await process_frame
	_save("res://refs/peek_rumour_flip.png")
	for i in 60:
		await process_frame
	_save("res://refs/peek_rumour.png")
	t.court.player.hand.append("whisper")
	t._rebuild_hand()
	for i in 30:
		await process_frame
	t._do_play("whisper", target)
	for i in 50:
		await process_frame
	_save("res://refs/peek_whisper.png")
	quit()


func _save(path: String) -> void:
	var img := root.get_viewport().get_texture().get_image()
	img.save_png(ProjectSettings.globalize_path(path))
	print("saved ", path)
