extends SceneTree
## Plays the tutorial by its plates ("guide"), through the real click handlers,
## and checks that nothing else is allowed meanwhile. Screenshots go to refs/tutg_*.png.
## Run (window): Godot --path . -s res://tools/tut_check.gd

var t: Control
var hints := 0


func _init() -> void:
	_run.call_deferred()


func _wait(n: int) -> void:
	for i in n:
		await process_frame


func _close_hints(n: int) -> void:
	for i in n:
		await process_frame
		if is_instance_valid(TutorialHint._open):
			hints += 1
			print("    hint: ", TutorialHint._open.text)
			if TutorialHint._open.text == tr(TutorialData.HOUSES_HINT):
				await _wait(15)
				_save("res://refs/tutg_houses_hint.png")
			TutorialHint._open._close()


func _view(entry: String) -> Control:
	for v in t.hand_views:
		if is_instance_valid(v) and v.entry == entry:
			return v
	return null


func _run() -> void:
	TutorialHint.memory_only = true
	TranslationServer.set_locale("ru")
	t = load("res://scenes/table.tscn").instantiate()
	root.add_child(t)
	await _wait(10)
	t._close_title()
	await _wait(5)
	t._select_tutorial()
	await _wait(5)
	t._on_done()   # prologue
	for s in TutorialData.STEPS.size():
		await _wait(30)
		if s == 1:
			_save("res://refs/tutg_flash.png")
		await _close_hints(150)
		var guide: Array = TutorialData.STEPS[s]["guide"]
		# nothing off-plate may happen: a wrong card, Done too early, a building
		var wrong := ""
		for v in t.hand_views:
			if v.entry != guide[0]["do"]:
				wrong = v.entry
		var pile: int = t.court.played.size()
		if wrong != "":
			t._on_card_clicked(_view(wrong))
		t._on_done()
		var b0: Dictionary = t.court.buildings[0]
		var coins: int = t.court.player.coins
		t._on_building_clicked(b0)
		print("step ", s + 1, " blocked: ", t.court.played.size() == pile and t.phase == "play" and t.court.player.coins == coins,
			" buyable ", t.city.buyable.size(), " done disabled ", t.done_button.disabled)
		for g in guide:
			print("  plate: ", t.guide_label.text if t.guide_panel.visible else "(none)")
			if s == 1 and g["do"] == "inf2":
				await _wait(20)
				_save("res://refs/tutg_step2.png")
			if s == 0 and g["do"] == "inf2":
				await _wait(20)
				_save("res://refs/tutg_step1.png")
			match String(g["do"]):
				"done":
					t._on_done()
				"purse":
					t._on_purse()
				"buy":
					_save("res://refs/tutg_buy.png")
					for b in t.court.buildings:
						if t.city.buyable.has(b["id"]):
							t._on_building_clicked(b)
							break
				_:
					var v: Control = _view(g["do"])
					if v == null:
						print("  MISSING card ", g["do"])
						continue
					t._on_card_clicked(v)
					if g.has("target"):
						await _wait(25)
						print("  plate: ", t.guide_label.text)
						_save("res://refs/tutg_arrow.png")
						t._on_seat_clicked(t.seats[g["target"]])
			await _close_hints(25)
		await _close_hints(400)
		print("  result: ", t.banner.text, " phase ", t.phase, " coins ", t.court.player.coins, " house area ", t.court.house_area)
		if t.court.house_area > 0.0:
			print("  plate: ", t.guide_label.text)
			t._on_done()   # take houses
			await _wait(30)
			_save("res://refs/tutg_houses.png")
			await _close_hints(30)
			print("  plate: ", t.guide_label.text, " pick ", t.city.house_pick.size())
			var front: Array = t.court.house_frontier(t.court.player)
			t._on_house_clicked(front[0])
			await _close_hints(10)
			print("  after houses: ", t.phase, " plate visible ", t.guide_panel.visible)
		t._on_done()
		await _wait(10)
	print("END phase ", t.phase, " hints ", hints)
	quit()


func _save(path: String) -> void:
	if DisplayServer.get_name() == "headless":
		return
	var img := root.get_viewport().get_texture().get_image()
	img.resize(960, 540)
	img.save_png(ProjectSettings.globalize_path(path))
