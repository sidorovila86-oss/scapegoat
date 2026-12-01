extends SceneTree
## Saves screenshots of the prototype screen: before and after handing a decree.
## Run (needs a window): Godot --path . -s res://tools/screenshot.gd


func _init() -> void:
	_run.call_deferred()


func _run() -> void:
	var main: Control = load("res://scenes/main.tscn").instantiate()
	root.add_child(main)
	for i in 90:
		await process_frame
	var card: OfficialCard = main.cards[1]
	card.hovered.emit(card)
	for i in 3:
		await process_frame
	_save("res://refs/proto_choose.png")
	card.picked.emit(card)
	for i in 8:
		await process_frame
	_save("res://refs/proto_result.png")
	quit()


func _save(path: String) -> void:
	var img := root.get_viewport().get_texture().get_image()
	img.save_png(ProjectSettings.globalize_path(path))
	print("saved ", path)
