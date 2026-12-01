extends SceneTree
## Two hints in a row: closing the first must open the second (web freeze 2026-11-24).

func _init() -> void:
	_run.call_deferred()


func _run() -> void:
	TutorialHint.memory_only = true
	var p := Control.new()
	root.add_child(p)
	var done := [false, false]
	var a := func() -> void:
		await TutorialHint.show_hint(p, "one", Rect2())
		done[0] = true
	var b := func() -> void:
		await TutorialHint.show_hint(p, "two", Rect2())
		done[1] = true
	a.call()
	b.call()
	await process_frame
	var first := TutorialHint._open
	print("open: ", first.text)
	first._close()
	for i in 5:
		await process_frame
	print("second open: ", is_instance_valid(TutorialHint._open) and TutorialHint._open.text == "two", " first done ", done[0])
	TutorialHint._open._close()
	for i in 3:
		await process_frame
	print("both done: ", done)
	quit()
