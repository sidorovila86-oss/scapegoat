extends SceneTree
const D := preload("res://scripts/court/court_data.gd")
## Balance check (no window): many games, prints stats per character, decree,
## card and city meter. Two modes: the player passive (plays nothing) and the
## player seat played by the same bot as everyone else.
## Run: Godot --headless --path . -s res://tools/balance_sim.gd

const GAMES := 600


func _init() -> void:
	if not "bot" in OS.get_cmdline_user_args():
		_run(false)
	_run(true)
	quit()


func _add(d: Dictionary, k, v := 1.0) -> void:
	d[k] = d.get(k, 0.0) + v


func _pct(a: float, b: float) -> String:
	return "%3d%%" % roundi(100.0 * a / maxf(b, 1.0))


func _run(player_bot: bool) -> void:
	print("\n================ ", "ALL SEATS BOTS" if player_bot else "PLAYER PASSIVE (plays nothing)", " — ", GAMES, " games")
	var lens := []
	var ends := {}
	var reasons := {}
	# per character
	var seats := {}; var alive_end := {}; var goal := {}; var execd := {}; var exec_day := {}
	var blame_end := {}; var coins_end := {}; var builds := {}; var as_exec := {}; var exec_ok := {}
	var blame_got := {}; var wins_last := {}
	# player seat (the chosen character)
	var p_games := {}; var p_alive := {}; var p_goal := {}; var p_won := {}
	# decrees
	var by_diff := {}; var by_diff_ok := {}
	var by_gap := {}; var by_gap_ok := {}   # diff - executor skill
	var total := 0; var ok := 0
	var cards := {}; var cards_minus := 0.0; var cards_plus := 0.0
	var fails_blame_exec := 0; var fails := 0
	var meters_end := {"mood": 0.0, "war": 0.0}
	var meters_min := {"mood": 0.0, "war": 0.0}
	var first_exec_days := []
	var exec_how := {}
	var goals_met_per_game := 0.0
	var finales := {}
	var caught := {}
	for g in GAMES:
		var c := Court.new()
		var pid: String = D.PLAYABLE[g % D.PLAYABLE.size()]
		c.start(pid, g)
		c.init_houses(CityView.house_points(c))
		if player_bot:
			c.player.is_player = false
		var mn := {"mood": c.mood, "war": c.war}
		var first_exec := -1
		var n := 0
		while c.game_over == "" and n < 400:
			# player passive: the bots already played in next_decree / start.
			var ex: Courtier = c.executor
			var diff := int(c.decree["diff"])
			var gap := diff - int(c.decree_skill(ex)["value"])
			CourtBot.caprice(c)
			for p in c.played:
				_add(cards, p["card"])
			var blame_before := {}
			for o in c.courtiers:
				blame_before[o] = o.blame
			var r := c.resolve()
			for p in c.played:
				var v := int(p.get("value", 0))
				if not p["cancelled"]:
					if v < 0:
						cards_minus += -v
						_add(seats, "sab_" + p["by"].id, -v)
					if p["card"] == "purse":
						_add(seats, "purse_" + p["by"].id, int(p["power"]))
					elif v > 0:
						cards_plus += v
			for o in c.courtiers:
				if o.blame > blame_before[o]:
					_add(blame_got, o.id, o.blame - blame_before[o])
			total += 1
			_add(by_diff, diff); _add(as_exec, ex.id)
			var gb := clampi(gap, -6, 10)
			_add(by_gap, gb)
			if r["success"]:
				ok += 1
				_add(by_diff_ok, diff); _add(by_gap_ok, gb); _add(exec_ok, ex.id)
			else:
				fails += 1
				if ex.blame > blame_before[ex]:
					fails_blame_exec += 1
			for o in r["executed"]:
				_add(execd, o.id)
				_add(exec_how, o.id + (":blame" if o.blame >= Court.blame_limit(o) else ":accused"))
				_add(exec_day, o.id, c.round_num)
				if first_exec < 0:
					first_exec = c.round_num
			for k in mn:
				mn[k] = mini(mn[k], c.get(k)) if k != "war" else maxi(mn[k], c.get(k))
			if c.game_over == "":
				c.next_decree()
			n += 1
		lens.append(c.round_num)
		ends[c.game_over] = ends.get(c.game_over, 0) + 1
		reasons[c.game_over_reason] = reasons.get(c.game_over_reason, 0) + 1
		if first_exec > 0:
			first_exec_days.append(first_exec)
		for k in meters_end:
			meters_end[k] += c.get(k)
			meters_min[k] += mn[k]
		finales[c.finale_id] = finales.get(c.finale_id, 0) + 1
		if c.story_done:
			var kk := "poisoner" if c.accused == c.poisoner else ("player" if c.accused == c.player else ("nobody" if c.accused == null else "wrong bot"))
			caught[kk] = caught.get(kk, 0) + 1
		for o in c.courtiers:
			_add(seats, o.id)
			if o.alive and c.owned(o).size() >= D.RARE_MIN_BUILDINGS:
				_add(seats, "rich3")
			if o.alive:
				_add(alive_end, o.id)
				_add(blame_end, o.id, o.blame)
				_add(coins_end, o.id, o.coins)
				_add(builds, o.id, c.owned(o).size())
			if c.game_over in ["run_end", "coup", "won"] and c.goal_met(o):
				_add(goal, o.id)
				goals_met_per_game += 1
		_add(p_games, pid)
		if c.player.alive:
			_add(p_alive, pid)
		if c.goal_met(c.player):
			_add(p_goal, pid)
		if c.player_won():
			_add(p_won, pid)
	lens.sort()
	first_exec_days.sort()
	print("days: median ", lens[lens.size() / 2], "  min ", lens[0], "  max ", lens[-1], "   decrees/game ", "%.1f" % (float(total) / GAMES))
	print("endings: ", ends)
	print("reasons: ", reasons)
	print("finales: ", finales, "   last decree executed: ", caught)
	print("games with an execution: ", _pct(first_exec_days.size(), GAMES), "   first execution day median ", first_exec_days[first_exec_days.size() / 2] if not first_exec_days.is_empty() else -1)
	var me := {}
	var mm := {}
	for k in meters_end:
		me[k] = snappedf(meters_end[k] / GAMES, 0.1)
		mm[k] = snappedf(meters_min[k] / GAMES, 0.1)
	print("meters at the end (avg): ", me, "   worst during the game (avg): ", mm, "   max ", D.METER_MAX)
	print("alive seats with 3+ buildings at the end: %.2f per game" % (seats.get("rich3", 0.0) / GAMES))
	print("goals met per game (all seats): %.2f" % (goals_met_per_game / GAMES))
	print("decree success: ", _pct(ok, total), "   failures where the executor got blame: ", _pct(fails_blame_exec, fails))
	print("influence put per decree: plus %.2f  minus %.2f" % [cards_plus / total, cards_minus / total])
	var dl := by_diff.keys(); dl.sort()
	var s := "success by difficulty:"
	for d in dl:
		s += "  %d:%s(%d)" % [d, _pct(by_diff_ok.get(d, 0.0), by_diff[d]), by_diff[d]]
	print(s)
	var gl := by_gap.keys(); gl.sort()
	s = "success by difficulty - executor skill:"
	for d in gl:
		s += "  %+d:%s(%d)" % [d, _pct(by_gap_ok.get(d, 0.0), by_gap[d]), by_gap[d]]
	print(s)
	print("\nhow they die (per 100 games): ", _how(exec_how))
	print("\nchar        survive  goal  executed  exec_day  blame_got/g  end_blame  end_coins  buildings  exec_succ")
	for id in D.PLAYABLE:
		var sn: float = seats.get(id, 0.0)
		var al: float = alive_end.get(id, 0.0)
		var ex: float = execd.get(id, 0.0)
		print("%-11s  %s   %s   %s     %5.1f      %5.2f       %4.2f      %5.1f       %4.2f     %s" % [id,
			_pct(al, sn), _pct(goal.get(id, 0.0), sn), _pct(ex, sn),
			exec_day.get(id, 0.0) / maxf(ex, 1.0), blame_got.get(id, 0.0) / maxf(sn, 1.0),
			blame_end.get(id, 0.0) / maxf(al, 1.0), coins_end.get(id, 0.0) / maxf(al, 1.0),
			builds.get(id, 0.0) / maxf(al, 1.0), _pct(exec_ok.get(id, 0.0), as_exec.get(id, 0.0))])
	s = "minus put per game:"
	for id in D.PLAYABLE:
		s += "  %s %.1f" % [id, seats.get("sab_" + id, 0.0) / GAMES]
	print(s)
	s = "purse points per game:"
	for id in D.PLAYABLE:
		s += "  %s %.1f" % [id, seats.get("purse_" + id, 0.0) / GAMES]
	print(s)
	print("\nas the PLAYER seat:  char  survive  goal  player_won")
	for id in D.PLAYABLE:
		var pg: float = p_games.get(id, 0.0)
		print("  %-11s %s  %s  %s" % [id, _pct(p_alive.get(id, 0.0), pg), _pct(p_goal.get(id, 0.0), pg), _pct(p_won.get(id, 0.0), pg)])
	var cl := cards.keys()
	cl.sort_custom(func(a, b) -> bool: return cards[a] > cards[b])
	s = "\ncards played per game:"
	for k in cl:
		s += "  %s %.1f" % [k, cards[k] / GAMES]
	print(s)


func _how(d: Dictionary) -> String:
	var out := ""
	for id in D.ORDER:
		out += "
  %-10s by blame %5.1f   accused at the end %5.1f" % [id, d.get(id + ":blame", 0.0) * 100.0 / GAMES, d.get(id + ":accused", 0.0) * 100.0 / GAMES]
	return out
