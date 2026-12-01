extends SceneTree
## Plays whole games through the table UI (random cards, hints closed, houses taken)
## and reports when the game stops waiting for nothing (Done stays disabled).
## Run: Godot --headless --path . -s res://tools/stuck_check.gd

const IDS := ["queen", "favourite", "bishop", "marshal", "treasurer", "mistress"]

var t: Control


func _init() -> void:
	_run.call_deferred()


func _wait(n: int) -> void:
	for i in n:
		await process_frame


func _run() -> void:
	TutorialHint.memory_only = true
	t = load("res://scenes/table.tscn").instantiate()
	root.add_child(t)
	await _wait(10)
	t._close_title()
	await _wait(5)
	var games := 0
	var rng := RandomNumberGenerator.new()
	for g in 12:
		var id: String = "favourite" if OS.get_cmdline_user_args().has("fav") else IDS[g % IDS.size()]
		t._start(id)
		await _wait(5)
		t._on_done()   # prologue
		var decrees := 0
		var stuck := false
		while t.court.game_over == "" and decrees < 60:
			await _wait(3)
			# play: put a random card or two
			if t.phase == "play":
				for k in rng.randi_range(0, 2):
					var hand: Array = t.court.player.hand
					if hand.is_empty():
						break
					var e: String = hand[rng.randi() % hand.size()]
					if t.court.can_play(t.court.player, e) == "":
						var tg: Courtier = null
						for c in t.court.alive():
							if c != t.court.player:
								tg = c
						t._do_play(e, tg)
						await _wait(4)
						t._cancel_target()
				t._on_done()
			# wait for the reveal to finish
			var f := 0
			var trace: Array = [t.phase]
			while f < 1500:
				await process_frame
				f += 1
				if t.phase != trace[-1]:
					trace.append(t.phase)
				if is_instance_valid(TutorialHint._open):
					TutorialHint._open._close()
				if t.phase == "caprice":
					t._on_done()
				if t.phase == "caprice_replace":
					t.caprice_done.emit()
				if t.phase in ["after", "over"] or t.court.game_over != "":
					break
				if t.phase == "houses":
					var front: Array = t.court.house_frontier(t.court.player)
					t._on_house_clicked(front[0])
			if t.court.game_over != "":
				break
			if t.phase != "after" or t.done_button.disabled:
				print("STUCK game ", g, " as ", id, " decree ", decrees, " phase ", t.phase, " disabled ", t.done_button.disabled)
				for l in t.court.log_lines.slice(-8):
					print("    ", l)
				print("    trace ", trace, " played ", t.court.played.size(), " hand ", t.court.player.hand)
				stuck = true
				break
			t._on_done()
			if t.phase == "houses":
				var front: Array = t.court.house_frontier(t.court.player)
				t._on_house_clicked(front[0])
				await _wait(2)
				t._on_done()
			decrees += 1
		print("game ", g, " ", id, " decrees ", decrees, " over ", t.court.game_over, " stuck ", stuck)
		games += 1
	quit()
