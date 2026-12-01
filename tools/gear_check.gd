extends SceneTree
## The settings gear: a click anywhere in its corner zone opens the settings.

func _init() -> void:
	_run.call_deferred()


func _wait(n: int) -> void:
	for i in n:
		await process_frame


func _click(p: Vector2) -> void:
	for down in [true, false]:
		var e := InputEventMouseButton.new()
		e.button_index = MOUSE_BUTTON_LEFT
		e.pressed = down
		e.position = p
		e.global_position = p
		root.push_input(e)
		await _wait(2)


func _run() -> void:
	var t: Control = load("res://scenes/table.tscn").instantiate()
	root.add_child(t)
	await _wait(20)
	t._close_title()
	await _wait(10)
	t._select_play()
	await _wait(30)
	# where the gear is SEEN: the screen point the curve maps onto the gear (12, 10)
	var seen := Vector2(12, 10)
	for i in 30:
		seen -= CrtCurve.bend(seen) - Vector2(12, 10)
	print("curve on ", CrtCurve.on, " ", CrtCurve.curve, " gear seen at ", seen.round())
	var xf := root.get_final_transform()
	for p in [seen, seen + Vector2(10, 8), seen + Vector2(-6, -5), Vector2(60, 50)]:
		await _click(xf * p)
		var opened: bool = is_instance_valid(t._settings)
		print("click ", p, " -> settings ", opened)
		if opened:
			t._settings.close()
			await _wait(3)
	quit()
