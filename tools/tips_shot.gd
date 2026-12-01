extends SceneTree
## Screenshots of the tooltip, the Shift window and a tutorial hint.
## Run (needs a window): Godot --path . -s res://tools/tips_shot.gd

func _init() -> void:
	_run.call_deferred()


func _run() -> void:
	TutorialHint.memory_only = true
	var t: Control = load("res://scenes/table.tscn").instantiate()
	root.add_child(t)
	for i in 10:
		await process_frame
	t._close_title()
	t._select.queue_free()
	t._select = null
	t._start("queen")
	t._on_done()   # close the prologue page
	for i in 90:
		await process_frame
	var v = t.hand_views[t.hand_views.size() - 1]
	v.hovered = true
	t._on_card_hover(v, true)
	for i in 4:
		await process_frame
	await process_frame
	_save("res://refs/tip_short.png")
	t._toggle_detail()
	for i in 12:
		await process_frame
	_save("res://refs/tip_more.png")
	t._hide_tip()
	TutorialHint.show_once(t, "blame", t.tr("For a failure the executor takes the blame. Three blames - execution."),
		t.seats[t.court.player.id].get_global_rect())
	for i in 20:
		await process_frame
	_save("res://refs/hint_blame.png")
	quit()


func _save(path: String) -> void:
	var img := root.get_viewport().get_texture().get_image()
	img.save_png(ProjectSettings.globalize_path(path))
	print("saved ", path)
