extends SceneTree
## Plays the tutorial through: screenshots of the hints and the end, outcome of every step.
## Run (needs a window): Godot --path . -s res://tools/tutorial_shot.gd

const PLAYS := [["inf2", "inf1", "inf1"], [], ["inf2", "inf1", "kickback"], ["@confiscate", "inf3", "inf1"], ["tagalong"], ["inf2", "inf1"]]

var t: Control


func _init() -> void:
	_run.call_deferred()


func _wait(n: int) -> void:
	for i in n:
		await process_frame


func _close_hint() -> void:
	for i in 200:
		if is_instance_valid(TutorialHint._open):
			TutorialHint._open._close()
			await _wait(3)
			return
		await process_frame


func _run() -> void:
	TutorialHint.memory_only = true
	TranslationServer.set_locale("ru")
	t = load("res://scenes/table.tscn").instantiate()
	root.add_child(t)
	await _wait(30)
	t._close_title()
	await _wait(10)
	t._select_tutorial()
	await _wait(20)
	_save("res://refs/tut_prologue.png")
	t._on_done()
	for s in PLAYS.size():
		await _wait(80)
		_save("res://refs/tut_step%d.png" % (s + 1))
		await _close_hint()
		if s == 5:
			await _wait(40)
			_save("res://refs/tut_step6b.png")
			await _close_hint()
		for e in PLAYS[s]:
			if t.court.player.hand.has(e):
				t._do_play(e, null)
				await _wait(20)
		if s == 5:
			t._on_purse()
			await _wait(10)
		t._on_done()   # reveal
		await _wait(420)
		_save("res://refs/tut_after%d.png" % (s + 1))
		await _close_hint()
		await _wait(30)
		var lines: Array = t.court.log_lines.slice(-6)
		print("STEP ", s + 1, " blame ", t.court.player.blame, " coins ", t.court.player.coins, " hand ", t.court.player.hand, " phase ", t.phase)
		for l in lines:
			print("    ", l)
		t._on_done()   # next decree / end
		await _wait(10)
	await _wait(30)
	_save("res://refs/tut_end.png")
	print("END phase ", t.phase)
	t._on_done()
	await _wait(20)
	print("after end phase ", t.phase)
	quit()


func _save(path: String) -> void:
	var img := root.get_viewport().get_texture().get_image()
	img.resize(960, 540)
	img.save_png(ProjectSettings.globalize_path(path))
