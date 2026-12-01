extends SceneTree
## Music: which track plays on the title, in the game, at the end; and the streams loop.

func _init() -> void:
	_run.call_deferred()


func _wait(n: int) -> void:
	for i in n:
		await process_frame


func _state(where: String) -> void:
	var m: Node = root.get_node("Music")
	var p: AudioStreamPlayer = m._players[m._on]
	print(where, ": ", m.current, " playing ", p.playing, " len ", snappedf(p.stream.get_length(), 0.1), " db ", snappedf(p.volume_db, 0.1))


func _run() -> void:
	var t: Control = load("res://scenes/table.tscn").instantiate()
	root.add_child(t)
	await _wait(150)
	_state("title")
	t._close_title()
	await _wait(10)
	t._select_play()
	await _wait(10)
	t._on_done()
	await _wait(150)
	_state("game")
	t.court.game_over = "executed"
	t._show_over()
	await _wait(150)
	_state("over")
	for id in ["feast", "bard"]:
		var s: AudioStreamWAV = load(root.get_node("Music").TRACKS[id])
		print(id, " loop_mode ", s.loop_mode, " format ", s.format)
	quit()
