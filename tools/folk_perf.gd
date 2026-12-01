extends SceneTree
## Townsfolk cost: time to build the path grid, time per path, time per frame.
## Run: Godot --headless --path . --fixed-fps 60 -s res://tools/folk_perf.gd

func _init() -> void:
	_run.call_deferred()


func _run() -> void:
	var t: Control = load("res://scenes/table.tscn").instantiate()
	root.add_child(t)
	for i in 5:
		await process_frame
	t._select.queue_free()
	t._select = null
	var t0 := Time.get_ticks_usec()
	t._start("queen")
	print("start (incl. city build): %.1f ms" % ((Time.get_ticks_usec() - t0) / 1000.0))
	var city: CityView = null
	for n in t.world.get_children():
		if n is CityView:
			city = n
	t0 = Time.get_ticks_usec()
	city._build_nav()
	print("path grid build: %.1f ms" % ((Time.get_ticks_usec() - t0) / 1000.0))
	# warm up, then measure the townsfolk update alone
	for i in 600:
		await process_frame
	var worst := 0.0
	var total := 0.0
	var frames := 1800
	for i in frames:
		var a := Time.get_ticks_usec()
		city._process(1.0 / 60.0)
		var dt := (Time.get_ticks_usec() - a) / 1000.0
		total += dt
		worst = maxf(worst, dt)
		await process_frame
	print("folk update: avg %.3f ms, worst %.3f ms per frame, people %d" % [total / frames, worst, city._walkers.size()])
	print("paths: ", city._path_stats)
	# one search, house far from the place
	var n := 50
	var a2 := Time.get_ticks_usec()
	for k in n:
		var h: Vector2 = city._houses[k * 7 % city._houses.size()]
		city._astar.get_point_path(city._cell(h), city._cell(city.C))
	print("one path search: %.3f ms" % ((Time.get_ticks_usec() - a2) / 1000.0 / n))
	# walker loop alone (no searches)
	city._paths_left = 0
	var a3 := Time.get_ticks_usec()
	for k in 300:
		for w in city._walkers:
			city._step_walker(w, 1.0 / 60.0, "day")
	print("walker loop: %.3f ms per frame" % ((Time.get_ticks_usec() - a3) / 1000.0 / 300))
	quit()
