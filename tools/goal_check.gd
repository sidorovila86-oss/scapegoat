extends SceneTree
## Author (2026-11-29): check the tutorial ending text and the one-off "goal" hint
## in the first real run: it must show once, and must not repeat in the next run.

var t: Control


func _init() -> void:
	_run.call_deferred()


func _wait(n: int) -> void:
	for i in n:
		await process_frame


func _close_hint() -> bool:
	if is_instance_valid(TutorialHint._open):
		print("HINT: ", TutorialHint._open.text.replace("\n", " | "))
		TutorialHint._open._close()
		return true
	return false


func _run() -> void:
	TutorialHint.memory_only = true
	TranslationServer.set_locale("en")
	t = load("res://scenes/table.tscn").instantiate()
	root.add_child(t)
	await _wait(20)

	# 1) the tutorial ending page
	t._close_title()
	await _wait(10)
	t._select_tutorial()
	await _wait(10)
	var end_text: String = tr(TutorialData.END)
	print("END has goal line: ", "Your goal" in end_text or "secret goal" in end_text)
	print("END text: ", end_text.replace("\n", " | "))

	# 2) a real run: the goal hint must appear once
	t._start("treasurer")
	await _wait(10)
	t._on_done()
	var seen := 0
	for i in 240:
		await _wait(1)
		if _close_hint():
			seen += 1
	print("hints in first real run: ", seen)
	await _wait(20)
	print("blame hint marked seen: ", TutorialHint.seen("blame"))

	# 3) a second run in the same session: no repeat
	t._start("marshal")
	await _wait(10)
	t._on_done()
	var again := 0
	for i in 240:
		await _wait(1)
		if _close_hint():
			again += 1
	print("hints in second run: ", again)
	quit()
